// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "StockfishKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "StockfishKit", targets: ["StockfishKit"])
    ],
    targets: [
        .target(
            name: "CStockfish",
            exclude: ["stockfish/Copying.txt", "stockfish/AUTHORS"],
            cxxSettings: [
                .headerSearchPath("stockfish"),
                .define("NDEBUG"),
                .define("IS_64BIT"),
                .define("USE_POPCNT"),
                // Not USE_NEON_DOTPROD: the A12, which iOS 17 supports, lacks those instructions.
                .define("USE_NEON", to: "8"),
                .define("NNUE_EMBEDDING_OFF"),
                .define("SF_NO_SHARED_MEMORY"),
                // Always optimised: an -O0 engine is too slow to play against, even in debug builds.
                .unsafeFlags(["-O3"])
            ]
        ),
        .target(
            name: "StockfishKit",
            dependencies: ["CStockfish"],
            // Copied one by one: iOS misreads a bundle that contains a folder named Resources.
            resources: [.copy("Resources/nn-61e7af4bb97d.nnue")]
        ),
        .testTarget(name: "StockfishKitTests", dependencies: ["StockfishKit"])
    ],
    cxxLanguageStandard: .cxx17
)
