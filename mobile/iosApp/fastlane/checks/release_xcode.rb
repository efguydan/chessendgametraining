require "open3"

# Finds the Xcode that releases are built with, so that xcode-select may point to another one.
module ReleaseXcode
  # @param major [Integer] such as 27
  # @return [String, nil] the developer folder of the first Xcode with that number: the selected one if it fits
  def self.find(major, folders = candidates) = folders.find { |folder| version(folder)&.start_with?("#{major}.") }

  # xcode-select also follows DEVELOPER_DIR.
  def self.candidates
    [Open3.capture2e("xcode-select", "-p").first.strip, *Dir.glob("/Applications/Xcode*.app/Contents/Developer").sort]
  end

  # @return [String, nil] such as 27.3
  def self.version(folder)
    # Asked directly, because xcodebuild on the path answers for the selected Xcode.
    Open3.capture2e({ "DEVELOPER_DIR" => nil }, File.join(folder, "usr/bin/xcodebuild"), "-version").first[/^Xcode (\d+(\.\d+)+)/, 1]
  rescue SystemCallError
    nil
  end
end
