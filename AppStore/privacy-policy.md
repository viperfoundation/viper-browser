# Viper Browser Privacy Policy (draft for https://viperfoundation.io/browser/privacy)

Last updated: (publish date)

Viper Browser is an iPhone app by Viper Foundation that opens TON Sites (.ton, .adnl and .bag addresses).

## What we collect
Nothing. Viper Browser has no account, no analytics, no crash reporting, no advertising and no tracking.

## What stays on your iPhone
- Open tabs, bookmarks and browsing history are stored only on your device, so they survive a restart. Delete history in Bookmarks & History > Clear History; delete everything by removing the app.
- Cookies, cache and other website data are kept in memory only and are erased when the app closes.

## What the network sees
In direct mode, the app talks directly to the TON network from your iPhone:
- it uses the public TON network configuration built into the app; only if the TON servers listed there no longer answer (an outdated version of the app) does it download a fresh copy from ton-blockchain.github.io (GitHub);
- it asks TON DNS (public TON lite servers) which server hosts the name you typed;
- it finds that server through the TON DHT and loads the page from it over TON's encrypted ADNL/RLDP transport.
These parties can see your IP address, as any internet service can. The site you open sees your requests, like any website. They are not operated by Viper Foundation, and we receive nothing from them.

The optional experimental Viper Proxy routes TON traffic through relays you configure. With two hops the first relay can see your IP and the second can see destinations. Sites see the second relay’s IP. A CDN can also see your IP. A shared operator or an observer comparing traffic patterns can link you to sites. Single-hop testing exposes your IP to the exit relay. See the [privacy limits](../docs/PROXY.md).

Ordinary web links (http/https outside TON) are never loaded inside the app; they open in Safari only after you confirm, and Safari's own privacy policy applies there.

## Children
The app can open any TON Site and is rated for adults (Unrestricted Web Access).

## Changes and contact
Changes are published on this page. Contact: https://t.me/viperfoundation
