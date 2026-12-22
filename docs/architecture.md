# How Viper Browser is built

Viper Browser is one iOS app process with two halves: a SwiftUI app that draws the browser,
and a Go library, compiled into the same binary, that talks to The Open Network. WebKit
connects them through an HTTP proxy on `127.0.0.1`.

![Architecture: SwiftUI app and WKWebView on the left, the Go library on the right, TON below](images/architecture.svg)

## A page load, step by step

1. You type `vipermessenger.ton`. `TonURL.from` turns it into `http://vipermessenger.ton/`
   (`App/TonURL.swift`).
2. `Tab.load` calls `WKWebView.load` (`App/Browser.swift`). If the TON proxy is not ready yet,
   the URL is kept as `pending` and loaded once `VBStatus()` says `ready`.
3. Each ordinary tab creates its own non-persistent `WKWebsiteDataStore` whose
   `proxyConfigurations` point at `127.0.0.1:18780`. WebKit opens an HTTP `CONNECT
   vipermessenger.ton:80` tunnel there.
4. The **CONNECT front** in `tonproxy/main.go` accepts the tunnel only for `.ton`, `.adnl` and
   `.bag` hosts on port 80. It reads the plain HTTP requests inside the tunnel and forwards each
   one, in absolute form, to the TON Site proxy on `127.0.0.1:18781`.
5. The **TON Site proxy** (`tonproxy/tonsite/proxy.go`) resolves the name in TON DNS through
   liteservers, finds the site's ADNL address in the DHT, and fetches the page over RLDP
   (`tonproxy/tonsite/transport/`). `.bag` sites and sites stored in TON Storage are read from
   storage peers into an in-memory `VirtualStorage`.
6. If something fails, the front replaces the response with a short error page
   (`classify`, `errorPage`), for example "has no TON Site record yet" or "site server is not
   answering". It also sets an `X-Vb-Error` header, which `Tab` reads so that failed pages are
   left out of history.

Why the extra CONNECT front? WebKit's `ProxyConfiguration` on iOS speaks HTTP CONNECT, while
the TON Site proxy expects ordinary proxy requests. The front sits between them. It is also
the place that enforces "TON only": anything else gets `403` and never reaches the network.

## Swift side (`App/`)

| File | Role |
|---|---|
| `ViperBrowserApp.swift` | App entry and all browser UI: `BrowserView` (address bar, progress bar, toolbar, menu, Safari confirm), `StartPage`, `TabSwitcher` / `TabCard`, `LibraryView` (bookmarks and history). In Debug builds, a `-vbScreen` launch argument drives the UI for App Store screenshots. |
| `Browser.swift` | `Browser` (`@Observable`): tabs, selection, bookmarks, history, proxy status. It starts the Go library and polls `VBStatus()` every 0.5 s until it is ready. `Tab` (one `WKWebView` each): KVO for title, URL, progress and back/forward state, plus navigation and UI delegates. |
| `TonURL.swift` | Pure functions for TON URLs. `from` parses user input (`name`, `name.ton`, `tonsite://`, `http(s)://`). `isTon` checks for `http` plus a `.ton`/`.adnl`/`.bag` host. `display` gives the address-bar form and `share` the `tonsite://` form. Covered by `Tests/TonURLTests.swift`. |
| `AboutView.swift` | About screen: what TON Sites are, privacy, version, open-source licences (`Licenses.txt`). |
| `Bridge.h` | C declarations of the Go exports, used as the Swift bridging header. |
| `PrivacyInfo.xcprivacy` | Privacy manifest: no tracking, no collected data, and the required-reason APIs that the Go runtime uses. |

Rules the Swift side enforces:

- **Clearnet never loads in the app.** `Tab.webView(_:decidePolicyFor:)` allows only TON URLs
  (plus `about:`, `blob:` and `data:`). A main-frame link anywhere else sets `browser.clearnet`,
  and the user is asked before it opens in Safari. Subframe requests to the clearnet are
  dropped.
- `tonsite://…` links, from pages or from other apps (`CFBundleURLTypes` in `Info.plist`),
  open as TON URLs.
- Popups (`target=_blank`, `window.open`) become new tabs that share the opener's
  configuration.
- State migrates from `UserDefaults` to a file with complete data protection: tab URLs, the selected tab, bookmarks, and up to 500 history
  entries. Cookies and site storage are not kept (non-persistent data store).

## Go side (`tonproxy/`)

| File | Role |
|---|---|
| `main.go` | `package main` built as a C archive (`-buildmode=c-archive`). It exports `VBStartTunnel(port, config)` for relay mode and `VBStart(port)`, which starts the front on `port` and the TON Site proxy on `port+1` once, and `VBStatus()`, which returns `starting: …`, `ready` or `error: …`; the caller frees the string. It also holds the CONNECT front, the tunnel loop and the error pages. |
| `tonsite/proxy.go` | `RunProxy`: takes the built-in network config (`fallback.go`; it downloads `global.config.json` only if none of the built-in liteservers answers), connects to liteservers, sets up DNS, DHT, ADNL gateway and storage, and serves the HTTP proxy. With `blockHttp = true` it refuses non-TON hosts. |
| `tonsite/transport/` | TON Site transport: RLDP sessions per site, HTTP-over-RLDP request and response streaming, storage-backed sites, content types. |
| `tonsite/fallback.go` | Built-in copy of the public TON network config (liteservers and DHT seed nodes), used at every start. Refresh it each release. The keys in it are public node keys. |
| `main_test.go` | `TestClassify` for error pages; `TestFrontTONOnly` for the TON-only rule of the CONNECT front (offline); `TestLive` (only with `VB_LIVE=1`) starts the real proxy, checks that non-TON CONNECTs get `403` and loads a live TON Site. |

`tonproxy/tonsite` is a local copy of the `proxy` package of
[tonutils-proxy](https://github.com/xssnick/tonutils-proxy) v1.8.3 (MIT, `tonsite/LICENSE`).
The upstream package depends on `adnl-tunnel`, which is GPL-3.0 and cannot ship in an App Store
binary. This fork removes it and adds the optional [Viper Proxy](PROXY.md) transport.

## Network and privacy

- In direct mode, the network config is built in. Only if none of its liteservers
  answers (an outdated build) does the app fetch `global.config.json` from GitHub. Everything
  else goes over TON's own encrypted transport (ADNL, UDP) to liteservers, DHT nodes and site
  servers.
- The app has no analytics, no account and no server of its own. See
  `AppStore/privacy-policy.md`.
- `NSAllowsArbitraryLoadsInWebContent` is on because TON Sites are `http://` at the WebKit
  level. The transport underneath is encrypted end to end by ADNL.

## Build pipeline

```
tonproxy/*.go ──build-proxy.sh──► lib/iphoneos/libvbproxy.a
                                  lib/iphonesimulator/libvbproxy.a
App/*.swift + Bridge.h ──Xcode──► links lib/$(PLATFORM_NAME)/libvbproxy.a  (OTHER_LDFLAGS)
```

`lib/` is generated and git-ignored. The Xcode project uses file-system synchronised groups,
so new files in `App/` and `Tests/` are picked up without editing the project. See
[building.md](building.md).
