@testable import Endgames
import Foundation
import Testing

struct BundledTextTests {
    private let bundle = Bundle(for: AppServices.self)
    private nonisolated static let files = [
        "LICENSE", "AUTHORS", "Apache-2.0.txt", "Chess-pieces-BSD.txt", "ThreeTen-BSD.txt", "Figtree-OFL.txt",
        "Kenney-License.txt", "Harmony-NOTICE.txt", "Unicode.txt", "MPMC-queue-BSD.txt"
    ]

    @Test(arguments: files) func everyTextIsInTheAppAndLosesNoWord(file: String) throws {
        let url = try #require(bundle.url(forResource: file, withExtension: nil))
        let original = try String(contentsOf: url, encoding: .utf8)
        let shown = BundledText(file: file, in: bundle).paragraphs.map(\.text).joined(separator: " ")
        #expect(words(shown) == words(original))
    }

    @Test func theLicenceIsTheWholeGPL() {
        let paragraphs = BundledText(file: "LICENSE", in: bundle).paragraphs.map(\.text)
        #expect(paragraphs.first == "GNU GENERAL PUBLIC LICENSE\nVersion 3, 29 June 2007")
        #expect(paragraphs.contains("17. Interpretation of Sections 15 and 16."))
        #expect(paragraphs.last?.contains("why-not-lgpl") == true)
    }

    @Test func linesAreJoinedOnlyWhenTheyWereBrokenForLength() {
        let text = BundledText("""
        # Founders
        Ada
        Grace

        A line that is long enough to have been broken because of its
        length goes on.
        -----
        End
        """)
        #expect(text.paragraphs == [
            .init(text: "Founders", isHeading: true),
            .init(text: "Ada\nGrace"),
            .init(text: "A line that is long enough to have been broken because of its length goes on."),
            .init(text: "End")
        ])
    }

    @Test func everyLicensedCreditHasItsText() {
        for credit in Credit.all where credit.licence != nil { #expect(credit.text != nil) }
    }

    @Test func theEndgamePositionsAreCredited() throws {
        let credit = try #require(Credit.all.first { $0.name == "Endgame positions" })
        let text = try #require(credit.text)
        var words = "", links: [String] = []
        for block in text() {
            switch block {
            case .text(let paragraph): words += paragraph
            case .link(_, let url): links.append(url.absoluteString)
            case .heading, .file: break
            }
        }
        for name in ["M. Croitor", "D. Kofránek", "no licence text"] { #expect(words.contains(name)) }
        #expect(links == [
            "https://github.com/mcroitor/endgame.md",
            "https://github.com/supertorpe/chessendgametraining/issues/102",
            "https://github.com/efguydan/chessendgametraining/issues"
        ])
    }

    /// The Apache License asks for this notice, because Kotlin/Native has code from Apache Harmony.
    @Test func theHarmonyNoticeIsShown() throws {
        let harmony = try #require(KotlinPart.all.first { $0.name == "Apache Harmony" })
        let paragraphs = try #require(harmony.text).paragraphs.map(\.text)
        #expect(paragraphs.first == "Apache Harmony\nCopyright 2006, 2010 The Apache Software Foundation.")
        #expect(paragraphs.last?.hasSuffix("(C) Copyright 2006 Intel Corporation") == true)
    }

    /// Without the marks that only draw lines.
    private func words(_ text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init).filter { !$0.allSatisfy { "-=*#".contains($0) } }
    }
}
