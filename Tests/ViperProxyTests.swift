import Foundation
import Testing
@testable import ViperBrowser

struct ViperProxyTests {
    private func defaults() -> UserDefaults {
        let name = "vp-test-\(UUID())"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func offByDefault() {
        #expect(Browser.tunnelConfig(defaults()) == nil)
    }

    @Test func onUsesTheStoredConfig() {
        let d = defaults()
        d.set(true, forKey: "viperProxy")
        d.set(#"{"egress":"127.0.0.1:9100","egress_key":"aa"}"#, forKey: "viperProxyConfig")
        #expect(Browser.tunnelConfig(d) == #"{"egress":"127.0.0.1:9100","egress_key":"aa"}"#)
    }

    // On without a config must not quietly go direct: "{}" makes the Go side report an error instead.
    @Test func onWithoutConfigIsAnErrorNotDirect() {
        let d = defaults()
        d.set(true, forKey: "viperProxy")
        #expect(Browser.tunnelConfig(d) == "{}")
        d.set("", forKey: "viperProxyConfig")
        #expect(Browser.tunnelConfig(d) == "{}")
    }
}
