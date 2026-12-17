# Building and testing

## Requirements

- macOS with **Xcode 26** (the project targets iOS 17.0 and later, iPhone only)
- **Go 1.26.11** or newer (`tonproxy/go.mod`). `build-proxy.sh` puts `~/sdk/go/bin` first
  on `PATH`; with Go installed elsewhere, it uses the `go` on your `PATH`.

## 1. Build the Go library

```sh
./build-proxy.sh
```

This builds `tonproxy` as a static C archive for the device, the arm64 simulator and Mac Catalyst:

```
lib/iphoneos/libvbproxy.a
lib/iphonesimulator/libvbproxy.a
lib/macosx/libvbproxy.a          # Mac Catalyst, arm64 + x86_64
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
`DEVELOPMENT_TEAM` and the bundle ids in the project (and `teamID` in
`AppStore/ExportOptions.plist`).

## Tests

Swift (URL rules), on a simulator:

```sh
xcodebuild test -project ViperBrowser.xcodeproj -scheme ViperBrowser \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max'
```

Go:

```sh
cd tonproxy
go test ./...                 # offline tests
VB_LIVE=1 go test -run TestLive -v .   # starts the real proxy and loads a live TON Site
```

## App Store screenshots

Debug builds accept a launch argument that drives the UI, for example:

```
-vbScreen "open:vipermessenger.ton;wait:30;tabs"
```

Steps are separated by `;`: `open:<names>` (comma-separated), `wait:<seconds>`, `tabs`,
`about`, `library`, `type:<text>`. While it runs, the TEST badge is hidden. The published set
is in `AppStore/screenshots/` (6.9" 1320×2868 and 6.5" 1284×2778, dark mode).

## Release

`AppStore/CHECKLIST.md` lists the release steps and the store metadata files
(`metadata-en.md`, `metadata-ru.md`, `review-notes.md`, `privacy-policy.md`). When you add or
upgrade a Go module, regenerate `App/Licenses.txt` so the in-app licence list stays complete.
