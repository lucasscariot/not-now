#!/usr/bin/env ruby
# frozen_string_literal: true

# Takes an App Store version from "build uploaded" to "waiting for review":
#
#   1. wait until App Store Connect has processed the build, then attach it
#   2. sync app-store/screenshots/<device>/*.png to every metadata locale
#   3. check everything review needs, then submit the version for review
#
# Every step is safe to run again: an attached build, unchanged screenshots and
# an existing submission are left as they are.
#
# Environment:
#   APP_STORE_VERSION          marketing version, such as 0.8.2 (required unless VALIDATE_ONLY)
#   BUILD_NUMBER               build to attach; blank attaches the newest valid build of the version
#   SUBMIT_FOR_REVIEW          true to submit once everything is in place (default false)
#   BUILD_WAIT_MINUTES         how long to wait for Apple's processing (default 60)
#   REQUIRED_SCREENSHOT_FAMILIES  device families review needs (default "iphone,ipad")
#   DRY_RUN                    true to only read from App Store Connect and print the plan
#   VALIDATE_ONLY              true to check the local screenshots and metadata without calling Apple
#   APP_STORE_METADATA_PATH    metadata file whose "locales" receive the screenshots
#   APP_STORE_SCREENSHOTS_DIR  default app-store/screenshots
#   APP_BUNDLE_ID              default fr.scariot.NotYet

require "digest"
require_relative "app_store_connect"

DEFAULT_METADATA_PATH = "app-store/metadata/en-US.json"
DEFAULT_SCREENSHOTS_DIR = "app-store/screenshots"

# Folder under app-store/screenshots => App Store Connect display type, and
# the portrait sizes Apple accepts for it (landscape is the same, swapped).
SCREENSHOT_FOLDERS = {
  "iphone-6.9" => { type: "APP_IPHONE_67", sizes: [[1320, 2868], [1290, 2796], [1260, 2736]] },
  "iphone-6.5" => { type: "APP_IPHONE_65", sizes: [[1284, 2778], [1242, 2688]] },
  "ipad-13" => { type: "APP_IPAD_PRO_3GEN_129", sizes: [[2064, 2752], [2048, 2732]] }
}.freeze

SCREENSHOT_FAMILY_PREFIXES = {
  "iphone" => "APP_IPHONE_",
  "ipad" => "APP_IPAD_"
}.freeze

# Age rating fields that may stay empty once the questionnaire is answered.
OPTIONAL_AGE_RATING_FIELDS = %w[
  kidsAgeBand
  ageRatingOverride
  ageRatingOverrideV2
  koreaAgeRatingOverride
  gracRatingClassificationNumber
  developerAgeRatingInfoUrl
].freeze

OPEN_REVIEW_SUBMISSION_STATES = %w[READY_FOR_REVIEW WAITING_FOR_REVIEW IN_REVIEW UNRESOLVED_ISSUES].freeze

def log_step(title)
  puts
  puts "== #{title}"
end

# ---------------------------------------------------------------- screenshots

def png_size(path)
  header = File.binread(path, 33)
  abort "#{path} is not a PNG file." unless header && header.start_with?("\x89PNG\r\n\x1A\n".b) && header[12, 4] == "IHDR"

  width, height = header[16, 8].unpack("NN")
  color_type = header.getbyte(25)
  [width, height, color_type]
end

# Returns { "ipad-13" => { type:, files: [path, ...] }, ... }
def local_screenshot_sets(root)
  abort "Screenshot folder not found: #{root}" unless File.directory?(root)

  Dir.children(root).sort.each_with_object({}) do |folder, sets|
    path = File.join(root, folder)
    next unless File.directory?(path)

    spec = SCREENSHOT_FOLDERS[folder]
    abort "Unknown screenshot folder #{path}. Known folders: #{SCREENSHOT_FOLDERS.keys.join(", ")}." unless spec

    files = Dir.glob(File.join(path, "*.png")).sort
    abort "#{path} has no PNG screenshots." if files.empty?
    abort "#{path} has #{files.length} screenshots; App Store Connect takes at most 10." if files.length > 10

    files.each do |file|
      width, height, color_type = png_size(file)
      portrait = [width, height].min == width ? [width, height] : [height, width]
      unless spec[:sizes].include?(portrait)
        accepted = spec[:sizes].map { |w, h| "#{w}x#{h}" }.join(", ")
        abort "#{file} is #{width}x#{height}; #{spec[:type]} takes #{accepted} (or landscape)."
      end
      warn "::warning::#{file} has an alpha channel; App Store Connect rejects transparent screenshots." if [4, 6].include?(color_type)
    end

    sets[folder] = { type: spec[:type], files: files }
  end
