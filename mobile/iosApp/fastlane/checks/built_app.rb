require "json"
require "open3"
require "tmpdir"

# Looks into a built app, before anything goes to Apple.
class BuiltApp
  ICLOUD = "com.apple.developer.ubiquity-kvstore-identifier"

  attr_reader :path

  def initialize(path)
    @path = path
  end

  # Unpacks an .ipa, yields the app in it, and cleans up.
  def self.in_package(ipa)
    Dir.mktmpdir do |folder|
      run("ditto", "-x", "-k", ipa, folder)
      yield new(Dir.glob(File.join(folder, "Payload", "*.app")).fetch(0))
    end
  end

  def self.run(*command)
    output, error, status = Open3.capture3(*command)
    raise "#{command.first} failed: #{error.strip}" unless status.success?

    output
  end

  def info
    @info ||= JSON.parse(self.class.run("plutil", "-convert", "json", "-o", "-", File.join(path, "Info.plist")))
  end

  # The identity of the code, which the symbols must share for crash reports to be readable.
  def self.code_ids(binary) = run("dwarfdump", "--uuid", binary).scan(/UUID: (\S+)/).flatten.sort

  def size_in_mb = (Dir.glob("#{path}/**/*").select { |file| File.file?(file) }.sum { |file| File.size(file) } / 1e6).round(1)

  def content_problems(bundle_id:, version:, build:, symbols:)
    expected = {
      "CFBundleIdentifier" => bundle_id,
      "CFBundleShortVersionString" => version,
      "CFBundleVersion" => build.to_s,
      "ITSAppUsesNonExemptEncryption" => false
    }
    found = expected.filter_map { |key, value| "#{key} is #{info[key].inspect} and should be #{value.inspect}." if info[key] != value }
    %w[PrivacyInfo.xcprivacy LICENSE AUTHORS].each do |file|
      found << "#{file} is not in the app." unless File.exist?(File.join(path, file))
    end
    binary = File.join(path, info.fetch("CFBundleExecutable"))
    found << "The symbols do not belong to this app, so crash reports would be unreadable." if self.class.code_ids(binary) != self.class.code_ids(symbols)
    found
  end

  def signature_problems(team_id:, bundle_id:)
    details = Open3.capture2e("codesign", "--display", "--verbose=2", path).first
    self.class.signature_problems(details, entitlements, team_id: team_id, bundle_id: bundle_id)
  end

  # Whether the personal team signed the app, for the App Store, with iCloud.
  def self.signature_problems(details, entitlements, team_id:, bundle_id:)
    signer = details[/^Authority=(.*)$/, 1].to_s
    found = []
    found << "The app is not signed by your team." unless details[/^TeamIdentifier=(.*)$/, 1] == team_id
    found << "The certificate is not one for the App Store." unless signer.match?(/\A(Apple|iPhone) Distribution: /)
    found << "The app id does not belong to your team." unless entitlements["application-identifier"] == "#{team_id}.#{bundle_id}"
    found << "iCloud is missing, or belongs to another app. Progress would not sync." unless entitlements[ICLOUD] == "#{team_id}.#{bundle_id}"
    found << "The app allows debugging, so it is signed for development." if entitlements["get-task-allow"]
    found
  end

  private

  def entitlements
    xml, = Open3.capture2("codesign", "--display", "--entitlements", "-", "--xml", path, err: File::NULL)
    return {} if xml.empty?

    JSON.parse(Open3.capture2("plutil", "-convert", "json", "-o", "-", "-", stdin_data: xml).first)
  end
end
