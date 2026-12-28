// Sets screenshots into the layout of the pictures for the App Store: a headline, and the screen below it.
// picture_maker.rb runs it: swift layout.swift <font> <list of pictures, as JSON>

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Picture: Decodable {
    let screen: String
    let output: String
    /// In pixels.
    let size: [Int]
    let headline: [String]
    let layout: Layout
}

/// In parts of `width`, so that one layout fits devices of a similar shape.
struct Layout: Decodable {
    let width: CGFloat
    /// Above the headline.
    let top: CGFloat
    let textSize: CGFloat
    /// Between the headline and the screen.
    let gap: CGFloat
    let screenWidth: CGFloat
    let cornerRadius: CGFloat
}

struct Problem: Error, CustomStringConvertible {
    let description: String
}

func colour(_ hex: UInt32, opacity: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: opacity
    )
}

// The app's theme Slate, in dark.
let surround = colour(0x161C27)
let ink = colour(0xEEF2F8)
let edge = colour(0xEEF2F8, opacity: 0.17)
let shadow = colour(0x000000, opacity: 0.36)

let fontName = "Figtree-ExtraBold"
let lineHeight: CGFloat = 1.05
let tracking: CGFloat = -0.03

func draw(_ picture: Picture) throws {
    guard let source = CGImageSourceCreateWithURL(URL(filePath: picture.screen) as CFURL, nil),
          let screen = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        throw Problem(description: "\(picture.screen) cannot be read")
    }
    let (width, height) = (picture.size[0], picture.size[1])
    // Without an alpha channel, which Apple does not take.
    guard let sRGB = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { throw Problem(description: "There is no room for a picture of \(width) x \(height) pixels") }
    let layout = picture.layout
    let unit = CGFloat(width) / layout.width

    context.setFillColor(surround)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    // The headline. Core Graphics counts upwards from the bottom.
    let font = CTFontCreateWithName(fontName as CFString, layout.textSize * unit, nil)
    guard CTFontCopyPostScriptName(font) as String == fontName else {
        throw Problem(description: "The font \(fontName) is not there")
    }
    let line = layout.textSize * lineHeight * unit
    let glyphs = CTFontGetAscent(font) + CTFontGetDescent(font)
    var top = CGFloat(height) - layout.top * unit
    for text in picture.headline {
        let attributes = [
            kCTFontAttributeName: font, kCTForegroundColorAttributeName: ink,
            kCTKernAttributeName: tracking * layout.textSize * unit
        ] as [CFString: Any]
        guard let string = CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary) else { continue }
        let words = CTLineCreateWithAttributedString(string)
        let length = CTLineGetTypographicBounds(words, nil, nil, nil)
        guard length <= CGFloat(width) * 0.9 else { throw Problem(description: "\"\(text)\" is too long for its line") }
        context.textPosition = CGPoint(
            x: (CGFloat(width) - length) / 2, y: top - (line - glyphs) / 2 - CTFontGetAscent(font)
        )
        CTLineDraw(words, context)
        top -= line
    }

    // The screen, with round corners, a fine edge and a soft shadow.
    let across = (layout.screenWidth * unit).rounded()
    let down = (across * CGFloat(screen.height) / CGFloat(screen.width)).rounded()
    let frame = CGRect(
        x: ((CGFloat(width) - across) / 2).rounded(), y: (top - layout.gap * unit - down).rounded(),
        width: across, height: down
    )
    guard frame.minY > 0 else { throw Problem(description: "The screen does not fit below the headline") }
    func shape(outside distance: CGFloat = 0) -> CGPath {
        let radius = layout.cornerRadius * unit + distance
        return CGPath(
            roundedRect: frame.insetBy(dx: -distance, dy: -distance), cornerWidth: radius, cornerHeight: radius,
            transform: nil
        )
    }
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -28 * unit), blur: 64 * unit, color: shadow)
    context.addPath(shape())
    context.setFillColor(surround)
    context.fillPath()
    context.restoreGState()

    context.addPath(shape(outside: unit))
    context.addPath(shape())
    context.setFillColor(edge)
    context.fillPath(using: .evenOdd)

    context.saveGState()
    context.addPath(shape())
    context.clip()
    context.interpolationQuality = .high
    context.draw(screen, in: frame)
    context.restoreGState()

    guard let image = context.makeImage(), let destination = CGImageDestinationCreateWithURL(
        URL(filePath: picture.output) as CFURL, UTType.png.identifier as CFString, 1, nil
    ) else { throw Problem(description: "\(picture.output) cannot be written") }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw Problem(description: "\(picture.output) cannot be written")
    }
}

do {
    let arguments = CommandLine.arguments
    guard arguments.count == 3 else { throw Problem(description: "Usage: layout.swift <font> <list of pictures>") }
    var error: Unmanaged<CFError>?
    guard CTFontManagerRegisterFontsForURL(URL(filePath: arguments[1]) as CFURL, .process, &error) else {
        throw Problem(description: "\(arguments[1]) is no font: \(String(describing: error?.takeRetainedValue()))")
    }
    let pictures = try JSONDecoder().decode([Picture].self, from: Data(contentsOf: URL(filePath: arguments[2])))
    for picture in pictures { try draw(picture) }
} catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
