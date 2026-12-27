import SwiftUI
import WebKit

struct ReaderArticle: Identifiable {
    let id = UUID()
    let title: String
    let text: String
    let source: String
}

struct BrowserBookmark: Codable, Identifiable, Equatable {
    let url: String
    let title: String
    var id: String { url }
}

@MainActor
final class BrowserModel: NSObject, ObservableObject, WKNavigationDelegate {
    @Published var address = "https://example.com"
    @Published var status = "Ready · persistent website store"
    @Published var filterStatus = "BPC filter: compiling supported cosmetic subset"
    @Published var isLoading = false
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var readerArticle: ReaderArticle?
    @Published var isBookmarksPresented = false
    @Published private(set) var bookmarks: [BrowserBookmark] = []
    @Published private(set) var webView: WKWebView

    private let websiteStore: WKWebsiteDataStore
    private let controller: WKUserContentController
    private var bpcEnabledForFixture = false
    private var bpcScriptInstalled = false
    private var filterRulesInstalled = false
    private var fixtureHTML = ""
    private let runtimeCheckMode = ProcessInfo.processInfo.arguments.contains("--phase0-self-check")
    var showsDiagnostics: Bool { ProcessInfo.processInfo.arguments.contains("--phase0-fixture") }
    private var cookieCheckAttempted = false
    private static let bookmarksKey = "personal-reading-browser.bookmarks"

    private static func loadBookmarks() -> [BrowserBookmark] {
        guard let data = UserDefaults.standard.data(forKey: bookmarksKey),
              let bookmarks = try? JSONDecoder().decode([BrowserBookmark].self, from: data) else { return [] }
        return bookmarks
    }

    override init() {
        let store = WKWebsiteDataStore.default()
        websiteStore = store
        let contentController = WKUserContentController()
        controller = contentController
        contentController.addUserScript(WKUserScript(
            source: "document.documentElement.dataset.phase0Injected = 'yes';",
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))
        webView = WKWebView(frame: .zero, configuration: Self.configuration(store: store, controller: contentController))
        super.init()
        bookmarks = Self.loadBookmarks()
        webView.navigationDelegate = self
        if !ProcessInfo.processInfo.arguments.contains("--phase0-fixture") {
            loadAddress()
        }
        compileUpstreamFilters()
    }

