import Foundation
import Testing

@testable import EOCAlert

struct BrowserTests {
    @Test func tellsTheSiteItIsTheApp() {
        #expect(Browser.userAgentTag.wholeMatch(of: /EOCAlert\/\d+(\.\d+)+ \(iOS\)/) != nil)
    }
}
