//
//  LegalWebView.swift
//  Pock
//

import SwiftUI
import WebKit

enum LegalPage {
    case privacyPolicy
    case termsOfUse

    var title: LocalizedStringKey {
        switch self {
        case .privacyPolicy:
            "Privacy Policy"
        case .termsOfUse:
            "Terms of Use"
        }
    }

    var url: URL {
        switch self {
        case .privacyPolicy:
            URL(string: "https://www.getpock.app/privacy")!
        case .termsOfUse:
            URL(string: "https://www.getpock.app/terms")!
        }
    }
}

struct LegalWebView: View {
    let page: LegalPage

    @State private var isLoading = true
    @State private var loadError: Error?
    @State private var reloadID = UUID()

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            WebView(
                url: page.url,
                reloadID: reloadID,
                isLoading: $isLoading,
                loadError: $loadError
            )

            if isLoading {
                ProgressView()
                    .tint(AppTheme.accent)
            } else if loadError != nil {
                ContentUnavailableView {
                    Label { Text("Unable to Load Page") } icon: { AppIcon(.wifiOff) }
                } description: {
                    Text("Check your internet connection and try again.")
                } actions: {
                    Button("Try Again") {
                        loadError = nil
                        isLoading = true
                        reloadID = UUID()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AppTheme.accent)
                }
            }
        }
        .navigationTitle(page.title)
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
    }
}

private struct WebView: UIViewRepresentable {
    let url: URL
    let reloadID: UUID
    @Binding var isLoading: Bool
    @Binding var loadError: Error?

    func makeCoordinator() -> Coordinator {
        Coordinator(isLoading: $isLoading, loadError: $loadError)
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.reloadID != reloadID else { return }
        context.coordinator.reloadID = reloadID
        webView.load(URLRequest(url: url))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var reloadID: UUID?

        private var isLoading: Binding<Bool>
        private var loadError: Binding<Error?>

        init(isLoading: Binding<Bool>, loadError: Binding<Error?>) {
            self.isLoading = isLoading
            self.loadError = loadError
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation?) {
            loadError.wrappedValue = nil
            isLoading.wrappedValue = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
            isLoading.wrappedValue = false
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation?,
            withError error: Error
        ) {
            finish(with: error)
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation?,
            withError error: Error
        ) {
            finish(with: error)
        }

        private func finish(with error: Error) {
            loadError.wrappedValue = error
            isLoading.wrappedValue = false
        }
    }
}

#Preview {
    NavigationStack {
        LegalWebView(page: .privacyPolicy)
    }
}
