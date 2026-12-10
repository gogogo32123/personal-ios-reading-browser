# Phase 0 — WKWebView and BPC feasibility

**Current state: buildable prototype harness implemented.** The free macOS runner successfully builds the app and UI test bundle. Xcode 26.5 segfaults (exit 139) immediately when asked to execute `xcodebuild test`, before reporting test discovery or launching a simulator. Therefore runtime tests are **not verified** and the Phase 0 gate remains **open**. The app packages an unchanged BPC filter-list snapshot and its English userscript plus required helper. It exercises them on a local fixture, not on publisher pages.

## Upstream inspection

- `bypass-paywalls-chrome-clean` documents the browser extension and points iOS users to a filter-list and a userscript manager. The cloned repository contains its install documentation, changelog, and MIT license; the installable source archive is distributed separately. It is not a WKWebView library.
- `bypass-paywalls-clean-filters` contains an Adblock Plus style static list and language-specific userscripts. The current snapshot is filter version **4.5.0.1** and English script version **4.5.1.0**. Its README says many sites need both a filter and a script, support on iOS is narrower, and scriptlet support varies by iOS blocker.
- The English userscript declares `GM.xmlHttpRequest`, multiple `@connect` hosts, and an `@require` for `bpc_func.js`. Its functions include publisher-specific DOM changes and external requests. The harness combines the two upstream JS files without editing them, provides a restricted `GM.xmlHttpRequest` shim, and guards execution to `fixture.com`. It does not claim that publisher-specific fixes work in WKWebView.
- wBlock is a native Safari extension product, not an embeddable browser engine. Its userscript injector implements Greasemonkey APIs, scriptlet support, isolated/page execution, policy checks, and native messaging. The app does not copy wBlock source. Its repository is GPL-3.0; reuse of its implementation in a distributed app would require a separate license review.

## WKWebView compatibility

| Area | Finding |
|---|---|
| Navigation and page JavaScript | WKWebView supports both. The prototype provides URL load and local fixture navigation. App compilation verified; simulator behavior not verified. |
| JavaScript injection | `WKUserScript` supports document-time injection and named `WKContentWorld`s. The prototype adds a test marker and runs the unmodified BPC English script plus helper in an isolated world, guarded to the fixture. App and test bundle compile; runtime not verified. |
| Userscripts | Plain DOM scripts can run. Script metadata matching, `GM.xmlHttpRequest`, grants, cross-origin policy, and storage need an adapter. The current shim only allows hosts listed by the upstream `@connect`; requests do not send page cookies. Other GM APIs and browser-extension APIs are unsupported. |
| BPC execution | The upstream bundle can be loaded/evaluated in WKWebView's isolated world. The fixture intentionally is not a BPC publisher domain, so this proves runtime compatibility and parsing, not that any paywall fix works. More BPC APIs or page-world access may be required for specific fixes. |
| Filters | WKContentRuleList consumes Apple's JSON format, not ABP syntax. The prototype translates only domain-scoped, plain cosmetic selector rules to `css-display-none`; it skips scriptlets, exceptions, styles, network rules, redirects, cookie rules, and unsupported syntax. Full BPC filter semantics are not supported. Runtime compile not verified. |
| Cookies and sessions | A persistent `WKWebsiteDataStore` is used. The prototype recreates a WKWebView and checks a cookie in that same persistent store; a UI test also checks after app relaunch. Private mode will require a separate nonpersistent store. |
| Reader extraction | A fixture-only DOM extraction reads title and article/main text. This is a feasibility demonstration, not a production Readability implementation. |
| Upstream updates | Technically feasible by fetching pinned upstream files, verifying version/hash, and keeping last-known-good snapshots. iOS background refresh is opportunistic; update-on-launch/manual refresh is dependable. This prototype pins a snapshot and does not yet update it. |

## Implemented prototype

- SwiftUI app with a WKWebView, address field, fixture page, loading state, and a compact diagnostic toolbar.
- Separate `Upstream/BPC-Filters` directory with original filter list, English userscript, required helper, MIT license, and source commit record.
- Filter subset compiler feeding a `WKContentRuleList`; no hand-maintained publisher rules are added.
- Isolated-world BPC userscript execution guarded to a local fixture and a constrained `GM.xmlHttpRequest` bridge.
- UI test source for fixture navigation, JavaScript/BPC execution, filter compilation, reader extraction, and cookie persistence/relaunch; the bundle compiles but Xcode's test execution currently crashes before running it.
- GitHub Actions macOS workflow builds both the app and UI test bundle on pushes.

## Explicitly unsupported in this prototype

- BPC Chrome extension APIs, its popup/options/update subsystem, host permission UI, full `GM_*` surface, scriptlets, page-world `unsafeWindow`, archive/publisher-specific outcomes, and broad cross-origin request parity.
- Full ABP/uBlock filter compilation; only a conservative cosmetic subset is translated.
- Automatic upstream update/rollback, per-domain settings/exclusions UI, private browsing, tabs, bookmarks, downloads, reader styling, and Bloomberg validation.
- Subscription login or paywall access outcomes. The fixture contains synthetic text only; no credentials or protected article content are used.

## Gate evidence needed

Resolve the Xcode 26.5 test-runner crash or run the UI tests on a working Xcode host. Then, on an authorized fixture/account, validate at least one BPC-supported site workflow and identify exactly which BPC metadata grants/APIs it uses. Until that is done, do not treat this harness as proof that BPC's site fixes work or proceed to the full browser.

## Sources and licenses

- [BPC Chrome repository](https://gitflic.ru/project/magnolia1234/bypass-paywalls-chrome-clean) — MIT notice in repository.
- [BPC clean filters](https://gitflic.ru/project/magnolia1234/bypass-paywalls-clean-filters) — MIT; copied files retain upstream license notice.
- [wBlock](https://github.com/0xCUB3/wBlock) — GPL-3.0; inspected only.
- [Apple `WKContentRuleList`](https://developer.apple.com/documentation/webkit/wkcontentrulelist)
- [Apple `WKUserContentController`](https://developer.apple.com/documentation/webkit/wkusercontentcontroller)
