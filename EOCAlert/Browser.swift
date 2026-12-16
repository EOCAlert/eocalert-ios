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

    /// After this long away, start again from the home screen instead of showing an
    /// old page. The site alone decides who is signed out.
    static let longAbsence: TimeInterval = 2 * 60 * 60

    /// Tells the site it's shown in the app, and which version. Information
    /// only: anyone can send the same text, so the site must never trust it.
    static var userAgentTag: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString")
        return "EOCAlert/\(version as? String ?? "0") (iOS)"
    }

    private(set) var screen = Screen.splash
    /// The person just sent a form, and it may or may not have gone through.
    var formMayHaveFailed = false

    @ObservationIgnored private(set) var site: Site?
    @ObservationIgnored private var leftAt: Date?
    /// The one thing being waited for: see `after`.
    @ObservationIgnored private var timer: Task<Void, Never>?
    /// The page that couldn't be opened, for "Try again".
    @ObservationIgnored private var failedURL: URL?
    /// A form was sent, and no page has come back yet.
    @ObservationIgnored private var isSendingForm = false
    /// The page now arriving is the answer to a form.
    @ObservationIgnored private var isFormAnswer = false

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
    func tryAgain() async {
        #if targetEnvironment(simulator)
            // The local site may have started after the app.
            if site == .configured {
                let current = await Site.current()
                // Checked again: the button and a regular attempt can overlap.
                if current != .configured, site == .configured, screen == .offline {
                    site = current
                    load(current.home)
                    return
                }
            }
        #endif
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
        // Whatever goes wrong, never leave the splash up forever.
        after(seconds: 20) {
            guard self.screen == .splash else { return }
            self.webView.stopLoading()
            self.couldNotOpen(url, isForm: false)
        }
    }

    /// Runs `action` later, unless something newer happens first.
    private func after(seconds: Double, _ action: @escaping () -> Void) {
        timer?.cancel()
        timer = Task {
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { action() }
        }
    }

    func showPage() {
        timer?.cancel()
        failedURL = nil
        screen = .page
    }

    func couldNotOpen(_ url: URL?, isForm: Bool) {
        timer?.cancel()
        isSendingForm = false
        if isForm, screen == .page {
            // Keep the page, and anything typed in it. Never send the form again by
            // itself, which could send an alert twice: the person must check first.
            formMayHaveFailed = true
        } else {
            failedURL = url
            screen = .offline
        }
    }

    private func navigationFailed(_ error: any Error, isForm: Bool) {
        let error = error as NSError
        // Stopped by the person, by a newer page, or by this app: nothing failed.
        let isCancelled = error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled
        let isInterrupted = error.domain == "WebKitErrorDomain" && error.code == 102
        guard !isCancelled, !isInterrupted else { return }
        couldNotOpen(error.userInfo[NSURLErrorFailingURLErrorKey] as? URL, isForm: isForm)
    }

    private func open(_ url: URL, in destination: LinkDestination) {
        switch destination {
        case .app: webView.load(URLRequest(url: url))
        case .sheet: openInSheet(url)
        case .otherApp: UIApplication.shared.open(url)
        }
    }

    /// Opens another site in a sheet over the app; closing it returns to the same page.
    private func openInSheet(_ url: URL) {
        topController?.present(SFSafariViewController(url: url), animated: true)
    }

    /// What's in front, for showing something over it.
    private var topController: UIViewController? {
        var top = webView.window?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }

    /// Shows one of the page's own pop-ups. True if the person chose OK.
    private func showDialog(_ message: String, canCancel: Bool) async -> Bool {
        guard let topController else { return false }
        return await withCheckedContinuation { answer in
            let dialog = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            if canCancel {
                dialog.addAction(
                    UIAlertAction(title: String(localized: "Cancel"), style: .cancel) { _ in
                        answer.resume(returning: false)
                    })
            }
            dialog.addAction(
                UIAlertAction(title: String(localized: "OK"), style: .default) { _ in
                    answer.resume(returning: true)
                })
            topController.present(dialog, animated: true)
            // Not shown, so nobody can answer: the page would wait forever.
            if dialog.presentingViewController == nil { answer.resume(returning: false) }
        }
    }
}

extension Browser: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard let site, let url = action.request.url else { return .cancel }
        // Swiping back to the result of a form would send the form again.
        if action.navigationType == .formResubmitted { return .cancel }
        let destination = LinkDestination(action, from: webView.url, site: site)
        if destination == .app {
            // Stays true through a redirect, and until a page arrives or fails.
            if action.targetFrame?.isMainFrame == true, action.request.httpMethod != "GET" {
                isSendingForm = true
            }
            return .allow
        }
        open(url, in: destination)
        return .cancel
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor response: WKNavigationResponse
    ) async -> WKNavigationResponsePolicy {
        // The hosting answered, but EOCAlert itself is down or restarting.
        guard response.isForMainFrame, let http = response.response as? HTTPURLResponse,
            (502...504).contains(http.statusCode)
        else { return .allow }
        couldNotOpen(http.url, isForm: isSendingForm)
        return .cancel
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        isFormAnswer = isSendingForm
        isSendingForm = false
        // The page has started to arrive. If part of it hangs, show what there is
        // instead of waiting for didFinish.
        after(seconds: 5) { self.showPage() }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        showPage()
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: any Error
    ) {
        navigationFailed(error, isForm: isSendingForm)
    }

    func webView(
        _ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error
    ) {
        navigationFailed(error, isForm: isFormAnswer)
    }

    /// iOS can throw away a page in the background to free memory, leaving it blank.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard let site else { return }
        screen = .splash
        load(webView.url ?? site.home)
    }
}

extension Browser: WKUIDelegate {
    // Without these two, a web view shows none of the page's pop-ups and answers
    // every "Are you sure?" with no, so an alert could silently not be sent.

    /// The page called alert().
    func webView(
        _ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo
    ) async {
        _ = await showDialog(message, canCancel: false)
    }

    /// The page called confirm(), as HTMX's hx-confirm does.
    func webView(
        _ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo
    ) async -> Bool {
        await showDialog(message, canCancel: true)
    }

    /// A page asked for a new window, but the app has only one. Pages can do this
    /// without a link, so decidePolicyFor may not have seen it.
    func webView(
        _ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
        for action: WKNavigationAction, windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let site, let url = action.request.url else { return nil }
        open(url, in: LinkDestination(url, site: site, fromSite: site.contains(webView.url), isTapped: true))
        return nil
    }
}
