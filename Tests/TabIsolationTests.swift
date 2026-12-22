import Testing
import WebKit
@testable import ViperBrowser

// Two tabs must not share cookies or storage, even for the same .ton site.
@MainActor
struct TabIsolationTests {
    @Test func tabsHaveSeparateStores() {
        let a = Browser.configuration(), b = Browser.configuration()
        #expect(a.websiteDataStore !== b.websiteDataStore)
        #expect(!a.websiteDataStore.isPersistent && !b.websiteDataStore.isPersistent)
        #expect(!a.websiteDataStore.proxyConfigurations.isEmpty && !b.websiteDataStore.proxyConfigurations.isEmpty)
    }

    @Test func cookieInOneTabIsInvisibleInAnother() async throws {
        let a = Browser.configuration(), b = Browser.configuration()
        let cookie = HTTPCookie(properties: [.domain: "isolation-test.ton", .path: "/", .name: "id", .value: "tab-a"])!
        await a.websiteDataStore.httpCookieStore.setCookie(cookie)
        let inA = await a.websiteDataStore.httpCookieStore.allCookies().filter { $0.name == "id" }
        let inB = await b.websiteDataStore.httpCookieStore.allCookies().filter { $0.name == "id" }
        #expect(inA.count == 1)
        #expect(inB.isEmpty)
    }
}
