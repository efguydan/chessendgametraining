require "open3"

# Finds the Xcode that releases are built with, so that xcode-select may point to another one.
module ReleaseXcode
  # @param major [Integer] such as 27
  # @return [String, nil] the developer folder of the selected Xcode if it has that number, or else of the newest
  #   that does. Never a beta, because Apple takes no builds from one for the App Store.
  def self.find(major, selected: self.selected, others: installed)
    fits = ->(folder) { version(folder)&.segments&.first == major && !beta?(folder) }
    return selected if fits.call(selected)

    others.select(&fits).max_by { |folder| version(folder) }
  end

  # xcode-select also follows DEVELOPER_DIR.
  def self.selected = Open3.capture2e("xcode-select", "-p").first.strip

  def self.installed = Dir.glob("/Applications/Xcode*.app/Contents/Developer").sort

  # @return [Gem::Version, nil] such as 27.3
  def self.version(folder)
    # Asked directly, because xcodebuild on the path answers for the selected Xcode.
    answer = Open3.capture2e({ "DEVELOPER_DIR" => nil }, File.join(folder, "usr/bin/xcodebuild"), "-version").first
    number = answer[/^Xcode (\d+(\.\d+)*)/, 1]
    Gem::Version.new(number) if number
  rescue SystemCallError
    nil
  end

  # By its name, also behind a link, or by its licence, which says GM for a released Xcode.
  def self.beta?(folder)
    licence = File.join(folder, "..", "Resources", "LicenseInfo.plist")
    type = File.read(licence)[%r{<key>licenseType</key>\s*<string>(.*?)</string>}, 1] if File.exist?(licence)
    File.realpath(folder).match?(%r{beta[^/]*\.app/}i) || (!type.nil? && type != "GM")
  end
end