    private static func configuration(store: WKWebsiteDataStore, controller: WKUserContentController) -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = store
        configuration.userContentController = controller
        return configuration
    }

    func goBack() {
        guard webView.canGoBack else { return }
        webView.goBack()
    }

    func goForward() {
        guard webView.canGoForward else { return }
        webView.goForward()
    }

    func reloadOrStop() {
        if isLoading { webView.stopLoading() }
        else { webView.reload() }
    }

    private func updateNavigationState() {
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    var isCurrentPageBookmarked: Bool {
        guard let currentURL = webView.url?.absoluteString else { return false }
        return bookmarks.contains { $0.url == currentURL }
    }

    func toggleCurrentBookmark() {
        guard let currentURL = webView.url?.absoluteString else { return }
        if let index = bookmarks.firstIndex(where: { $0.url == currentURL }) {
            bookmarks.remove(at: index)
        } else {
            let pageTitle = webView.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            bookmarks.insert(BrowserBookmark(url: currentURL, title: pageTitle.isEmpty ? currentURL : pageTitle), at: 0)
        }
        saveBookmarks()
    }

    func removeBookmark(_ bookmark: BrowserBookmark) {
        bookmarks.removeAll { $0.id == bookmark.id }
        saveBookmarks()
    }

    func openBookmark(_ bookmark: BrowserBookmark) {
        guard let url = URL(string: bookmark.url) else { return }
        address = url.absoluteString
        webView.load(URLRequest(url: url))
    }

    private func saveBookmarks() {
        guard let data = try? JSONEncoder().encode(bookmarks) else { return }
        UserDefaults.standard.set(data, forKey: Self.bookmarksKey)
    }

    func loadAddress() {
        let value = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }

        let candidate: String
        if value.contains("://") {
            guard let scheme = URLComponents(string: value)?.scheme?.lowercased(),
                  ["http", "https"].contains(scheme) else {
                status = "Only HTTP and HTTPS addresses are supported"
                return
            }
            candidate = value
        } else if !value.contains(where: { $0.isWhitespace }) &&
                    (value.contains(".") || value.lowercased() == "localhost" || value.lowercased().hasPrefix("localhost:")) {
            candidate = "https://" + value
        } else {
            var components = URLComponents()
            components.scheme = "https"
            components.host = "duckduckgo.com"
            components.path = "/"
            components.queryItems = [URLQueryItem(name: "q", value: value)]
            guard let searchURL = components.url else { status = "Invalid search"; return }
            candidate = searchURL.absoluteString
        }

        guard let url = URL(string: candidate) else { status = "Invalid address"; return }
        webView.load(URLRequest(url: url))
    }

    func loadFixture(includeBPC: Bool = false) {
        bpcEnabledForFixture = includeBPC
        if includeBPC { installBPCUserscript() }
        fixtureHTML = """
        <!doctype html><html><head><meta charset="utf-8"><title>Phase 0 fixture</title></head>
        <body><main><article><h1>Local reading fixture</h1><p id="fixture-copy">This sample text is local test content for the reader extraction spike.</p><div id="filter-fixture">Filter target</div></article></main></body></html>
        """
        address = "https://fixture.com/phase0"
        webView.loadHTMLString(fixtureHTML, baseURL: URL(string: address))
        status = includeBPC ? "Loading local fixture with upstream BPC userscript" : "Loading local fixture"
    }

    private func installBPCUserscript() {
        guard !bpcScriptInstalled,
              let resources = Bundle.main.resourceURL,
              let script = try? String(contentsOf: resources.appendingPathComponent("Upstream/BPC-Filters/userscript/bpc.en.user.js"), encoding: .utf8),
              let helper = try? String(contentsOf: resources.appendingPathComponent("Upstream/BPC-Filters/userscript/bpc_func.js"), encoding: .utf8) else {
            status = "BPC userscript resources are missing from the app bundle"
            return
        }
        bpcScriptInstalled = true

        let connectHosts = ["archive.fo", "archive.is", "archive.li", "archive.md", "archive.ph", "archive.vn", "djservices.io"]
        let shim = """
        const GM = { xmlHttpRequest(options) {
          const target = new URL(options.url, location.href);
          const allowed = \(String(data: (try? JSONSerialization.data(withJSONObject: connectHosts)) ?? Data(), encoding: .utf8) ?? "[]");
          if (!allowed.some(host => target.hostname === host || target.hostname.endsWith('.' + host))) {
            options.onerror?.({error: 'Host is not declared by BPC @connect'}); return {abort(){}};
          }
          const request = new XMLHttpRequest(); request.open(options.method || 'GET', target.href);
          request.withCredentials = false;
          request.onload = () => options.onload?.({status: request.status, responseText: request.responseText, finalUrl: request.responseURL});
          request.onerror = () => options.onerror?.({error: 'WKWebView request failed'});
          request.send(options.data || null); return {abort(){request.abort();}};
        }};
        """
        let source = """
        if (location.hostname === 'fixture.com') {
          \(shim)
          \(helper)
          \(script)
          document.documentElement.dataset.bpcPrototypeLoaded = 'yes';
        }
        """
        let world = WKContentWorld.world(name: "BPCPrototype")
        controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world))
    }

    private func compileUpstreamFilters() {
        guard let resources = Bundle.main.resourceURL,
              let listURL = Optional(resources.appendingPathComponent("Upstream/BPC-Filters/bpc-paywall-filter.txt")),
              let source = try? String(contentsOf: listURL, encoding: .utf8) else {
            status = "BPC filter list missing"
            return
        }
        let report = BPCFilterCompiler.compile(source: source)
        guard !report.rules.isEmpty else {
            filterStatus = "BPC filter: 0 supported rules · \(report.skipped) skipped"
            return
        }
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "BPCPrototype-\(report.rules.count)",
            encodedContentRuleList: report.encodedRules
        ) { [weak self] ruleList, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let ruleList, !self.filterRulesInstalled {
                    self.controller.add(ruleList)
                    self.filterRulesInstalled = true
                    self.filterStatus = "PASS · compiled \(report.rules.count) BPC cosmetic rules · \(report.skipped) unsupported rules skipped"
                    self.recordRuntimeCheck("filter_compilation", passed: true, details: "\(report.rules.count) rules compiled; \(report.skipped) unsupported lines skipped")
                } else if let error {
                    self.filterStatus = "FAIL · BPC filter compile failed: \(error.localizedDescription)"
                    self.recordRuntimeCheck("filter_compilation", passed: false, details: error.localizedDescription)
                }
            }
        }
    }

    func runCookiePersistenceCheck() {
        let cookie = HTTPCookie(properties: [
            .domain: "fixture.com", .path: "/", .name: "phase0_session", .value: "persisted",
            .secure: "TRUE", .expires: Date(timeIntervalSinceNow: 60 * 60)
        ])!
        websiteStore.httpCookieStore.setCookie(cookie) { [weak self] in
            guard let self else { return }
            self.webView.stopLoading()
            self.webView = WKWebView(frame: .zero, configuration: Self.configuration(store: self.websiteStore, controller: self.controller))
            self.webView.navigationDelegate = self
            self.loadFixture(includeBPC: self.bpcEnabledForFixture)
            self.status = "Cookie set; checking it in a new WKWebView with the persistent store"
        }
    }

    func extractReaderContent() {
        let script = """
        (() => {
          const root = document.querySelector('article') || document.querySelector('main') || document.body;
          const text = (root?.innerText || '').trim();
          return JSON.stringify({title: document.querySelector('h1')?.innerText || document.title, text});
        })()
        """
        webView.evaluateJavaScript(script) { [weak self] value, error in
            guard let self else { return }
            if let value = value as? String, let data = value.data(using: .utf8),
               let article = try? JSONSerialization.jsonObject(with: data) as? [String: String],
               let title = article["title"], let text = article["text"], !text.isEmpty {
                self.readerArticle = ReaderArticle(
                    title: title,
                    text: text,
                    source: self.webView.url?.host ?? ""
                )
                self.status = "PASS · reader extracted ‘\(title)’ (\(text.count) characters)"
            } else {
                self.status = "Reader extraction failed · \(error?.localizedDescription ?? "no article text")"
            }
        }
    }

    func checkJavaScriptMarkers() {
        webView.evaluateJavaScript("[document.documentElement.dataset.phase0Injected, document.documentElement.dataset.bpcPrototypeLoaded]") { [weak self] value, error in
            guard let self else { return }
            let markers = value as? [Any?]
            let injected = markers?.first as? String == "yes"
            let bpc = markers?.dropFirst().first as? String == "yes"
            self.status = "\(injected ? "PASS" : "FAIL") · WKUserScript injection · \(bpc ? "PASS" : "not run") · BPC script"
            if error != nil { self.status = "JavaScript check failed · \(error!.localizedDescription)" }
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        updateNavigationState()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        updateNavigationState()
        if let currentURL = webView.url?.absoluteString { address = currentURL }
        if webView.url?.host == "fixture.com" {
            if runtimeCheckMode {
                recordRuntimeCheck("fixture_navigation", passed: true, details: webView.url?.absoluteString ?? "fixture.com")
                webView.evaluateJavaScript("[document.documentElement.dataset.phase0Injected, document.documentElement.dataset.bpcPrototypeLoaded, document.querySelector('h1')?.innerText, document.querySelector('article')?.innerText]") { [weak self] value, error in
                    guard let self else { return }
                    let values = value as? [Any?]
                    let injected = values?.first as? String == "yes"
                    let bpcRan = values?.dropFirst().first as? String == "yes"
                    let title = values?.dropFirst(2).first as? String ?? ""
                    let articleText = values?.dropFirst(3).first as? String ?? ""
                    self.recordRuntimeCheck("javascript_injection", passed: injected && error == nil, details: "WKUserScript marker=\(injected)")
                    self.recordRuntimeCheck("bpc_userscript", passed: bpcRan && error == nil, details: "isolated-world marker=\(bpcRan)")
                    self.recordRuntimeCheck("reader_extraction", passed: title == "Local reading fixture" && articleText.contains("sample text"), details: "title=\(title), characters=\(articleText.count)")
                }
            }
            webView.evaluateJavaScript("document.cookie.includes('phase0_session=persisted')") { [weak self] value, _ in
                guard let self else { return }
                if (value as? Bool) == true {
                    self.status = "PASS · persistent cookie visible in recreated WKWebView"
                    if self.runtimeCheckMode { self.recordRuntimeCheck("cookie_persistence", passed: true, details: "cookie visible after fixture navigation") }
                } else if self.runtimeCheckMode && !self.cookieCheckAttempted {
                    if ProcessInfo.processInfo.arguments.contains("--phase0-relaunch-check") {
                        self.recordRuntimeCheck("cookie_relaunch", passed: false, details: "cookie missing after app relaunch")
                    }
                    self.cookieCheckAttempted = true
                    self.runCookiePersistenceCheck()
                } else {
                    self.checkJavaScriptMarkers()
                }
                if self.runtimeCheckMode, ProcessInfo.processInfo.arguments.contains("--phase0-relaunch-check"), (value as? Bool) == true {
                    self.recordRuntimeCheck("cookie_relaunch", passed: true, details: "cookie survived app termination and relaunch")
                }
            }
        } else {
            status = "Loaded \(webView.url?.host ?? "page")"
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        updateNavigationState()
        status = "Navigation failed · \(error.localizedDescription)"
        if runtimeCheckMode { recordRuntimeCheck("fixture_navigation", passed: false, details: error.localizedDescription) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
        updateNavigationState()
        status = "Navigation failed · \(error.localizedDescription)"
        if runtimeCheckMode { recordRuntimeCheck("fixture_navigation", passed: false, details: error.localizedDescription) }
    }

    private func recordRuntimeCheck(_ name: String, passed: Bool, details: String) {
        guard runtimeCheckMode,
              let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let reportURL = documents.appendingPathComponent("phase0-report.json")
        var report = (try? Data(contentsOf: reportURL)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: [String: Any]] } ?? [:]
        report[name] = ["passed": passed, "details": details, "timestamp": ISO8601DateFormatter().string(from: Date())]
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: reportURL, options: .atomic)
        }
    }
}

