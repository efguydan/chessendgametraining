import Foundation

/// Somebody else's work that is in the app or that the app uses.
struct Credit: Identifiable {
    let name: String
    let detail: String
    /// Such as "GPL-3.0". `nil` when nothing of theirs is in the app.
    var licence: String?
    /// The licence and what else has to be told. `nil` when there is nothing more to read.
    var text: (() -> [TextPage.Block])?

    var id: String { name }
}

extension Credit {
    static let all: [Credit] = [
        Credit(
            name: "Chess Endgame Training", detail: "The app this one is based on, by supertorpe and contributors",
            licence: "GPL-3.0"
        ) {
            [
                .text(
                    "This app uses the positions and ideas of Chess Endgame Training, with a new app around them, made "
                        + "in 2026. The two are not affiliated."
                ),
                .link("Source code", AppInfo.original),
                .file(.gpl)
            ]
        },
        Credit(name: "Stockfish 19", detail: "Chess engine, by the Stockfish developers", licence: "GPL-3.0") {
            [
                .text(
                    "Stockfish runs inside the app. It was changed in December 2026: it uses a smaller network, keeps "
                        + "that in the app's own memory, and is started by the app instead of from a command line."
                ),
                .link("Stockfish", url("https://stockfishchess.org")),
                .link("Source code with the changes", AppInfo.source.appending(path: "tree/HEAD/mobile/engine")),
                .file(.stockfishAuthors),
                .heading("Licence"),
                .file(.gpl)
            ]
        },
        Credit(
            name: "Small network patch", detail: "Keeps Stockfish small, by sscg13 and Niklas Fiekas",
            licence: "GPL-3.0"
        ) {
            [
                .text("The patch comes from lila-stockfish-web, which Lichess uses to run Stockfish in a browser."),
                .link("Source code", url("https://github.com/lichess-org/lila-stockfish-web")),
                .file(.gpl)
            ]
        },
        Credit(name: "Lichess tablebase", detail: "Perfect replies with 7 pieces or fewer"),
        Credit(name: "Syzygy", detail: "The tablebase format, by Ronald de Man"),
        Credit(name: "Endgame positions", detail: "Many are studies, collected by M. Croitor") {
            [
                .text(
                    "Many of the endgame positions are studies, made by hundreds of composers over more than a "
                        + "century. Where the app knows who composed a position, it says so under the goal."
                ),
                .text(
                    "Many of them come from the collection of M. Croitor. According to the owner of Chess Endgame "
                        + "Training, D. Kofránek collected positions there and sorted them for training. The names "
                        + "and years come from the collection as well, which has no licence text."
                ),
                .link("M. Croitor's collection", url("https://github.com/mcroitor/endgame.md")),
                .link("Where the positions come from", AppInfo.original.appending(path: "issues/102")),
                .text("If a name is wrong or missing, please report it."),
                .link("Report a problem", AppInfo.issues)
            ]
        },
        Credit(name: "Mate puzzles", detail: "Mate in 1 to 10, by calebjcourtney", licence: "GPL-3.0") {
            [
                .link("Source code", url("https://github.com/calebjcourtney/chess-endgame-training")),
                .file(.gpl)
            ]
        },
        Credit(name: "Chess pieces", detail: "By Colin M.L. Burnett, recoloured", licence: "BSD") {
            [
                .text(
                    "Colin M.L. Burnett, who is Cburnett on Wikimedia Commons, drew the pieces and offers them under "
                        + "several licences. This app uses them under the BSD licence below. The Soft pieces have new "
                        + "colours, and the Classic ones are as drawn."
                ),
                .link(
                    "The pieces on Wikimedia Commons", url("https://commons.wikimedia.org/wiki/File:Chess_klt45.svg")
                ),
                .file(.piecesBSD)
            ]
        },
        Credit(name: "Figtree", detail: "Typeface, by The Figtree Project Authors", licence: "OFL 1.1") {
            [.file(.figtreeOFL)]
        },
        Credit(name: "Piece sounds", detail: "By simone_ds, cut and softened", licence: "CC0") {
            [
                .text(
                    "simone_ds shared a recording of chess pieces on freesound. Wood uses it for moves, captures and "
                        + "checks. Felt uses the same recording, softened."
                ),
                .link("The recording on freesound", url("https://freesound.org/people/simone_ds/sounds/366065/")),
                .heading("Licence"),
                .file(.cc0)
            ]
        },
        Credit(
            name: "Instrument sounds", detail: "Vibraphone, marimba and wood block, by Versilian Studios",
            licence: "CC0"
        ) {
            [
                .text(
                    "They come from the Versilian Community Sample Library, and were cut, joined and partly retuned. "
                        + "The vibraphone is in Felt, the wood block in Wood, and Marimba uses nothing else."
                ),
                .link("Versilian Community Sample Library", url("https://github.com/sgossner/VCSL")),
                .heading("Licence"),
                .file(.cc0)
            ]
        },
        Credit(name: "Interface Sounds", detail: "By Kenney, made quieter and shorter", licence: "CC0") {
            [.text("These are the sounds of Plain."), .file(.kenneyCC0)]
        }
    ]

