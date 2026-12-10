# Personal Reading Browser

An incremental native SwiftUI and WKWebView project. The current commit is a navigation-shell spike only; it does not yet include BPC integration, tabs, filter compilation, userscript APIs, or reader extraction. The Phase 0 feasibility gate remains open until those upstream resources are demonstrated in a WKWebView prototype.

## Build

Open `ReadingBrowser.xcodeproj` in Xcode, select the `ReadingBrowser` scheme and an iOS Simulator, then build. GitHub Actions builds the simulator target on pushes to `main`, pull requests, and manual dispatch.

## Upstream and licensing

See [outputs/FEASIBILITY.md](outputs/FEASIBILITY.md) for the initial compatibility assessment and upstream links. No upstream source has been copied into this repository.
