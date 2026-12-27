# Personal Reading Browser

An incremental native SwiftUI and WKWebView project. The Phase 0 prototype bundles upstream BPC filters and an English userscript, compiles a conservative static cosmetic-filter subset, and runs fixture-backed checks for userscript execution, reader extraction, and cookie persistence on GitHub's free iOS simulator runner. The app supports address-bar search, back, forward, reload/stop, persistent bookmarks, and a native reader sheet with adjustable text size. This verifies integration primitives only; publisher-specific BPC fixes are not validated. The XCTest runner crashed in the earlier Xcode 26.5 baseline, so CI runs equivalent app-level checks using `simctl`.

## Build

Open `ReadingBrowser.xcodeproj` in Xcode and select the `ReadingBrowser` scheme to build and run in an iOS Simulator. GitHub Actions builds the app and UI test bundle, runs the Phase 0 app-level checks, then publishes the simulator `.app` as a 14-day Actions artifact on pushes to `main`, pull requests, and manual dispatch. Download it from the workflow run's **Artifacts** section. See the feasibility report for test coverage and limitations.

## Personal iPhone

Push a `v*` tag to build an unsigned device `.ipa` and publish it as a GitHub prerelease. Sign and install it with a sideloading tool and your free Apple account. Free-account signing expires after 7 days and needs refreshing. This route is for personal-device use.

## Upstream and licensing

See [outputs/FEASIBILITY.md](outputs/FEASIBILITY.md) and [ARCHITECTURE.md](ARCHITECTURE.md) for the compatibility assessment, prototype boundaries, and source links. Upstream files are unmodified and separated under `Upstream/BPC-Filters/`; review its MIT license before redistributing.
