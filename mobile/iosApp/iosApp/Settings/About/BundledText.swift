import Foundation

/// A plain text file from the app, such as a licence, as paragraphs that fit any width.
struct BundledText {
    struct Paragraph: Equatable {
        var text: String
        var isHeading = false
    }

    let paragraphs: [Paragraph]

    init(paragraphs: [Paragraph]) { self.paragraphs = paragraphs }

    /// Crashes when the file is missing, because the app may not be given out without these texts.
    ///
    /// - Parameter bundle: The app's own, which is not always `.main` while tests run.
    init(file name: String, in bundle: Bundle = Bundle(for: AppServices.self)) {
        guard let url = bundle.url(forResource: name, withExtension: nil),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { fatalError("\(name) is not in the app") }
        self.init(text)
    }

    /// Joins lines that were broken to fit 80 columns, and keeps the breaks that mean something. No word is lost.
    init(_ text: String) {
        var paragraphs: [Paragraph] = []
        var current = ""
        /// Whether the line above ran on into this one.
        var runsOn = false

        func finish() {
            if !current.isEmpty { paragraphs.append(Paragraph(text: current)) }
            current = ""
            runsOn = false
        }

        // The end of a line in a file from Windows is a single character, but not "\n".
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            let words = line.trimmingCharacters(in: .whitespacesAndNewlines)
            let isRuler = words.count > 3 && words.allSatisfy { "-=*".contains($0) }
            if words.isEmpty || isRuler {
                finish()
            } else if words.hasPrefix("# ") {
                finish()
                paragraphs.append(Paragraph(text: String(words.dropFirst(2)), isHeading: true))
            } else {
                if !current.isEmpty { current += runsOn ? " " : "\n" }
                current += words
                runsOn = line.count >= Self.fullLine
            }
        }
        finish()
        self.paragraphs = paragraphs
    }

    /// A line at least this long was broken for its length.
    private static let fullLine = 55
}

/// The texts that come with the app, read once.
extension BundledText {
    static let gpl = BundledText(file: "LICENSE")
    static let apache = BundledText(file: "Apache-2.0.txt")
    static let piecesBSD = BundledText(file: "Chess-pieces-BSD.txt")
    static let threeTenBSD = BundledText(file: "ThreeTen-BSD.txt")
    static let harmonyNotice = BundledText(file: "Harmony-NOTICE.txt")
    static let unicode = BundledText(file: "Unicode.txt")
    static let queueBSD = BundledText(file: "MPMC-queue-BSD.txt")
    static let figtreeOFL = BundledText(file: "Figtree-OFL.txt")
    static let cc0 = BundledText(file: "CC0-1.0.txt")
    static let kenneyCC0 = BundledText(file: "Kenney-License.txt")
    static let stockfishAuthors = BundledText(file: "AUTHORS")
}
