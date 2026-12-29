# What the pictures for the App Store show, and how they are laid out. picture_maker.rb makes them.
module PictureList
  # `name` becomes a part of the file's name. The arguments are those of LaunchOptions.swift.
  Screen = Struct.new(:name, :headline, :arguments, keyword_init: true)
  # `size` is in pixels, upright. `arguments` replace those of a screen on this device.
  Device = Struct.new(:set, :simulator, :size, :layout, :arguments, keyword_init: true)

  # In the order of the store page. The first three show in search results.
  #
  # The positions are from our lessons or among the mate puzzles, which are GPL. Every move is fixed, so that the
  # pictures come out the same each time. The hint and the opponent's moves are those that the app gave by itself.
  SCREENS = [
    Screen.new(name: "practise", headline: ["Practise chess", "endgames"],
               arguments: { lesson: "opposite-bishops-fortress.3", moves: "a5a6 d2b4" }),
    Screen.new(name: "lessons", headline: ["26 classic", "lessons"], arguments: { lesson: "square-of-the-pawn" }),
    Screen.new(name: "to-the-end", headline: ["Play it out", "to the end"],
               arguments: { lesson: "two-bishops-mate.0", moves: "c3f6 b8a7 f6e5 a7a8 c6c7 a8a7 e5d4 a7a8 c4d5" }),
    Screen.new(name: "hint", headline: ["Stuck?", "Ask for a hint"], arguments: { lesson: "bishop-and-knight-mate.1", hint: "d5f4" }),
    Screen.new(name: "mate-puzzles", headline: ["Mate puzzles,", "1 to 10 moves"],
               arguments: { puzzle: "3", fen: "5QR1/p2k4/7N/4p2p/4P2P/r2r4/5K2/8 w - - 3 45" }),
    Screen.new(name: "premoves", headline: ["Line up your", "next moves"],
               arguments: { lesson: "shouldering.1", moves: "f7e6", queue: "e6d5 d5c6 c6b7" })
  ].freeze

  # Everything is measured in parts of `width`, so both iPhones share one layout.
  PHONE = { width: 603, top: 76, textSize: 70, gap: 52, screenWidth: 440, cornerRadius: 66 }.freeze
  TABLET = { width: 1032, top: 84, textSize: 96, gap: 62, screenWidth: 712, cornerRadius: 20 }.freeze

  # One after the other. The sets are those of StorePictures.
  #
  # The iPhone Duo goes here once the app has a layout for it: a set for each display that we show, each with a layout
  # of its own, because the displays are much wider for their height than PHONE. StorePictures has to know the sets
  # too. PictureMaker needs a way to open and close the simulator, and to say which display `simctl io` takes. The plan
  # for the release has what is known: mobile/docs/plans/release.md#screenshots
  DEVICES = [
    Device.new(set: "iphone-large", simulator: "iPhone 18 Pro Max", size: [1320, 2868], layout: PHONE, arguments: {}),
    Device.new(set: "iphone-medium", simulator: "iPhone 18 Pro", size: [1206, 2622], layout: PHONE, arguments: {}),
    # Fewer pieces suit the large board.
    Device.new(set: "ipad", simulator: "iPad Pro 13-inch (M5)", size: [2064, 2752], layout: TABLET,
               arguments: { "mate-puzzles" => { puzzle: "3", fen: "6k1/R5P1/7K/1p1p4/1P1P4/P1P5/8/8 w - - 3 46" } })
  ].freeze

  # Such as iphone-large-02-lessons.png.
  def self.file_name(device, screen) = format("%s-%02d-%s.png", device.set, SCREENS.index(screen) + 1, screen.name)

  def self.arguments(device, screen) = device.arguments.fetch(screen.name, screen.arguments)
end
