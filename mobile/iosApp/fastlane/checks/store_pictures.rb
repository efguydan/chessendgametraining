require_relative "store_texts"

# The screenshots for the App Store, where fastlane's deliver looks for them. It tells the devices apart by the
# size of a picture, and sorts by name.
class StorePictures
  # Upright, in pixels. Sideways is fine too. The first size is the one we make.
  SETS = {
    "iphone-large" => [[1320, 2868], [1290, 2796], [1260, 2736]],
    "iphone-medium" => [[1206, 2622], [1179, 2556]],
    "ipad" => [[2064, 2752], [2048, 2732]]
  }.freeze
  MOST = 10
  NAME = /\A(?<set>#{SETS.keys.join('|')})-\d\d-[a-z0-9-]+\.(png|jpg)\z/

  def initialize(folder)
    @folder = File.join(folder, StoreTexts::LANGUAGE)
  end

  def problems
    names = Dir.children(@folder).reject { |name| name.start_with?(".") }.sort
    counts = names.group_by { |name| name[NAME, "set"] }.transform_values(&:size)
    found = SETS.filter_map do |set, sizes|
      count = counts.fetch(set, 0)
      if count.zero? then "#{set} has no picture. Apple wants at least one, of #{sizes.first.join(' x ')} pixels."
      elsif count > MOST then "#{set} has #{count} pictures. Apple takes #{MOST}."
      end
    end
    found + names.flat_map { |name| picture_problems(name) }
  end

  # Width, height and whether it can be transparent, or nil for anything but a PNG or a JPEG.
  def self.read(path)
    data = File.binread(path)
    if data.start_with?("\x89PNG\r\n\x1A\n".b)
      width, height, _, colours = data[16, 10].unpack("NNCC")
      { type: "png", size: [width, height], transparent: [4, 6].include?(colours) || data[0, data.index("IDAT") || 0].include?("tRNS") }
    elsif data.start_with?("\xFF\xD8".b)
      size = jpeg_size(data)
      { type: "jpg", size: size, transparent: false } if size
    end
  end

  # A JPEG is a row of segments. The one that starts a frame has the size.
  def self.jpeg_size(data)
    place = 2
    while place + 9 <= data.bytesize
      marker, length = data[place + 1, 3].unpack("Cn")
      return data[place + 5, 4].unpack("nn").reverse if (0xC0..0xCF).cover?(marker) && ![0xC4, 0xC8, 0xCC].include?(marker)

      place += 2 + length
    end
  end
  private_class_method :jpeg_size

  private

  def picture_problems(name)
    set = name[NAME, "set"]
    return ["#{name} is not named like #{SETS.keys.first}-01-lesson.png."] unless set

    picture = self.class.read(File.join(@folder, name))
    return ["#{name} is not a #{File.extname(name).delete('.').upcase} inside."] unless picture && picture[:type] == File.extname(name).delete(".")

    found = []
    unless SETS[set].include?(picture[:size].sort)
      found << "#{name} is #{picture[:size].join(' x ')} pixels. For #{set} it has to be #{SETS[set].map { |size| size.join(' x ') }.join(' or ')}."
    end
    found << "#{name} has an alpha channel, which Apple does not take." if picture[:transparent]
    found
  end
end
