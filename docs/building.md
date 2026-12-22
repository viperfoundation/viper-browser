# Building and testing

## Requirements

- macOS with **Xcode 26** (the project targets iOS 17.0 and later, iPhone only)
- **Go 1.26.11** or newer (`tonproxy/go.mod`). `build-proxy.sh` puts `~/sdk/go/bin` first
  on `PATH`; with Go installed elsewhere, it uses the `go` on your `PATH`.

## 1. Build the Go library

```sh
./build-proxy.sh
```

This builds `tonproxy` as a static C archive for the device and the arm64 simulator:

```
lib/iphoneos/libvbproxy.a
lib/iphonesimulator/libvbproxy.a
```

`lib/` is git-ignored. Run the script again whenever you change Go code. Xcode links
`lib/$(PLATFORM_NAME)/libvbproxy.a` through `OTHER_LDFLAGS` and sees the exports through
`App/Bridge.h`.

## 2. Build and run the app

```sh
open ViperBrowser.xcodeproj
```

Pick the **ViperBrowser** scheme and a simulator, then Run. The first connection to TON
takes about 10–30 seconds ("Connecting to TON…"), after which the start tab loads
`vipermessenger.ton`.

Debug and Release differ:

| | Debug | Release |
|---|---|---|
| Bundle id | `com.viper.experiments.viperbrowser` | `com.viper.browser` |
| Extras | orange **TEST** badge, "Debug build" in About, `-vbScreen` screenshot hook | none |

To sign for a device or for the App Store with your own account, change
`DEVELOPMENT_TEAM` and the bundle ids in the project (and add `teamID` in
`AppStore/ExportOptions.plist`).

## Tests

Swift (URL rules, privacy, tab isolation and proxy settings), on a simulator:

```sh
nice -n 19 xcodebuild test -project ViperBrowser.xcodeproj -scheme ViperBrowser \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' CODE_SIGNING_ALLOWED=NO
```

Go:

```sh
(cd proxy && go test ./...)
cd tonproxy
go test ./...                 # offline tests
VB_LIVE=1 go test -run TestLive -v .   # starts the real proxy and loads a live TON Site
```

The browser downloads [Viper Proxy at `6f1b8a0db92e`](https://github.com/viperfoundation/viper-proxy/tree/6f1b8a0db92e042c144ac614ec2e5e99817d44fd) through Go modules.
The `proxy/` directory contains the same relay sources for local testing.
See [Viper Proxy](PROXY.md) for simulator setup.
