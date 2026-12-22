import Testing
import WebKit
@testable import ViperBrowser

@MainActor
struct PrivacyTests {
    // History and bookmarks: one file with complete data protection, nothing left in UserDefaults.
    @Test func savedStateUsesProtectedFileNotDefaults() throws {
        let d = UserDefaults.standard
        d.set(try JSONEncoder().encode([Site(url: URL(string: "http://old.ton/")!, title: "old")]), forKey: "history")
        try? FileManager.default.removeItem(at: Browser.file)
        let st = Browser.load()
        #expect(st.history.first?.title == "old")
        #expect(d.object(forKey: "history") == nil)
        let attrs = try FileManager.default.attributesOfItem(atPath: Browser.file.path)
        #if !targetEnvironment(simulator)
        #expect(attrs[.protectionKey] as? FileProtectionType == .complete)
        #endif
        _ = attrs
        #expect(try Data(contentsOf: Browser.file).count > 0)
    }

    // The JavaScript switch: on by default, off when the user turns it off.
    @Test func javaScriptSwitch() {
        UserDefaults.standard.removeObject(forKey: "javaScript")
        #expect(Browser.javaScript)
        UserDefaults.standard.set(false, forKey: "javaScript")
        defer { UserDefaults.standard.removeObject(forKey: "javaScript") }
        #expect(!Browser.javaScript)
    }
}
