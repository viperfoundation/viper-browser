import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    private let version = "\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") ?? ""))"

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 6) {
                        if let icon = UIImage(named: "Logo") {
                            Image(uiImage: icon).resizable().frame(width: 72, height: 72).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            Image(systemName: "globe").font(.system(size: 44)).foregroundStyle(.tint)
                        }
                        Text("Viper Browser").font(.title2.bold())
                        Text("Version \(version)").font(.footnote).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                }
                Section("TON Sites") {
                    Text("Viper Browser opens TON Sites: websites with names like vipermessenger.ton that live on The Open Network instead of a single web host. The app finds each site through TON DNS and loads it over TON's encrypted peer-to-peer transport, right on your \(TonURL.onMac ? "Mac" : "iPhone").")
                    Text("Ordinary web addresses are never loaded here; they open in \(TonURL.onMac ? "your web browser" : "Safari") after you confirm.")
                }
                Section("Privacy") {
                    Text("Viper Browser has no accounts, no analytics and no ads. Cookies and site data last only until the app closes. Your tabs, bookmarks and history stay on this \(TonURL.onMac ? "Mac" : "iPhone"), and you can clear history at any time.")
                    Link("Privacy Policy", destination: URL(string: "https://viperfoundation.io/browser/privacy/")!)
                }
                Section {
                    NavigationLink("Open-Source Licences") { LicencesView() }
                    #if DEBUG
                    if UserDefaults.standard.string(forKey: "vbScreen") == nil { Text("Debug build").foregroundStyle(.orange) }
                    #endif
                } footer: {
                    Text("© Viper Foundation")
                }
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.bold() } }
        }
    }
}

struct LicencesView: View {
    private let text = Bundle.main.url(forResource: "Licenses", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""

    var body: some View {
        ScrollView {
            Text(text).font(.system(.caption, design: .monospaced)).textSelection(.enabled).padding()
        }
        .navigationTitle("Licences")
        .navigationBarTitleDisplayMode(.inline)
    }
}