end

def version_localizations(version_id)
  request(
    :get,
    "/v1/appStoreVersions/#{version_id}/appStoreVersionLocalizations?#{query("fields[appStoreVersionLocalizations]" => "locale", "limit" => 50)}"
  ).fetch("data", [])
end

# Returns [{ "id", "type" => display type, "screenshots" => [{ "id", "attributes" }] }]
def remote_screenshot_sets(localization_id)
  response = request(
    :get,
    "/v1/appStoreVersionLocalizations/#{localization_id}/appScreenshotSets?#{query(
      "fields[appScreenshotSets]" => "screenshotDisplayType,appScreenshots",
      "include" => "appScreenshots",
      "fields[appScreenshots]" => "fileName,fileSize,sourceFileChecksum,assetDeliveryState",
      "limit[appScreenshots]" => 50,
      "limit" => 50
    )}"
  )
  included = response.fetch("included", []).to_h { |item| [item.fetch("id"), item] }

  response.fetch("data", []).map do |set|
    ids = set.dig("relationships", "appScreenshots", "data") || []
    {
      "id" => set.fetch("id"),
      "type" => resource_attributes(set)["screenshotDisplayType"],
      "screenshots" => ids.map { |ref| included.fetch(ref.fetch("id"), ref) }
    }
  end
end

def screenshot_state(screenshot)
  resource_attributes(screenshot).dig("assetDeliveryState", "state")
end

def create_screenshot_set(localization_id, display_type)
  request(
    :post,
    "/v1/appScreenshotSets",
    payload: {
      data: {
        type: "appScreenshotSets",
        attributes: { screenshotDisplayType: display_type },
        relationships: {
          appStoreVersionLocalization: { data: { type: "appStoreVersionLocalizations", id: localization_id } }
        }
      }
    }
  ).fetch("data").merge("screenshots" => [])
end

def upload_parts(operations, bytes)
  operations.each do |operation|
    uri = URI(operation.fetch("url"))
    part = Net::HTTPGenericRequest.new(operation.fetch("method"), true, true, uri)
    operation.fetch("requestHeaders", []).each { |header| part[header.fetch("name")] = header.fetch("value") }
    part.body = bytes.byteslice(operation.fetch("offset"), operation.fetch("length"))

    attempts = 0
    begin
      attempts += 1
      response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: uri.scheme == "https", read_timeout: 120) { |http| http.request(part) }
      raise "upload part failed: #{response.code} #{response.body.to_s[0, 300]}" unless response.code.to_i.between?(200, 299)
    rescue StandardError => e
      raise if attempts >= 3

      warn "Retrying screenshot upload part after #{e.message}"
      sleep(5 * attempts)
      retry
    end
  end
end

def upload_screenshot(set_id, path)
  bytes = File.binread(path)
  checksum = Digest::MD5.hexdigest(bytes)
  reservation = request(
    :post,
    "/v1/appScreenshots",
    payload: {
      data: {
        type: "appScreenshots",
        attributes: { fileName: File.basename(path), fileSize: bytes.bytesize },
        relationships: { appScreenshotSet: { data: { type: "appScreenshotSets", id: set_id } } }
      }
    }
  ).fetch("data")
  screenshot_id = reservation.fetch("id")

  upload_parts(resource_attributes(reservation).fetch("uploadOperations", []), bytes)
  request(
    :patch,
    "/v1/appScreenshots/#{screenshot_id}",
    payload: {
      data: {
        type: "appScreenshots",
        id: screenshot_id,
        attributes: { uploaded: true, sourceFileChecksum: checksum }
      }
    }
  )
  screenshot_id