private struct BPCFilterCompiler {
    struct Report { let rules: [[String: Any]]; let skipped: Int; var encodedRules: String { (try? String(data: JSONSerialization.data(withJSONObject: rules), encoding: .utf8)) ?? "[]" } }

    static func compile(source: String) -> Report {
        var rules: [[String: Any]] = []
        var skipped = 0
        for rawLine in source.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("!") else { continue }
            guard let separator = line.range(of: "##") else { skipped += 1; continue }
            let domainText = String(line[..<separator.lowerBound])
            let selector = String(line[separator.upperBound...]).trimmingCharacters(in: .whitespaces)
            guard !selector.isEmpty, !selector.hasPrefix("+js("), !selector.contains(":") else { skipped += 1; continue }
            let domains = domainText.split(separator: ",").map(String.init)
            let validDomain = try! NSRegularExpression(pattern: "^[A-Za-z0-9.-]+$")
            guard !domains.isEmpty, domains.allSatisfy({ domain in
                let range = NSRange(domain.startIndex..<domain.endIndex, in: domain)
                return validDomain.firstMatch(in: domain, range: range) != nil
            }) else { skipped += 1; continue }
            let trigger: [String: Any] = ["url-filter": ".*", "if-domain": domains.map { "*\($0)" }]
            rules.append(["trigger": trigger, "action": ["type": "css-display-none", "selector": selector]])
        }
        return Report(rules: rules, skipped: skipped)
    }
}

