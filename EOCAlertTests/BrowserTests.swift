import Foundation
import Testing

@testable import EOCAlert

struct BrowserTests {
    let browser = Browser()
    let left = Date(timeIntervalSince1970: 0)

    init() {
        browser.open(Site(host: "alerts.yourmunicipality.example")!)
    }

    @Test func tellsTheSiteItIsTheApp() {
        #expect(Browser.userAgentTag.wholeMatch(of: /EOCAlert\/\d+(\.\d+)+ \(iOS\)/) != nil)
    }

    @Test func showsTheSplashUntilThereIsAPage() {
        #expect(browser.screen == .splash)
        browser.showPage()
        #expect(browser.screen == .page)
    }

    @Test func showsTheOfflineScreenWhenThereIsNoPage() {
        browser.couldNotOpen(nil, isForm: false)
        #expect(browser.screen == .offline)
        #expect(!browser.formMayHaveFailed)
    }

    @Test func showsTheOfflineScreenWhenTheNextPageFails() {
        browser.showPage()
        browser.couldNotOpen(nil, isForm: false)
        #expect(browser.screen == .offline)
        #expect(!browser.formMayHaveFailed)
    }

    @Test func keepsThePageAndWarnsWhenAFormFails() {
        browser.showPage()
        browser.couldNotOpen(nil, isForm: true)
        #expect(browser.screen == .page)
        #expect(browser.formMayHaveFailed)
    }

    @Test func keepsThePageAfterAShortAbsence() {
        browser.showPage()
        browser.appLeft(at: left)
        browser.appReturned(at: left + Browser.longAbsence - 1)
        #expect(browser.screen == .page)
    }

    @Test func startsAgainAfterALongAbsence() {
        browser.showPage()
        browser.appLeft(at: left)
        browser.appLeft(at: left + 60)  // iOS can report it twice: the first one counts
        browser.appReturned(at: left + Browser.longAbsence)
        #expect(browser.screen == .splash)
    }

    @Test func countsEachAbsenceSeparately() {
        browser.showPage()
        browser.appLeft(at: left)
        browser.appReturned(at: left + 60)
        browser.appLeft(at: left + Browser.longAbsence)
        browser.appReturned(at: left + Browser.longAbsence + 60)
        #expect(browser.screen == .page)
    }
}
