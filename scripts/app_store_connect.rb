# frozen_string_literal: true

# Shared App Store Connect API helpers for the scripts in this directory.
#
# Credentials come from APP_STORE_CONNECT_API_KEY_ID,
# APP_STORE_CONNECT_API_ISSUER_ID and APP_STORE_CONNECT_API_PRIVATE_KEY (the raw
# .p8 contents).

require "base64"
require "json"
require "net/http"
require "openssl"
require "time"
require "uri"

BASE_URL = "https://api.appstoreconnect.apple.com"

# Version states in which App Store Connect accepts edits, a new build and a
# review submission. READY_FOR_REVIEW means the version sits in a review
# submission draft that was never sent.
EDITABLE_VERSION_STATES = %w[
  PREPARE_FOR_SUBMISSION
  READY_FOR_REVIEW
  DEVELOPER_REJECTED
  REJECTED
  METADATA_REJECTED
  INVALID_BINARY
].freeze

# States of a version that has been on the App Store. Until one exists,
# App Store Connect refuses whatsNew on the first version.
RELEASED_VERSION_STATES = %w[
  READY_FOR_SALE
  READY_FOR_DISTRIBUTION
  REPLACED_WITH_NEW_VERSION
  REMOVED_FROM_SALE
  DEVELOPER_REMOVED_FROM_SALE
].freeze

class RetryableResponse < StandardError; end

# Requests that can be sent again safely after a network error, 429 or 5xx.
RETRYABLE_METHODS = %i[get patch delete].freeze

def required_env(name)
  value = ENV.fetch(name, "").strip
  abort "Missing required environment variable: #{name}" if value.empty?
  value
end

def truthy_env?(name, default: "false")
  %w[1 true yes].include?(ENV.fetch(name, default).to_s.strip.downcase)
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

# Returns a JWT, renewed after ten minutes so long waits never send an
# expired token (Apple caps a token's lifetime at 20 minutes).
def app_store_token
  now = Time.now.to_i
  return @app_store_token if @app_store_token && now - @app_store_token_issued_at < 600

  key_id = required_env("APP_STORE_CONNECT_API_KEY_ID")
  issuer_id = required_env("APP_STORE_CONNECT_API_ISSUER_ID")
  private_key = required_env("APP_STORE_CONNECT_API_PRIVATE_KEY")

  header = { alg: "ES256", kid: key_id, typ: "JWT" }
  payload = { iss: issuer_id, iat: now, exp: now + (20 * 60), aud: "appstoreconnect-v1" }
  signing_input = "#{base64url(JSON.generate(header))}.#{base64url(JSON.generate(payload))}"
  signature = jwt_signature(signing_input, private_key)

  @app_store_token_issued_at = now
  @app_store_token = "#{signing_input}.#{base64url(signature)}"
end

def request(method, path, token = nil, payload: nil, fatal: true)
  uri = URI("#{BASE_URL}#{path}")
  request_class = {
    get: Net::HTTP::Get,
    post: Net::HTTP::Post,
    patch: Net::HTTP::Patch,
    delete: Net::HTTP::Delete
  }.fetch(method)

  attempts = 0
  begin
    attempts += 1
    request = request_class.new(uri)
    request["Accept"] = "application/json"
    request["Authorization"] = "Bearer #{token || app_store_token}"

    if payload
      request["Content-Type"] = "application/json"
      request.body = JSON.generate(payload)
    end

    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, read_timeout: 120) do |http|
      http.request(request)
    end
    status = response.code.to_i
    raise RetryableResponse, "#{status} #{response.body}" if RETRYABLE_METHODS.include?(method) && (status == 429 || status >= 500)
  rescue RetryableResponse, Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNRESET, SocketError => e
    if attempts < 4 && RETRYABLE_METHODS.include?(method)
      warn "Retrying #{method.upcase} #{path} after #{e.class}: #{e.message[0, 200]}"
      sleep(5 * attempts)
      retry
    end
    raise unless e.is_a?(RetryableResponse)
  end

  if response.code.to_i.between?(200, 299)
    response.body.to_s.empty? ? {} : JSON.parse(response.body)
  else
    message = "App Store Connect request failed (#{method.upcase} #{path}): #{response.code} #{response.body}"
    abort message if fatal

    warn message
    body = response.body.to_s.empty? ? {} : JSON.parse(response.body)
    body.merge("_error_message" => message, "_status" => response.code.to_i)
  end
end

def query(params)
  URI.encode_www_form(params)
end

def resource_attributes(resource)
  resource.fetch("attributes", {})
end

def app_store_error_details(result)
  result.fetch("errors", []).map { |error| error.fetch("detail", "") }
end

# appVersionState replaces the deprecated appStoreState; read either.
def version_state(version)
  attributes = resource_attributes(version)
  attributes["appVersionState"] || attributes["appStoreState"]
end

def editable_version?(version)
  EDITABLE_VERSION_STATES.include?(version_state(version))
end

def released_before?(versions)
  versions.any? { |item| RELEASED_VERSION_STATES.include?(version_state(item)) }
end

def find_app(token:, bundle_id:)
  apps = request(
    :get,
    "/v1/apps?#{query("filter[bundleId]" => bundle_id, "fields[apps]" => "name,bundleId,primaryLocale,contentRightsDeclaration")}",
    token
  ).fetch("data", [])

  abort "No App Store Connect app found for bundle ID #{bundle_id}." if apps.empty?

  apps.first
end

def app_store_versions(token:, app_id:)
  request(
    :get,
    "/v1/apps/#{app_id}/appStoreVersions?#{query("filter[platform]" => "IOS", "fields[appStoreVersions]" => "appStoreState,appVersionState,platform,versionString,copyright,releaseType", "limit" => 200)}",
    token
  ).fetch("data", [])
end

# App info states in which name, subtitle and age rating can still change.
EDITABLE_APP_INFO_STATES = %w[
  PREPARE_FOR_SUBMISSION
  READY_FOR_REVIEW
  DEVELOPER_REJECTED
  REJECTED
].freeze

# After the first release an app has two appInfos: the live one and the one
# for the next version. Prefer the one that can still change.
def app_info(token:, app_id:)
  app_infos = request(
    :get,
    "/v1/apps/#{app_id}/appInfos?#{query("fields[appInfos]" => "appStoreState,state")}",
    token
  ).fetch("data", [])

  abort "No appInfo resource found for app #{app_id}." if app_infos.empty?

  app_infos.find { |item| EDITABLE_APP_INFO_STATES.include?(resource_attributes(item)["state"] || resource_attributes(item)["appStoreState"]) } ||
    app_infos.first
end

# English locales the listing is published in. The metadata file holds one
# English text applied to every locale in "locales".
def metadata_locales(metadata)
  Array(metadata["locales"] || metadata["locale"])
end
