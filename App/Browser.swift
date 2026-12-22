import Network
import UIKit
import WebKit

struct Site: Codable, Hashable, Identifiable {
    var id: String { url.absoluteString }
    let url: URL
    var title: String
    var date = Date()
}

@Observable
final class Browser {
    static let port: UInt16 = 18780
    static let favourites = [
        Site(url: URL(string: "http://vipermessenger.ton/")!, title: "Viper Messenger"),
        Site(url: URL(string: "http://utils.ton/")!, title: "TonUtils"),
    ]

    var tabs: [Tab] = []
    var selectedID: UUID?
    var bookmarks: [Site] = []
    var history: [Site] = []
    var status = "Connecting to TON…"
    var proxyReady = false
    var clearnet: URL?
    /// Viper Proxy was on when the Go proxy started (the toggle applies on the next launch).
    let viaViperProxy: Bool

    // Each tab gets its own in-memory store: cookies, storage and cache never cross tabs.
    // A popup keeps its opener's store, because WebKit hands us the opener's configuration.
    static func store() -> WKWebsiteDataStore {
        let s = WKWebsiteDataStore.nonPersistent()
        s.proxyConfigurations = [ProxyConfiguration(httpCONNECTProxy: .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: Browser.port)!))]
        return s
    }

    static func configuration() -> WKWebViewConfiguration {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = store()
        c.allowsInlineMediaPlayback = true
        c.userContentController.addUserScript(noWebRTC)
        return c
    }

    // WebRTC sends UDP (STUN/TURN) straight from the phone, around the TON proxy, and would show a site the real IP.
    // iOS has no public switch for it, so remove the API in every frame before any page script runs.
    static let noWebRTC = WKUserScript(source: """
        for (const k of ['RTCPeerConnection', 'webkitRTCPeerConnection']) delete window[k];
        if (window.MediaDevices) delete MediaDevices.prototype.getUserMedia;
        delete Navigator.prototype.getUserMedia; delete Navigator.prototype.webkitGetUserMedia;
        """, injectionTime: .atDocumentStart, forMainFrameOnly: false)

    init() {
        let tunnel = Self.tunnelConfig(.standard)
        viaViperProxy = tunnel != nil
        let st = Self.load()
        bookmarks = st.bookmarks
        history = st.history
        tabs = st.tabs.map { Tab(browser: self, url: URL(string: $0)) }
        if tabs.isEmpty { tabs = [Tab(browser: self, url: TonURL.start)] }
        let i = min(max(st.selectedTab, 0), tabs.count - 1)
        selectedID = tabs[i].id
        if let tunnel { VBStartTunnel(Browser.port, tunnel) } else { VBStart(Browser.port) }
        pollProxy()
    }

    /// The Viper Proxy config to start with, or nil for a direct connection. With the toggle on and no usable
    /// config it returns "{}", which the Go side reports as an error: it never falls back to direct silently.
    static func tunnelConfig(_ d: UserDefaults) -> String? {
        guard d.bool(forKey: "viperProxy") else { return nil }
        return d.string(forKey: "viperProxyConfig").flatMap { $0.isEmpty ? nil : $0 } ?? "{}"
    }

    var selected: Tab? { tabs.first { $0.id == selectedID } ?? tabs.first }

    private func pollProxy() {
        let p = VBStatus()!
        let s = String(cString: p)
        free(p)
        if s == "ready" {
            proxyReady = true
            status = viaViperProxy ? "Connected to TON via Viper Proxy" : "Connected to TON"
            selected?.loadPending()
        } else {
            status = s.hasPrefix("error") ? "TON " + s : viaViperProxy ? "Connecting to TON via Viper Proxy…" : "Connecting to TON…"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.pollProxy() }
        }
    }

    func select(_ tab: Tab) {
        if tab.id != selectedID { selected?.takeSnapshot() }
        selectedID = tab.id
        tab.loadPending()
        save()
    }

    @discardableResult
    func newTab(_ url: URL? = nil, select: Bool = true, configuration: WKWebViewConfiguration? = nil) -> Tab {
        let t = Tab(browser: self, url: url, configuration: configuration)
        let at = (tabs.firstIndex { $0.id == selectedID }).map { $0 + 1 } ?? tabs.count
        tabs.insert(t, at: at)
        if select { self.select(t) } else { save() }
        return t
    }

    func close(_ tab: Tab) {
        guard let i = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.remove(at: i)
        if tabs.isEmpty { tabs = [Tab(browser: self, url: nil)] }
        if selectedID == tab.id { select(tabs[min(i, tabs.count - 1)]) } else { save() }
    }

    func open(_ input: String, in tab: Tab? = nil) {
        guard let url = TonURL.from(input) else { return }
        guard TonURL.isTon(url) else { clearnet = url; return }
        (tab ?? selected ?? newTab()).load(url)
    }

    func isBookmarked(_ url: URL?) -> Bool { bookmarks.contains { $0.url == url } }

    func toggleBookmark(_ tab: Tab) {
        guard let u = tab.url else { return }
        if isBookmarked(u) { bookmarks.removeAll { $0.url == u } } else { bookmarks.insert(Site(url: u, title: tab.title), at: 0) }
        save()
    }

    func removeBookmarks(_ offsets: IndexSet) { bookmarks.remove(atOffsets: offsets); save() }

    func visited(_ url: URL, title: String) {
        if history.first?.url == url { history[0].title = title; history[0].date = Date() } else { history.insert(Site(url: url, title: title), at: 0) }
        if history.count > 500 { history.removeLast(history.count - 500) }
        save()
    }

    func clearHistory() { history.removeAll(); save() }

    // Tabs, bookmarks and history live in one file with complete data protection:
    // iOS keeps it encrypted with the passcode-derived key while the iPhone is locked.
    struct Saved: Codable {
        var tabs = [TonURL.start.absoluteString]
        var selectedTab = 0
        var bookmarks: [Site] = []
        var history: [Site] = []
    }

    static var file: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("browser.json")
    }

    func save() {
        let st = Saved(tabs: tabs.map { $0.url?.absoluteString ?? "" }, selectedTab: tabs.firstIndex { $0.id == selectedID } ?? 0, bookmarks: bookmarks, history: history)
        Self.write(st)
    }

    static func write(_ st: Saved) {
        guard let data = try? JSONEncoder().encode(st) else { return }
        try? data.write(to: file, options: [.atomic, .completeFileProtection])
    }

    static func load() -> Saved {
        if let data = try? Data(contentsOf: file), let st = try? JSONDecoder().decode(Saved.self, from: data) { return st }
        // One-time move from the old plain UserDefaults keys, which are then removed.
        let d = UserDefaults.standard
        let dec: (String) -> [Site]? = { k in d.data(forKey: k).flatMap { try? JSONDecoder().decode([Site].self, from: $0) } }
        var st = Saved()
        if let t = d.stringArray(forKey: "tabs") { st.tabs = t }
        st.selectedTab = d.integer(forKey: "selectedTab")
        st.bookmarks = dec("bookmarks") ?? []
        st.history = dec("history") ?? []
        write(st)
        for k in ["tabs", "selectedTab", "bookmarks", "history"] { d.removeObject(forKey: k) }
        return st
    }

    /// Off = no page scripts on any site; takes effect on the next load.
    static var javaScript: Bool { UserDefaults.standard.object(forKey: "javaScript") as? Bool ?? true }
}

