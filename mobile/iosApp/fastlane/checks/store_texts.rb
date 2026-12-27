# The texts for the App Store, one file each, where fastlane's deliver looks for them.
class StoreTexts
  LANGUAGE = "en-GB"
  # Apple's limits, in characters. Keywords are counted in bytes.
  LIMITS = {
    "name" => 30, "subtitle" => 30, "promotional_text" => 170, "description" => 4000, "keywords" => 100,
    "release_notes" => 4000
  }.freeze
  ADDRESSES = %w[support_url marketing_url privacy_url].freeze
  OPTIONAL = %w[promotional_text marketing_url release_notes].freeze

  def initialize(folder)
    @folder = folder
  end

  def [](name) = File.exist?(file(name)) ? File.read(file(name), encoding: "UTF-8").strip : ""

  def size(name) = name == "keywords" ? self[name].bytesize : self[name].length

  def problems
    known = LIMITS.keys + ADDRESSES
    found = (known - OPTIONAL).filter_map { |name| "#{name} is missing." if self[name].empty? }
    # deliver ignores a file it does not know, so a wrong name would go unnoticed.
    found += (Dir.children(File.join(@folder, LANGUAGE)) - known.map { |name| "#{name}.txt" }).map { |name| "#{name} is not a file that fastlane knows." }
    found += LIMITS.filter_map { |name, limit| "#{name} has #{size(name)} characters. The limit is #{limit}." if size(name) > limit }
    found += ADDRESSES.filter_map { |name| "#{name} does not start with https://." unless self[name].empty? || self[name].start_with?("https://") }
    found + keyword_problems
  end

  private

  def file(name) = File.join(@folder, LANGUAGE, "#{name}.txt")

  def keyword_problems
    words = self["keywords"].split(",", -1)
    in_name = self["name"].downcase.split
    found = words.filter_map do |word|
      if word != word.strip then "The keyword \"#{word.strip}\" has a space beside it, which wastes a character."
      elsif word.length < 3 then "The keyword \"#{word}\" is too short. Apple wants more than two characters."
      elsif in_name.include?(word.downcase) then "The keyword \"#{word}\" is already in the name."
      end
    end
    found + words.tally.filter_map { |word, count| "The keyword \"#{word}\" is there #{count} times." if count > 1 }
  end
end
