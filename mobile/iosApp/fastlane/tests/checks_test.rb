# Run with: ruby fastlane/tests/checks_test.rb
# Needs neither fastlane nor Apple. Every id in here is made up.
require "fileutils"
require "minitest/autorun"
require "tmpdir"
%w[owner_settings built_app store_texts].each { |file| require_relative "../checks/#{file}" }

module Folders
  def setup
    @folder = File.realpath(Dir.mktmpdir)
  end

  def teardown
    FileUtils.rm_rf(@folder)
  end

  def write(name, text, mode: 0o600)
    path = File.join(@folder, name)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, text)
    File.chmod(mode, path)
    path
  end
end

class OwnerSettingsTest < Minitest::Test
  include Folders

  TEAM = "MADEUPTEAM"
  GOOD = { "team_id" => TEAM, "api_key_id" => "MADEUPKEY1", "api_issuer_id" => "00000000-1111-2222-3333-444444444444" }.freeze

  def setup
    super
    @repository = File.join(@folder, "repository")
    FileUtils.mkdir_p(@repository)
    system("git", "-C", @repository, "init", "--quiet")
    @key = write("AuthKey.p8", "not a key")
  end

  def test_complete_settings_are_fine
    assert_empty problems
  end

  def test_a_missing_file_says_what_to_write
    found = OwnerSettings.new(repository: @repository, path: File.join(@folder, "none")).problems
    assert_equal 1, found.size
    OwnerSettings::FIELDS.each_key { |name| assert_includes found.first, name }
  end

  def test_every_missing_or_wrong_value_is_named
    assert_problems(/team_id is missing/, "team_id" => "")
    assert_problems(/team_id .* does not look right/, "team_id" => "My Team")
    assert_problems(/api_key_id .* does not look right/, "api_key_id" => "short")
    assert_problems(/api_issuer_id .* does not look right/, "api_issuer_id" => "1234")
    assert_problems(/no key file/, "api_key_file" => File.join(@folder, "gone.p8"))
  end

  def test_messages_never_show_a_wrong_value
    refute_includes problems("team_id" => "secret-by-mistake").join, "secret-by-mistake"
  end

  def test_files_that_others_can_read_are_refused
    File.chmod(0o644, @key)
    assert_problems(/key file.*chmod 600/)
    File.chmod(0o600, @key)
    assert_problems(/settings file.*chmod 600/, mode: 0o644)
  end

  def test_a_key_in_the_repository_is_refused
    inside = write("repository/AuthKey.p8", "not a key")
    assert_problems(/key file is inside the repository/, "api_key_file" => inside)
  end

  def test_a_team_id_in_the_project_is_found
    write("repository/project.pbxproj", "DEVELOPMENT_TEAM = #{TEAM};")
    assert_problems(/project\.pbxproj contains one of your private ids/)
  end

  private

  def problems(mode: 0o600, **changes)
    values = GOOD.merge("api_key_file" => @key).merge(changes)
    path = write("release.conf", values.map { |name, value| "#{name} = #{value}\n" }.join, mode: mode)
    OwnerSettings.new(repository: @repository, path: path).problems
  end

  def assert_problems(pattern, **changes)
    found = problems(**changes)
    assert_equal 1, found.size, found.join("\n")
    assert_match pattern, found.first
  end
end

class SignatureTest < Minitest::Test
  TEAM = "MADEUPTEAM"
  APP = "me.example.app"
  SIGNED = "Identifier=#{APP}\nAuthority=Apple Distribution: Some Body (#{TEAM})\nTeamIdentifier=#{TEAM}\n".freeze
  RIGHTS = { "application-identifier" => "#{TEAM}.#{APP}", BuiltApp::ICLOUD => "#{TEAM}.#{APP}", "get-task-allow" => false }.freeze

  def test_the_right_signature_is_fine
    assert_empty problems
  end

  def test_another_team_is_refused
    found = problems(details: SIGNED.gsub(TEAM, "OTHERTEAM1"), rights: RIGHTS.transform_values { |value| value ? value.sub(TEAM, "OTHERTEAM1") : value })
    assert_equal 3, found.size, found.join("\n")
  end

  def test_a_development_signature_is_refused
    found = problems(details: SIGNED.sub("Distribution", "Development"), rights: RIGHTS.merge("get-task-allow" => true))
    assert_equal 2, found.size, found.join("\n")
  end

  def test_missing_icloud_is_found
    assert_match(/iCloud/, problems(rights: RIGHTS.except(BuiltApp::ICLOUD)).join)
  end

  def test_an_unsigned_app_is_refused
    refute_empty problems(details: "code object is not signed at all", rights: {})
  end

  private

  def problems(details: SIGNED, rights: RIGHTS)
    BuiltApp.signature_problems(details, rights, team_id: TEAM, bundle_id: APP)
  end
end

class StoreTextsTest < Minitest::Test
  include Folders

  def setup
    super
    FileUtils.cp_r(File.join(__dir__, "..", "metadata", StoreTexts::LANGUAGE), @folder)
  end

  def test_the_texts_are_within_the_limits
    assert_empty problems
  end

  def test_a_text_that_is_too_long_is_found
    text("subtitle", "x" * 30)
    assert_empty problems
    text("subtitle", "x" * 31)
    assert_match(/subtitle has 31 characters/, problems.join)
  end

  def test_keywords_are_counted_in_bytes
    text("keywords", "#{'x' * 98}é")
    assert_empty problems
    text("keywords", "#{'x' * 99}é")
    assert_match(/keywords has 101/, problems.join)
  end

  def test_wasted_keywords_are_found
    text("keywords", "rook, pawn,rook,ab,chess")
    assert_equal 4, problems.size, problems.join("\n")
  end

  def test_missing_and_misspelt_files_are_found
    FileUtils.mv(path("description"), path("descripton"))
    assert_equal 2, problems.size, problems.join("\n")
  end

  private

  def problems = StoreTexts.new(@folder).problems

  def path(name) = File.join(@folder, StoreTexts::LANGUAGE, "#{name}.txt")

  def text(name, value) = File.write(path(name), "#{value}\n")
end
