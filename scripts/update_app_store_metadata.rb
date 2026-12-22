#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "app_store_connect"
require_relative "release_notes"

DEFAULT_METADATA_PATH = "app-store/metadata/en-US.json"

FIELD_LIMITS = {
  ["app_info", "name"] => 30,
  ["app_info", "subtitle"] => 30,
  ["app_store_version", "promotional_text"] => 170,
  ["app_store_version", "keywords"] => 100,
  ["app_store_version", "description"] => 4_000,
  ["app_store_version", "whats_new"] => 4_000
}.freeze

REQUIRED_FIELDS = [
  ["app_info", "name"],
  ["app_info", "subtitle"],
  ["app_info", "privacy_policy_url"],
  ["app_store_version", "description"],
  ["app_store_version", "keywords"],
  ["app_store_version", "support_url"]
].freeze

URL_FIELDS = [
  ["app_info", "privacy_policy_url"],
  ["app_info", "privacy_choices_url"],
  ["app_store_version", "marketing_url"],
  ["app_store_version", "support_url"]
].freeze

def deep_fetch(hash, keys)
  keys.reduce(hash) do |current, key|
    current.is_a?(Hash) ? current[key] : nil
  end
end

def compact_hash(hash)
  hash.compact.reject { |_key, value| value.respond_to?(:empty?) && value.empty? }
end

def camelized_app_info_attributes(app_info)
  compact_hash(
    name: app_info["name"],
    subtitle: app_info["subtitle"],
    privacyPolicyUrl: app_info["privacy_policy_url"],
    privacyChoicesUrl: app_info["privacy_choices_url"]
  )
end

def camelized_version_localization_attributes(version_metadata)
  compact_hash(
    description: version_metadata["description"],
    keywords: version_metadata["keywords"],
    marketingUrl: version_metadata["marketing_url"],
    promotionalText: version_metadata["promotional_text"],
    supportUrl: version_metadata["support_url"],
    whatsNew: version_metadata["whats_new"]
  )
end

def camelized_version_attributes(version_metadata)
  compact_hash(
    copyright: version_metadata["copyright"]
  )
end

def valid_url?(value)
  uri = URI.parse(value)
  %w[http https].include?(uri.scheme) && !uri.host.to_s.empty?
rescue URI::InvalidURIError
  false
end

def blocked_version_creation?(result)
  app_store_error_details(result).any? { |detail| detail.include?("cannot create a new version") }
end

def validate_metadata!(metadata)
  REQUIRED_FIELDS.each do |keys|
    value = deep_fetch(metadata, keys)
    abort "Missing required metadata field: #{keys.join(".")}" if value.to_s.strip.empty?
  end

  locales = metadata_locales(metadata)
  abort "Metadata must list at least one App Store locale in \"locales\"." if locales.empty?
  locales.each do |locale|
    next if locale.is_a?(String) && locale.match?(/\Aen-[A-Z]{2}\z/)

    abort "Only English App Store locales are supported here (such as en-GB or en-US); got #{locale.inspect}."
  end
  abort "Metadata locales must not repeat: #{locales.inspect}." unless locales.uniq.length == locales.length

  FIELD_LIMITS.each do |keys, limit|
    value = deep_fetch(metadata, keys).to_s
    abort "#{keys.join(".")} is #{value.length} characters; App Store limit is #{limit}." if value.length > limit
  end

  URL_FIELDS.each do |keys|
    value = deep_fetch(metadata, keys).to_s.strip
    next if value.empty?

    abort "#{keys.join(".")} must be an absolute http(s) URL." unless valid_url?(value)
  end

  scan_strings(metadata) do |path, value|
    next if value.ascii_only?

    abort "#{path} contains non-ASCII text. Keep App Store metadata English-only and ASCII in this repo."
  end
end

def scan_strings(value, path = [], &block)
  case value
  when Hash
    value.each { |key, child| scan_strings(child, path + [key], &block) }
  when Array
    value.each_with_index { |child, index| scan_strings(child, path + [index], &block) }
  when String
    yield(path.join("."), value)
  end
end

def load_metadata(path)
  abort "Metadata file not found: #{path}" unless File.file?(path)

  metadata = JSON.parse(File.read(path, encoding: "UTF-8"))
  validate_metadata!(metadata)
  metadata
rescue JSON::ParserError => e
  abort "Invalid metadata JSON in #{path}: #{e.message}"
end