struct BrowserView: View {
    @StateObject private var model = BrowserModel()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("Address or search", text: $model.address)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit(model.loadAddress)
                    .textFieldStyle(.roundedBorder)
                Button(action: model.loadAddress) { Image(systemName: "arrow.right.circle.fill") }
                    .accessibilityLabel("Go")
                    .accessibilityIdentifier("goButton")
            }
            .padding(10)

            HStack(spacing: 18) {
                Button(action: model.goBack) { Image(systemName: "chevron.backward") }
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("backButton")
                    .disabled(!model.canGoBack)
                Button(action: model.goForward) { Image(systemName: "chevron.forward") }
                    .accessibilityLabel("Forward")
                    .accessibilityIdentifier("forwardButton")
                    .disabled(!model.canGoForward)
                Button(action: model.reloadOrStop) {
                    Image(systemName: model.isLoading ? "xmark" : "arrow.clockwise")
                }
                .accessibilityLabel(model.isLoading ? "Stop loading" : "Reload page")
                .accessibilityIdentifier("reloadButton")
                Button("Reader", action: model.extractReaderContent)
                    .accessibilityIdentifier("readerButton")
                Button {
                    model.isBookmarksPresented = true
                } label: {
                    Image(systemName: "book")
                }
                .accessibilityLabel("Bookmarks")
                .accessibilityIdentifier("bookmarksButton")
                .sheet(isPresented: $model.isBookmarksPresented) {
                    BookmarksSheet(model: model)
                }
                Button(action: model.toggleCurrentBookmark) {
                    Image(systemName: model.isCurrentPageBookmarked ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(model.isCurrentPageBookmarked ? "Remove bookmark" : "Bookmark page")
                .accessibilityIdentifier("bookmarkPageButton")
                Spacer(minLength: 0)
            }
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            if model.showsDiagnostics {
                HStack(spacing: 10) {
                    Button("Fixture") { model.loadFixture() }.accessibilityIdentifier("fixtureButton")
                    Button("Fixture + BPC") { model.loadFixture(includeBPC: true) }.accessibilityIdentifier("bpcButton")
                    Button("Cookie") { model.runCookiePersistenceCheck() }.accessibilityIdentifier("cookieButton")
                    Button("JS Check") { model.checkJavaScriptMarkers() }.accessibilityIdentifier("jsCheckButton")
                }
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }

            Text(model.status)
                .font(.caption2)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .accessibilityIdentifier("statusLabel")

            Text(model.filterStatus)
                .font(.caption2)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .accessibilityIdentifier("filterStatusLabel")

            if model.isLoading { ProgressView().progressViewStyle(.linear) }
            WebViewContainer(webView: model.webView)
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--phase0-fixture") { model.loadFixture(includeBPC: true) }
        }
        .sheet(item: $model.readerArticle) { article in
            ReaderSheet(article: article)
        }
    }
}

