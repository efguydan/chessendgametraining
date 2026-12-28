@testable import Endgames
import Foundation
import Testing

struct BundledTextTests {
    private let bundle = Bundle(for: AppServices.self)
    private nonisolated static let files = [
        "LICENSE", "AUTHORS", "Apache-2.0.txt", "Chess-pieces-BSD.txt", "ThreeTen-BSD.txt", "Figtree-OFL.txt",
        "Kenney-License.txt", "CC0-1.0.txt", "Harmony-NOTICE.txt", "Unicode.txt", "MPMC-queue-BSD.txt"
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

    @Test func filesFromWindowsHaveTheirLinesToo() throws {
        let text = BundledText("# Founders\r\nAda\r\nGrace\r\n\r\n\t-----\r\nEnd\r\n")
        #expect(text.paragraphs == [
            .init(text: "Founders", isHeading: true), .init(text: "Ada\nGrace"), .init(text: "End")
        ])
        let kenney = BundledText(file: "Kenney-License.txt", in: bundle).paragraphs.map(\.text)
        #expect(kenney.first == "Interface Sounds (1.0)")
        #expect(kenney.contains(
            "License: (Creative Commons Zero, CC0)\nhttp://creativecommons.org/publicdomain/zero/1.0/"
        ))
        #expect(!kenney.contains { $0.contains("---") })
    }

    @Test func everyLicensedCreditHasItsText() {
        for credit in Credit.all where credit.licence != nil { #expect(credit.text != nil) }
    }

    @Test func theEndgamePositionsAreCredited() throws {
        let (words, links, _) = try content(of: "Endgame positions")
        for name in ["M. Croitor", "D. Kofránek", "no licence text"] { #expect(words.contains(name)) }
        #expect(links == [
            "https://github.com/mcroitor/endgame.md",
            "https://github.com/supertorpe/chessendgametraining/issues/102",
            "https://github.com/efguydan/chessendgametraining/issues"
        ])
    }

    /// Each source of sounds says which sets it is in, and has its licence.
    @Test func theSoundsAreCredited() throws {
        let pieces = try content(of: "Piece sounds")
        #expect(pieces.words.contains("Wood") && pieces.words.contains("Felt"))
        #expect(pieces.links == ["https://freesound.org/people/simone_ds/sounds/366065/"])

        let instruments = try content(of: "Instrument sounds")
        for name in ["Felt", "Wood", "Marimba"] { #expect(instruments.words.contains(name)) }
        #expect(instruments.links == ["https://github.com/sgossner/VCSL"])

        for credit in [pieces, instruments] {
            let licence = try #require(credit.licence).paragraphs.map(\.text)
            #expect(licence.first == "Creative Commons Legal Code")
            #expect(licence.contains("CC0 1.0 Universal"))
            #expect(licence.last?.contains("this CC0 or use of the Work") == true)
        }

        let plain = try content(of: "Interface Sounds")
        #expect(plain.words.contains("Plain"))
        #expect(plain.licence?.paragraphs.contains { $0.text.contains("Kenney") } == true)
    }

    private func content(of name: String) throws -> (words: String, links: [String], licence: BundledText?) {
        let credit = try #require(Credit.all.first { $0.name == name })
        let text = try #require(credit.text)
        var content: (words: String, links: [String], licence: BundledText?) = ("", [], nil)
        for block in text() {
            switch block {
            case .text(let paragraph): content.words += paragraph
            case .link(_, let url): content.links.append(url.absoluteString)
            case .file(let file): content.licence = file
            case .heading: break
            }
        }
        return content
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