@Observable
final class Tab: NSObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let id = UUID()
    let web: WKWebView
    var url: URL?
    var title = ""
    var progress = 0.0
    var loading = false
    var canBack = false
    var canForward = false
    var error: String?
    var snapshot: UIImage?
    @ObservationIgnored private var pending: URL?
    @ObservationIgnored private weak var browser: Browser?
    @ObservationIgnored private var kvo: [NSKeyValueObservation] = []

    init(browser: Browser, url: URL?, configuration: WKWebViewConfiguration? = nil) {
        self.browser = browser
        web = WKWebView(frame: .zero, configuration: configuration ?? Browser.configuration())
        super.init()
        if let url, TonURL.isTon(url) { self.url = url; pending = url; title = TonURL.display(url) }
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.allowsLinkPreview = true
        let refresh = UIRefreshControl()
        refresh.addAction(UIAction { [weak self] _ in self?.reload() }, for: .valueChanged)
        web.scrollView.refreshControl = refresh
        kvo = [
            web.observe(\.estimatedProgress) { [weak self] w, _ in self?.progress = w.estimatedProgress },
            web.observe(\.isLoading) { [weak self] w, _ in self?.loading = w.isLoading },
            web.observe(\.canGoBack) { [weak self] w, _ in self?.canBack = w.canGoBack },
            web.observe(\.canGoForward) { [weak self] w, _ in self?.canForward = w.canGoForward },
            web.observe(\.title) { [weak self] w, _ in if let t = w.title, !t.isEmpty { self?.title = t } },
            web.observe(\.url) { [weak self] w, _ in
                guard let self, let u = w.url, TonURL.isTon(u) else { return }
                self.url = u
                self.browser?.save()
            },
        ]
    }

    var displayTitle: String { title.isEmpty ? (url.map(TonURL.display) ?? "Start Page") : title }

    func load(_ url: URL) {
        self.url = url
        error = nil
        if title.isEmpty || pending != nil { title = TonURL.display(url) }
        guard browser?.proxyReady == true else { pending = url; return }
        pending = nil
        web.load(URLRequest(url: url))
    }

    func loadPending() { if let p = pending, browser?.proxyReady == true { load(p) } }

    func reload() {
        if let p = pending ?? (web.url == nil ? url : nil) { load(p) } else { web.reload() }
    }

    func takeSnapshot() {
        guard web.url != nil, web.bounds.width > 0 else { return }
        web.takeSnapshot(with: nil) { [weak self] img, _ in if let img { self?.snapshot = img } }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, preferences: WKWebpagePreferences) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        preferences.allowsContentJavaScript = Browser.javaScript
        guard let url = action.request.url else { return (.cancel, preferences) }
        if TonURL.isTon(url) || url.scheme == "about" || url.scheme == "blob" || url.scheme == "data" { return (.allow, preferences) }
        if url.scheme?.lowercased() == "tonsite", let u = TonURL.from(url.absoluteString) {
            load(u)
            return (.cancel, preferences)
        }
        // Clearnet never loads inside the web view; main-frame links go to a Safari confirm.
        if action.targetFrame?.isMainFrame ?? true { browser?.clearnet = url }
        return (.cancel, preferences)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if response.isForMainFrame, let r = response.response as? HTTPURLResponse {
            error = r.value(forHTTPHeaderField: "X-Vb-Error")
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        web.scrollView.refreshControl?.endRefreshing()
        if error == nil, let u = webView.url, TonURL.isTon(u) { browser?.visited(u, title: displayTitle) }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { fail(error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail(error) }

    private func fail(_ e: Error) {
        web.scrollView.refreshControl?.endRefreshing()
        if (e as NSError).code != NSURLErrorCancelled { error = e.localizedDescription }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard let browser, let url = action.request.url else { return nil }
        guard TonURL.isTon(url) || url.absoluteString.isEmpty || url.scheme == "about" else {
            if let u = TonURL.from(url.absoluteString), TonURL.isTon(u) { browser.newTab(u) } else { browser.clearnet = url }
            return nil
        }
        return browser.newTab(nil, configuration: configuration).web
    }

    func webViewDidClose(_ webView: WKWebView) { browser?.close(self) }

    func webView(_ webView: WKWebView, contextMenuConfigurationFor element: WKContextMenuElementInfo) async -> UIContextMenuConfiguration? {
        guard let link = element.linkURL, let u = TonURL.from(link.absoluteString), TonURL.isTon(u) else { return nil }
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
            UIMenu(title: TonURL.display(u), children: [
                UIAction(title: "Open in New Tab", image: UIImage(systemName: "plus.square.on.square")) { [weak self] _ in self?.browser?.newTab(u, select: false) },
                UIAction(title: "Copy Link", image: UIImage(systemName: "doc.on.doc")) { _ in UIPasteboard.general.string = TonURL.share(u) },
                UIAction(title: "Share…", image: UIImage(systemName: "square.and.arrow.up")) { [weak self] _ in self?.presentShare(TonURL.share(u)) },
            ])
        }
    }

    private func presentShare(_ text: String) {
        var top = web.window?.rootViewController
        while let p = top?.presentedViewController { top = p }
        let vc = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        vc.popoverPresentationController?.sourceView = web
        top?.present(vc, animated: true)
    }
}