end

def wait_for_screenshots(ids, timeout_seconds: 600)
  deadline = Time.now + timeout_seconds
  pending = ids.dup
  until pending.empty?
    pending.reject! do |id|
      screenshot = request(:get, "/v1/appScreenshots/#{id}?#{query("fields[appScreenshots]" => "fileName,assetDeliveryState")}").fetch("data")
      state = screenshot_state(screenshot)
      if state == "FAILED"
        errors = resource_attributes(screenshot).dig("assetDeliveryState", "errors")
        abort "App Store Connect could not process screenshot #{resource_attributes(screenshot)["fileName"]}: #{JSON.generate(errors)}"
      end
      state == "COMPLETE"
    end
    break if pending.empty?

    abort "Screenshots still processing after #{timeout_seconds / 60} minutes: #{pending.join(", ")}" if Time.now > deadline
    sleep 10
  end
end

def sync_screenshot_set(localization, local_set, remote_sets, dry_run:)
  locale = resource_attributes(localization)["locale"]
  label = "#{locale} #{local_set[:type]}"
  local_checksums = local_set[:files].map { |file| Digest::MD5.file(file).hexdigest }
  remote = remote_sets.find { |set| set["type"] == local_set[:type] }
  remote_checksums = remote ? remote["screenshots"].map { |shot| resource_attributes(shot)["sourceFileChecksum"] } : []
  failed = remote && remote["screenshots"].any? { |shot| screenshot_state(shot) == "FAILED" }

  if remote_checksums == local_checksums && !failed
    puts "#{label}: #{local_checksums.length} screenshots already up to date"
    unfinished = remote["screenshots"].reject { |shot| screenshot_state(shot) == "COMPLETE" }.map { |shot| shot.fetch("id") }
    wait_for_screenshots(unfinished) unless dry_run || unfinished.empty?
    return
  end

  puts "#{label}: replacing #{remote_checksums.length} screenshots with #{local_checksums.length} from the repository"
  return if dry_run

  remote ||= create_screenshot_set(localization.fetch("id"), local_set[:type])
  remote["screenshots"].each { |shot| request(:delete, "/v1/appScreenshots/#{shot.fetch("id")}") }

  ids = local_set[:files].map do |file|
    puts "  uploading #{File.basename(file)}"
    upload_screenshot(remote.fetch("id"), file)
  end
  wait_for_screenshots(ids)

  request(
    :patch,
    "/v1/appScreenshotSets/#{remote.fetch("id")}/relationships/appScreenshots",
    payload: { data: ids.map { |id| { type: "appScreenshots", id: id } } }
  )
end

def sync_screenshots(version, locales, local_sets, dry_run:)
  log_step "Screenshots"
  localizations = version_localizations(version.fetch("id"))

  locales.each do |locale|
    localization = localizations.find { |item| resource_attributes(item)["locale"] == locale }
    unless localization
      abort "Version #{resource_attributes(version)["versionString"]} has no #{locale} localization. Run the metadata sync first." unless dry_run

      puts "#{locale}: no localization yet; the metadata sync creates it before screenshots upload"
      next
    end

    remote_sets = remote_screenshot_sets(localization.fetch("id"))
    local_sets.each_value { |local_set| sync_screenshot_set(localization, local_set, remote_sets, dry_run: dry_run) }
  end
end

# --------------------------------------------------------------------- builds

def find_build(app_id, version_string, build_number)
  params = {
    "filter[app]" => app_id,
    "filter[preReleaseVersion.version]" => version_string,
    "fields[builds]" => "version,processingState,uploadedDate,expired,usesNonExemptEncryption",
    "sort" => "-uploadedDate",
    "limit" => 20
  }
  params["filter[version]"] = build_number unless build_number.empty?
  builds = request(:get, "/v1/builds?#{query(params)}").fetch("data", [])
  return builds.first unless build_number.empty?

  # Without a build number, take the newest build Apple has finished with.
  builds.find { |build| resource_attributes(build)["processingState"] == "VALID" && !resource_attributes(build)["expired"] } ||
    builds.first
