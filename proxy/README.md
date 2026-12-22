# Running Viper Proxy relays

This directory contains the MIT-licensed relay source and tests from Viper Foundation’s
[Viper Proxy at `6f1b8a0db92e`](https://github.com/viperfoundation/viper-proxy/tree/6f1b8a0db92e042c144ac614ec2e5e99817d44fd). The browser pins that same public revision in
[`tonproxy/go.mod`](../tonproxy/go.mod). Changes here affect local node builds only.

**Ingress and egress must be different operators** for the privacy model to work.
Use separate administration, credentials, hosting and logs. A two-process test on one
computer checks connectivity only. The prototype has no independent audit or protection
against timing and volume correlation. See [the browser guide](../docs/PROXY.md).

## Local two-hop test

Use Go 1.26.11 or later. From this directory, build the binaries and run the egress first.

```sh
umask 077
mkdir -p run
go test ./...
go build -o run/ ./cmd/...
./run/egress -listen 127.0.0.1:9100 -key run/egress.key
```

The egress needs outbound HTTPS for the default public TON configuration, TCP to
liteservers for TON DNS and UDP to TON peers. Use `-config /path/to/global.config.json`
with a trusted local copy to skip the HTTPS fetch. Wait for the public key in the log.
In another terminal in this directory, start the ingress.

```sh
umask 077
./run/ingress -listen 127.0.0.1:9000 -key run/ingress.key -egress 127.0.0.1:9100
```

Each process generates its own X25519 private key if missing. Keep the files private.
Copy only the two **public** hex values into `run/tunnel.json`, replacing the placeholders.

```json
{
  "ingresses": [{"udp":"127.0.0.1:9000","key":"INGRESS_PUBLIC_HEX"}],
  "egress":"127.0.0.1:9100",
  "egress_key":"EGRESS_PUBLIC_HEX"
}
```

Check the link with `./run/vp-probe -config run/tunnel.json -net lab`.
Follow [simulator setup](../docs/PROXY.md#enable-it) to use the same file in the app.
A physical phone's loopback address points to the phone itself.

## Separate hosts and fallback links

- Bind each listener to its own reachable interface. Allow UDP 9000 from clients
  to ingress and UDP 9100 from approved ingress addresses to egress. Set
  `-egress` to a comma-separated allowlist of numeric IP:port pairs. The client's
  `egress` must match a pair exactly. Restrict access with a firewall, limit traffic
  and monitor abuse. The egress forwards UDP to public destinations, so keep it
  closed to arbitrary clients. Avoid debug and access logs containing addresses.
- For TLS add `-tls :443 -cover cover.example:443` on ingress. Use an authorized
  reachable cover server. Set `tls` to the ingress host and TCP port and `cover` to
  the cover hostname in the same ingress entry. Unauthenticated connections are
  forwarded to the cover server. Give the process only the privileges needed to bind.
- For CDN add `-cdn 127.0.0.1:8080 -cdn-path "$VP_PATH"`, where
  `VP_PATH="/assets/$(openssl rand -hex 24)"` is generated once per deployment.
  Put a WebSocket-capable HTTPS reverse proxy or CDN in front of the plain HTTP
  origin. Keep the origin private, disable caching and path logging, and set the
  entry's `cdn` to the full HTTPS URL including that path. Use separate endpoints
  for TLS and the HTTPS front if both need port 443. Optional `-cdn-site` serves
  a static directory on other paths. Keep keys outside that directory.

## Sign an entry list

On a trusted publisher machine, create a separate Ed25519 key and sign the list.
The example reads the ingress entries from the local config and requires jq.

```sh
umask 077
./run/vplist -key run/list.key -pub
jq '{version:1, ingresses:.ingresses}' run/tunnel.json > run/list.json
./run/vplist -key run/list.key -ttl 720h < run/list.json > run/signed.json
```

Distribute the printed public key over an authenticated channel as `list_key`.
Replace `ingresses` in the client config with `signed_list`, the single-line
base64 encoding of the entire signed JSON file. Keep the egress address and
public key. The client checks the signature and expiry. Renew before expiry and
distribute updated configs manually. Never distribute the publisher seed.
