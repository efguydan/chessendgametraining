require "digest"
require "fileutils"
require "json"
require "open3"
require_relative "picture_list"

# Makes the pictures for the App Store: builds the app, shows each screen in a simulator, and sets it into its layout.
# Everything on the way is in build/pictures. The simulators are made for this and deleted again, one at a time.
class PictureMaker
  Problem = Class.new(StandardError)

  # The major version of iOS. Its newest simulator is taken.
  SYSTEM = 27
  # Its name shows whose it is, and lets a later run delete one that was left behind.
  SIMULATOR = "Endgames pictures"
  # English as in the UK, in a region that writes 9:41 and Tue 9 Jan.
  LANGUAGE = "en-GB"
  REGION = "en_AU"
  # The iPad shows the date too, so this is a day with nothing to it. simctl takes a date only in this form.
  TIME = Time.new(2024, 1, 9, 9, 41).utc.strftime("%Y-%m-%dT%H:%M:%S.000Z").freeze
  # In seconds. Generous, because the Mac may be busy.
  PATIENCE = 120
  # For so long nothing may move before a screen is taken. The bar at the bottom of the screen is there when an app opens,
  # and goes a little later. On a busy Mac that took more than five seconds.
  REST = 8

  # @param app_folder [String] the one with the Xcode project
  # @param output [String] where the finished pictures go
  def initialize(app_folder:, bundle_id:, output:)
    @app_folder = app_folder
    @bundle_id = bundle_id
    @output = output
    @work = File.join(app_folder, "build", "pictures")
  end

  # @yield [String] what it does next
  def run(&say)
    @say = say
    build
    FileUtils.rm_rf([screens, finished])
    FileUtils.mkdir_p([screens, finished])
    PictureList::DEVICES.each { |device| take(device) }
    lay_out
    replace
  end

  # What the app is started with, so that it shows a screen and says when it does.
  def self.launch_arguments(device, screen, report:)
    given = PictureList.arguments(device, screen).merge(storage: "temporary", sound: "off", report: report)
    given.flat_map { |name, value| ["-#{name}", value] }
  end

  # The newest runtime of `major` that has a device of this name.
  # @param runtimes [Array<Hash>] as `simctl list --json runtimes` has them
  # @return [Array(String, String), nil] the ids of the device type and of the runtime
  def self.simulator_ids(runtimes, name, major: SYSTEM)
    fitting = runtimes.select { |runtime| runtime["isAvailable"] && runtime["version"].to_i == major && runtime["name"].start_with?("iOS") }
    pairs = fitting.filter_map do |runtime|
      type = runtime["supportedDeviceTypes"].find { |device| device["name"] == name }
      [Gem::Version.new(runtime["version"]), type["identifier"], runtime["identifier"]] if type
    end
    pairs.max_by(&:first)&.drop(1)
  end

  # Apps in a simulator are processes of the Mac.
  def self.running?(process)
    Process.kill(0, process)
    true
  rescue Errno::ESRCH, Errno::EPERM
    false
  end

  private

  def screens = File.join(@work, "screens")

  def finished = File.join(@work, "finished")

  def derived = File.join(@work, "derived")

  # A debug build, because release builds ignore the arguments. The core and the engine have no simulator build for
  # other Macs than those with Apple's chips.
  def build
    @say.call("Building the app")
    # Swift modules from another Xcode are not always built again, so this starts clean, like a release.
    FileUtils.rm_rf([derived, File.join(@app_folder, "..", "sharedLogic", "build")])
    run_command("xcodebuild", "build", "-quiet", "-project", File.join(@app_folder, "iosApp.xcodeproj"), "-scheme", "iosApp",
                "-configuration", "Debug", "-destination", "generic/platform=iOS Simulator",
                "-derivedDataPath", derived, "ARCHS=arm64", "CODE_SIGNING_ALLOWED=NO")
  end

  def take(device)
    with_simulator(device) do |id|
      PictureList::SCREENS.each do |screen|
        @say.call("#{device.simulator}: #{screen.name}")
        app = show(id, device, screen)
        photograph(id, screen_file(device, screen))
        # Whatever ran after the picture was there for it too. Otherwise the Home Screen may be on it.
        check_running(app, device, screen)
      end
    end
  end

  def screen_file(device, screen) = File.join(screens, PictureList.file_name(device, screen))

  def with_simulator(device)
    delete_left_over_simulators
    type, runtime = self.class.simulator_ids(JSON.parse(simctl("list", "--json", "runtimes"))["runtimes"], device.simulator)
    raise Problem, "Xcode has no simulator of #{device.simulator} with iOS #{SYSTEM}. Get it in Xcode, Settings, Components." unless type

    @say.call("#{device.simulator}: starting its simulator")
    id = simctl("create", SIMULATOR, type, runtime).strip
    begin
      set_up(id)
      simctl("install", id, File.join(derived, "Build", "Products", "Debug-iphonesimulator", "Endgames.app"))
      yield id
    ensure
      delete(id)
    end
  end

  def delete_left_over_simulators
    devices = JSON.parse(simctl("list", "--json", "devices"))["devices"].values.flatten
    devices.each { |device| delete(device["udid"]) if device["name"] == SIMULATOR }
  end

  def delete(id)
    simctl("shutdown", id, may_fail: true)
    simctl("delete", id, may_fail: true)
  end

  def set_up(id)
    start(id)
    settings = ->(*arguments) { simctl("spawn", id, "defaults", "write", *arguments) }
    settings.call("-g", "AppleLanguages", "-array", LANGUAGE)
    settings.call("-g", "AppleLocale", REGION)
    # A new simulator takes this from the Mac.
    settings.call("-g", "AppleICUForce24HourTime", "-bool", "false")
    # An app fills the iPad's screen, instead of being a window with a handle in its corner.
    settings.call("com.apple.springboard", "SBMedusaMultitaskingEnabled", "-bool", "false")
    # The system only reads these when it starts.
    simctl("shutdown", id)
    start(id)
    simctl("ui", id, "appearance", "dark")
    simctl("status_bar", id, "override", "--batteryState", "discharging", "--batteryLevel", "100", "--cellularMode", "active",
           "--cellularBars", "4", "--wifiMode", "active", "--wifiBars", "3", "--dataNetwork", "wifi", "--operatorName", "")
    # On its own, because together with the others the day of the week comes out wrong.
    simctl("status_bar", id, "override", "--time", TIME)
  end

  def start(id)
    simctl("boot", id)
    simctl("bootstatus", id, "-b")
  end

  # Starts the app and waits until it says that everything the arguments ask for has happened.
  # @return [Integer] the app's process
  def show(id, device, screen)
    report = File.join(@work, "report")
    FileUtils.rm_f(report)
    answer = simctl("launch", "--terminate-running-process", id, @bundle_id, *self.class.launch_arguments(device, screen, report: report))
    app = answer[/^#{Regexp.escape(@bundle_id)}: (\d+)$/, 1]&.to_i or raise Problem, "The app did not start: #{answer}"
    wait_until("#{screen.name} on #{device.simulator} did not finish") do
      File.exist?(report) || check_running(app, device, screen)
    end
    answer = File.read(report)
    raise Problem, "#{screen.name} on #{device.simulator}: #{answer}" unless answer == "done"

    app
  end

  def check_running(app, device, screen)
    return if self.class.running?(app)

    raise Problem, "The app stopped by itself while it showed #{screen.name} on #{device.simulator}. " \
                   "Look for a crash report of Endgames in ~/Library/Logs/DiagnosticReports."
  end

  # Takes the screen again and again until it has been the same for a while.
  def photograph(id, file)
    before = since = nil
    wait_until("#{File.basename(file)} does not come to rest") do
      simctl("io", id, "screenshot", "--type=png", "--mask=ignored", file)
      now = Digest::SHA256.file(file).hexdigest
      since = clock unless now == before
      before = now
      clock - since >= REST
    end
  end

  def wait_until(problem)
    deadline = clock + PATIENCE
    until yield
      raise Problem, problem if clock > deadline

      sleep(0.2)
    end
  end

  # In seconds, whatever happens to the Mac's time.
  def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  def lay_out
    @say.call("Laying out the pictures")
    pictures = PictureList::DEVICES.product(PictureList::SCREENS).map do |device, screen|
      name = PictureList.file_name(device, screen)
      { screen: screen_file(device, screen), output: File.join(finished, name), size: device.size, headline: screen.headline, layout: device.layout }
    end
    list = File.join(@work, "pictures.json")
    File.write(list, JSON.pretty_generate(pictures))
    font = File.join(@app_folder, "iosApp", "DesignSystem", "Fonts", "Figtree[wght].ttf")
    run_command("xcrun", "--sdk", "macosx", "swift", File.join(__dir__, "layout.swift"), font, list)
  end

  # Only once all of them are there, so a run that fails changes nothing.
  def replace
    FileUtils.mkdir_p(@output)
    FileUtils.rm_f(Dir.glob(File.join(@output, "*.{png,jpg}")))
    FileUtils.cp(Dir.glob(File.join(finished, "*.png")), @output)
  end

  def simctl(*arguments, may_fail: false) = run_command("xcrun", "simctl", *arguments, may_fail: may_fail)

  def run_command(*command, may_fail: false)
    output, status = Open3.capture2e(*command)
    # A tool can print bytes that are no text, and no pattern works on those.
    output = output.scrub
    return output if status.success? || may_fail

    # A build says a lot, and the reason is somewhere in it.
    errors = output.lines.grep(/error:/).uniq
    raise Problem, "#{command.first(3).join(' ')} failed:\n#{(errors.empty? ? output.lines : errors).last(20).join}"
  end
end