end

def wait_for_build(app_id, version_string, build_number, timeout_minutes:, dry_run:)
  log_step "Build"
  label = build_number.empty? ? "newest build of #{version_string}" : "build #{version_string} (#{build_number})"
  deadline = Time.now + (timeout_minutes * 60)

  loop do
    build = find_build(app_id, version_string, build_number)
    state = build ? resource_attributes(build)["processingState"] : "not listed yet"
    puts "#{Time.now.utc.strftime("%H:%M:%S")} #{label}: #{state}"

    return build if state == "VALID"
    abort "App Store Connect could not process #{label}: #{state}. Check the email Apple sent about it." if %w[INVALID FAILED].include?(state)
    if dry_run
      puts "Dry run: not waiting for processing."
      return nil
    end
    abort "#{label} was still #{state} after #{timeout_minutes} minutes. Run the workflow again with upload_build=false to resume." if Time.now > deadline

    sleep 30
  end
end

def attach_build(version, build, dry_run:)
  version_id = version.fetch("id")
  current = request(:get, "/v1/appStoreVersions/#{version_id}/build?#{query("fields[builds]" => "version")}", nil, fatal: false)
  current_id = current.dig("data", "id")
  build_label = "build #{resource_attributes(build)["version"]}"

  if current_id == build.fetch("id")
    puts "#{build_label} is already attached to version #{resource_attributes(version)["versionString"]}"
    return
  end

  puts "Attaching #{build_label} to version #{resource_attributes(version)["versionString"]}"
  return if dry_run

  request(
    :patch,
    "/v1/appStoreVersions/#{version_id}/relationships/build",
    payload: { data: { type: "builds", id: build.fetch("id") } }
  )
end

# ------------------------------------------------------------------ preflight

def resource_exists?(path)
  result = request(:get, path, nil, fatal: false)
  !result.key?("_status") && result.key?("data")
end

def preflight_problems(app, version, locales, required_families)
  problems = []
  app_id = app.fetch("id")
  version_id = version.fetch("id")

  info = app_info(token: nil, app_id: app_id)
  age_rating = request(:get, "/v1/appInfos/#{info.fetch("id")}/ageRatingDeclaration", nil, fatal: false)
  if age_rating.key?("_status")
    problems << "Age rating: no declaration found. Answer the questionnaire under App Information."
  else
    unanswered = resource_attributes(age_rating.fetch("data")).select { |key, value| value.nil? && !OPTIONAL_AGE_RATING_FIELDS.include?(key) }.keys
    problems << "Age rating: unanswered questions #{unanswered.join(", ")}. Answer them under App Information." unless unanswered.empty?
  end

  problems << "Content rights: not declared. Set it under App Information." if resource_attributes(app)["contentRightsDeclaration"].nil?

  prices = request(:get, "/v1/apps/#{app_id}/appPriceSchedule?#{query("include" => "manualPrices", "limit[manualPrices]" => 1)}", nil, fatal: false)
  manual_prices = prices.dig("data", "relationships", "manualPrices", "data") || []
  problems << "Pricing: no price schedule. Set a price (Free is fine) under Pricing and Availability." if prices.key?("_status") || manual_prices.empty?

  availability = request(:get, "/v1/apps/#{app_id}/appAvailabilityV2", nil, fatal: false)
  if availability.key?("_status")
    problems << "Availability: no territories set. Choose them under Pricing and Availability."
  else
    territories = request(
      :get,
      "/v2/appAvailabilities/#{availability.dig("data", "id")}/territoryAvailabilities?#{query("fields[territoryAvailabilities]" => "available", "limit" => 200)}",
      nil,
      fatal: false
    )
    available = territories.fetch("data", []).any? { |item| resource_attributes(item)["available"] }
    problems << "Availability: the app is not available in any territory." unless available
  end

  build = request(:get, "/v1/appStoreVersions/#{version_id}/build?#{query("fields[builds]" => "version,processingState,usesNonExemptEncryption")}", nil, fatal: false)
  build_attributes = build["data"] ? resource_attributes(build["data"]) : nil
  if build_attributes.nil?
    problems << "Build: none attached to the version."
  else
    problems << "Build: #{build_attributes["version"]} is #{build_attributes["processingState"]}, not VALID." unless build_attributes["processingState"] == "VALID"
    if build_attributes["usesNonExemptEncryption"].nil?
      problems << "Build: export compliance is unanswered. Keep ITSAppUsesNonExemptEncryption in Info.plist or answer it in App Store Connect."
    end
  end

  review = request(:get, "/v1/appStoreVersions/#{version_id}/appStoreReviewDetail", nil, fatal: false)
  review_attributes = review["data"] ? resource_attributes(review["data"]) : {}
  missing_contact = %w[contactFirstName contactLastName contactPhone contactEmail].select { |key| review_attributes[key].to_s.strip.empty? }
  problems << "App Review information: missing #{missing_contact.join(", ")}. Fill it in on the version page." unless missing_contact.empty?

  localizations = version_localizations(version_id)
  locales.each do |locale|
    localization = localizations.find { |item| resource_attributes(item)["locale"] == locale }
    unless localization
      problems << "#{locale}: no version localization."
      next
    end

    complete_types = remote_screenshot_sets(localization.fetch("id")).select do |set|
      !set["screenshots"].empty? && set["screenshots"].all? { |shot| screenshot_state(shot) == "COMPLETE" }
    end.map { |set| set["type"] }

    required_families.each do |family|
      prefix = SCREENSHOT_FAMILY_PREFIXES.fetch(family) { abort "Unknown screenshot family #{family}; use #{SCREENSHOT_FAMILY_PREFIXES.keys.join(" or ")}." }
      next if complete_types.any? { |type| type.start_with?(prefix) }

      problems << "#{locale}: no finished #{family} screenshots. Add a folder under #{DEFAULT_SCREENSHOTS_DIR}/ (such as #{family == "ipad" ? "ipad-13" : "iphone-6.9"})."
    end
  end

  problems
