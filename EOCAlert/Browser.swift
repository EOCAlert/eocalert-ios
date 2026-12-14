import Observation
import SafariServices
import WebKit

/// The web view and what the app does around it: which screen to show, links to
/// other sites, and failed pages.
///
/// Pages are only ever loaded by address, never with WKWebView's reload(): that
/// repeats a form that was just submitted, which could send an alert twice.
@Observable
final class Browser: NSObject {
    enum Screen {
        case splash, page, offline
    }

    /// Signed-out operators come back to the home screen. Matches the site's
    /// two-hour sign-out.
    static let longAbsence: TimeInterval = 2 * 60 * 60

    /// Tells the site it's shown in the app, and which version. Information
    /// only: anyone can send the same text, so the site must never trust it.
    static var userAgentTag: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
        return "EOCAlert/\(version as? String ?? "0") (iOS)"
    }

    private(set) var screen = Screen.splash
    /// A page failed to open while another one is still showing.
    var pageFailed = false

    @ObservationIgnored private(set) var site: Site?
    @ObservationIgnored private var leftAt: Date?
    /// The page that couldn't be opened, for "Try again".
    @ObservationIgnored private var failedURL: URL?

    @ObservationIgnored private(set) lazy var webView: WKWebView = {
        let configuration = WKWebViewConfiguration()
        configuration.applicationNameForUserAgent = Self.userAgentTag

        let webView = WKWebView(frame: .zero, configuration: configuration)
        // The splash's color, not white, behind a page while it's drawn.
        webView.isOpaque = false
        webView.backgroundColor = .launchBackground
        webView.scrollView.backgroundColor = .launchBackground
        webView.scrollView.bounces = false
        webView.allowsBackForwardNavigationGestures = true
        webView.navigationDelegate = self
        webView.uiDelegate = self
        #if DEBUG
            // Lets Safari's Develop menu inspect the pages.
            webView.isInspectable = true
        #endif
        return webView
    }()

    /// Opens the site. Does nothing if it's already open.
    func open(_ site: Site) {
        guard self.site == nil else { return }
        self.site = site
        load(site.home)
    }

    /// From the offline screen: its button, and its own regular attempts.
    func tryAgain() {
        guard screen == .offline, !webView.isLoading, let url = failedURL ?? site?.home else { return }
        load(url)
    }

    func appLeft(at date: Date = .now) {
        // Kept from the first moment away: iOS can report this more than once.
        leftAt = leftAt ?? date
    }

    func appReturned(at date: Date = .now) {
        defer { leftAt = nil }
        guard let leftAt, let site, date.timeIntervalSince(leftAt) >= Self.longAbsence else { return }
        // Cover the old page: its sign-in has ended.
        screen = .splash
        load(site.home)
    }

    private func load(_ url: URL) {
        webView.load(URLRequest(url: url, timeoutInterval: 15))
    }

    private func showPage() {
        failedURL = nil
        screen = .page
    }

    private func couldNotOpen(_ url: URL?) {
        if screen == .page {
            // Keep the page, and anything typed in it, but never fail silently:
            // the person must know that what they just did may not have worked.
            pageFailed = true
        } else {
            failedURL = url
            screen = .offline
        }
    }

    private func navigationFailed(_ error: any Error) {
        let error = error as NSError
        // Cancelled: the person, or a newer page, stopped it. Nothing failed.
        guard error.domain == NSURLErrorDomain, error.code != NSURLErrorCancelled else { return }
        couldNotOpen(error.userInfo[NSURLErrorFailingURLErrorKey] as? URL)
    }

    /// Opens another site in a sheet over the app; closing it returns to the same page.
    private func openInSheet(_ url: URL) {
        var presenter = webView.window?.rootViewController
        while let next = presenter?.presentedViewController { presenter = next }
        presenter?.present(SFSafariViewController(url: url), animated: true)
    }
}

extension Browser: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard let site, let url = action.request.url else { return .cancel }
        switch LinkDestination(action, from: webView.url, site: site) {
        case .app:
            return .allow
        case .sheet:
            openInSheet(url)
        case .otherApp:
            await UIApplication.shared.open(url)
        }
        return .cancel
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor response: WKNavigationResponse
    ) async -> WKNavigationResponsePolicy {
        // The hosting answered, but EOCAlert itself is down or restarting.
        guard response.isForMainFrame, let http = response.response as? HTTPURLResponse,
            (502...504).contains(http.statusCode)
        else { return .allow }
        couldNotOpen(http.url)
        return .cancel
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        // The page has started to arrive. If part of it hangs, show what there is
        // instead of waiting for didFinish.
        Task {
            try? await Task.sleep(for: .seconds(5))
            if webView.isLoading { showPage() }
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        showPage()
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        navigationFailed(error)
    }

    func webView(
        _ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error
    ) {
        navigationFailed(error)
    }

    /// iOS can throw away a page in the background to free memory, leaving it blank.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard let site else { return }
        screen = .splash
        load(webView.url ?? site.home)
    }
}

extension Browser: WKUIDelegate {
    /// Links that ask for a new window: there's only one, so use it.
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        // Links to other sites were already sent elsewhere by decidePolicyFor.
        webView.load(action.request)
        return nil
    }
}
