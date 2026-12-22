# Viper Proxy

**Experimental and off by default.** Viper Proxy carries this browser's TON traffic.
Safari, other apps and ordinary device traffic stay outside it. There is no bundled
relay service. You need a trusted configuration and a restart.

## Enable it

1. Obtain a two-hop config and verify the relay public keys with their operators.
   For a simulator test, [run the nodes](../proxy/README.md) and create
   `proxy/run/tunnel.json`. The app reads JSON from the `viperProxyConfig` preference.
   There is no config editor in the app.
2. Run the Debug app once on a booted simulator, then quit it. From the repository root
   install the config and reopen the app.

   ```sh
   app=com.viper.experiments.viperbrowser
   xcrun simctl spawn booted defaults write "$app" viperProxyConfig -string "$(cat proxy/run/tunnel.json)"
   xcrun simctl launch booted "$app"
   ```

3. In **About Viper Browser → Network**, turn on **Viper Proxy**. Fully quit and
   relaunch. Check for “Connecting to TON via Viper Proxy…” and the relay icon in
   the address bar. The icon indicates the selected mode. A loaded page confirms
   connectivity. To return to direct mode, turn it off and relaunch.

With the toggle on, a missing or invalid config stops connection. A failed link
can trigger another configured relay transport. The client never silently switches
to direct TON access. Omitting ingress is an error unless the config explicitly
sets `one_hop: true`. That measurement mode exposes your IP to egress.

<img src="screenshots/proxy/01-settings-toggle.png" width="220" alt="Network toggle in About">
<img src="screenshots/proxy/02-proxy-on-connecting.png" width="220" alt="Connecting in proxy mode">

## Who sees what

![Phone, ingress, egress and TON network visibility](screenshots/proxy/who-sees-what.png)

| Observer | Two-hop view |
|---|---|
| Ingress | Client IP on a direct first link, egress address and traffic patterns. The TON destination stays inside the inner layer. |
| Egress | Ingress IP, TON DNS queries and destinations. The client's IP is absent from the relay protocol. |
| Site, DHT nodes and liteservers | Egress IP. Sites still see requests and whatever you submit. |
| ISP and optional CDN | The ISP sees the first connection. A CDN can see the client IP and front URL. Hostname lookups can reveal relay infrastructure to a resolver. |

The egress handles TON DNS. The browser sends DHT, site and storage traffic through
the tunnel and uses built-in bootstrap data. The site session remains encrypted
between browser and site. Accounts, cookies and fingerprints can still identify you.

**No anonymity claim.** Both prototype relays ran on one Mac under one operator,
who could link the client to a site. Separate operators are essential. Even then,
an observer can correlate timing and volume across both ends.

## Access and measurements

When configured, the client tries UDP → TLS on TCP 443 → WebSocket through an
HTTPS CDN. Attempts can overlap. The first working link wins and the client checks
for recovery. These alternatives can help on networks that block UDP. They cannot
guarantee access. In a local blocking simulation TLS alone failed all 25 active
probe trials while CDN succeeded in 25 of 25.

In the December 2026 prototype run across **five live sites**, each mode completed
**105/105 loads** in total. Direct and one-hop runs were controls. Two-hop UDP
used 1.56× the direct traffic and two-hop TLS used 1.60×. CDN was outside this
series. Latency across independent real-world relays on Wi-Fi or LTE remains
unmeasured. These historical results describe the test setup, not expected uptime.

<img src="screenshots/proxy/03-proxy-on-vipermessenger.png" width="220" alt="Viper Messenger through the proxy">
<img src="screenshots/proxy/04-proxy-off-vipermessenger.png" width="220" alt="Viper Messenger in direct mode">
<img src="screenshots/proxy/05-proxy-on-tls-utils.png" width="220" alt="utils.ton using the TLS link">
