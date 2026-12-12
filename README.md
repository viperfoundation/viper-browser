<p align="center"><img src="Design/icon-256.png" width="128" height="128" alt="Viper Browser icon"></p>

# Viper Browser

**[Download on the App Store](https://apps.apple.com/app/id6846128379)**

An iPhone browser for **TON Sites**: websites whose names end in `.ton`, found through TON DNS
and loaded peer to peer over The Open Network instead of from a web host.

Type `vipermessenger.ton` and the page loads straight from the network. There is no
central server in between, no account and no analytics.

![Viper Browser screens: a TON Site, a blog, the address bar, the tab grid, About](docs/images/screens.png)

## Features

- `.ton`, `.adnl` and `.bag` sites in WKWebView, with the TON network client built into the app
- Tabs with a grid switcher and snapshots; `target=_blank` and `window.open` open new tabs
- Bookmarks, history, a start page with favourites
- Long-press menu on links (Open in New Tab, Copy Link, Share), swipe back, pull to refresh
- `tonsite://` links open in the app; shared links use the same form
- Private by default: cookies and site data are wiped when the app closes, nothing is collected
- Ordinary `http(s)://` links never load inside the app; they open in Safari after you confirm

## How it works

The app is SwiftUI on top of a small Go library. Each tab's WKWebView uses WebKit's
`ProxyConfiguration` to send requests to `127.0.0.1` inside the app process. The Go library
(based on [tonutils-proxy](https://github.com/xssnick/tonutils-proxy)) resolves the name in
TON DNS, finds the site's server in the DHT and fetches the page over ADNL/RLDP. It refuses
anything that is not a TON address.

There is no VPN or Network Extension: only the app's own web views are touched.

See **[docs/architecture.md](docs/architecture.md)** for how the code is organised.

## Build

You need macOS with Xcode 26 and Go 1.26. The app runs on iOS 17 or later.

```sh
./build-proxy.sh                     # Go library → lib/iphoneos and lib/iphonesimulator
open ViperBrowser.xcodeproj          # then Run on a simulator or device
```

Details, tests and signing: **[docs/building.md](docs/building.md)**.

## Repository layout

| Path | What it is |
|---|---|
| `App/` | SwiftUI app: browser UI, tab model, URL rules, About screen, privacy manifest |
| `tonproxy/` | Go library linked into the app (`libvbproxy.a`): CONNECT front and TON Site proxy |
| `tonproxy/tonsite/` | Local copy of the tonutils-proxy proxy package (MIT), without its GPL tunnel dependency |
| `Tests/` | Unit tests for the URL rules |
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
