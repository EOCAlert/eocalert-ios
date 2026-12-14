import WebKit

/// Where an address opens.
enum LinkDestination {
    case app, sheet, otherApp

    /// - Parameters:
    ///   - fromSite: the page asking for it belongs to the site.
    ///   - isTapped: it's a link the person tapped, or it asks for a new window.
    init(_ url: URL, site: Site, fromSite: Bool, isTapped: Bool) {
        switch url.scheme?.lowercased() {
        case "http", "https":
            // Redirects stay in the app, so signing in through another site
            // (such as Microsoft) can come back.
            self = !site.contains(url) && fromSite && isTapped ? .sheet : .app
        case nil, "about", "blob", "data", "javascript":
            self = .app  // the web view's own addresses, such as about:blank
        default:
            self = .otherApp  // such as tel:, sms:, mailto:, and maps:
        }
    }

    /// - Parameter page: the page on screen, or nil before the first one opens.
    init(_ action: WKNavigationAction, from page: URL?, site: Site) {
        // Not action.sourceFrame: before the first page it's missing on iOS 17 and
        // 18, although Swift is told it never is, and reading it crashes the app.
        self.init(
            action.request.url ?? site.home,
            site: site,
            fromSite: site.contains(page),
            isTapped: action.navigationType == .linkActivated || action.targetFrame == nil
        )
    }
}
