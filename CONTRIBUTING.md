# Contributing

Thanks for helping with Viper Browser.

## Before you start

- For anything larger than a small fix, open an issue first so we can agree on the approach.
- Read [docs/architecture.md](docs/architecture.md); it explains how the Swift app and the Go
  library fit together.

## Making a change

1. Fork the repository and create a branch from `main`.
2. Build with [docs/building.md](docs/building.md). After changing Go code, run
   `./build-proxy.sh` again.
3. Add or update tests where it makes sense: `Tests/` for Swift, `tonproxy/*_test.go` for Go.
4. Run the tests and try the change on a simulator.
5. Open a pull request that says what changed, why, and how you tested it. Screenshots help
   for UI changes.

## Ground rules

- **TON only.** The browser must never load clearnet pages inside the app. Keep the checks in
  `Tab.webView(_:decidePolicyFor:)` and in the CONNECT front (`tonproxy/main.go`) intact.
- **No data collection.** No analytics, no trackers, no new network endpoints without
  discussion. Update `App/PrivacyInfo.xcprivacy` if you use a required-reason API.
- **Licences.** Only add dependencies under licences compatible with App Store distribution
  (MIT, BSD, Apache 2.0, …). No GPL or AGPL code. Update `App/Licenses.txt` when you add or
  upgrade a Go module.
- Keep the code style of the file you are editing. Swift: SwiftUI with `@Observable`. Go:
  `gofmt`.

## Reporting bugs

Open an issue with the iOS version, the device or simulator, the `.ton` address and what you
saw. For security problems, follow [SECURITY.md](SECURITY.md) instead of opening a public
issue.
