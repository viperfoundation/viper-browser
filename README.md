<img src="Design/icon-256.png" width="128" height="128" alt="Viper Browser icon">

# Viper Browser

**[Download on the App Store](https://apps.apple.com/app/id6846128379)**

An iPhone browser for **TON Sites**: websites whose names end in `.ton`, found through TON DNS
and loaded peer to peer over The Open Network instead of from a web host.

Open `vipermessenger.ton` directly or try the experimental two-relay transport in
this branch. The app requires no account and has no analytics. These unreleased
features may differ from the App Store build.

![Viper Browser screens: a TON Site, a blog, the address bar, the tab grid, About](docs/images/screens.png)

## Features

- `.ton`, `.adnl` and `.bag` sites in WKWebView, with the TON network client built into the app
- Tabs with a grid switcher and snapshots; `target=_blank` and `window.open` open new tabs
- Bookmarks, history, a start page with favourites
- Long-press menu on links (Open in New Tab, Copy Link, Share), swipe back, pull to refresh
- `tonsite://` links open in the app; shared links use the same form
- Isolated in-memory tab storage, a JavaScript switch and WebRTC disabled
- Ordinary `http(s)://` links never load inside the app; they open in Safari after you confirm

## Viper Proxy

**Experimental, off by default.** [Install a relay config](docs/PROXY.md#enable-it),
turn on **About Viper Browser → Network → Viper Proxy**, then fully quit and reopen.
Missing or invalid settings stop the connection. [Run your own nodes](proxy/README.md)
using the included Go module. The browser depends on [Viper Proxy at `6f1b8a0db92e`](https://github.com/viperfoundation/viper-proxy/tree/6f1b8a0db92e042c144ac614ec2e5e99817d44fd).

With two independent relays, ingress sees your IP but not the TON site. Egress sees
the site but not your IP. Sites, DHT nodes and liteservers see the egress address.
Configured links can fall back from UDP to TLS on port 443 and then to a CDN if
a network blocks access.

The prototype completed **105/105 loads across five live sites** in each tested
mode. Two hops used about **1.6×** the direct traffic. CDN was outside that run.
**No anonymity claim** applies. One operator ran both test relays, timing and volume
can still be correlated, and latency across independent relays on real networks
remains unmeasured. [See the measurements and limits](docs/PROXY.md).

![Who can see your IP and destination](docs/screenshots/proxy/who-sees-what.png)

<img src="docs/screenshots/proxy/01-settings-toggle.png" width="145" alt="Proxy setting">
<img src="docs/screenshots/proxy/02-proxy-on-connecting.png" width="145" alt="Connecting">
<img src="docs/screenshots/proxy/03-proxy-on-vipermessenger.png" width="145" alt="Proxy on">
<img src="docs/screenshots/proxy/04-proxy-off-vipermessenger.png" width="145" alt="Proxy off">
<img src="docs/screenshots/proxy/05-proxy-on-tls-utils.png" width="145" alt="TLS fallback">

## Privacy model

Direct mode exposes your IP to TON peers and sites. If every built-in liteserver
fails, direct mode can fetch an updated configuration from GitHub. WebRTC blocking
doesn't hide network addresses from peers. Each ordinary tab has its own temporary
cookies and storage. Popups share the opener's store. Tab URLs, bookmarks and up
to 500 history entries persist in a file with complete iOS data protection.
Sites can recognize you through sign-ins or fingerprinting. Safari and other apps
are outside the tunnel.

## How it works

The app is SwiftUI on top of a small Go library. Each tab's WKWebView uses WebKit's
`ProxyConfiguration` to send requests to `127.0.0.1` inside the app process. The Go library
(based on [tonutils-proxy](https://github.com/xssnick/tonutils-proxy)) resolves the name in
TON DNS, finds the site's server in the DHT and fetches the page over ADNL/RLDP. It refuses
anything that is not a TON address.

There is no VPN or Network Extension: only the app's own web views are touched.

See **[docs/architecture.md](docs/architecture.md)** for how the code is organised.

## Build

You need macOS with Xcode 26 and Go 1.26.11 or newer. The app runs on iOS 17 or later.

```sh
./build-proxy.sh                     # Go library → lib/iphoneos and lib/iphonesimulator
open ViperBrowser.xcodeproj          # then Run on a simulator or device
```

## Tests

After building the Go archives, run from the repository root on macOS.

```sh
(cd proxy && go test ./...)
(cd tonproxy && go test ./...)
nice -n 19 xcodebuild test -project ViperBrowser.xcodeproj -scheme ViperBrowser \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' CODE_SIGNING_ALLOWED=NO
```

See [build and test details](docs/building.md) and the [changelog](CHANGELOG.md).

## Repository layout

| Path | What it is |
|---|---|
| `App/` | SwiftUI app: browser UI, tab model, URL rules, About screen, privacy manifest |
| `tonproxy/` | Go library linked into the app (`libvbproxy.a`): CONNECT front and TON Site proxy |
| `tonproxy/tonsite/` | Local copy of the tonutils-proxy proxy package (MIT), without its GPL tunnel dependency |
| `proxy/` | Relay nodes, signed lists, client, fallback links and tests |
| `Tests/` | URL, tab isolation, privacy and proxy settings tests |
| `build-proxy.sh` | Builds the Go library for device and simulator |
| `AppStore/` | Store listing, review notes, privacy policy draft, screenshots, release checklist |
| `Design/` | Icon sources and concepts |

## Contributing and security

Issues and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). To report a
security problem privately, see [SECURITY.md](SECURITY.md).

## License

Viper Browser is released under the [MIT License](LICENSE). It includes open-source
software under MIT, BSD and Apache 2.0 licences; the full texts are in
[App/Licenses.txt](App/Licenses.txt) and in the app under About › Open-Source Licences.
