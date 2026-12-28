import Foundation
import Testing

@testable import EOCAlert

struct SiteTests {
    let site = Site(host: "alerts.yourmunicipality.example")!

    @Test func alwaysUsesHTTPS() {
        #expect(site.home.absoluteString == "https://alerts.yourmunicipality.example/")
    }

    @Test(arguments: [
        "", "https:", "https://yourmunicipality.example", "yourmunicipality.example/page", "yourmunicipality",
        "a b.example",
    ])
    func rejectsAnythingButASiteName(host: String) {
        #expect(Site(host: host) == nil)
    }

    /// Fails if local-ios/Settings.xcconfig has a mistake in the address.
    @Test func thisBuildHasAValidSite() {
        #expect(Site.configured.home.scheme == "https")
    }

    @Test(arguments: [
        ("https://alerts.yourmunicipality.example/eoc/", true),
        ("https://ALERTS.yourmunicipality.example/", true),
        ("http://alerts.yourmunicipality.example/", false),
        ("https://yourmunicipality.example/", false),
        ("https://other.alerts.yourmunicipality.example/", false),
        ("https://alerts.yourmunicipality.example.evil.example/", false),
        ("https://alerts.yourmunicipality.example:8443/", false),
    ])
    func knowsItsOwnPages(address: String, isOwn: Bool) {
        #expect(site.contains(URL(string: address)) == isOwn)
    }
}