private struct ReaderSheet: View {
    let article: ReaderArticle
    @Environment(\.dismiss) private var dismiss
    @State private var fontSize: CGFloat = 18

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(article.title)
                        .font(.largeTitle.bold())
                        .accessibilityIdentifier("readerTitle")
                    if !article.source.isEmpty {
                        Text(article.source)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 20) {
                        Button("A−") { fontSize = max(14, fontSize - 1) }
                            .accessibilityLabel("Decrease reader text size")
                        Button("A+") { fontSize = min(30, fontSize + 1) }
                            .accessibilityLabel("Increase reader text size")
                    }
                    .buttonStyle(.bordered)
                    Text(article.text)
                        .font(.system(size: fontSize, design: .serif))
                        .lineSpacing(6)
                        .textSelection(.enabled)
                        .accessibilityIdentifier("readerBody")
                }
                .frame(maxWidth: 700, alignment: .leading)
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .navigationTitle("Reader")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("readerDoneButton")
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}

private struct BookmarksSheet: View {
    @ObservedObject var model: BrowserModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if model.bookmarks.isEmpty {
                    ContentUnavailableView(
                        "No Bookmarks",
                        systemImage: "book",
                        description: Text("Save a page with the bookmark button to find it here.")
                    )
                } else {
                    List {
                        ForEach(model.bookmarks) { bookmark in
                            Button {
                                model.openBookmark(bookmark)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(bookmark.title).font(.headline).lineLimit(2)
                                    Text(bookmark.url).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("bookmarkRow-\(bookmark.id)")
                            .swipeActions {
                                Button(role: .destructive) {
                                    model.removeBookmark(bookmark)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Bookmarks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct WebViewContainer: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
