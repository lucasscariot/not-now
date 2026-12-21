# frozen_string_literal: true

require "minitest/autorun"
require "tmpdir"
require_relative "release_notes"

class ReleaseNotesTest < Minitest::Test
  CHANGELOG = <<~MD
    # Changelog

    ## [0.8.2](https://github.com/x/y/compare/a...b) (2026-12-21)


    ### Bug Fixes

    * **app-store:** skip whats new before the first release ([#10](https://github.com/x/y/issues/10)) ([62f50c6](https://github.com/x/y/commit/62f50c6))

    ## [0.8.0](https://github.com/x/y/compare/a...b) (2026-07-13)


    ### Features

    * **purchase:** autofill products from links ([13461aa](https://github.com/x/y/commit/13461aa))
    * **ci:** cache builds ([aaaaaaa](https://github.com/x/y/commit/aaaaaaa))


    ### Bug Fixes

    * clear totals when the currency changes ([bbbbbbb](https://github.com/x/y/commit/bbbbbbb))

    ## [0.7.0](https://github.com/x/y/compare/a...b) (2026-07-01)

    ### Features

    * **decisions:** celebrate intentional choices ([28f7104](https://github.com/x/y/commit/28f7104))
  MD

  def test_turns_user_facing_entries_into_sentences
    assert_equal ["Autofill products from links.", "Clear totals when the currency changes."],
                 ReleaseNotes.entries_for(CHANGELOG, "0.8.0")
  end

  def test_stops_at_the_next_version
    assert_equal ["Celebrate intentional choices."], ReleaseNotes.entries_for(CHANGELOG, "0.7.0")
  end

  def test_internal_only_release_falls_back
    with_files(changelog: CHANGELOG) do |changelog, notes|
      assert_equal ReleaseNotes::FALLBACK_NOTES,
                   ReleaseNotes.for_version("0.8.2", changelog_path: changelog, notes_dir: notes)
    end
  end

  def test_formats_a_bulleted_list
    with_files(changelog: CHANGELOG) do |changelog, notes|
      assert_equal "- Autofill products from links.\n- Clear totals when the currency changes.",
                   ReleaseNotes.for_version("0.8.0", changelog_path: changelog, notes_dir: notes)
    end
  end

  def test_hand_written_notes_win
    with_files(changelog: CHANGELOG, override: ["0.8.0", "Faster product autofill.\n"]) do |changelog, notes|
      assert_equal "Faster product autofill.",
                   ReleaseNotes.for_version("0.8.0", changelog_path: changelog, notes_dir: notes)
    end
  end

  def test_unknown_version_falls_back
    with_files(changelog: CHANGELOG) do |changelog, notes|
      assert_equal ReleaseNotes::FALLBACK_NOTES,
                   ReleaseNotes.for_version("9.9.9", changelog_path: changelog, notes_dir: notes)
    end
  end

  def test_does_not_match_a_longer_version_with_the_same_prefix
    changelog = <<~MD
      ## [0.8.10](https://github.com/x/y/compare/a...b) (2026-12-21)

      ### Features

      * newer feature ([ccccccc](https://github.com/x/y/commit/ccccccc))

      ## 0.8.1 (2026-12-01)

      ### Features

      * older feature ([ddddddd](https://github.com/x/y/commit/ddddddd))
    MD
    assert_equal ["Older feature."], ReleaseNotes.entries_for(changelog, "0.8.1")
    assert_equal ["Newer feature."], ReleaseNotes.entries_for(changelog, "0.8.10")
  end

  def test_rejects_hand_written_notes_over_the_limit
    too_long = "a" * (ReleaseNotes::MAX_LENGTH + 1)
    with_files(changelog: CHANGELOG, override: ["0.8.0", too_long]) do |changelog, notes|
      assert_raises(ReleaseNotes::Error) do
        ReleaseNotes.for_version("0.8.0", changelog_path: changelog, notes_dir: notes)
      end
      assert_raises(ReleaseNotes::Error) { ReleaseNotes.validate_overrides!(notes) }
    end
  end

  def test_rejects_empty_hand_written_notes
    with_files(changelog: CHANGELOG, override: ["0.8.0", "  \n"]) do |_changelog, notes|
      assert_raises(ReleaseNotes::Error) { ReleaseNotes.validate_overrides!(notes) }
    end
  end

  def test_accepts_valid_hand_written_notes
    with_files(changelog: CHANGELOG, override: ["0.8.0", "Faster product autofill.\n"]) do |_changelog, notes|
      ReleaseNotes.validate_overrides!(notes)
    end
  end

  private

  def with_files(changelog:, override: nil)
    Dir.mktmpdir do |dir|
      changelog_path = File.join(dir, "CHANGELOG.md")
      File.write(changelog_path, changelog)
      notes_dir = File.join(dir, "notes")
      Dir.mkdir(notes_dir)
      File.write(File.join(notes_dir, "#{override[0]}.txt"), override[1]) if override
      yield changelog_path, notes_dir
    end
  end
end