def update_app_info_localization(token:, app_info_id:, locale:, attributes:, dry_run:)
  localizations = request(
    :get,
    "/v1/appInfos/#{app_info_id}/appInfoLocalizations?#{query("fields[appInfoLocalizations]" => "locale,name,subtitle,privacyPolicyUrl,privacyChoicesUrl", "limit" => 200)}",
    token
  ).fetch("data", [])

  localization = localizations.find { |item| resource_attributes(item).fetch("locale", nil) == locale }

  payload = {
    data: {
      type: "appInfoLocalizations",
      attributes: attributes
    }
  }

  if localization
    localization_id = localization.fetch("id")
    puts "Updating app info localization #{locale}"
    return if dry_run

    payload[:data][:id] = localization_id
    request(:patch, "/v1/appInfoLocalizations/#{localization_id}", token, payload: payload)
  else
    puts "Creating app info localization #{locale}"
    return if dry_run

    payload[:data][:attributes] = attributes.merge(locale: locale)
    payload[:data][:relationships] = {
      appInfo: {
        data: {
          type: "appInfos",
          id: app_info_id
        }
      }
    }
    request(:post, "/v1/appInfoLocalizations", token, payload: payload)
  end
end

def create_app_store_version(token:, app_id:, version_string:, dry_run:)
  puts "Creating iOS App Store version #{version_string}"
  return { "id" => "dry-run-version", "attributes" => { "versionString" => version_string, "appStoreState" => "PREPARE_FOR_SUBMISSION" } } if dry_run

  result = request(
    :post,
    "/v1/appStoreVersions",
    token,
    fatal: false,
    payload: {
      data: {
        type: "appStoreVersions",
        attributes: {
          platform: "IOS",
          versionString: version_string
        },
        relationships: {
          app: {
            data: {
              type: "apps",
              id: app_id
            }
          }
        }
      }
    }
  )
  if blocked_version_creation?(result)
    warn "Skipping App Store version metadata for #{version_string}: App Store Connect does not allow creating a new version in the current app state."
    return nil
  end

  abort result.fetch("_error_message", "Could not create App Store version #{version_string}.") unless result.key?("data")

  result.fetch("data")
end

def rename_app_store_version(token:, version:, version_string:, dry_run:)
  version_id = version.fetch("id")
  previous = resource_attributes(version).fetch("versionString", version_id)
  puts "Renaming editable App Store version #{previous} (#{version_state(version)}) to #{version_string}"
  return version.merge("attributes" => resource_attributes(version).merge("versionString" => version_string)) if dry_run

  request(
    :patch,
    "/v1/appStoreVersions/#{version_id}",
    token,
    payload: {
      data: {
        type: "appStoreVersions",
        id: version_id,
        attributes: { versionString: version_string }
      }
    }
  ).fetch("data")
end

# Finds the App Store version to edit. When version_string has no version yet,
# it renames the editable version (Apple allows only one) if
# RENAME_EDITABLE_VERSION is set, or creates a new one. Returns nil when the
# version is already submitted or live, or cannot be created and
# REQUIRE_APP_STORE_VERSION is not set.
def resolve_app_store_version(token:, app_id:, version_string:, create_version:, dry_run:)
  versions = app_store_versions(token: token, app_id: app_id)
  require_version = truthy_env?("REQUIRE_APP_STORE_VERSION")

  if version_string.empty?
    version = versions.find { |item| editable_version?(item) }
    abort "No editable iOS App Store version found and no APP_STORE_METADATA_VERSION was provided." unless version

    return version
  end

  version = versions.find { |item| resource_attributes(item).fetch("versionString", nil) == version_string }
  if version
    return version if editable_version?(version)

    warn "App Store version #{version_string} is #{version_state(version)}, so it can no longer be edited; skipping version metadata."
    return nil
  end

  abort "No iOS App Store version #{version_string} found. Set CREATE_APP_STORE_VERSION=true to create it." unless create_version

  editable = versions.find { |item| editable_version?(item) }
  if editable && truthy_env?("RENAME_EDITABLE_VERSION")
    return rename_app_store_version(token: token, version: editable, version_string: version_string, dry_run: dry_run)
  end

  created = create_app_store_version(token: token, app_id: app_id, version_string: version_string, dry_run: dry_run)
  return created if created

  blocking = versions.reject { |item| editable_version?(item) || RELEASED_VERSION_STATES.include?(version_state(item)) }
                     .map { |item| "#{resource_attributes(item)["versionString"]} (#{version_state(item)})" }
  message = "App Store Connect would not create version #{version_string}. " \
            "Another version is still in flight: #{blocking.empty? ? "unknown" : blocking.join(", ")}. " \
            "Wait until it is approved or rejected, then run the release workflow again by hand with upload_build=false."
  abort message if require_version

  warn message
  nil
end

def update_app_store_version(token:, version:, attributes:, dry_run:)
  return unless version
  return if attributes.empty?

  version_id = version.fetch("id")
  version_string = resource_attributes(version).fetch("versionString", version_id)
  puts "Updating App Store version #{version_string}"
  return if dry_run

  request(
    :patch,
    "/v1/appStoreVersions/#{version_id}",
    token,
    payload: {
      data: {
        type: "appStoreVersions",
        id: version_id,
        attributes: attributes
      }
    }
  )
