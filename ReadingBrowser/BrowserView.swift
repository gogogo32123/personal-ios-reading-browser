import SwiftUI
import WebKit

struct BrowserView: View {
    @State private var address = "https://example.com"
    @State private var webView = WKWebView()
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var isLoading = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("Address or search", text: $address)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit(loadAddress)
                    .textFieldStyle(.roundedBorder)
                Button(action: loadAddress) {
                    Image(systemName: "arrow.right.circle.fill")
                }
                .accessibilityLabel("Go")
            }
            .padding(10)

            if isLoading { ProgressView().progressViewStyle(.linear) }
            WebView(webView: webView, canGoBack: $canGoBack,
                    canGoForward: $canGoForward, isLoading: $isLoading)

            HStack {
                Button { webView.goBack() } label: { Image(systemName: "chevron.backward") }
                    .disabled(!canGoBack)
                Spacer()
                Button { webView.goForward() } label: { Image(systemName: "chevron.forward") }
                    .disabled(!canGoForward)
                Spacer()
                Button { webView.reload() } label: { Image(systemName: "arrow.clockwise") }
                Spacer()
                Button { webView.load(URLRequest(url: URL(string: "https://example.com")!)) } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("New tab")
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .onAppear(perform: loadAddress)
    }

    private func loadAddress() {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let candidate = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let url = URL(string: candidate) else { return }
        webView.load(URLRequest(url: url))
    }
}

private struct WebView: UIViewRepresentable {
    let webView: WKWebView
    @Binding var canGoBack: Bool
    @Binding var canGoForward: Bool
    @Binding var isLoading: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        webView.navigationDelegate = context.coordinator
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let parent: WebView
        init(_ parent: WebView) { self.parent = parent }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            sync(webView, loading: true)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            sync(webView, loading: false)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            sync(webView, loading: false)
        }

        private func sync(_ webView: WKWebView, loading: Bool) {
            parent.canGoBack = webView.canGoBack
            parent.canGoForward = webView.canGoForward
            parent.isLoading = loading
        }
    }
}
