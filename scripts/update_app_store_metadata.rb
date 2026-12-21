#!/usr/bin/env ruby
# frozen_string_literal: true

require "base64"
require "json"
require "net/http"
require "openssl"
require "time"
require "uri"

BASE_URL = "https://api.appstoreconnect.apple.com"
DEFAULT_METADATA_PATH = "app-store/metadata/en-US.json"
EDITABLE_VERSION_STATES = %w[
  PREPARE_FOR_SUBMISSION
  DEVELOPER_REJECTED
  REJECTED
  METADATA_REJECTED
  INVALID_BINARY
].freeze

# States of a version that has been on the App Store. Until one exists,
# App Store Connect refuses whatsNew on the first version.
RELEASED_VERSION_STATES = %w[
  READY_FOR_SALE
  REPLACED_WITH_NEW_VERSION
  REMOVED_FROM_SALE
  DEVELOPER_REMOVED_FROM_SALE
].freeze

FIELD_LIMITS = {
  ["app_info", "name"] => 30,
  ["app_info", "subtitle"] => 30,
  ["app_store_version", "promotional_text"] => 170,
  ["app_store_version", "keywords"] => 100,
  ["app_store_version", "description"] => 4_000,
  ["app_store_version", "whats_new"] => 4_000
}.freeze

REQUIRED_FIELDS = [
  ["locale"],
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

def required_env(name)
  value = ENV.fetch(name, "").strip
  abort "Missing required environment variable: #{name}" if value.empty?
  value
end

def truthy_env?(name)
  %w[1 true yes].include?(ENV.fetch(name, "false").downcase)
end

def base64url(value)
  Base64.urlsafe_encode64(value).delete("=")
end

def jwt_signature(signing_input, private_key)
  key = OpenSSL::PKey::EC.new(private_key.gsub("\\n", "\n"))
  der_signature = key.sign(OpenSSL::Digest.new("SHA256"), signing_input)
  sequence = OpenSSL::ASN1.decode(der_signature)

  r = sequence.value[0].value.to_s(2).rjust(32, "\0")[-32, 32]
  s = sequence.value[1].value.to_s(2).rjust(32, "\0")[-32, 32]

  r + s
end

def app_store_token
  key_id = required_env("APP_STORE_CONNECT_API_KEY_ID")
  issuer_id = required_env("APP_STORE_CONNECT_API_ISSUER_ID")
  private_key = required_env("APP_STORE_CONNECT_API_PRIVATE_KEY")
  now = Time.now.to_i

  header = { alg: "ES256", kid: key_id, typ: "JWT" }
  payload = { iss: issuer_id, iat: now, exp: now + (20 * 60), aud: "appstoreconnect-v1" }
  signing_input = "#{base64url(JSON.generate(header))}.#{base64url(JSON.generate(payload))}"
  signature = jwt_signature(signing_input, private_key)

  "#{signing_input}.#{base64url(signature)}"
end

def request(method, path, token, payload: nil, fatal: true)
  uri = URI("#{BASE_URL}#{path}")
  request_class = {
    get: Net::HTTP::Get,
    post: Net::HTTP::Post,
    patch: Net::HTTP::Patch
  }.fetch(method)
  request = request_class.new(uri)
  request["Accept"] = "application/json"
  request["Authorization"] = "Bearer #{token}"

  if payload
    request["Content-Type"] = "application/json"
    request.body = JSON.generate(payload)
  end

  response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) do |http|
    http.request(request)
  end

  unless response.code.to_i.between?(200, 299)
    message = "App Store Connect request failed (#{method.upcase} #{path}): #{response.code} #{response.body}"
    abort message if fatal

    warn message
    body = response.body.empty? ? {} : JSON.parse(response.body)
    body.merge("_error_message" => message, "_status" => response.code.to_i)
  else
    response.body.empty? ? {} : JSON.parse(response.body)
  end
end

def query(params)
  URI.encode_www_form(params)
end

def resource_attributes(resource)
  resource.fetch("attributes", {})
end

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

def app_store_error_details(result)
  result.fetch("errors", []).map { |error| error.fetch("detail", "") }
