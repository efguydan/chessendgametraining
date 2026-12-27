# Run with: ruby fastlane/tests/checks_test.rb
# Needs neither fastlane nor Apple. Every id in here is made up.
require "fileutils"
require "minitest/autorun"
require "tmpdir"
require "zlib"
%w[owner_settings foreign_variables built_app store_texts store_pictures].each { |file| require_relative "../checks/#{file}" }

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

class ForeignVariablesTest < Minitest::Test
  def test_a_usual_shell_is_fine
    assert_empty problems("PATH", "HOME", "DEVELOPER_DIR", "FASTLANE_SKIP_UPDATE_CHECK", "XCODE_VERSION")
  end

  def test_the_option_of_an_action_is_found
    assert_equal 1, problems("LATEST_VERSION").size
  end

  def test_variables_that_no_action_lists_are_found
    names = %w[XCODE_XCCONFIG_FILE FASTLANE_USER FASTLANE_PASSWORD FASTLANE_SESSION FASTLANE_TEAM_ID FASTLANE_ITC_TEAM_ID
               DELIVER_USER SPACESHIP_CONNECT_API_KEY]
    assert_equal names.size, problems(*names).size
  end

  def test_the_message_names_the_variable_but_not_its_value
    assert_match(/XCODE_XCCONFIG_FILE.*unset XCODE_XCCONFIG_FILE.*\.env/, problems("XCODE_XCCONFIG_FILE").first)
    refute_includes problems("FASTLANE_PASSWORD").first, "a secret"
  end

  private

  def problems(*names) = ForeignVariables.problems(%w[LATEST_VERSION DELIVER_FORCE], names.to_h { |name| [name, "a secret"] })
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

class StorePicturesTest < Minitest::Test
  include Folders

  SIZES = { "iphone-large" => [1320, 2868], "iphone-medium" => [1206, 2622], "ipad" => [2064, 2752] }.freeze

  def setup
    super
    FileUtils.mkdir_p(File.join(@folder, StoreTexts::LANGUAGE))
    SIZES.each { |set, size| (1..6).each { |number| picture("#{set}-0#{number}-lesson.png", png(*size)) } }
  end

  def test_six_pictures_for_each_device_are_fine
    assert_empty problems
  end

  def test_sideways_and_jpeg_are_fine
    FileUtils.rm(path("ipad-02-lesson.png"))
    picture("ipad-02-lesson.jpg", jpeg(2752, 2064))
    assert_empty problems
  end

  def test_a_missing_picture_is_found
    FileUtils.rm(path("ipad-01-lesson.png"))
    assert_problem(/ipad has 5 of 6 pictures.*2064 x 2752/)
  end

  def test_one_too_many_is_found
    picture("iphone-large-07-lesson.png", png(1320, 2868))
    assert_problem(/iphone-large has 7 of 6 pictures/)
  end

  def test_a_wrong_size_is_found
    picture("iphone-large-02-lesson.png", png(1206, 2622))
    assert_problem(/iphone-large-02-lesson.png is 1206 x 2622/)
  end

  def test_an_alpha_channel_is_found
    picture("ipad-02-lesson.png", png(2064, 2752, colours: 6))
    assert_problem(/alpha channel/)
  end

  def test_wrong_names_and_contents_are_found
    picture("Screenshot 1.png", png(1320, 2868))
    FileUtils.mv(path("ipad-02-lesson.png"), path("ipad-02-lesson.jpg"))
    assert_equal 2, problems.size, problems.join("\n")
  end

  private

  def problems = StorePictures.new(@folder).problems

  def assert_problem(pattern)
    assert_equal 1, problems.size, problems.join("\n")
    assert_match pattern, problems.first
  end

  def path(name) = File.join(@folder, StoreTexts::LANGUAGE, name)

  def picture(name, data) = File.binwrite(path(name), data)

  # Only the parts that say what the picture is.
  def png(width, height, colours: 2)
    header = "IHDR".b + [width, height, 8, colours, 0, 0, 0].pack("NNC5")
    "\x89PNG\r\n\x1A\n".b + [13].pack("N") + header + [Zlib.crc32(header)].pack("N") + [0].pack("N") + "IDAT".b
  end

  def jpeg(width, height)
    "\xFF\xD8".b + "\xFF\xE0".b + [16].pack("n") + "JFIF".b.ljust(14, "\0") + "\xFF\xC0".b + [17, 8, height, width, 3].pack("nCnnC") + "\0".b * 9
  end
end
