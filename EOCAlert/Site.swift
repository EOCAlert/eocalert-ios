import Foundation

/// The EOCAlert site this app shows, and the rules about its addresses.
struct Site: Equatable {
    let home: URL

    /// Nil unless `host` is only a site's name, such as "alerts.yourmunicipality.ca".
    init?(host: String) {
        guard let url = URL(string: "https://\(host)/"), host.contains("."), url.host() == host
        else { return nil }
        home = url
    }

    private init(home: URL) {
        self.home = home
    }

    /// The site set in Config or local-ios when the app was built.
    static let configured: Site = {
        let host = Bundle.main.object(forInfoDictionaryKey: "EOCAlertHost") as? String ?? ""
        guard let site = Site(host: host) else {
            fatalError("EOCALERT_HOST must be only the site's name, without https://. Got: \"\(host)\"")
        }
        return site
    }()

    /// True for pages of this site, and false for every other site, even a subdomain.
    func contains(_ url: URL?) -> Bool {
        guard let url else { return false }
        return url.scheme?.lowercased() == home.scheme
            && url.host()?.lowercased() == home.host()?.lowercased()
            && url.port == home.port
    }

    #if targetEnvironment(simulator)
        /// EOCAlert running on this Mac (scripts/run.sh in the eocalert repository).
        static let local = Site(home: URL(string: "http://localhost:8000/")!)

        /// In the Simulator: the local site if it's running, otherwise the configured one.
        /// Checked when the app starts, and at each new attempt to open the site.
        /// Builds for real phones don't contain this.
        static func current() async -> Site {
            let icon = local.home.appending(path: "static/app_icon.svg")
            var request = URLRequest(url: icon, timeoutInterval: 5)
            request.httpMethod = "HEAD"
            let answered = (try? await URLSession.shared.data(for: request)) != nil
            return answered ? local : configured
        }
    #else
        static func current() async -> Site { configured }
    #endif
}
