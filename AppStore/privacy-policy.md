# Viper Browser Privacy Policy (draft for https://viperfoundation.io/browser/privacy)

Last updated: (publish date)

Viper Browser is an iPhone app by Viper Foundation that opens TON Sites (.ton, .adnl and .bag addresses).

## What we collect
Nothing. Viper Browser has no account, no analytics, no crash reporting, no advertising and no tracking. Viper Foundation runs no server that the app talks to.

## What stays on your iPhone
- Open tabs, bookmarks and browsing history are stored only on your device, so they survive a restart. Delete history in Bookmarks & History > Clear History; delete everything by removing the app.
- Cookies, cache and other website data are kept in memory only and are erased when the app closes.

## What the network sees
To open a site, the app talks directly to the TON network from your iPhone:
- it downloads the public TON network configuration from ton-blockchain.github.io (GitHub);
- it asks TON DNS (public TON lite servers) which server hosts the name you typed;
- it finds that server through the TON DHT and loads the page from it over TON's encrypted ADNL/RLDP transport.
These parties can see your IP address, as any internet service can. The site you open sees your requests, like any website. They are not operated by Viper Foundation, and we receive nothing from them.

Ordinary web links (http/https outside TON) are never loaded inside the app; they open in Safari only after you confirm, and Safari's own privacy policy applies there.

## Children
The app can open any TON Site and is rated for adults (Unrestricted Web Access).

## Changes and contact
Changes are published on this page. Contact: https://t.me/viperfoundation
