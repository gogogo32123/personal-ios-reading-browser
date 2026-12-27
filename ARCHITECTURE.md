# Prototype architecture

This document describes the Phase 0 feasibility harness. It is deliberately smaller than the proposed browser architecture.

```mermaid
flowchart LR
  UI[SwiftUI diagnostic shell] --> WV[WKWebView]
  UI --> BM[BrowserModel]
  BM --> JS[WKUserContentController]
  BM --> CR[WKContentRuleListStore]
  JS --> BA[BPC fixture adapter]
  BA --> UP[Unmodified BPC userscript + helper]
  CR --> FC[Conservative BPC cosmetic compiler]
  FC --> FILTER[Unmodified BPC filter snapshot]
  WV --> RM[Fixture reader extraction]
```

## Data boundaries

- `ReadingBrowser/` contains app-owned Swift code.
- `Upstream/BPC-Filters/` contains upstream files copied without edits, plus a source/version record and upstream license.
- `outputs/FEASIBILITY.md` records compatibility findings, test evidence, and limitations.
- The BPC script is enabled only on the synthetic `fixture.com` page in this spike. No publisher page is used by automated tests.

## Runtime pieces

- **BrowserModel** owns a persistent `WKWebsiteDataStore`, the web view, back/forward/reload state, locally persisted bookmarks, fixture navigation, and diagnostic statuses.
- **BPC fixture adapter** loads the original English script and its `@require` helper. A named `WKContentWorld` isolates globals. The `GM.xmlHttpRequest` shim permits only upstream `@connect` hosts and omits page cookies.
- **BPC filter compiler** translates only static `domain##selector` cosmetics into WebKit `css-display-none` rules. All other BPC syntax is counted as skipped. Compile errors remain visible in the diagnostic status.
- **Reader mode** extracts a page title and text with a DOM query, then presents it in a native reader sheet with adjustable type. Extracted content stays in memory; the app does not fetch or save article text. Bookmarks are saved in `UserDefaults` on the device.

## Next architecture after the feasibility gate

If the prototype gate passes, split the current spike code into `ContentBlockerManager`, `UserscriptManager`, `BPCAdapter`, `FilterListManager`, `ReaderModeManager`, and `SiteConfigurationManager`. Preserve upstream snapshots separately, validate versions and checksums, and keep adapter API coverage explicit. Add the remaining browser features only after concrete BPC script requirements and license obligations are understood.
