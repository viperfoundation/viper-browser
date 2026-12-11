# Create the app record (owner, 1 minute)

The ASC API key cannot create apps (`POST /v1/apps` -> 403 "apps does not allow CREATE"), so this one step is manual.

Bundle id `com.viper.browser` is already registered (team QG7K2G7RJM, id 63TSLB5237, no capabilities beyond Apple's default).

App Store Connect -> Apps -> + -> New App:

| Field | Value |
|---|---|
| Platforms | iOS |
| Name | Viper Browser (if "already in use": Viper Browser for TON) |
| Primary Language | English (U.S.) |
| Bundle ID | com.viper.browser - Viper Browser |
| SKU | viper-browser-ios |
| User Access | Full Access |

After it exists, tell Claude: the build upload, internal TestFlight, metadata (EN + RU), screenshots, category, age rating, App Privacy and review notes can then be done with the API key.
Still needs the owner after that: approve publishing the privacy policy page (AppStore/privacy-policy.md -> https://viperfoundation.io/browser/privacy, public repo), and the final Submit for Review.

Ready for upload (2026-12-11): signed Release archive 1.0 (1), com.viper.browser, team QG7K2G7RJM at
/tmp/ViperBrowser-1-signed.xcarchive (scratchpad: may be cleared; re-archive with CHECKLIST.md if gone).
Once the record exists: the `xcodebuild -exportArchive` command from CHECKLIST.md with that -archivePath (no ASC key flags).

## Done 2026-12-11 (app id 6846128379, "Viper Browser")
Build 1.0 (1) uploaded, VALID, encryption answered NO, attached to version 1.0; internal group "01" (all builds) with the Viper Messenger internal tester: IN_BETA_TESTING.
Filled by API: EN+RU name/subtitle/description/keywords/promo/support+marketing URL, copyright, Utilities + Productivity, age rating (Unrestricted Web Access only), review notes + contact (copied from Viper Messenger), screenshots 6.9 + 6.5 for EN and RU.
Owner, in the web UI: App Privacy "Data Not Collected" (no public API), Content Rights, Pricing Free + availability, privacy policy URL after the page is published, then Submit.
