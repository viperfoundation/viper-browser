# Changelog

## Unreleased · viper-proxy

- Added an optional two-relay TON transport, signed entry lists, UDP, TLS and CDN
  fallback links, and [operator instructions](proxy/README.md). One hop requires explicit opt-in.
- Pinned the browser client to the public Viper Proxy commit `6f1b8a0db92e`.
- Isolated ordinary tabs, protected saved browsing state, disabled WebRTC and added a JavaScript switch.
- Removed identifying proxy headers, blocked nested CONNECT and bundled TON bootstrap data.
- Added Swift privacy and configuration tests and macOS socket confinement tests for both Go modules.
- Documented [proxy setup, screenshots, measurements and privacy limits](docs/PROXY.md).