    private static func url(_ string: String) -> URL { URL(string: string)! }
}

/// The Kotlin libraries inside the shared code, all under the Apache License 2.0.
///
/// `./gradlew :sharedLogic:dependencies --configuration iosArm64CompileKlibraries` lists them. SKIE adds its own
/// runtime. A library with a NOTICE file has the words of that file here.
struct CodeLibrary: Identifiable {
    let name: String
    let notice: String

    var id: String { name }

    static let all = [
        CodeLibrary(
            name: "Kotlin", notice: "Copyright 2010-2024 JetBrains s.r.o and respective authors and developers"
        ),
        CodeLibrary(name: "kotlinx.coroutines", notice: "Copyright 2016-2025 JetBrains s.r.o and contributors"),
        CodeLibrary(
            name: "kotlinx.serialization",
            notice: "Copyright 2017-2019 JetBrains s.r.o and respective authors and developers"
        ),
        CodeLibrary(
            name: "kotlinx.atomicfu", notice: "Copyright 2017 JetBrains s.r.o and respective authors and developers"
        ),
        CodeLibrary(
            name: "kotlinx-io", notice: "Copyright 2017-2023 JetBrains s.r.o and respective authors and developers"
        ),
        CodeLibrary(name: "Ktor", notice: "Copyright 2000-2023 JetBrains s.r.o."),
        CodeLibrary(name: "Okio", notice: "By Square and contributors"),
        CodeLibrary(name: "AndroidX DataStore", notice: "By The Android Open Source Project"),
        CodeLibrary(name: "Metro", notice: "By Zac Sweers and contributors"),
        CodeLibrary(name: "SKIE", notice: "By Touchlab and contributors")
    ]
}

/// Code by others that Kotlin/Native puts into every app, with the words they ask for.
///
/// The texts are copies from `licenses/third_party` in the Kotlin/Native distribution. Look there again when Kotlin is
/// updated. Its other files are about the compiler or other platforms. The exception is Boost, whose licence asks for
/// nothing in a compiled app.
struct KotlinPart: Identifiable {
    let name: String
    let detail: String
    /// `nil` when the Apache License 2.0 says it all.
    var text: BundledText?

    var id: String { name }

    static let all = [
        KotlinPart(
            name: "Apache Harmony",
            detail: "Kotlin's number parsing and regular expressions come from Apache Harmony, under the Apache "
                + "License 2.0. This is its notice.",
            text: .harmonyNotice
        ),
        KotlinPart(
            name: "Guava and Google Web Toolkit",
            detail: "Parts of Kotlin's unsigned numbers and collections come from Guava, by The Guava Authors, and "
                + "from Google Web Toolkit, by Google Inc. Both are under the Apache License 2.0."
        ),
        KotlinPart(
            name: "ThreeTen", detail: "Parts of how Kotlin handles time come from ThreeTen, under this licence.",
            text: .threeTenBSD
        ),
        KotlinPart(
            name: "Unicode",
            detail: "Kotlin's regular expressions contain data from Unicode, changed into code, under this licence.",
            text: .unicode
        ),
        KotlinPart(
            name: "Bounded queue",
            detail: "Kotlin's memory manager contains a queue by Dmitry Vyukov, under this licence.",
            text: .queueBSD
        )
    ]
}