end

def update_version_localization(token:, version:, locale:, attributes:, dry_run:)
  return unless version

  version_id = version.fetch("id")
  version_string = resource_attributes(version).fetch("versionString", version_id)
  localizations = if dry_run && version_id == "dry-run-version"
                    []
                  else
                    request(
                      :get,
                      "/v1/appStoreVersions/#{version_id}/appStoreVersionLocalizations?#{query("fields[appStoreVersionLocalizations]" => "locale,description,keywords,marketingUrl,promotionalText,supportUrl,whatsNew", "limit" => 200)}",
                      token
                    ).fetch("data", [])
                  end

  localization = localizations.find { |item| resource_attributes(item).fetch("locale", nil) == locale }

  payload = {
    data: {
      type: "appStoreVersionLocalizations",
      attributes: attributes
    }
  }

  if localization
    localization_id = localization.fetch("id")
    puts "Updating version #{version_string} localization #{locale}"
    return if dry_run

    payload[:data][:id] = localization_id
    request(:patch, "/v1/appStoreVersionLocalizations/#{localization_id}", token, payload: payload)
  else
    puts "Creating version #{version_string} localization #{locale}"
    return if dry_run

    payload[:data][:attributes] = attributes.merge(locale: locale)
    payload[:data][:relationships] = {
      appStoreVersion: {
        data: {
          type: "appStoreVersions",
          id: version_id
        }
      }
    }
    request(:post, "/v1/appStoreVersionLocalizations", token, payload: payload)
  end
end

metadata_path = ENV.fetch("APP_STORE_METADATA_PATH", DEFAULT_METADATA_PATH)
metadata = load_metadata(metadata_path)
puts "Validated App Store metadata at #{metadata_path}"
begin
  ReleaseNotes.validate_overrides!
rescue ReleaseNotes::Error => e
  abort "Invalid release notes: #{e.message}"
end

if truthy_env?("VALIDATE_ONLY")
  puts "Validation only; no App Store Connect changes made."
  exit 0
end

bundle_id = ENV.fetch("APP_BUNDLE_ID", "fr.scariot.NotYet")
dry_run = truthy_env?("DRY_RUN")
create_version = truthy_env?("CREATE_APP_STORE_VERSION")
version_string = ENV.fetch("APP_STORE_METADATA_VERSION", ENV.fetch("MARKETING_VERSION", "")).strip
token = app_store_token
app = find_app(token: token, bundle_id: bundle_id)
app_id = app.fetch("id")
locales = metadata_locales(metadata)
version_metadata = metadata.fetch("app_store_version", {})

puts "Syncing App Store metadata for #{bundle_id} (app #{app_id}, locales #{locales.join(", ")}, version #{version_string.empty? ? "editable" : version_string}, dry_run=#{dry_run})"
version = resolve_app_store_version(
  token: token,
  app_id: app_id,
  version_string: version_string,
  create_version: create_version,
  dry_run: dry_run
)
# Resolve the version first: creating it also creates the appInfo that the
# next version's name and subtitle live on.
info = app_info(token: token, app_id: app_id)
info_id = info.fetch("id")
info_state = resource_attributes(info)["state"] || resource_attributes(info)["appStoreState"]
if EDITABLE_APP_INFO_STATES.include?(info_state)
  locales.each do |locale|
    update_app_info_localization(
      token: token,
      app_info_id: info_id,
      locale: locale,
      attributes: camelized_app_info_attributes(metadata.fetch("app_info")),
      dry_run: dry_run
    )
  end
else
  warn "App info is #{info_state}, so name, subtitle and privacy URLs can not change now; skipping them."
end

update_app_store_version(
  token: token,
  version: version,
  attributes: camelized_version_attributes(version_metadata),
  dry_run: dry_run
)
localization_attributes = camelized_version_localization_attributes(version_metadata)
if version && !localization_attributes.key?(:whatsNew)
  # Generated from CHANGELOG.md unless app-store/release-notes/<version>.txt exists.
  notes_version = version_string.empty? ? resource_attributes(version).fetch("versionString", "") : version_string
  localization_attributes[:whatsNew] = ReleaseNotes.for_version(notes_version) unless notes_version.empty?
end
if localization_attributes.key?(:whatsNew) && !released_before?(app_store_versions(token: token, app_id: app_id))
  puts "Skipping whatsNew: the app has no released version yet."
  localization_attributes.delete(:whatsNew)
elsif localization_attributes.key?(:whatsNew)
  puts "What's New:\n#{localization_attributes[:whatsNew]}"
end
locales.each do |locale|
  update_version_localization(
    token: token,
    version: version,
    locale: locale,
    attributes: localization_attributes,
    dry_run: dry_run
  )
end
puts "App Store metadata sync complete."
