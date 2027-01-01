# Run with: ruby fastlane/tests/checks_test.rb
# Needs neither fastlane nor Apple. Every id in here is made up.
require "fileutils"
require "minitest/autorun"
require "tmpdir"
require "zlib"
%w[owner_settings foreign_variables release_xcode checkout built_app store_texts store_pictures store_page].each { |file| require_relative "../checks/#{file}" }
require_relative "../pictures/picture_maker"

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
  # owner_settings has the check in it.
  def test_every_lane_looks_for_them
    lanes = File.read(File.expand_path("../Fastfile", __dir__), encoding: "UTF-8").scan(/^  lane :(\w+) do$(.*?)^  end$/m)
    assert_operator lanes.size, :>=, 8
    lanes.each { |name, body| assert_match(/variable_problems|owner_settings/, body, name) }
  end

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

# With scripts in the place of Xcode.
class ReleaseXcodeTest < Minitest::Test
  include Folders

  def test_the_selected_one_wins_if_it_fits
    assert_equal xcode("27.0"), find(selected: xcode("27.0"), others: [xcode("27.3")])
  end

  def test_otherwise_the_newest_that_fits_wins
    others = [xcode("26.6"), xcode("27.0"), xcode("27.10"), xcode("27.3"), xcode("28.0")]
    assert_equal xcode("27.10"), find(selected: xcode("26.6"), others: others)
  end

  def test_betas_are_passed_over
    others = [xcode("27.0"), xcode("27.4", name: "Xcode-beta"), xcode("27.5", licence: "Beta")]
    others.each { |folder| assert_equal xcode("27.0"), find(selected: folder, others: others) }
  end

  def test_a_link_to_a_beta_is_passed_over
    link = File.join(@folder, "Xcode.app")
    File.symlink(File.dirname(xcode("27.4", name: "Xcode_27.4_beta_2"), 2), link)
    assert_nil find(selected: File.join(link, "Contents/Developer"), others: [])
  end

  def test_a_licence_that_cannot_be_read_does_not_matter
    assert_equal xcode("27.3", licence: nil), find(selected: xcode("27.3", licence: nil), others: [])
  end

  def test_a_folder_without_xcode_is_passed_over
    tools = File.dirname(write("tools/usr/bin/xcodebuild", "#!/bin/sh\necho 'error: requires Xcode'\nexit 1\n", mode: 0o755), 3)
    [tools, File.join(@folder, "none")].each do |folder|
      assert_equal xcode("27.3"), find(selected: folder, others: [folder, xcode("27.3")])
    end
  end

  def test_no_fitting_xcode_is_noticed
    assert_nil find(selected: xcode("26.6"), others: [xcode("127.0")])
  end

  private

  def find(...) = ReleaseXcode.find(27, ...)

  # The same version and name give the same folder.
  def xcode(version, name: "Xcode_#{version}", licence: "GM")
    contents = "#{name}.app/Contents"
    write("#{contents}/Resources/LicenseInfo.plist", "<dict>\n\t<key>licenseType</key>\n\t<string>#{licence}</string>\n</dict>\n") if licence
    write("#{contents}/Developer/usr/bin/xcodebuild", "#!/bin/sh\necho 'Xcode #{version}'\necho 'Build version 1A1'\n", mode: 0o755)
    File.join(@folder, contents, "Developer")
  end
end

