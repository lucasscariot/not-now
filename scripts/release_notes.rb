#!/usr/bin/env ruby
# frozen_string_literal: true

# Builds the App Store "What's New" text for a version.
#
# A hand-written app-store/release-notes/<version>.txt wins. Otherwise the
# text comes from that version's CHANGELOG.md section (written by
# release-please): Features, Bug Fixes and Performance entries, minus scopes
# that only matter to developers. A release with nothing user-facing gets
# FALLBACK_NOTES.
#
# Usage: ruby scripts/release_notes.rb 0.8.2
module ReleaseNotes
  USER_SECTIONS = ["Features", "Bug Fixes", "Performance Improvements"].freeze
  INTERNAL_SCOPES = %w[app-store ci build deps release main docs test tests chore].freeze
  FALLBACK_NOTES = "Bug fixes and small improvements."
  MAX_LENGTH = 4_000

  class Error < StandardError; end

  module_function

  def for_version(version, changelog_path: "CHANGELOG.md", notes_dir: "app-store/release-notes")
    override = File.join(notes_dir, "#{version}.txt")
    return read_override(override) if File.exist?(override)

    entries = File.exist?(changelog_path) ? entries_for(File.read(changelog_path), version) : []
    text = entries.empty? ? FALLBACK_NOTES : entries.map { |entry| "- #{entry}" }.join("\n")
    text.length > MAX_LENGTH ? "#{text[0, MAX_LENGTH - 3]}..." : text
  end

  # Checks every hand-written override so a bad one fails validation, not the release.
  def validate_overrides!(notes_dir = "app-store/release-notes")
    Dir.glob(File.join(notes_dir, "*.txt")).sort.each { |path| read_override(path) }
  end

  def read_override(path)
    text = File.read(path, encoding: "UTF-8").strip
    raise Error, "#{path} is empty." if text.empty?
    if text.length > MAX_LENGTH
      raise Error, "#{path} is #{text.length} characters; App Store limit is #{MAX_LENGTH}."
    end

    text
  end

  # User-facing sentences for one version's changelog section.
  def entries_for(changelog, version)
    # The boundary after the version keeps 0.8.1 from matching a 0.8.10 heading.
    section = changelog[/^## \[?#{Regexp.escape(version)}(?:\]|[ \t]|$)[^\n]*\n(.*?)(?=^## |\z)/m, 1]
    return [] unless section

    entries = []
    current = nil
    section.each_line do |line|
      if (heading = line[/^### (.+)$/, 1])
        current = heading.strip
      elsif USER_SECTIONS.include?(current) && (sentence = sentence_from(line))
        entries << sentence
      end
    end
    entries.uniq
  end

  # "* **purchase:** autofill products from links ([abc](url))" -> "Autofill products from links."
  def sentence_from(line)
    item = line[/^\s*[*-] (.+)$/, 1]
    return nil unless item

    scope = item[/\A\*\*([^*:]+):\*\*/, 1]
    return nil if scope && INTERNAL_SCOPES.include?(scope.strip.downcase)

    text = item.sub(/\A\*\*[^*]+:\*\*\s*/, "")
    text = text.gsub(/\s*\(\[[^\]]*\]\([^)]*\)\)/, "") # "([#10](url))" and "([abc123](url))"
    text = text.gsub(/\[([^\]]+)\]\([^)]*\)/, '\1').strip
    return nil if text.empty?

    text = text[0].upcase + text[1..]
    text.end_with?(".", "!", "?") ? text : "#{text}."
  end
end

if $PROGRAM_NAME == __FILE__
  version = ARGV.fetch(0) { abort "usage: ruby scripts/release_notes.rb <version>" }
  puts ReleaseNotes.for_version(version)
end