end

def blocked_version_creation?(result)
  app_store_error_details(result).any? { |detail| detail.include?("cannot create a new version") }
end

def validate_metadata!(metadata)
  REQUIRED_FIELDS.each do |keys|
    value = deep_fetch(metadata, keys)
    abort "Missing required metadata field: #{keys.join(".")}" if value.to_s.strip.empty?
  end

  locale = metadata.fetch("locale")
  abort "Only English App Store metadata is supported here; expected locale en-US, got #{locale.inspect}." unless locale == "en-US"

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

def find_app(token:, bundle_id:)
  apps = request(
    :get,
    "/v1/apps?#{query("filter[bundleId]" => bundle_id, "fields[apps]" => "name,bundleId,primaryLocale")}",
    token
  ).fetch("data", [])

  abort "No App Store Connect app found for bundle ID #{bundle_id}." if apps.empty?

  apps.first
end

def app_info(token:, app_id:)
  app_infos = request(
    :get,
    "/v1/apps/#{app_id}/appInfos?#{query("fields[appInfos]" => "appStoreState")}",
    token
  ).fetch("data", [])

  abort "No appInfo resource found for app #{app_id}." if app_infos.empty?

  app_infos.first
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

def app_store_versions(token:, app_id:)
  request(
    :get,
    "/v1/apps/#{app_id}/appStoreVersions?#{query("fields[appStoreVersions]" => "appStoreState,platform,versionString,copyright", "limit" => 200)}",
    token
  ).fetch("data", []).select { |item| resource_attributes(item).fetch("platform", "IOS") == "IOS" }
end

def editable_version?(version)
  EDITABLE_VERSION_STATES.include?(resource_attributes(version).fetch("appStoreState", nil))
end

def released_before?(versions)
  versions.any? { |item| RELEASED_VERSION_STATES.include?(resource_attributes(item).fetch("appStoreState", nil)) }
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

def resolve_app_store_version(token:, app_id:, version_string:, create_version:, dry_run:)
  versions = app_store_versions(token: token, app_id: app_id)

  if version_string.empty?
    version = versions.find { |item| editable_version?(item) }
    abort "No editable iOS App Store version found and no APP_STORE_METADATA_VERSION was provided." unless version

    return version
  end

  version = versions.find { |item| resource_attributes(item).fetch("versionString", nil) == version_string }
  if version
    state = resource_attributes(version).fetch("appStoreState", "UNKNOWN")
    abort "App Store version #{version_string} is not editable; current state is #{state}." unless editable_version?(version)

    return version
  end

  abort "No iOS App Store version #{version_string} found. Set CREATE_APP_STORE_VERSION=true to create it." unless create_version

  create_app_store_version(token: token, app_id: app_id, version_string: version_string, dry_run: dry_run)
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
locale = metadata.fetch("locale")
info = app_info(token: token, app_id: app_id)
info_id = info.fetch("id")
version_metadata = metadata.fetch("app_store_version", {})

puts "Syncing App Store metadata for #{bundle_id} (app #{app_id}, locale #{locale}, version #{version_string.empty? ? "editable" : version_string}, dry_run=#{dry_run})"
update_app_info_localization(
  token: token,
  app_info_id: info_id,
  locale: locale,
  attributes: camelized_app_info_attributes(metadata.fetch("app_info")),
  dry_run: dry_run
)

version = resolve_app_store_version(
  token: token,
  app_id: app_id,
  version_string: version_string,
  create_version: create_version,
  dry_run: dry_run
)
update_app_store_version(
  token: token,
  version: version,
  attributes: camelized_version_attributes(version_metadata),
  dry_run: dry_run
)
localization_attributes = camelized_version_localization_attributes(version_metadata)
if localization_attributes.key?(:whatsNew) && !released_before?(app_store_versions(token: token, app_id: app_id))
  puts "Skipping whatsNew: the app has no released version yet."
  localization_attributes.delete(:whatsNew)
end
update_version_localization(
  token: token,
  version: version,
  locale: locale,
  attributes: localization_attributes,
  dry_run: dry_run
)
puts "App Store metadata sync complete."