end

# ----------------------------------------------------------------- submission

def version_in_submission?(submission_id, version_id)
  items = request(
    :get,
    "/v1/reviewSubmissions/#{submission_id}/items?#{query("include" => "appStoreVersion", "fields[reviewSubmissionItems]" => "state,appStoreVersion", "limit" => 50)}"
  ).fetch("data", [])
  items.any? { |item| item.dig("relationships", "appStoreVersion", "data", "id") == version_id }
end

def submit_for_review(app_id, version, dry_run:)
  log_step "Review submission"
  version_id = version.fetch("id")
  version_string = resource_attributes(version)["versionString"]

  submissions = request(
    :get,
    "/v1/reviewSubmissions?#{query("filter[app]" => app_id, "filter[platform]" => "IOS", "filter[state]" => OPEN_REVIEW_SUBMISSION_STATES.join(","), "limit" => 20)}"
  ).fetch("data", [])

  sent = submissions.find { |item| resource_attributes(item)["state"] != "READY_FOR_REVIEW" && version_in_submission?(item.fetch("id"), version_id) }
  if sent
    puts "Version #{version_string} is already submitted (#{resource_attributes(sent)["state"]})."
    return
  end

  draft = submissions.find { |item| resource_attributes(item)["state"] == "READY_FOR_REVIEW" }
  if dry_run
    puts "Dry run: would #{draft ? "reuse draft submission #{draft.fetch("id")}" : "create a review submission"}, add version #{version_string} and submit it."
    return
  end

  draft ||= request(
    :post,
    "/v1/reviewSubmissions",
    payload: {
      data: {
        type: "reviewSubmissions",
        attributes: { platform: "IOS" },
        relationships: { app: { data: { type: "apps", id: app_id } } }
      }
    }
  ).fetch("data")
  submission_id = draft.fetch("id")

  unless version_in_submission?(submission_id, version_id)
    puts "Adding version #{version_string} to review submission #{submission_id}"
    request(
      :post,
      "/v1/reviewSubmissionItems",
      payload: {
        data: {
          type: "reviewSubmissionItems",
          relationships: {
            reviewSubmission: { data: { type: "reviewSubmissions", id: submission_id } },
            appStoreVersion: { data: { type: "appStoreVersions", id: version_id } }
          }
        }
      }
    )
  end

  puts "Submitting version #{version_string} for review"
  result = request(
    :patch,
    "/v1/reviewSubmissions/#{submission_id}",
    payload: { data: { type: "reviewSubmissions", id: submission_id, attributes: { submitted: true } } }
  )
  puts "Review submission #{submission_id} is #{resource_attributes(result.fetch("data", {}))["state"]}."
