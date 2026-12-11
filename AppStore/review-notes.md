# App Review notes (paste into "Notes" in App Review Information; no emoji)

Viper Browser is a web browser for TON Sites. TON Sites are ordinary HTML websites whose names end in .ton (for example vipermessenger.ton). Instead of a single web host, they are found through TON DNS on The Open Network and served peer to peer over TON's encrypted ADNL/RLDP transport.

How it works: all pages render in WKWebView. The app contains an open-source library (tonutils, MIT licence, compiled into the app binary) that resolves .ton names and fetches pages from the TON network. WKWebView reaches it through WebKit's ProxyConfiguration pointed at 127.0.0.1 inside the app process. It is not a VPN: no Network Extension, no device-wide routing, and no other app's traffic is touched. No executable code is downloaded; the library is static and part of the reviewed binary. Ordinary http/https links are never loaded inside the app; they open in Safari after the user confirms.

No sign-in is needed. The app collects no data.

Steps to review:
1. Launch the app. The first connection to the TON network takes about 10-30 seconds ("Connecting to TON..."); after that, vipermessenger.ton (our own site) opens automatically.
2. Tap the address bar, type vipermessenger.ton/blog and tap Go.
3. Long-press any link on a page and choose "Open in New Tab". Tap the tab button (the square with a number, bottom right) to see the tab grid; tap a tab to switch, tap the X to close, tap + for a new tab with favourites.
4. Open the menu (the circle with three dots): Add Bookmark, Bookmarks & History (Clear History), About Viper Browser (privacy statement and open-source licences).
5. Swipe from the left edge to go back; pull down to refresh; the share button shares a tonsite:// link.

If a site shows "site server is not answering", that individual site's server is offline; please open vipermessenger.ton (first entry under Favourites on the start page).

Age rating: Unrestricted Web Access is set to Yes because the user can open any TON Site.

Encryption: the app uses encryption only for networking (standard TLS for the one HTTPS download of the public network configuration, and TON's standard published transport encryption to fetch pages). It has no proprietary encryption and offers no encryption to the user as a feature; ITSAppUsesNonExemptEncryption is set to NO, as for our app Viper Messenger.
