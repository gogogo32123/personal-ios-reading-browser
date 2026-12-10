# Personal Reading Browser

An incremental native SwiftUI and WKWebView project. The current build is a Phase 0 feasibility harness: it bundles upstream BPC filters and an English userscript, compiles a conservative static cosmetic-filter subset, runs the script against a synthetic local fixture, and probes cookie persistence and reader extraction. It is not a full browser and does not claim publisher-specific BPC fixes work. The Phase 0 gate remains open pending hosted simulator results and a representative authorized-site check.

## Build

Open `ReadingBrowser.xcodeproj` in Xcode, select the `ReadingBrowser` scheme and an iOS Simulator, then build or run its UI tests. GitHub Actions builds and tests the simulator target on pushes to `main`, pull requests, and manual dispatch.

## Upstream and licensing

See [outputs/FEASIBILITY.md](outputs/FEASIBILITY.md) and [ARCHITECTURE.md](ARCHITECTURE.md) for the compatibility assessment, prototype boundaries, and source links. Upstream files are unmodified and separated under `Upstream/BPC-Filters/`; review its MIT license before redistributing.