# With a folder in the place of GitHub.
class CheckoutTest < Minitest::Test
  include Folders

  TAG = "0.0.1"

  def setup
    super
    @github = File.join(@folder, "github")
    @repository = File.join(@folder, "repository")
    run_git("init", "--quiet", "--bare", @github, at: @folder)
    run_git("init", "--quiet", "--initial-branch=develop", @repository, at: @folder)
    run_git("remote", "add", "origin", @github)
    write("repository/.gitignore", "*.log")
    commit
    run_git("push", "--quiet", "origin", "develop")
    @checkout = checkout
  end

  def test_a_published_commit_is_fine
    assert_empty @checkout.problems + @checkout.unpublished_problems + @checkout.tag_problems(TAG) + @checkout.problems_since_the_start
  end

  def test_another_branch_is_refused
    run_git("switch", "--quiet", "--create", "idea")
    assert_match(/this is idea/, @checkout.problems.join)
  end

  def test_what_is_not_committed_is_found
    write("repository/app/debug.log", "")
    assert_equal ["app/debug.log is not in git but would be in the app."], @checkout.problems
    write("repository/new.txt", "")
    assert_equal 2, @checkout.problems.size
  end

  def test_a_commit_that_is_not_public_is_found
    commit
    assert_match(/not the same commit/, checkout.unpublished_problems.join)
  end

  def test_a_change_during_the_build_is_found
    write("repository/new.txt", "")
    assert_match(/not committed/, @checkout.problems_since_the_start.join)
    commit
    assert_match(/Another commit/, @checkout.problems_since_the_start.join)
  end

  def test_the_tag_is_pushed
    assert_nil @checkout.push_tag(TAG)
    assert_equal @checkout.commit, run_git("rev-parse", "refs/tags/#{TAG}", at: @github)
  end

  def test_a_version_that_is_released_is_refused
    run_git("tag", "--no-sign", TAG)
    assert_match(/only on this Mac/, @checkout.tag_problems(TAG).join)
    run_git("push", "--quiet", "origin", TAG)
    run_git("tag", "--delete", TAG)
    assert_match(/released already.*on GitHub.*Raise MARKETING_VERSION/, @checkout.tag_problems(TAG).join)
    assert_empty @checkout.tag_problems("0.0.2")
  end

  def test_trying_the_tag_leaves_none
    @checkout.tag_problems(TAG)
    assert_empty run_git("tag") + run_git("tag", at: @github)
  end

  def test_github_out_of_reach_is_found_before_the_upload
    FileUtils.rm_rf(@github)
    assert_match(/could not get develop/, @checkout.unpublished_problems.join)
    assert_match(/could not ask/, @checkout.tag_problems(TAG).join)
  end

  def test_a_remote_that_takes_no_push_is_found_before_the_upload
    run_git("remote", "set-url", "--push", "origin", File.join(@folder, "nowhere"))
    assert_match(/could not be pushed/, @checkout.tag_problems(TAG).join)
  end

  def test_after_a_failed_push_the_command_works
    hook = write("github/hooks/pre-receive", "#!/bin/sh\nexit 1\n", mode: 0o755)
    assert_match(/pre-receive/, @checkout.push_tag(TAG))
    FileUtils.rm(hook)
    system(@checkout.tag_command(TAG), chdir: @repository, err: File::NULL)
    assert_equal @checkout.commit, run_git("rev-parse", "refs/tags/#{TAG}", at: @github)
  end

  def test_a_tag_in_master_can_go_to_the_app_store
    publish(TAG, "develop:master")
    assert_empty @checkout.submission_problems(TAG)
    run_git("checkout", "--quiet", "--detach")
    assert_empty @checkout.submission_problems(TAG)
    write("repository/new.txt", "")
    assert_match(/\AThere are changes that are not committed[^\n]*\z/, @checkout.submission_problems(TAG).join("\n"))
  end

  def test_a_tag_with_a_message_counts_as_its_commit
    run_git("tag", "--no-sign", "--annotate", "--message", "The first", TAG)
    publish(TAG, "develop:master")
    assert_empty @checkout.submission_problems(TAG)
  end

  def test_a_version_without_a_public_tag_is_not_submitted
    run_git("push", "--quiet", "origin", "develop:master")
    run_git("tag", "--no-sign", TAG)
    assert_match(/GitHub has no tag 0\.0\.1/, @checkout.submission_problems(TAG).join)
  end

  def test_a_tag_that_is_not_in_master_is_not_submitted
    run_git("push", "--quiet", "origin", "develop:master")
    commit
    publish("develop:refs/tags/#{TAG}")
    assert_match(/\A0\.0\.1 is not in master on GitHub[^\n]*\z/, @checkout.submission_problems(TAG).join("\n"))
    # The merge is only on this Mac.
    run_git("branch", "master", "develop")
    assert_equal 1, @checkout.submission_problems(TAG).size
  end

  def test_another_commit_than_that_of_the_tag_is_not_submitted
    publish("develop:refs/tags/#{TAG}", "develop:master")
    commit
    assert_match(/\AThis is not the commit of 0\.0\.1.*git checkout 0\.0\.1\z/, @checkout.submission_problems(TAG).join("\n"))
  end

  def test_nothing_is_submitted_without_github
    FileUtils.rm_rf(@github)
    assert_match(/could not ask GitHub/, @checkout.submission_problems(TAG).join)
  end

  private

  def publish(*what)
    run_git("tag", "--no-sign", TAG) if what.include?(TAG) && run_git("tag", "--list", TAG).empty?
    run_git("push", "--quiet", "origin", *what)
  end

  def checkout = Checkout.new(@repository, app: File.join(@repository, "app"))

  def commit
    run_git("add", "--all")
    run_git("commit", "--quiet", "--allow-empty", "--no-gpg-sign", "--message", "A commit")
  end

  def run_git(*arguments, at: @repository)
    output, status = Open3.capture2e("git", "-c", "user.name=Test", "-c", "user.email=test@example.com", "-C", at, *arguments)
    assert status.success?, output
    output.strip
  end
