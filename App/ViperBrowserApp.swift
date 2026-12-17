import SwiftUI
import WebKit

@main
struct ViperBrowserApp: App {
    @State private var b = Browser()

    #if targetEnvironment(macCatalyst)
    // A single-window app (App Review 4): closing the window quits, so the app never runs with no window to reopen.
    // Browser.save() already runs on every change; synchronize flushes the last write before exit.
    init() {
        NotificationCenter.default.addObserver(forName: UIScene.didDisconnectNotification, object: nil, queue: .main) { _ in
            UserDefaults.standard.synchronize()
            exit(0)
        }
    }
    #endif

    var body: some Scene {
        WindowGroup { BrowserView(b: b) }
            .commands {
                // One window: every tab lives in this one Browser (the Mac app has no "New Window").
                CommandGroup(replacing: .newItem) {
                    Button("New Tab") { b.newTab(); b.focusAddress = true }.keyboardShortcut("t")
                    Button("Open Location…") { b.focusAddress = true }.keyboardShortcut("l")
                }
                CommandGroup(replacing: .saveItem) {
                    Button("Close Tab") { if let t = b.selected { b.close(t) } }.keyboardShortcut("w")
                }
                CommandGroup(before: .toolbar) {
                    Button("Reload Page") { b.selected?.reload() }.keyboardShortcut("r")
                }
            }
    }
}

