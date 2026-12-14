import Foundation
import Testing

@testable import EOCAlert

struct LinkDestinationTests {
    let site = Site(host: "alerts.yourmunicipality.example")!

    func destination(_ address: String, fromSite: Bool = true, isTapped: Bool = true) -> LinkDestination {
        LinkDestination(URL(string: address)!, site: site, fromSite: fromSite, isTapped: isTapped)
    }

    @Test func theSitesOwnLinksStayInTheApp() {
        #expect(destination("https://alerts.yourmunicipality.example/ess/") == .app)
    }

    @Test func linksToOtherSitesOpenInASheet() {
        #expect(destination("https://maps.example/place") == .sheet)
    }

    @Test func signingInThroughAnotherSiteStaysInTheApp() {
        #expect(destination("https://login.example/", isTapped: false) == .app)
        #expect(destination("https://login.example/next", fromSite: false) == .app)
    }

    @Test func theWebViewKeepsItsOwnAddresses() {
        #expect(destination("about:blank") == .app)
    }

    @Test(arguments: [
        "tel:+15555550100", "sms:+15555550100", "mailto:eoc@yourmunicipality.example",
        "maps://?daddr=City+Hall",
    ])
    func phoneNumbersEmailAndMapsOpenTheirOwnApps(address: String) {
        #expect(destination(address) == .otherApp)
    }
}
