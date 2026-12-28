import SwiftUI
import WebKit

struct ContentView: View {
    @State private var browser = Browser()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            // Behind the status bar, where the page doesn't reach.
            Color.launchBackground.ignoresSafeArea()

            WebView(webView: browser.webView)
                .ignoresSafeArea(edges: .bottom)

            switch browser.screen {
            case .splash: SplashView().transition(.opacity)
            case .page: EmptyView()
            case .offline: OfflineView(tryAgain: browser.tryAgain).transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: browser.screen)
        .alert("Can't reach \(appName)", isPresented: $browser.formMayHaveFailed) {
            Button("OK") {}
        } message: {
            Text(
                "What you just did may not have gone through. Check your connection, then check whether it worked before doing it again."
            )
        }
        .task {
            browser.open(await Site.current())
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: browser.appLeft()
            case .active: browser.appReturned()
            default: break
            }
        }
    }
}

/// The name under the app's icon (APP_NAME in Config or local-ios).
let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "EOCAlert"

private struct WebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ webView: WKWebView, context: Context) {}
}
