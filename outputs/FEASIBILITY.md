# Personal iOS reading browser — Phase 0 feasibility

**Status: feasibility gate not passed in this environment.** The published material supports a promising design, but the requested runtime proof cannot be performed here: this workspace runs Linux, has neither Swift nor Xcode, and outbound Git access failed (`Could not resolve host: github.com`). No full browser implementation is started.

## Findings

### Upstream material

- **BPC filters** are a static Adblock Plus/uBlock-style filter list. Its upstream README says many sites also require a userscript, warns that support is lower on iOS, and calls out possible login breakage caused by cookie removal or blocking paywall scripts. It also notes iOS may lack scriptlet support. These are not equivalent to a complete paywall engine.
- **BPC userscripts** are JavaScript userscripts, organized by language. The upstream README lists wBlock as an iOS userscript host. This establishes that BPC script content can run in a compatible host, not that it runs unchanged in a plain `WKWebView`.
- **wBlock** is a native Safari content-blocker/userscript product, not a WKWebView library. Its project describes a custom Rust filter engine, Safari content blocker extensions, and a separate Greasemonkey-compatible extension supporting `GM_*`/`GM.*`, scriptlets and userscripts. Its catalog includes Bypass Paywalls Clean. Reusing the app's extension architecture inside another app would require a compatible embedding/API boundary; none has been demonstrated here.

### WKWebView compatibility assessment

| Capability | Assessment |
|---|---|
| Normal navigation and page JavaScript | Supported by WKWebView in principle. |
| Inject JavaScript | Supported through `WKUserScript` at document start/end and `WKContentWorld`; test ordering and frame behavior on device. |
| Userscripts | Feasible for scripts that are plain JS and need only DOM/page APIs. A manager must parse metadata, match URL patterns, inject at the requested run phase, and handle frames. |
| Extension APIs | Require adaptation or are unsupported without replacements: `GM_*` storage/menu/style APIs, `GM_xmlhttpRequest`, grants and connect permissions, cross-origin requests, browser tabs/runtime APIs, persistent background execution, and privileged network access. WKWebView does not expose a WebExtension runtime. |
| Static filters | WKContentRuleList accepts Apple's JSON rule format, not ABP/uBO syntax. A compiler/converter is needed. Rules using cosmetic selectors, scriptlets, redirects, header/cookie operations, or unsupported conditions cannot be represented directly. Compiling a subset is feasible; full semantic parity is unproven. |
| Cookie/session persistence | A persistent `WKWebsiteDataStore` supports cookies and website data across launches; private mode should use a nonpersistent store. BPC filters/scripts may alter login behavior, so compatibility requires explicit authorized-account tests. |
| Reader extraction | A DOM-based readability extractor is feasible, but not verified in this spike. |
| Automatic upstream updates | Feasible by polling upstream version/commit metadata and downloading pinned files, with checksum/version storage and rollback. iOS background execution is opportunistic, not guaranteed; update-on-launch/manual refresh is reliable. |
| Bloomberg regression | Cannot be established without a device/simulator and authorized test content/account. |

### Dependencies and licensing

- wBlock repository declares GPL-3.0. Copying/reusing its code in a distributed app triggers GPL obligations; linking to or independently implementing a documented compatibility layer is different from copying code. Review the repository's complete license and bundled component notices before distribution.
- BPC source and filter repositories need direct inspection of their current `LICENSE`/headers before copying or redistributing any file. The GitFlic project page was reachable, but the source repository page was not. Do not assume filter-list permission also covers userscript redistribution.
- Any bundled scripts and filter lists need an inventory of per-file attribution and licenses. Personal local use and App Store distribution can have different obligations.

## Proposed architecture if the gate is later resumed

1. Keep upstream BPC scripts and filter snapshots isolated and unmodified, recording source URL, commit/version, retrieval time, and hashes.
2. `UserscriptManager` handles metadata, URL matching, run phase, and an explicit compatibility report. `BPCAdapter` supplies only the APIs demonstrably needed by chosen BPC scripts; unsupported grants fail closed and are surfaced to the user.
3. `FilterListManager` fetches/pins upstream lists. A separately tested converter emits supported `WKContentRuleList` rules and reports skipped rules. Preserve source rules; never silently claim full parity.
4. `ContentBlockerManager` compiles/caches rules and swaps rule lists. `SiteConfigurationManager` owns domain toggles and exclusions. `ReaderModeManager` is independent of BPC.
5. Persistent and private `WKWebsiteDataStore` instances are separate. No proxy, backend, telemetry, credential collection, or article-content redistribution.

## Required proof before Phase 1

This environment did not produce the requested working prototype or runtime tests. On macOS with Xcode, create a tiny SwiftUI host that loads a local fixture and a normal HTTPS page; inject a test userscript; compile/load one simple static filter; run one unmodified BPC script and record its metadata grants/errors; verify persistent versus nonpersistent cookies; and extract a fixture article. Then inspect exact BPC source files and licenses. Only after representative BPC scripts execute and the filter subset is measured should the Phase 0 gate be reconsidered.

## Source links

- [wBlock repository and README](https://github.com/0xCUB3/wBlock)
- [BPC filters project and README](https://gitflic.ru/project/magnolia1234/bypass-paywalls-clean-filters)
- [BPC userscripts repository](https://gitflic.ru/project/magnolia1234/bypass-paywalls-chrome-clean)
- [Apple WKContentRuleList documentation](https://developer.apple.com/documentation/webkit/wkcontentrulelist)
- [Apple WKUserContentController documentation](https://developer.apple.com/documentation/webkit/wkusercontentcontroller)
