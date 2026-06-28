#!/usr/bin/env ruby
# frozen_string_literal: true

require "base64"
require "json"
require "net/http"
require "openssl"
require "time"
require "uri"

BASE_URL = "https://api.appstoreconnect.apple.com"

def required_env(name)
  value = ENV.fetch(name, "").strip
  abort "Missing required environment variable: #{name}" if value.empty?
  value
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

def request(method, path, token, payload: nil)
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
    abort "App Store Connect request failed (#{method.upcase} #{path}): #{response.code} #{response.body}"
  end

  response.body.empty? ? {} : JSON.parse(response.body)
end

def query(params)
  URI.encode_www_form(params)
end

def resource_attributes(resource)
  resource.fetch("attributes", {})
end

def update_app_info_localization(token:, app_id:, locale:, name:, subtitle:, dry_run:)
  app_infos = request(
    :get,
    "/v1/apps/#{app_id}/appInfos?#{query("fields[appInfos]" => "appStoreState")}",
    token
  ).fetch("data", [])

  abort "No appInfo resource found for app #{app_id}." if app_infos.empty?

  app_info_id = app_infos.first.fetch("id")
  localizations = request(
    :get,
    "/v1/appInfos/#{app_info_id}/appInfoLocalizations?#{query("fields[appInfoLocalizations]" => "locale,name,subtitle")}",
    token
  ).fetch("data", [])

  localization = localizations.find { |item| resource_attributes(item).fetch("locale", nil) == locale }

  payload = {
    data: {
      type: "appInfoLocalizations",
      attributes: {
        name: name,
        subtitle: subtitle
      }
    }
  }

  if localization
    localization_id = localization.fetch("id")
    current = resource_attributes(localization)
    puts "App info localization #{locale}: #{current["name"].inspect} -> #{name.inspect}"
    return if dry_run

    payload[:data][:id] = localization_id
    request(:patch, "/v1/appInfoLocalizations/#{localization_id}", token, payload: payload)
  else
    puts "Creating app info localization #{locale}: #{name.inspect}"
    return if dry_run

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

def update_keywords_if_possible(token:, app_id:, locale:, keywords:, dry_run:)
  return if keywords.empty?

  versions = request(
    :get,
    "/v1/apps/#{app_id}/appStoreVersions?#{query("filter[platform]" => "IOS", "fields[appStoreVersions]" => "appStoreState,versionString")}",
    token
  ).fetch("data", [])

  editable_states = %w[
    PREPARE_FOR_SUBMISSION
    DEVELOPER_REJECTED
    REJECTED
    METADATA_REJECTED
    INVALID_BINARY
  ]
  version = versions.find { |item| editable_states.include?(resource_attributes(item).fetch("appStoreState", nil)) }

  unless version
    warn "No editable iOS app version found; skipped keyword update."
    return
  end

  version_id = version.fetch("id")
  version_string = resource_attributes(version).fetch("versionString", version_id)
  localizations = request(
    :get,
    "/v1/appStoreVersions/#{version_id}/appStoreVersionLocalizations?#{query("fields[appStoreVersionLocalizations]" => "locale,keywords")}",
    token
  ).fetch("data", [])

  localization = localizations.find { |item| resource_attributes(item).fetch("locale", nil) == locale }
  unless localization
    warn "No App Store version localization found for #{locale} on version #{version_string}; skipped keyword update."
    return
  end

  localization_id = localization.fetch("id")
  puts "Version #{version_string} keywords #{locale}: updating #{keywords.length} characters"
  return if dry_run

  request(
    :patch,
    "/v1/appStoreVersionLocalizations/#{localization_id}",
    token,
    payload: {
      data: {
        type: "appStoreVersionLocalizations",
        id: localization_id,
        attributes: {
          keywords: keywords
        }
      }
    }
  )
rescue SystemExit
  raise
rescue StandardError => e
  warn "Keyword update skipped after App Store Connect error: #{e.message}"
end

bundle_id = ENV.fetch("APP_BUNDLE_ID", "fr.scariot.NotYet")
name = required_env("APP_STORE_NAME")
subtitle = required_env("APP_STORE_SUBTITLE")
keywords = ENV.fetch("APP_STORE_KEYWORDS", "").strip
dry_run = ENV.fetch("DRY_RUN", "false") == "true"
token = app_store_token

apps = request(
  :get,
  "/v1/apps?#{query("filter[bundleId]" => bundle_id, "fields[apps]" => "name,bundleId,primaryLocale")}",
  token
).fetch("data", [])

abort "No App Store Connect app found for bundle ID #{bundle_id}." if apps.empty?

app = apps.first
app_id = app.fetch("id")
app_attributes = resource_attributes(app)
locale = ENV.fetch("APP_STORE_LOCALE", app_attributes.fetch("primaryLocale", "en-US")).strip

puts "Updating App Store metadata for #{bundle_id} (app #{app_id}, locale #{locale}, dry_run=#{dry_run})"
update_app_info_localization(token: token, app_id: app_id, locale: locale, name: name, subtitle: subtitle, dry_run: dry_run)
update_keywords_if_possible(token: token, app_id: app_id, locale: locale, keywords: keywords, dry_run: dry_run)
puts "App Store metadata update complete."
