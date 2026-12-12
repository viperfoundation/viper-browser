import Foundation

enum TonURL {
    static let start = URL(string: "http://vipermessenger.ton/")!
    #if targetEnvironment(macCatalyst)
    static let onMac = true
    #else
    static let onMac = false
    #endif

    static func isTonHost(_ host: String) -> Bool {
        let h = host.lowercased()
        return h.hasSuffix(".ton") || h.hasSuffix(".adnl") || h.hasSuffix(".bag")
    }

    static func isTon(_ url: URL) -> Bool {
        guard url.scheme == "http", let h = url.host else { return false }
        return isTonHost(h)
    }

    static func from(_ input: String) -> URL? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || s.contains(where: \.isWhitespace) { return nil }
        if let r = s.range(of: "://") {
            let scheme = s[..<r.lowerBound].lowercased()
            let rest = String(s[r.upperBound...])
            if scheme == "tonsite" {
                s = rest
            } else if scheme == "http" || scheme == "https", let h = URL(string: s)?.host, isTonHost(h) {
                s = rest
            } else {
                return URL(string: s)
            }
        }
        if s.isEmpty { return nil }
        let hostEnd = s.firstIndex(where: { "/?#".contains($0) }) ?? s.endIndex
        if !s[..<hostEnd].contains(".") { s.insert(contentsOf: ".ton", at: hostEnd) }
        return URL(string: "http://" + s)
    }

    static func display(_ url: URL) -> String {
        guard isTon(url), let h = url.host else { return url.absoluteString }
        var s = h.lowercased()
        let path = url.path(percentEncoded: true)
        if path != "/" { s += path }
        if let q = url.query(percentEncoded: true) { s += "?" + q }
        if let f = url.fragment(percentEncoded: true) { s += "#" + f }
        return s
    }

    static func share(_ url: URL) -> String {
        isTon(url) ? "tonsite://" + display(url) : url.absoluteString
    }
}
