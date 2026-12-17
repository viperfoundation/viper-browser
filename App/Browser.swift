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
        Site(url: TonURL.start, title: "dogedogego: TON Sites search"),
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
    var focusAddress = false

    private static let store: WKWebsiteDataStore = {
        let s = WKWebsiteDataStore.nonPersistent()
        s.proxyConfigurations = [ProxyConfiguration(httpCONNECTProxy: .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: Browser.port)!))]
        return s
    }()

    static func configuration() -> WKWebViewConfiguration {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = store
        c.allowsInlineMediaPlayback = true
        return c
    }

    init() {
        let d = UserDefaults.standard
        bookmarks = Self.decode(d.data(forKey: "bookmarks")) ?? []
        history = Self.decode(d.data(forKey: "history")) ?? []
        let saved = d.stringArray(forKey: "tabs") ?? [TonURL.start.absoluteString]
        tabs = saved.map { Tab(browser: self, url: URL(string: $0)) }
        if tabs.isEmpty { tabs = [Tab(browser: self, url: TonURL.start)] }
        let i = min(max(d.integer(forKey: "selectedTab"), 0), tabs.count - 1)
        selectedID = tabs[i].id
        VBStart(Browser.port)
        pollProxy()
    }

    var selected: Tab? { tabs.first { $0.id == selectedID } ?? tabs.first }

    private func pollProxy() {
        let p = VBStatus()!
        let s = String(cString: p)
        free(p)
        if s == "ready" {
            proxyReady = true
            status = "Connected to TON"
            selected?.loadPending()
        } else {
            status = s.hasPrefix("error") ? "TON " + s : "Connecting to TON…"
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
        let t = Tab(browser: self, url: url ?? (configuration == nil ? TonURL.start : nil), configuration: configuration) // a page's popup gets its own URL
        let at = (tabs.firstIndex { $0.id == selectedID }).map { $0 + 1 } ?? tabs.count
        tabs.insert(t, at: at)
        if select { self.select(t) } else { save() }
        return t
    }

    func close(_ tab: Tab) {
        guard let i = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.remove(at: i)
        if tabs.isEmpty { tabs = [Tab(browser: self, url: TonURL.start)] }
        if selectedID == tab.id { select(tabs[min(i, tabs.count - 1)]) } else { save() }
    }

    func open(_ input: String, in tab: Tab? = nil) {
        guard let url = TonURL.from(input) ?? TonURL.search(input) else { return }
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

    func save() {
        let d = UserDefaults.standard
        d.set(tabs.map { $0.url?.absoluteString ?? "" }, forKey: "tabs")
        d.set(tabs.firstIndex { $0.id == selectedID } ?? 0, forKey: "selectedTab")
        d.set(try? JSONEncoder().encode(bookmarks), forKey: "bookmarks")
        d.set(try? JSONEncoder().encode(history), forKey: "history")
    }

    private static func decode(_ data: Data?) -> [Site]? { data.flatMap { try? JSONDecoder().decode([Site].self, from: $0) } }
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
        #if !targetEnvironment(macCatalyst) // pull to refresh is iPhone-only; the Mac has ⌘R
        let refresh = UIRefreshControl()
        refresh.addAction(UIAction { [weak self] _ in self?.reload() }, for: .valueChanged)
        web.scrollView.refreshControl = refresh
        #endif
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

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }
        if TonURL.isTon(url) || url.scheme == "about" || url.scheme == "blob" || url.scheme == "data" { return .allow }
        if url.scheme?.lowercased() == "tonsite", let u = TonURL.from(url.absoluteString) {
            load(u)
            return .cancel
        }
        // Clearnet never loads inside the web view; main-frame links go to a Safari confirm.
        if action.targetFrame?.isMainFrame ?? true { browser?.clearnet = url }
        return .cancel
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
