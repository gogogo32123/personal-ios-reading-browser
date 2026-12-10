# Phase 0 — WKWebView and BPC feasibility

**Current state: Phase 0 runtime prototype verified on an iOS simulator.** The free macOS runner builds the app and UI test bundle, launches the app in an iPhone simulator, and passes app-level runtime checks for fixture navigation, JavaScript injection, BPC userscript execution, compilation of 158 supported filter rules, reader extraction, cookie persistence after WebView recreation, and cookie persistence after app relaunch. Xcode 26.5 still segfaults (exit 139) when asked to execute `xcodebuild test`, so XCTest itself remains unavailable; the equivalent checks run through an app diagnostic mode and `simctl`. This verifies the proposed integration primitives on synthetic content. It does not validate any publisher-specific BPC fix. The implementation gate for the fixture-backed feasibility spike is passed; the publisher compatibility gate remains open.

## Upstream inspection

- `bypass-paywalls-chrome-clean` documents the browser extension and points iOS users to a filter-list and a userscript manager. The cloned repository contains its install documentation, changelog, and MIT license; the installable source archive is distributed separately. It is not a WKWebView library.
- `bypass-paywalls-clean-filters` contains an Adblock Plus style static list and language-specific userscripts. The current snapshot is filter version **4.5.0.1** and English script version **4.5.1.0**. Its README says many sites need both a filter and a script, support on iOS is narrower, and scriptlet support varies by iOS blocker.
- The English userscript declares `GM.xmlHttpRequest`, multiple `@connect` hosts, and an `@require` for `bpc_func.js`. Its functions include publisher-specific DOM changes and external requests. The harness combines the two upstream JS files without editing them, provides a restricted `GM.xmlHttpRequest` shim, and guards execution to `fixture.com`. It does not claim that publisher-specific fixes work in WKWebView.
- wBlock is a native Safari extension product, not an embeddable browser engine. Its userscript injector implements Greasemonkey APIs, scriptlet support, isolated/page execution, policy checks, and native messaging. The app does not copy wBlock source. Its repository is GPL-3.0; reuse of its implementation in a distributed app would require a separate license review.

## WKWebView compatibility

| Area | Finding |
|---|---|
| Navigation and page JavaScript | WKWebView supports both. Local fixture navigation was verified on the iPhone simulator. General public-web navigation is not part of this test. |
| JavaScript injection | `WKUserScript` supports document-time injection and named `WKContentWorld`s. The app's injection marker passed on the simulator. The unmodified BPC English script plus helper also executed in an isolated world on the fixture. |
| Userscripts | Plain DOM scripts can run. Script metadata matching, `GM.xmlHttpRequest`, grants, cross-origin policy, and storage need an adapter. The current shim only allows hosts listed by the upstream `@connect`; requests do not send page cookies. Other GM APIs and browser-extension APIs are unsupported. |
| BPC execution | The upstream bundle can be loaded/evaluated in WKWebView's isolated world. The fixture intentionally is not a BPC publisher domain, so this proves runtime compatibility and parsing, not that any paywall fix works. More BPC APIs or page-world access may be required for specific fixes. |
| Filters | WKContentRuleList consumes Apple's JSON format, not ABP syntax. The prototype compiled 158 domain-scoped, plain cosmetic selector rules on the simulator and skipped 605 unsupported lines. It skips scriptlets, exceptions, styles, network rules, redirects, cookie rules, and unsupported syntax. Full BPC filter semantics are not supported. |
| Cookies and sessions | A persistent `WKWebsiteDataStore` passed checks after recreating a WKWebView and after terminating and relaunching the app. Private mode will require a separate nonpersistent store. |
| Reader extraction | Fixture-only DOM extraction returned the title and article text on the simulator. This is a feasibility demonstration, not a production Readability implementation. |
| Upstream updates | Technically feasible by fetching pinned upstream files, verifying version/hash, and keeping last-known-good snapshots. iOS background refresh is opportunistic; update-on-launch/manual refresh is dependable. This prototype pins a snapshot and does not yet update it. |

## Implemented prototype

- SwiftUI app with a WKWebView, address field, fixture page, loading state, and a compact diagnostic toolbar.
- Separate `Upstream/BPC-Filters` directory with original filter list, English userscript, required helper, MIT license, and source commit record.
- Filter subset compiler feeding a `WKContentRuleList`; no hand-maintained publisher rules are added.
- Isolated-world BPC userscript execution guarded to a local fixture and a constrained `GM.xmlHttpRequest` bridge.
- UI test source for fixture navigation, JavaScript/BPC execution, filter compilation, reader extraction, and cookie persistence/relaunch. The bundle compiles; Xcode's XCTest executor still crashes before running it. An app-level diagnostic mode runs the same checks through `simctl` and passes on the hosted simulator.
- GitHub Actions macOS workflow builds both targets and runs the app-level simulator checks on pushes.

## Explicitly unsupported in this prototype

- BPC Chrome extension APIs, its popup/options/update subsystem, host permission UI, full `GM_*` surface, scriptlets, page-world `unsafeWindow`, archive/publisher-specific outcomes, and broad cross-origin request parity.
- Full ABP/uBlock filter compilation; only a conservative cosmetic subset is translated.
- Automatic upstream update/rollback, per-domain settings/exclusions UI, private browsing, tabs, bookmarks, downloads, reader styling, and Bloomberg validation.
- Subscription login or paywall access outcomes. The fixture contains synthetic text only; no credentials or protected article content are used.

## Gate evidence needed

Resolve the Xcode 26.5 test-runner crash or run the UI tests on a working Xcode host. On an authorized fixture/account, validate at least one BPC-supported site workflow and identify exactly which BPC metadata grants/APIs it uses before treating this harness as proof that BPC's publisher fixes work. The verified work is the Phase 0 feasibility prototype; it does not authorize assuming compatibility for publisher sites or building the full browser without that separate check.

## Sources and licenses

- [BPC Chrome repository](https://gitflic.ru/project/magnolia1234/bypass-paywalls-chrome-clean) — MIT notice in repository.
- [BPC clean filters](https://gitflic.ru/project/magnolia1234/bypass-paywalls-clean-filters) — MIT; copied files retain upstream license notice.
- [wBlock](https://github.com/0xCUB3/wBlock) — GPL-3.0; inspected only.
- [Apple `WKContentRuleList`](https://developer.apple.com/documentation/webkit/wkcontentrulelist)
- [Apple `WKUserContentController`](https://developer.apple.com/documentation/webkit/wkusercontentcontroller)
