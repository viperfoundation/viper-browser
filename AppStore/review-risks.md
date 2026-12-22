# App Review risk review (internal, do not paste into ASC)

| Guideline | Verdict | Why / what was done |
|---|---|---|
| Licences (GPL in an App Store binary) | WAS A BLOCKER, FIXED | tonutils-proxy v1.8.3 pulls github.com/ton-blockchain/adnl-tunnel (GPL-3.0); GPL-3 terms conflict with App Store distribution (the VLC 2011 case). The MIT proxy package is now a local copy (tonproxy/tonsite) without the tunnel; the binary contains 0 adnl-tunnel strings. All linked modules: MIT / BSD-3 / Apache-2.0, texts in About > Open-Source Licences. |
| 2.5.6 WebKit | OK | All pages render in WKWebView. |
| 2.5.2 downloaded code | OK | Go library is static in the binary. Only web JS runs, inside WebKit. |
| Custom proxy in the app | OK, explain | WebKit ProxyConfiguration to 127.0.0.1 in our own process, only for our own WKWebView. No NetworkExtension, no VPN profile, so 5.4 (VPN apps) does not apply. Explained in review-notes.md. |
| 4.2 minimum functionality | OK now | Tabs, tab grid, bookmarks, history, start page, long-press menu, share, pull to refresh, swipe navigation, tonsite:// handler. A bare web view would have been at risk. |
| 2.1 completeness | MEDIUM | First TON connect takes 10-30 s; many .ton sites are offline (live probe 2026-12-11: vipermessenger, utils, fragment, piracy and one other site answered; foundation, viperfoundation, tonkeeper, getgems and most others did not). The error page says "site server is not answering", and the notes point the reviewer to sites that work. Keep vipermessenger.ton online during review. |
| 5.1.1 / 5.1.2 privacy | OK after policy page | Data Not Collected is accurate. The privacy policy URL must cover the browser: the current viperfoundation.io/privacy names only Viper Messenger. Draft: privacy-policy.md. |
| 1.2 user-generated content | LOW | A general browser is not a UGC app; Apple asks for the Unrestricted Web Access age flag instead (18+). No report/block feature added. If a reviewer asks, a per-site "Block" list is a small addition. |
| 1.1 / territory content | LOW | Favourites, screenshots and reviewer steps use only vipermessenger.ton (our own site) and utils.ton. Territories are the owner's call. |
| 3.1.5 crypto | OK | No wallet, no payments, no mining. Keep "blockchain/crypto" wording out of the marketing; the copy talks about sites, not tokens. |
| piracy.ton | Do not feature | It is live but must never appear in favourites, screenshots or notes. fragment.ton is a third-party trademark; not featured. |
| ATS | OK | NSAllowsArbitraryLoadsInWebContent only (TON Sites are http:// inside ADNL encryption). The Go library's only HTTPS fetch (network config from GitHub, now only when the built-in liteservers no longer answer) does not go through ATS. |
| Export compliance | OK, owner to confirm | ITSAppUsesNonExemptEncryption = NO, same as Viper Messenger: encryption only for networking with standard published algorithms, not offered as a feature. |
| 2.3.7 metadata | OK | No prices, no other platforms' names, no emoji in ASC text. Screenshots show only our own site (vipermessenger.ton) and app UI. |
| iPad | LOW | iPhone-only target; on iPad it runs in compatibility mode. Reviewers sometimes test on iPad; the layout is plain SwiftUI and works there. |
