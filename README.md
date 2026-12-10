# Personal Reading Browser

An incremental native SwiftUI and WKWebView project. The current build is a Phase 0 feasibility harness: it bundles upstream BPC filters and an English userscript, compiles a conservative static cosmetic-filter subset, runs the script against a synthetic local fixture, and probes cookie persistence and reader extraction. It is not a full browser and does not claim publisher-specific BPC fixes work. The app and UI test bundle compile on GitHub Actions' free macOS runner. Xcode 26.5 currently crashes before executing UI tests, so runtime behavior and the Phase 0 gate remain unverified.

## Build

Open `ReadingBrowser.xcodeproj` in Xcode and select the `ReadingBrowser` scheme to build and run in an iOS Simulator. GitHub Actions builds the app and UI test bundle on pushes to `main`, pull requests, and manual dispatch. The current Xcode 26.5 runner crashes before launching UI tests; see the feasibility report.

## Upstream and licensing

See [outputs/FEASIBILITY.md](outputs/FEASIBILITY.md) and [ARCHITECTURE.md](ARCHITECTURE.md) for the compatibility assessment, prototype boundaries, and source links. Upstream files are unmodified and separated under `Upstream/BPC-Filters/`; review its MIT license before redistributing.