end

# What must never be in this public repository.
class PrivateFilesTest < Minitest::Test
  FASTLANE = File.expand_path("..", __dir__)

  def test_git_has_nothing_about_the_contact_for_app_review
    assert_equal ["notes.txt"], git("ls-files", "metadata/review_information").lines(chomp: true).map { |file| File.basename(file) }
  end

  def test_git_ignores_private_files
    contact = %w[first_name last_name phone_number email_address].map { |name| "metadata/review_information/#{name}.txt" }
    files = contact + %w[AuthKey_MADEUPKEY1.p8 ../../../AuthKey_MADEUPKEY1.p8 .env .env.local release.conf ../build/release/release.xcconfig]
    assert_equal files, git("check-ignore", "--no-index", *files).lines(chomp: true)
  end

  def test_the_licence_has_no_contact_details
    contact = File.read(File.join(FASTLANE, "licence_agreement.txt"), encoding: "UTF-8")[/^7\. Contact\n(.*)\z/m, 1]
    assert_equal "[The developer's name, address, telephone number and email address. Apple asks for them here. " \
                 "They go into App Store Connect only, never into this repository.]\n", contact
  end

  private

  def git(*arguments) = Open3.capture2("git", "-C", FASTLANE, *arguments).first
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

# What the lanes say about App Store Connect. submit_test.rb covers how it is read.
class StorePageTest < Minitest::Test
  FOLDER = File.expand_path("..", __dir__)
  TEXTS = StoreTexts.new(File.join(FOLDER, "metadata"))
  CONTACT = "Some Body, 1 Made-up Street"
  COUNTRIES = %w[CHN DEU GBR USA VNM].freeze

  def test_a_page_that_is_ready_has_no_problems
    assert_empty page.problems + page.remarks
    assert_nil page.settled
    assert_equal "3", page.build
  end

  def test_every_set_of_our_screenshots_has_a_place_at_apple
    assert_equal StorePictures::SETS.keys, StorePage::PICTURE_SETS.keys
  end

  def test_an_app_that_nobody_has_filled_in_misses_everything
    nothing = { version: { number: "1.0", state: "PREPARE_FOR_SUBMISSION", release: "AFTER_APPROVAL" }, update: false, builds: [], submissions: [],
                texts: { "name" => "Chess Endgames Training" }, pictures: {}, categories: { "primary_category" => nil }, age: { answers: {}, rating: nil },
                rights: nil, prices: [], countries: nil, licence: nil, contact: nil }
    empty = StorePage.new(nothing, version: "1.0.0", folder: FOLDER)
    names = ["Version", "Build", "Texts", "Screenshots", "Category", "Age rating", "Content rights", "Copyright", "Price", "Countries", "Licence",
             "Contact for App Review", "Release"]
    assert_equal names, empty.problems.map { |problem| problem[/\A[^:]+/] }
    assert_empty empty.ready + empty.remarks
  end

  def test_versions_for_testflight_are_refused
    assert_problem(/0\.0\.2, and below 0\.1\.0 a version is for TestFlight only/, version: { number: "0.0.2" }, ours: "0.0.2")
    %w[0.1.0 0.1.1 1.0.1].each { |number| assert_empty page(version: { number: number }, ours: number).problems }
  end

  def test_another_version_at_apple_is_refused
    assert_problem(/has 1\.0, being prepared, and not 1\.0\.0\. Run store_texts/, version: { number: "1.0" })
    assert_problem(/has 1\.0\.0, in Apple's review, and not 1\.0\.1\. Only one/, version: { state: "IN_REVIEW" }, ours: "1.0.1")
    assert_match(/has none, and not 1\.0\.0\. Run store_texts/, page(version: nil).problems.first)
  end

  def test_a_version_that_apple_has_is_settled
    assert_equal "1.0.0 is waiting for Apple's review.", page(version: { state: "WAITING_FOR_REVIEW" }).settled
    assert_match(/approved\. Release it by hand/, page(version: { state: "PENDING_DEVELOPER_RELEASE" }).settled)
    assert_match(/in the App Store/, page(version: { state: "READY_FOR_DISTRIBUTION" }).settled)
    assert_nil page(version: { state: "IN_REVIEW" }, ours: "1.0.1").settled
  end

  def test_a_rejected_version_can_be_sent_again_but_not_a_refused_build
    assert_empty page(version: { state: "REJECTED" }).problems
    assert_problem(/refused by Apple because of its build/, version: { state: "INVALID_BINARY" })
    assert_problem(/does not know \(SOMETHING_NEW\)/, version: { state: "SOMETHING_NEW" })
  end

  def test_an_open_submission_is_in_the_way
    assert_problem(/objections/, submissions: [{ state: "UNRESOLVED_ISSUES", items: 1 }])
    assert_problem(/draft/, submissions: [{ state: "READY_FOR_REVIEW", items: 1 }])
    assert_problem(/in a draft that was not sent/, version: { state: "READY_FOR_REVIEW" }, submissions: [{ state: "READY_FOR_REVIEW", items: 1 }])
    assert_empty page(submissions: [{ state: "READY_FOR_REVIEW", items: 0 }]).problems
  end

  def test_only_one_build_that_was_tested_will_do
    build = { number: "3", state: "VALID", expired: false, testers: ["inside"] }
    assert_problem(/TestFlight has none of 1\.0\.0/, builds: [])
    assert_problem(/still processing/, builds: [build.merge(state: "PROCESSING")])
    assert_problem(/expired/, builds: [build.merge(expired: true)])
    assert_problem(/no tester/, builds: [build.merge(testers: [])])
    assert_problem(/has 2 of 1\.0\.0: 10, 9\. The tag is that of the newest, \(10\)/, builds: [build.merge(number: "10"), build.merge(number: "9")])
    assert_equal "4", page(builds: [build.merge(number: "4"), build.merge(expired: true)]).build
  end

  # Such as after an upload that was reported as failed, and so has no tag.
  def test_an_older_build_will_not_do_for_the_newest
    build = { number: "3", state: "VALID", expired: false, testers: ["inside"] }
    { { state: "PROCESSING" } => /still processing/, { state: "INVALID" } => /refused/, { state: "FAILED" } => /refused/,
      { expired: true } => /expired/ }.each do |change, words|
      builds = [build, build.merge(number: "4", **change)]
      assert_problem(words, builds: builds)
      assert_problem(/\(4\) cannot be sent.*The tag is that of \(4\), so \(3\) will not do/, builds: builds)
      assert_nil page(builds: builds).build
    end
  end

  def test_missing_texts_stop_and_other_texts_do_not
    assert_problem(/keywords not there/, texts: { "keywords" => " " })
    assert_remark(/description not as in the repository/, texts: { "description" => "Something else" })
    assert_empty page(texts: { "description" => TEXTS["description"].gsub("\n", "\r\n") }).remarks
    assert_problem(/release_notes not there/, update: true, texts: { "release_notes" => nil })
    assert_empty page(update: true, texts: { "release_notes" => "Something new" }).problems
  end

  def test_screenshots_are_counted_and_compared
    ready = facts[:pictures]["APP_IPAD_PRO_3GEN_129"]
    assert_problem(/ipad has 5 of 6/, pictures: { "APP_IPAD_PRO_3GEN_129" => ready.drop(1) })
    assert_problem(/ipad has 5 of 6/, pictures: { "APP_IPAD_PRO_3GEN_129" => ready.drop(1) + [{ ready: false, checksum: nil }] })
    assert_remark(/ipad not as in the repository/, pictures: { "APP_IPAD_PRO_3GEN_129" => ready.reverse })
  end

  def test_the_answers_about_the_content_are_compared
    assert_problem(/1 of 25 questions have no answer/, age: { answers: { "gambling" => nil } })
    assert_remark(/gambling not as in age_rating\.json/, age: { answers: { "gambling" => true } })
    assert_remark(/nine plus, and we expect 4\+/, age: { rating: "NINE_PLUS" })
    assert_problem(/nothing in the app is from others/, rights: "DOES_NOT_USE_THIRD_PARTY_CONTENT")
    assert_remark(/Games \(Board\), then Education, which is not/, categories: { "primary_second_sub_category" => nil })
  end

  def test_only_free_and_without_china_and_vietnam_will_do
    assert_problem(/not free/, prices: [0.0, 0.99])
    assert_problem(/offered in Vietnam, where a game needs a licence/, countries: offer("DEU", "GBR", "USA", "VNM"))
    assert_problem(/not offered in DEU/, countries: offer("GBR", "USA"))
    # What every country says until the first release.
    assert_empty page(countries: offer("DEU", "GBR", "USA", statuses: %w[CANNOT_SELL AVAILABLE_FOR_SALE_UNRELEASED_APP])).remarks
    statuses = %w[CANNOT_SELL TRADER_STATUS_NOT_PROVIDED AVAILABLE_FOR_SALE_UNRELEASED_APP]
    assert_remark(/Apple reports "trader status not provided" for 3\./, countries: offer("DEU", "GBR", "USA", statuses: statuses))
  end

  def test_a_list_of_countries_that_is_not_whole_is_refused
    assert_match(/not complete: China mainland and Vietnam not in it/, page(countries: { new: false, list: [] }).problems.first)
    assert_problem(/not complete: Vietnam not in it/, countries: { new: false, list: offer("DEU", "GBR", "USA")[:list].reject { |country| country[:id] == "VNM" } })
    nowhere = page(countries: offer).problems
    assert_match(/not offered in DEU, GBR, USA/, nowhere.first)
    assert_match(/Licence: .*only when those for the app are chosen/, nowhere.last)
    assert_match(/not offered anywhere/, page(countries: { new: false, list: offer[:list].select { |country| %w[CHN VNM].include?(country[:id]) } }).problems.first)
  end

  # Otherwise nothing could ever be sent.
  def test_a_country_that_apple_keeps_closed_stops_nothing
    closed = lambda do |status|
      { new: false, list: offer("GBR", "USA")[:list].map { |country| country[:id] == "DEU" ? country.merge(statuses: ["CANNOT_SELL", status]) : country } }
    end
    assert_remark(/"cannot sell casino" for 1/, countries: closed.call("CANNOT_SELL_CASINO"))
    assert_match(/2 of 5, all but China mainland and Vietnam and DEU/, page(countries: closed.call("CANNOT_SELL_CASINO")).ready.join)
    # Says nothing by itself, or is for the owner to solve.
    %w[AVAILABLE_FOR_SALE_UNRELEASED_APP TRADER_STATUS_NOT_PROVIDED MISSING_RATING].each { |status| assert_problem(/not offered in DEU/, countries: closed.call(status)) }
  end

  def test_the_licence_needs_the_contact_and_every_country
    assert_problem(/without your contact/, licence: { text: TEXTS_OF_LICENCE })
    assert_problem(/without your contact/, licence: { text: "Some other text" })
    assert_problem(/not for 1 of the countries/, licence: { countries: %w[GBR USA] })
    assert_remark(/above the contact not as/, licence: { text: "Another\n7. Contact\n#{CONTACT}" })
  end

  def test_the_contact_is_only_set_or_missing
    assert_problem(/telephone number missing/, contact: { set: { "telephone number" => false } })
    assert_problem(/sign-in/, contact: { sign_in: true })
    assert_remark(/Note for App Review: not as/, contact: { note: "" })
    refute_match(/Some Body|Made-up/, (page.ready + page.problems + page.remarks).join)
  end

  def test_it_is_released_by_hand_and_at_once
    assert_problem(/by itself/, version: { release: "AFTER_APPROVAL" })
    assert_problem(/by itself/, version: { release: "SCHEDULED" })
    assert_problem(/in phases/, version: { phased: true })
    assert page.by_hand?
    refute page(version: { release: "AFTER_APPROVAL" }).by_hand?
    refute page(version: { phased: true }).by_hand?
  end

  private

  TEXTS_OF_LICENCE = File.read(File.join(FOLDER, "licence_agreement.txt"), encoding: "UTF-8").freeze

  def assert_problem(pattern, **changes)
    found = page(**changes).problems
    assert_equal 1, found.size, found.join("\n")
    assert_match pattern, found.first
  end

  def assert_remark(pattern, **changes)
    changed = page(**changes)
    assert_empty changed.problems
    assert_equal 1, changed.remarks.size, changed.remarks.join("\n")
    assert_match pattern, changed.remarks.first
  end

  # The changes go into the facts of a page that is ready.
  def page(ours: "1.0.0", **changes) = StorePage.new(change(facts, changes), version: ours, folder: FOLDER)

  def change(old, new) = old.merge(new) { |_, one, other| one.is_a?(Hash) && other.is_a?(Hash) ? change(one, other) : other }

  def facts
    {
      version: { number: "1.0.0", state: "PREPARE_FOR_SUBMISSION", copyright: file("metadata/copyright.txt"), release: "MANUAL", phased: false, build: nil },
      update: false,
      builds: [{ number: "3", state: "VALID", expired: false, testers: %w[inside outside] }],
      submissions: [],
      texts: (StoreTexts::LIMITS.keys + StoreTexts::ADDRESSES).to_h { |name| [name, TEXTS[name]] },
      pictures: StorePage::PICTURE_SETS.to_h { |set, type| [type, pictures(set)] },
      categories: { "primary_category" => "GAMES", "primary_first_sub_category" => "GAMES_BOARD", "primary_second_sub_category" => "GAMES_STRATEGY",
                    "secondary_category" => "EDUCATION" },
      age: { answers: JSON.parse(file("age_rating.json")), rating: "FOUR_PLUS" },
      rights: "USES_THIRD_PARTY_CONTENT",
      prices: [0.0],
      countries: offer("DEU", "GBR", "USA"),
      licence: { text: TEXTS_OF_LICENCE.sub(/^\[The developer.*\z/m, CONTACT), countries: COUNTRIES },
      contact: { set: { "first name" => true, "telephone number" => true }, sign_in: false, note: file("metadata/review_information/notes.txt") }
    }
  end

  def pictures(set) = Dir.glob("#{FOLDER}/screenshots/en-GB/#{set}-*").sort.map { |path| { ready: true, checksum: Digest::MD5.file(path).hexdigest } }

  def offer(*on, statuses: []) = { new: false, list: COUNTRIES.map { |id| { id: id, on: on.include?(id), statuses: statuses } } }

  def file(name) = File.read(File.join(FOLDER, name), encoding: "UTF-8").strip
end

# What the pictures show, against the files that the app itself is made from.
class PictureListTest < Minitest::Test
  REPOSITORY = File.expand_path("../../../..", __dir__)
  LESSONS = JSON.parse(File.read(File.join(REPOSITORY, "mobile/content/lessons.json"), encoding: "UTF-8"))["lessons"].freeze
  # The puzzles with mate in n are at n - 1.
  PUZZLES = JSON.parse(File.read(File.join(REPOSITORY, "code/src/static/checkmate.json"), encoding: "UTF-8")).freeze

  def test_the_pictures_are_what_the_check_expects
    assert_equal StorePictures::SETS.transform_values(&:first), PictureList::DEVICES.to_h { |device| [device.set, device.size] }
    assert_equal StorePictures::COUNT, PictureList::SCREENS.size
    each_picture { |device, screen| assert_match StorePictures::NAME, PictureList.file_name(device, screen) }
    assert_equal "iphone-large-02-lessons.png", PictureList.file_name(PictureList::DEVICES[0], PictureList::SCREENS[1])
  end

  def test_no_position_is_from_the_catalogue
    each_picture do |device, screen|
      given = PictureList.arguments(device, screen)
      assert_equal 1, given.slice(:lesson, :puzzle).size, screen.name
      if given[:lesson]
        id, index = given[:lesson].split(".")
        lesson = LESSONS.find { |known| known["id"] == id }
        assert lesson&.dig("positions", index.to_i), given[:lesson]
      else
        assert_includes PUZZLES[given[:puzzle].to_i - 1], given[:fen]
      end
    end
  end

  def test_the_numbers_in_the_headlines_are_right
    headlines = PictureList::SCREENS.map { |screen| screen.headline.join(" ") }
    assert_includes headlines, "#{LESSONS.size} classic lessons"
    assert_includes headlines, "Mate puzzles, 1 to #{PUZZLES.size} moves"
  end

  # Guidelines 2.3.7 and 2.3.10.
  def test_the_headlines_have_nothing_that_apple_refuses
    PictureList::SCREENS.each { |screen| refute_match(/free|price|best|#1|apple|iphone|ipad|android|lichess|chess\.com/i, screen.headline.join(" ")) }
  end

  def test_the_app_knows_every_argument
    options = File.read(File.join(REPOSITORY, "mobile/iosApp/iosApp/App/LaunchOptions.swift"), encoding: "UTF-8")
    each_picture do |device, screen|
      PictureMaker.launch_arguments(device, screen, report: "/tmp/report").each_slice(2) { |name, _| assert_includes options, "`#{name} " }
    end
  end

  private

  def each_picture(&) = PictureList::DEVICES.product(PictureList::SCREENS).each(&)
end

class PictureMakerTest < Minitest::Test
  def test_the_newest_system_that_has_the_device_is_taken
    runtimes = [runtime("26.5", "iPad"), runtime("27.0", "iPad", "iPhone"), runtime("27.10", "iPad"), runtime("27.2", "iPad", "iPhone"),
                runtime("27.3", "iPhone Duo"), runtime("28.0", "iPad")]
    assert_equal ["type.iPad", "runtime.27.10"], ids(runtimes, "iPad")
    assert_equal ["type.iPhone", "runtime.27.2"], ids(runtimes, "iPhone")
    assert_nil ids(runtimes, "iPod")
  end

  def test_a_system_that_is_not_there_or_not_ios_is_passed_over
    assert_nil ids([runtime("27.2", "iPad").merge("isAvailable" => false), runtime("27.2", "iPad").merge("name" => "tvOS 27.2")], "iPad")
  end

  def test_an_app_that_has_stopped_is_noticed
    process = Process.spawn("true")
    Process.wait(process)
    refute PictureMaker.running?(process)
    assert PictureMaker.running?(Process.pid)
  end

  def test_the_app_starts_with_no_progress_and_no_sound
    device = PictureList::Device.new(arguments: {})
    screen = PictureList::Screen.new(name: "hint", arguments: { lesson: "lucena.1", hint: "e1e4" })
    assert_equal %w[-lesson lucena.1 -hint e1e4 -storage temporary -sound off -report /tmp/report],
                 PictureMaker.launch_arguments(device, screen, report: "/tmp/report")
  end

  private

  def ids(...) = PictureMaker.simulator_ids(...)

  def runtime(version, *devices)
    { "name" => "iOS #{version}", "version" => version, "identifier" => "runtime.#{version}", "isAvailable" => true,
      "supportedDeviceTypes" => devices.map { |name| { "name" => name, "identifier" => "type.#{name}" } } }
  end
end
