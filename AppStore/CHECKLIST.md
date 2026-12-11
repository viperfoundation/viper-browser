# Viper Browser 1.0 (1) - App Store checklist

Proposed bundle id: `com.viper.browser` (follows Viper Messenger's `com.viper.mobile`; Release config).
Debug keeps `com.viper.experiments.viperbrowser`, so the TEST build and the store build can sit side by side.
Team QG7K2G7RJM. Version 1.0, build 1. iOS 17.0+ (WKWebsiteDataStore.proxyConfigurations and @Observable need 17). iPhone only.

## Done locally

- [x] Release config: bundle id com.viper.browser, display name "Viper Browser", 1.0 (1), LSApplicationCategoryType utilities, dSYMs on.
- [x] Debug-only UI behind `#if DEBUG`: TEST badge, "Debug build" line in About, screenshot hook (`-vbScreen`). Release has none of them.
- [x] Features for 4.2: tabs (grid switcher with snapshots, close, count badge, new tab, target=_blank and window.open open a tab), long-press link menu (Open in New Tab / Copy Link / Share), start page (favourites, bookmarks, recent), bookmarks, history (clearable), progress bar, pull to refresh, share sheet, swipe back/forward, tonsite:// URL scheme (opens in a new tab). Tabs, bookmarks, history persist (UserDefaults).
- [x] URLs shown as `vipermessenger.ton` / `host/path`; Copy Link and Share give `tonsite://host/path`. Formatter unit tests: Tests/TonURLTests.swift, 7 tests / 13 cases passed (xcodebuild test, iPhone 17 Pro Max simulator).
- [x] LICENCE BLOCKER FIXED: tonutils-proxy v1.8.3 linked `github.com/ton-blockchain/adnl-tunnel` (GPL-3.0, incompatible with App Store distribution) plus ton-payment-network. The proxy package (MIT) is now a local copy in `tonproxy/tonsite/` with the tunnel code removed (we never used it: tunCfg was nil). `go list -deps` and `strings libvbproxy.a` show 0 adnl-tunnel / ton-payment-network. Every linked module is now MIT, BSD-3 or Apache-2.0.
- [x] Licences screen: About > Open-Source Licences shows App/Licenses.txt (full texts: tonutils-proxy, tonutils-go v1.15.5, tonutils-storage v1.3.1, raptorq, zerolog, pterm, ... , Go standard library). Regenerate with the loop in this file's "Licences" section after any go.mod change.
- [x] About screen: what TON Sites are, privacy statement, version, licences.
- [x] App/PrivacyInfo.xcprivacy: tracking NO, collected data none; UserDefaults CA92.1, FileTimestamp C617.1 (Go stat/fstat/fstatat/lstat), SystemBootTime 35F9.1 (Go mach_absolute_time/sysctl). No disk-space API in Swift or the Go lib.
- [x] Info.plist: ITSAppUsesNonExemptEncryption = NO (same answer as Viper Messenger), ATS NSAllowsArbitraryLoadsInWebContent (TON Sites are http:// inside the encrypted ADNL transport), CFBundleURLTypes tonsite.
- [x] Review risk table: review-risks.md (GPL blocker found and fixed; others low/medium).
- [x] Metadata EN + RU: metadata-en.md, metadata-ru.md (lengths checked). Review notes: review-notes.md. Privacy policy draft: privacy-policy.md.
- [x] Screenshots: screenshots/6.9/ (1320x2868) and screenshots/6.5/ (1284x2778).
- [x] Release archive builds locally (unsigned, see "Archive proof").
- [x] App icon: AppIcon-1024.png (Design/v2/concept-1-portal-globe.png, 1024x1024, no alpha) in App/Assets.xcassets/AppIcon.appiconset; also shown in About.

## App icon (done; to replace it later)

1. Take the final 1024x1024 PNG, sRGB, no alpha, no rounded corners: `sips -g hasAlpha Design/<icon>.png` must say `no`.
2. `cp Design/<icon>.png App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`
3. In `App/Assets.xcassets/AppIcon.appiconset/Contents.json` add `"filename" : "AppIcon-1024.png",` to the single image entry (idiom universal, platform ios, size 1024x1024). Optional dark/tinted variants: add two more entries with `"appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ]` / `"tinted"`.
4. `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` is already set in both configs. Archive again; upload fails without the icon (missing 1024 icon).

## Needs the owner (nothing below was done)

1. Register the bundle id `com.viper.browser` (developer portal, or let Xcode do it with -allowProvisioningUpdates at archive time). No capabilities needed.
2. Create the app record in App Store Connect: platform iOS, name "Viper Browser" (check it is free), primary language English (U.S.), bundle id com.viper.browser, SKU e.g. `viper-browser-ios`, full access.
3. Publish the privacy policy (privacy-policy.md) at https://viperfoundation.io/browser/privacy. The current /privacy names only Viper Messenger, so it cannot be used as is. Optionally a support page with a contact line.
4. App Privacy: "Data Not Collected". Privacy Policy URL as above.
5. Age rating questionnaire: Unrestricted Web Access = Yes, everything else None/No (gives 18+).
6. Pricing: Free (suggested). Territories: owner's call; consider leaving out regions where TON-related apps are restricted.
7. Export compliance: answered in the binary (NO). If Apple asks, the reasoning is in review-notes.md. Confirm this matches how you file for Viper Messenger.
8. Fill metadata, screenshots, review notes (no contact sign-in needed), contact info, copyright "2026 Viper Foundation", category Utilities.
9. Territories: owner's call (see review-risks.md).
10. Upload and submit (commands below).

## Upload commands (run only after approval)

```bash
pgrep -fl 'xcodebuild|mlx_lm'   # nothing heavy alongside
cd ~/Desktop/viper/viper-apple/Experiments/ViperBrowser

nice -n 10 xcodebuild archive \
  -project ViperBrowser.xcodeproj -scheme ViperBrowser \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath /tmp/ViperBrowser-1.xcarchive \
  -allowProvisioningUpdates \
  -authenticationKeyPath ~/.appstoreconnect/private_keys/AuthKey_33N274DB3K.p8 \
  -authenticationKeyID 33N274DB3K \
  -authenticationKeyIssuerID 0697738c-3705-4a4c-a1d5-97daa7afc055

# Export + upload: NO ASC key flags here (they force cloud signing and fail); Xcode's Apple ID signs.
xcodebuild -exportArchive \
  -archivePath /tmp/ViperBrowser-1.xcarchive \
  -exportOptionsPlist AppStore/ExportOptions.plist \
  -exportPath /tmp/ViperBrowser-1-export \
  -allowProvisioningUpdates
```

Then check `errors`/`warnings` in the export's `xcdistributionlogs/ContentDelivery.log`, wait for VALID, attach build 1 to version 1.0 and submit. The fastlane lanes in ~/.appstoreconnect are wired to Viper Messenger's app id; do not use them for this app without changing the app identifier.
Next builds: bump CURRENT_PROJECT_VERSION in both target configs of project.pbxproj.

## Licences regeneration

```bash
cd tonproxy && PATH=~/sdk/go/bin:$PATH GOOS=ios GOARCH=arm64 CGO_ENABLED=1 \
  go list -deps -f '{{with .Module}}{{.Path}}@{{.Version}}{{end}}' . | sort -u
```
Each module's LICENSE text goes into App/Licenses.txt (the file was generated from exactly this list). Any GPL/LGPL/AGPL module is a blocker.

## Rebuild the Go library

`zsh build-proxy.sh` (needs ~/sdk/go), then `cd tonproxy && go test -run TestClassify .`

## Archive proof (2026-12-11)

```bash
nice -n 10 xcodebuild archive -project ViperBrowser.xcodeproj -scheme ViperBrowser -configuration Release \
  -destination 'generic/platform=iOS' -archivePath /tmp/ViperBrowser-1.xcarchive \
  -derivedDataPath /tmp/dd-vbrowser CODE_SIGNING_ALLOWED=NO
```
ARCHIVE SUCCEEDED. Archived Info.plist: com.viper.browser, "Viper Browser", 1.0 (1), MinimumOSVersion 17.0, ITSAppUsesNonExemptEncryption false; PrivacyInfo.xcprivacy and Licenses.txt in the bundle; dSYM present; 0 "vbScreen" (Debug hook) and 0 adnl-tunnel strings in the binary. Unsigned on purpose: signing would need the bundle id registered.
Live check of the GPL-free proxy on the Mac: `cd tonproxy && VB_LIVE=1 go test -run Live -v` (vipermessenger.ton and utils.ton 200, clearnet CONNECT refused 403).

## Screenshots

screenshots/6.9/ (1320x2868, iPhone 17 Pro Max simulator, dark mode, 9:41 status bar) and screenshots/6.5/ (1284x2778, scaled from the same captures and cropped 6 px top/bottom):
01 vipermessenger.ton, 02 vipermessenger.ton/blog, 03 typing a name over the start page (favourites, recent), 04 tab grid, 05 About with the app icon. screenshots/home-icon.png (home screen with the icon) is for checking only, not for App Store Connect.
Retake: Debug build, `xcrun simctl launch <sim> com.viper.experiments.viperbrowser -vbScreen "wait:45;open:vipermessenger.ton/blog/;wait:50;tabs"` (steps: open:, wait:, tabs, about, library, type:). The hook hides the TEST badge; it does not exist in Release.