struct WebView: UIViewRepresentable {
    let web: WKWebView
    func makeUIView(context: Context) -> WKWebView { web }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct BrowserView: View {
    let b: Browser
    @State private var field = ""
    @State private var showTabs = false
    @State private var showLibrary = false
    @State private var showAbout = false
    @FocusState private var editing: Bool

    var body: some View {
        VStack(spacing: 0) {
            addressBar
            if let tab = b.selected, tab.loading { ProgressView(value: tab.progress).progressViewStyle(.linear).frame(height: 2) } else { Divider() }
            content
            Divider()
            toolbar
        }
        .onAppear(perform: syncField)
        .onOpenURL { if let u = TonURL.from($0.absoluteString), TonURL.isTon(u) { b.newTab(u) } }
        #if DEBUG
        .task { await screenshotHook() }
        #endif
        .onChange(of: b.selected?.url) { syncField() }
        .onChange(of: b.selectedID) { syncField() }
        .onChange(of: editing) { syncField() }
        .onChange(of: b.focusAddress) { if b.focusAddress { editing = true; b.focusAddress = false } }
        #if targetEnvironment(macCatalyst)
        .onAppear {
            for case let s as UIWindowScene in UIApplication.shared.connectedScenes { s.sizeRestrictions?.minimumSize = CGSize(width: 720, height: 520) }
        }
        #endif
        .fullScreenCover(isPresented: $showTabs) { TabSwitcher(b: b) }
        .sheet(isPresented: $showLibrary) { LibraryView(b: b).macSheet() }
        .sheet(isPresented: $showAbout) { AboutView().macSheet() }
        .confirmationDialog("Open outside TON?", isPresented: Binding(get: { b.clearnet != nil }, set: { if !$0 { b.clearnet = nil } }), titleVisibility: .visible) {
            Button(TonURL.onMac ? "Open in Browser" : "Open in Safari") { if let u = b.clearnet { UIApplication.shared.open(u) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(b.clearnet?.absoluteString ?? "")
        }
    }

    #if DEBUG
    private var shooting: Bool { UserDefaults.standard.string(forKey: "vbScreen") != nil }

    // Drives the UI for App Store screenshots: -vbScreen "open:a.ton;wait:30;tabs" (steps: open:<names>, wait:<s>, tabs, about, library, type:<text>,
    // typeslow:<text>, go, mark:<name>, load:<name>, newtab, bookmark, close, size:<w>x<h> on Mac).
    private func screenshotHook() async {
        guard let script = UserDefaults.standard.string(forKey: "vbScreen") else { return }
        try? await Task.sleep(for: .seconds(1))
        for step in script.split(separator: ";").map(String.init) {
            if step == "tabs" { b.selected?.takeSnapshot(); try? await Task.sleep(for: .seconds(1)); showTabs = true }
            if step == "about" { showAbout = true }
            if step == "library" { showLibrary = true }
            if step.hasPrefix("type:") { editing = true; field = String(step.dropFirst(5)) }
            if step.hasPrefix("open:") { for n in step.dropFirst(5).split(separator: ",") { b.newTab(TonURL.from(String(n))) } }
            if step.hasPrefix("typeslow:") { editing = true; field = ""; for c in step.dropFirst(9) { field.append(c); try? await Task.sleep(for: .milliseconds(140)) } }
            if step.hasPrefix("mark:") { print("VBMARK", step.dropFirst(5)); fflush(stdout) } // a capture script waits for this line
            if step == "go" { b.open(field); editing = false }
            if step.hasPrefix("load:") { b.open(String(step.dropFirst(5))) }
            if step == "newtab" { b.newTab() }
            if step == "bookmark", let t = b.selected, !b.isBookmarked(t.url) { b.toggleBookmark(t) }
            if step == "close" { showAbout = false; showLibrary = false; showTabs = false; editing = false }
            #if targetEnvironment(macCatalyst)
            // size:1440x900 pins the window size (points) for Mac screenshots and previews.
            if step.hasPrefix("size:") {
                let wh = step.dropFirst(5).split(separator: "x").compactMap { Double($0) }
                for case let s as UIWindowScene in UIApplication.shared.connectedScenes {
                    s.sizeRestrictions?.minimumSize = CGSize(width: wh[0], height: wh[1]); s.sizeRestrictions?.maximumSize = CGSize(width: wh[0], height: wh[1])
                }
            }
            #endif
            if step.hasPrefix("wait:"), let t = Double(step.dropFirst(5)) { try? await Task.sleep(for: .seconds(t)) }
        }
    }
    #endif

    private func syncField() {
        if !editing { field = b.selected?.url.map(TonURL.display) ?? "" }
    }

    private var addressBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: b.proxyReady ? "globe" : "antenna.radiowaves.left.and.right").foregroundStyle(.secondary).font(.footnote)
                TextField("Enter a site name, e.g. name.ton", text: $field)
                    .focused($editing)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .onSubmit { b.open(field); editing = false }
                if editing && !field.isEmpty {
                    Button { field = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }
                        .accessibilityLabel("Clear")
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            if editing {
                Button("Cancel") { editing = false }
            } else if let tab = b.selected, tab.url != nil {
                Button { tab.loading ? tab.web.stopLoading() : tab.reload() } label: { Image(systemName: tab.loading ? "xmark" : "arrow.clockwise") }
                    .accessibilityLabel(tab.loading ? "Stop" : "Reload")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    @ViewBuilder private var content: some View {
        if let tab = b.selected {
            ZStack {
                if tab.url == nil || editing {
                    StartPage(b: b) { b.open($0.url.absoluteString); editing = false }
                } else {
                    WebView(web: tab.web).id(tab.id).ignoresSafeArea(.container, edges: .bottom)
                }
                if !b.proxyReady && tab.url != nil && !editing {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text(b.status).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .padding(24).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var toolbar: some View {
        HStack {
            let tab = b.selected
            Button { tab?.web.goBack() } label: { Image(systemName: "chevron.left") }
                .disabled(!(tab?.canBack ?? false)).accessibilityLabel("Back")
            Spacer()
            Button { tab?.web.goForward() } label: { Image(systemName: "chevron.right") }
                .disabled(!(tab?.canForward ?? false)).accessibilityLabel("Forward")
            Spacer()
            if let u = tab?.url {
                ShareLink(item: TonURL.share(u)) { Image(systemName: "square.and.arrow.up") }.accessibilityLabel("Share")
            } else {
                Image(systemName: "square.and.arrow.up").foregroundStyle(.tertiary)
            }
            Spacer()
            Menu {
                Button { b.newTab() } label: { Label("New Tab", systemImage: "plus.square.on.square") }
                if let tab, tab.url != nil {
                    Button { b.toggleBookmark(tab) } label: {
                        b.isBookmarked(tab.url) ? Label("Remove Bookmark", systemImage: "star.slash") : Label("Add Bookmark", systemImage: "star")
                    }
                }
                Button { showLibrary = true } label: { Label("Bookmarks & History", systemImage: "book") }
                Button { showAbout = true } label: { Label("About Viper Browser", systemImage: "info.circle") }
            } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("Menu")
            Spacer()
            Button { b.selected?.takeSnapshot(); showTabs = true } label: { TabCount(n: b.tabs.count) }
                .contextMenu {
                    Button { b.newTab() } label: { Label("New Tab", systemImage: "plus") }
                    if let tab { Button(role: .destructive) { b.close(tab) } label: { Label("Close This Tab", systemImage: "xmark") } }
                }
                .accessibilityLabel("Tabs, \(b.tabs.count) open")
        }
        .font(.title3)
        .padding(.horizontal, 24).padding(.vertical, 10)
        .overlay(alignment: .topTrailing) {
            #if DEBUG
            if !shooting { Text("TEST").font(.caption2.bold()).foregroundStyle(.orange).padding(.trailing, 4) }
            #endif
        }
    }
}

extension View {
    // Mac sheets default to a small form; give lists room to read.
    func macSheet() -> some View {
        #if targetEnvironment(macCatalyst)
        frame(minWidth: 600, minHeight: 720)
        #else
        self
        #endif
    }
}

struct TabCount: View {
    let n: Int
    var body: some View {
        Text(n < 100 ? "\(n)" : "∞").font(.system(size: 13, weight: .semibold))
            .frame(width: 24, height: 24)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(lineWidth: 2))
    }
}

struct StartPage: View {
    let b: Browser
    let open: (Site) -> Void

    var body: some View {
        List {
            Section("Favourites") {
                ForEach(Browser.favourites) { row($0, icon: "star.fill") }
            }
            if !b.bookmarks.isEmpty {
                Section("Bookmarks") { ForEach(b.bookmarks) { row($0, icon: "book") } }
            }
            if !b.history.isEmpty {
                Section("Recently Visited") { ForEach(b.history.prefix(8)) { row($0, icon: "clock") } }
            }
            Section {
                Text("Type a TON Site name such as vipermessenger.ton. Pages load straight from the TON network, with no central server in between.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .listStyle(.insetGrouped)
    }

    private func row(_ s: Site, icon: String) -> some View {
        Button { open(s) } label: { SiteRow(site: s, icon: icon) }
    }
}

struct SiteRow: View {
    let site: Site
    let icon: String
    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(site.title).foregroundStyle(.primary).lineLimit(1)
                Text(TonURL.display(site.url)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        } icon: { Image(systemName: icon).foregroundStyle(.tint) }
    }
}

struct TabSwitcher: View {
    let b: Browser
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: TonURL.onMac ? [GridItem(.adaptive(minimum: 320), spacing: 20)] : [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 16) {
                    ForEach(b.tabs) { tab in
                        TabCard(tab: tab, selected: tab.id == b.selectedID) { b.close(tab) }
                            .onTapGesture { b.select(tab); dismiss() }
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(b.tabs.count == 1 ? "1 Tab" : "\(b.tabs.count) Tabs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { b.newTab(); dismiss() } label: { Image(systemName: "plus") }.accessibilityLabel("New Tab")
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.bold() }
            }
        }
    }
}

struct TabCard: View {
    let tab: Tab
    let selected: Bool
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text(tab.displayTitle).font(.caption.weight(.medium)).lineLimit(1)
                Spacer(minLength: 0)
                Button(action: close) { Image(systemName: "xmark").font(.caption2.bold()).padding(4) }
                    .accessibilityLabel("Close \(tab.displayTitle)")
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            Color(.systemBackground)
                .overlay(alignment: .top) {
                    if let img = tab.snapshot {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else {
                        VStack(spacing: 6) {
                            Image(systemName: tab.url == nil ? "star.square.on.square" : "globe").font(.largeTitle).foregroundStyle(.tint)
                            Text(tab.url.map(TonURL.display) ?? "Start Page").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(maxHeight: .infinity)
                    }
                }
                .clipped()
        }
        .aspectRatio(TonURL.onMac ? 1.45 : 0.66, contentMode: .fit)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? Color.accentColor : .clear, lineWidth: 3))
        .contentShape(Rectangle())
    }
}

struct LibraryView: View {
    let b: Browser
    @State private var page = 0
    @State private var confirmClear = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if page == 0 {
                    if b.bookmarks.isEmpty { Text("No bookmarks yet. Use the menu on any page to add one.").foregroundStyle(.secondary) }
                    ForEach(b.bookmarks) { s in Button { go(s) } label: { SiteRow(site: s, icon: "book") } }
                        .onDelete(perform: b.removeBookmarks)
                } else {
                    if b.history.isEmpty { Text("No history.").foregroundStyle(.secondary) }
                    ForEach(b.history) { s in
                        Button { go(s) } label: {
                            SiteRow(site: s, icon: "clock")
                                .badge(Text(s.date, format: .relative(presentation: .named)).font(.caption2))
                        }
                    }
                    .onDelete { b.history.remove(atOffsets: $0); b.save() }
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("", selection: $page) { Text("Bookmarks").tag(0); Text("History").tag(1) }.pickerStyle(.segmented).frame(width: 240)
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.bold() }
                if page == 1 && !b.history.isEmpty {
                    ToolbarItem(placement: .bottomBar) { Button("Clear History", role: .destructive) { confirmClear = true } }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Clear all history?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear History", role: .destructive) { b.clearHistory() }
            }
        }
    }

    private func go(_ s: Site) { b.open(s.url.absoluteString); dismiss() }
}
