# Run with: ruby fastlane/tests/submit_test.rb
#
# Runs the real lanes store_status and submit, with fastlane's own code, in a small repository that is made here.
# apple_stand_in.rb answers in the place of Apple, and a folder in the place of GitHub. Every id and the key are made up,
# so this can never reach the real account. Needs the gems, but no Mac.
require "fileutils"
require "json"
require "minitest/autorun"
require "open3"
require "openssl"
require "pty"
require "tmpdir"

class SubmitTest < Minitest::Test
  FASTLANE = File.expand_path("..", __dir__)
  QUESTION = "(y/n)"
  # What Apple has for an app that nobody has filled in.
  NEW_APP = { filled: false, number: "1.0", release: "AFTER_APPROVAL", rights: nil, price: nil, offered: nil, licence: false, contact: false }.freeze

  def setup
    @folder = File.realpath(Dir.mktmpdir)
    @app = File.join(@folder, "repository", "mobile", "iosApp")
    @log = File.join(@folder, "log")
    # Linux has none, and these lanes build nothing.
    @tools = File.dirname(write("tools/xcode-select", "#!/bin/sh\necho /none\n", mode: 0o700))
    make_settings
    make_repository
  end

  def teardown
    FileUtils.rm_rf(@folder)
  end

  def test_yes_sends_the_tested_build_and_nothing_else
    output, status = submit(answer: "y")
    assert status.success?, output
    assert_match(/1\.0\.0 is waiting for Apple's review.*waits for you to release it/m, output)
    assert_equal ["PATCH /v1/appStoreVersions/version", "POST /v1/reviewSubmissions", "POST /v1/reviewSubmissionItems", "PATCH /v1/reviewSubmissions/submission"],
                 changes.map { |line| line.split(" ", 3).first(2).join(" ") }
    assert_includes changes.first, '"id":"build-3"'
    assert_equal({ "submitted" => true }, JSON.parse(changes.last.split(" ", 3).last).dig("data", "attributes"))
    assert_nothing_private(output)
  end

  def test_no_sends_nothing
    output, status = submit(answer: "n")
    assert status.success?, output
    assert_match(/Send 1\.0\.0 \(3\) to Apple's review/, output)
    assert_match(/Nothing was sent/, output)
    assert_empty changes
  end

  # The yes is waiting all the same, and must not count.
  def test_without_somebody_to_answer_nothing_is_sent
    in_ci = submit(answer: "y", surroundings: { "GITHUB_ACTION" => "__run_2" })
    piped = Open3.capture2e(environment({}), *command("submit"), stdin_data: "y\n", chdir: @app, unsetenv_others: true)
    [in_ci, piped].each do |output, status|
      refute status.success?, output
      assert_match(/Send 1\.0\.0 \(3\) to Apple's review.*non-interactive mode/m, output)
    end
    assert_empty changes
  end

  def test_what_is_with_apple_already_is_left_alone
    { "WAITING_FOR_REVIEW" => /waiting for Apple's review/, "IN_REVIEW" => /in Apple's review/, "PENDING_DEVELOPER_RELEASE" => /approved\. Release it by hand/,
      "READY_FOR_DISTRIBUTION" => /in the App Store/ }.each do |state, words|
      output, status = submit(state: state, submission: { state: "WAITING_FOR_REVIEW", items: 1 })
      assert status.success?, output
      assert_match words, output
      assert_match(/nothing to send/, output)
      refute_includes output, QUESTION
    end
    assert_empty changes
  end

  def test_everything_that_is_missing_is_named_at_once
    git("switch", "--quiet", "develop")
    git("commit", "--quiet", "--allow-empty", "--no-gpg-sign", "--message", "Later")
    output = assert_refused(**NEW_APP, builds: [])
    ["not the commit of 1.0.0", "has 1.0, being prepared, and not 1.0.0", "TestFlight has none", "Texts: ", "Screenshots: ", "Category: ",
     "Age rating: 25 of 25", "Content rights: ", "Copyright: ", "Price: not set", "Countries: not chosen", "Licence: Apple's standard one",
     "Contact for App Review: ", "Release: "].each { |words| assert_includes output, words }
  end

  def test_one_missing_thing_is_enough
    { { release: "AFTER_APPROVAL" } => /by itself/, { phased: true } => /in phases/, { price: "0.99" } => /not free/, { offered: %w[DEU GBR USA VNM] } => /Vietnam/,
      { builds: [{ number: "3", testing: "READY_FOR_BETA_TESTING" }] } => /no tester/, { team: "OTHERTEAM1" } => /belongs to another team/,
      { submission: { state: "UNRESOLVED_ISSUES", items: 1 } } => /objections/ }.each { |change, words| assert_match words, assert_refused(**change) }
  end

  # The tag is that of the newest upload. Build 3 is fine, but its source is another.
  def test_an_older_build_does_not_go_out_under_the_tag_of_the_newest
    older = { number: "3" }
    { "4 is not ready" => { builds: [{ number: "4", processingState: "PROCESSING" }, older] },
      "4 was refused" => { builds: [{ number: "4", processingState: "INVALID" }, older] },
      "4 has expired" => { builds: [{ number: "4", expired: true }, older] },
      "4 never became a build" => { uploads: { "4" => "FAILED" } } }.each do |name, world|
      assert_match(/1\.0\.0 \(4\) cannot be sent: .* so \(3\) will not do/, assert_refused(**world), name)
    end
    assert_match(/has 2 of 1\.0\.0: 4, 3\. The tag is that of the newest, \(4\)/, assert_refused(builds: [{ number: "4" }, older]))
  end

  def test_an_answer_that_fails_stops_before_the_question
    { "endUserLicenseAgreement" => "the licence", "buildUploads" => "the builds", "reviewSubmissions" => "the submissions" }.each do |path, part|
      assert_includes assert_refused(broken: path), "did not answer as expected about #{part}"
    end
  end

  def test_a_change_while_the_question_is_open_stops
    { { release: "AFTER_APPROVAL" } => /by itself/, { price: "0.99" } => /not free/, { builds: [{ number: "4" }] } => /this changed while.*1\.0\.0 \(4\)/m,
      { state: "IN_REVIEW" } => /nothing to send/ }.each do |change, words|
      output, = submit(answer: "y", meanwhile: change)
      assert_includes output, QUESTION
      assert_match words, output
      assert_empty changes
    end
  end

  def test_a_submission_is_found_however_the_answer_comes
    output, status = submit(answer: "y", lost: true, late: 3)
    assert status.success?, output
    assert_match(/connection is gone.*waiting for Apple's review/m, output)
  end

  def test_nobody_is_told_that_it_was_not_sent_when_that_is_not_known
    output, status = submit(answer: "y", afterwards: { broken: "appStoreVersions" })
    refute status.success?, output
    assert_match(/did not answer as expected about the versions/, output)
    assert_match(/may have been sent all the same\. Look under App Review/, output)
  end

  def test_the_end_is_true_about_the_release
    output, status = submit(answer: "y", afterwards: { release: "AFTER_APPROVAL" })
    assert status.success?, output
    assert_match(/would release it by itself/, output)
    refute_match(/waits for you/, output)
  end

  # upload_to_app_store would send it all the same.
  def test_a_dead_address_on_the_page_is_enough
    assert_match(/HTTP 404.*did not pass fastlane's check/m, assert_refused(website: 404))
  end

  def test_the_reason_of_apple_is_shown_with_what_to_do
    output, status = submit(answer: "y", refusal: "App Privacy is not published.")
    refute status.success?, output
    assert_match(/App Privacy is not published/, output)
    assert_match(/does not show 1\.0\.0 \(3\) in its review.*If there is only a draft/m, output)
  end

  # What the run before leaves behind.
  def test_a_draft_is_in_the_way
    assert_match(/in a draft that was not sent/, assert_refused(state: "READY_FOR_REVIEW", chosen: true, submission: { state: "READY_FOR_REVIEW", items: 1 }))
  end

  def test_store_status_only_reads
    [{}, NEW_APP, { state: "IN_REVIEW" }].each do |world|
      output, status = run_lane("store_status", **world)
      assert status.success?, output
      assert_nothing_private(output)
    end
    assert_empty changes
  end

  private

  def submit(...) = run_lane("submit", ...)

  def assert_refused(**world)
    output, status = submit(**world)
    refute status.success?, output
    refute_includes output, QUESTION
    assert_empty changes
    output
  end

  # In a terminal, because fastlane only asks in one. A question that nobody expects gets a no, so that no test waits.
  def run_lane(lane, answer: "n", surroundings: {}, **world)
    output = +""
    reader, writer, process = PTY.spawn(environment(world, surroundings), *command(lane), chdir: @app, unsetenv_others: true)
    begin
      loop do
        output << reader.readpartial(4096).force_encoding("UTF-8")
        next unless answer && output.include?(QUESTION)

        writer.puts(answer)
        answer = nil
      end
    rescue EOFError, Errno::EIO
      # The end of a terminal.
    end
    [output.scrub.gsub(/\e\[[\d;]*m/, "").delete("\r"), Process.wait2(process).last]
  end

  def command(lane) = ["bundle", "exec", "ruby", File.join(__dir__, "apple_stand_in.rb"), lane]

  # All that a lane gets. Nothing else from outside, because fastlane does not ask when it finds one of 17 variables,
  # such as GITHUB_ACTION: https://github.com/fastlane/fastlane/blob/2.243.0/fastlane_core/lib/fastlane_core/helper.rb
  def environment(world, surroundings = {})
    ENV.slice("HOME", "TMPDIR").merge(
      "PATH" => [@tools, RbConfig::CONFIG["bindir"], ENV.fetch("PATH")].join(":"), "LANG" => "C.UTF-8", "LC_ALL" => "C.UTF-8", "BUNDLE_GEMFILE" => File.expand_path("../Gemfile", FASTLANE),
      "ENDGAMES_RELEASE_SETTINGS" => @settings, "STAND_IN_LOG" => @log, "STAND_IN_CHANGES" => JSON.generate(world), **surroundings
    )
  end

  def changes = File.exist?(@log) ? File.readlines(@log, chomp: true) : []

  def assert_nothing_private(output)
    ["Private-", "MADEUPTEAM", "MADEUPKEY1", "00000000-1111", "PRIVATE KEY"].each { |words| refute_includes output, words }
  end

  def make_settings
    key = write("AuthKey.p8", OpenSSL::PKey::EC.generate("prime256v1").private_to_pem)
    @settings = write("release.conf", "team_id = MADEUPTEAM\napi_key_id = MADEUPKEY1\napi_issuer_id = 00000000-1111-2222-3333-444444444444\napi_key_file = #{key}\n")
  end

  # 1.0.0, tagged and merged into master, with only the files that the lanes read.
  def make_repository
    FileUtils.mkdir_p(File.join(@app, "iosApp"))
    FileUtils.cp(File.expand_path("../.gitignore", FASTLANE), @app)
    FileUtils.cp_r(FASTLANE, @app)
    FileUtils.rm_rf(%w[screenshots tests report.xml].map { |name| File.join(@app, "fastlane", name) })
    %w[iphone-large iphone-medium ipad].product((1..6).to_a) do |set, number|
      write("repository/mobile/iosApp/fastlane/screenshots/en-GB/#{set}-0#{number}-lesson.png", "#{set} #{number}")
    end
    write("repository/mobile/iosApp/Configuration/Config.xcconfig", "MARKETING_VERSION = 1.0.0\n")
    github = File.join(@folder, "github")
    git("init", "--quiet", "--bare", github, at: @folder)
    git("init", "--quiet", "--initial-branch=develop", at: File.join(@folder, "repository"))
    git("remote", "add", "origin", github)
    git("add", "--all")
    git("commit", "--quiet", "--no-gpg-sign", "--message", "1.0.0")
    git("push", "--quiet", "origin", "develop", "develop:master", "develop:refs/tags/1.0.0")
    git("fetch", "--quiet", "--tags")
    git("checkout", "--quiet", "1.0.0")
  end

  def write(name, text, mode: 0o600)
    path = File.join(@folder, name)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, text)
    File.chmod(mode, path)
    path
  end

  def git(*arguments, at: @app)
    output, status = Open3.capture2e("git", "-c", "user.name=Test", "-c", "user.email=test@example.com", "-C", at, *arguments)
    assert status.success?, output
  end
end
