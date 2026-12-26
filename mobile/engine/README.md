# StockfishKit

Runs Stockfish inside the app and exposes it to Swift as `StockfishEngine`. The C interface in
`Sources/CStockfish/include` has no Apple-only code, so an Android app can use it too.

`Sources/CStockfish/stockfish` is Stockfish 19 (tag `sf_19`, commit `edb0d9db`), licensed under GPL-3.0
(see `Copying.txt`), with these changes made in December 2026:

- Applied `0001-simple-mirrored-piece-square-features.patch` from
  [lila-stockfish-web](https://github.com/lichess-org/lila-stockfish-web), which adds support for a 1.1 MB network.
- Removed `main.cpp`, the `universal` folder and the `Makefile`. `bridge.cpp` and `Package.swift` take their place.
- Removed `incbin/UNLICENCE`, which places `incbin.h` in the public domain.
- `shm.h`: added `SF_NO_SHARED_MEMORY`, which `Package.swift` sets, to keep the network in the app's own memory
  instead of sharing it with other processes through sockets and files in `/tmp`.

The network, `nn-61e7af4bb97d.nnue`, comes from <https://tests.stockfishchess.org/api/nn/nn-61e7af4bb97d.nnue>.
Networks there are uploaded under [CC0](https://creativecommons.org/publicdomain/zero/1.0/). We have not confirmed who
made this one.

## Building

Only arm64 is supported. For a build that targets every simulator, pass `ARCHS=arm64`.

```bash
swift test
xcodebuild build -scheme StockfishKit -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO
```