end

# ----------------------------------------------------------------------- main

def load_locales(path)
  abort "Metadata file not found: #{path}" unless File.file?(path)

  locales = metadata_locales(JSON.parse(File.read(path, encoding: "UTF-8")))
  abort "#{path} lists no locales." if locales.empty?
  locales
end

metadata_path = ENV.fetch("APP_STORE_METADATA_PATH", DEFAULT_METADATA_PATH)
screenshots_dir = ENV.fetch("APP_STORE_SCREENSHOTS_DIR", DEFAULT_SCREENSHOTS_DIR)
locales = load_locales(metadata_path)
local_sets = local_screenshot_sets(screenshots_dir)
required_families = ENV.fetch("REQUIRED_SCREENSHOT_FAMILIES", "iphone,ipad").split(",").map(&:strip).reject(&:empty?)

puts "Locales: #{locales.join(", ")}"
local_sets.each { |folder, set| puts "Screenshots #{folder} -> #{set[:type]}: #{set[:files].length} files" }

if truthy_env?("VALIDATE_ONLY")
  missing = required_families.reject { |family| local_sets.values.any? { |set| set[:type].start_with?(SCREENSHOT_FAMILY_PREFIXES.fetch(family)) } }
  warn "::warning::No local #{missing.join(" or ")} screenshots; review needs them in App Store Connect already." unless missing.empty?
  puts "Validation only; no App Store Connect requests made."
  exit 0
end

dry_run = truthy_env?("DRY_RUN")
submit = truthy_env?("SUBMIT_FOR_REVIEW")
version_string = required_env("APP_STORE_VERSION")
build_number = ENV.fetch("BUILD_NUMBER", "").strip
bundle_id = ENV.fetch("APP_BUNDLE_ID", "fr.scariot.NotYet")
timeout_minutes = Integer(ENV.fetch("BUILD_WAIT_MINUTES", "60"))

app = find_app(token: nil, bundle_id: bundle_id)
app_id = app.fetch("id")
puts "Releasing #{bundle_id} #{version_string} (app #{app_id}, build #{build_number.empty? ? "newest valid" : build_number}, submit=#{submit}, dry_run=#{dry_run})"

version = app_store_versions(token: nil, app_id: app_id).find { |item| resource_attributes(item)["versionString"] == version_string }
unless version
  abort "App Store version #{version_string} does not exist. The metadata sync creates it; run that step first." unless dry_run

  puts "Dry run: version #{version_string} does not exist yet, so there is nothing more to check."
  exit 0
end

unless editable_version?(version)
  puts "Version #{version_string} is #{version_state(version)}: it is already submitted or released. Nothing to do."
  exit 0
end

build = wait_for_build(app_id, version_string, build_number, timeout_minutes: timeout_minutes, dry_run: dry_run)
attach_build(version, build, dry_run: dry_run) if build
sync_screenshots(version, locales, local_sets, dry_run: dry_run)

log_step "Preflight"
problems = preflight_problems(app, version, locales, required_families)
if problems.empty?
  puts "Everything App Review needs is in place."
else
  problems.each { |problem| puts "::error::#{problem}" }
  if submit && !dry_run
    abort "Version #{version_string} is not ready for review. Fix the items above, then run the release workflow again with upload_build=false."
  end
end

if submit
  submit_for_review(app_id, version, dry_run: dry_run) if problems.empty? || dry_run
else
  puts "SUBMIT_FOR_REVIEW is off: version #{version_string} is ready but not submitted."
end
puts "App Store release step complete."
