# Releasing PanScience Hub to Google Play and the App Store

Everything you need is in this repo:

| What | Where |
|---|---|
| Android App Bundle (signed, ready to upload) | `build/app/outputs/bundle/release/app-release.aab` |
| iOS archive (ready to distribute from Xcode) | `build/ios/archive/Runner.xcarchive` |
| Android upload key + passwords | `android/app/upload-keystore.jks`, `android/key.properties` |
| Screenshots, iPhone 6.9" (1320×2868) | `store/screenshots/ios-6.9/` |
| Screenshots, Android phone (1080×1920) | `store/screenshots/android-phone/` |
| Screenshots, Android 7" tablet (1920×1200) | `store/screenshots/android-tablet-7/` |
| Screenshots, Android 10" tablet (2560×1600) | `store/screenshots/android-tablet-10/` |
| Play icon 512 / feature graphic 1024×500 | `store/graphics/` |
| App Store icon 1024 (already inside the build too) | `store/graphics/app-store-icon-1024.png` |
| Store texts (name, descriptions, keywords) | `store/listing.md` |
| Privacy policy page | `store/privacy-policy.html` |

---

## 0. Before you start (do these first)

1. **Back up the Android upload key.** Copy `android/app/upload-keystore.jks` and
   `android/key.properties` to your password manager or a secure drive. Without
   them you cannot publish updates. Both files are git-ignored on purpose.
2. **Publish the privacy policy.** Fill in the contact email in
   `store/privacy-policy.html`, then host it at a public URL (for example
   `https://panscience.ai/hub/privacy`). Both stores reject apps without one.
3. **Create a demo reviewer account** in OwnTasks and OwnHRMS (email + password,
   with some sample data). Apple and Google both need to sign in to review the app.
   It must work with email/password, not Google/Microsoft sign-in.
4. **Check the screenshots.** They were taken from a real workspace and show
   real names (employees, a client project). Replace them with screenshots from
   the demo account if you don't want those public. Keep the same sizes.

---

## Part A — Google Play (Android)

### A1. Create the app
1. Go to <https://play.google.com/console>, choose your organisation's
   developer account (pay the one-time $25 if you don't have one), then **Create app**.
2. App name **PanScience Hub**, default language English, **App**, **Free**.
   Accept the declarations and click **Create app**.

### A2. Set up the store listing
**Grow users → Store presence → Main store listing**:
- Short and full description: copy them from `store/listing.md`.
- App icon: `store/graphics/play-icon-512.png`.
- Feature graphic: `store/graphics/play-feature-graphic-1024x500.png`.
- Phone screenshots: all six images in `store/screenshots/android-phone/`.
- 7-inch tablet screenshots: `store/screenshots/android-tablet-7/`.
- 10-inch tablet screenshots: `store/screenshots/android-tablet-10/`.
- Click **Save**.

### A3. Complete "App content"
Under **Policy and programs → App content**, finish every item:
- **Privacy policy**: your hosted URL.
- **App access**: "All or some functionality is restricted", then add the demo
  account's email and password and a note: "Sign in with email/password on the
  OwnTasks or OwnHRMS login screen."
- **Ads**: No.
- **Content rating**: fill in the questionnaire (category *Utility, Productivity,
  Communication*; answer No to violence etc.). You'll get Everyone/3+.
- **Target audience**: 18 and over.
- **Data safety**:
  - Data collected: Yes. Declare what OwnTasks/OwnHRMS/OwnChat collect through the
    app: *Personal info* (name, email, user IDs), *Messages* (OwnChat), *Files
    and docs* (uploads), *App activity* (in-app actions). Purpose: *App
    functionality, Account management*. Shared with third parties: No.
  - Encrypted in transit: Yes.
  - Users can request deletion: Yes (through their administrator or your email).
- **Government apps / Financial features / Health**: No.
- **Category**: Business. Fill in the contact details email (and optionally a website).

### A4. Upload the build
1. **Test and release → Production → Create new release**.
2. When asked about **Play App Signing**, accept *Use Google-generated key*.
   Your `upload-keystore.jks` stays your *upload* key.
3. Upload `build/app/outputs/bundle/release/app-release.aab`.
4. Release name `1.0.0 (1)`, release notes: "First release of PanScience Hub."
5. **Next → Save → Send for review**. Choose the countries first
   (**Production → Countries/regions**, e.g. India or all countries).

> **New developer account?** Personal accounts created after Nov 2023 must run a
> *closed test* with 12+ testers for 14 days before Production unlocks.
> Organisation accounts are exempt. If you're asked, publish to **Closed testing**
> first with the same .aab.

Review usually takes 1–7 days. You'll get an email when it's live.

---

## Part B — Apple App Store (iOS)

### B1. Create the app record
1. Go to <https://appstoreconnect.apple.com> → **Apps → + → New App**.
2. Platform **iOS**, name **PanScience Hub**, primary language English (U.S. or
   India), bundle ID **ai.panscience.panscienceHub** (Xcode already registered it
   when you ran the app on the iPhone; if it's missing, create it under
   developer.apple.com → Identifiers), SKU `panscience-hub`, User access: Full.

### B2. Upload the build from Xcode
1. Open the archive: `open build/ios/archive/Runner.xcarchive`
   (Xcode → Organizer opens with it selected).
2. Click **Distribute App → App Store Connect → Distribute**.
   Keep "Automatically manage signing". Xcode creates the *iOS Distribution*
   certificate and App Store profile with your Admin account.
3. Wait for "Upload successful". The build appears in App Store Connect →
   your app → **TestFlight** after 5–30 minutes of processing.
   Export compliance is already answered in the app (no non-exempt encryption).

> To rebuild later, run `flutter build ipa` in this folder, then repeat B2 with the new
> archive. Raise `version:` in `pubspec.yaml` (e.g. `1.0.1+2`) for every new upload.

### B3. Fill in the App Store page
In App Store Connect → your app → **iOS App 1.0 Prepare for Submission**:
- **Screenshots**: the *6.9" Display* slot ← all images in
  `store/screenshots/ios-6.9/`. (The app is iPhone-only, so no iPad screenshots are needed.)
- Promotional text, description, keywords, support URL, marketing URL: copy them from
  `store/listing.md`.
- **Build**: click **+** and choose the build uploaded in B2.
- **App Review Information**: demo account email + password, contact details, and
  these notes:

  > PanScience Hub is the official companion app for employees of PanScience
  > Innovations workspaces. It provides native navigation, an app switcher,
  > persistent sign-in and phone-optimised layouts for our OwnChat, OwnTasks and
  > OwnHRMS services.
  > Accounts are created by the organisation's administrator (no public sign-up),
  > so account deletion is handled by the administrator. Google/Microsoft sign-in
  > are the customers' existing work identity providers (Guideline 4.8 exemption
  > for business apps using the company's own sign-in).
  > Demo login: use the email/password above on the OwnTasks or OwnHRMS screen.

- **App Privacy** (left menu): Data collection: Yes. Contact info (name, email),
  User content (messages, files, other), Identifiers (user ID). All *Linked to
  user*, purpose *App functionality*. *Not used for tracking*.
  Privacy policy URL: your hosted URL.
- **Age rating**: answer None to everything, which gives 4+.
- **Pricing and Availability**: Free, choose the countries.

### B4. Submit
Click **Add for Review → Submit to App Review**. Review usually takes 24–48 hours.

> **Heads-up on Guideline 4.2 (minimum functionality).** Apple sometimes rejects
> apps that mostly show websites. The hub has real native features (switcher,
> persistent sessions, native navigation), and the notes above
> explain them. If Apple still objects, the usual fix for an employee-only app is
> **Unlisted App distribution** (request it at
> developer.apple.com/contact/request/unlisted-app) or **Custom App** via Apple
> Business Manager. Both use the same build.

---

## Updating the app later
1. Change the code, then raise the version in `pubspec.yaml`
   (`1.0.0+1` → `1.0.1+2`; the number after `+` must always go up).
2. Android: `flutter build appbundle --release`, then upload a new release in Play Console.
3. iOS: `flutter build ipa`, then use Organizer → Distribute (B2), pick the new build
   in App Store Connect and submit.

## OwnChat
OwnChat opens inside the hub (chat.panscience.ai), like OwnTasks and OwnHRMS,
even when the OwnChat app is installed. To hand off to the installed app
instead, restore `androidPackage` and `iosUrlScheme` for OwnChat in
`lib/config.dart`; once OwnChat is in the stores, also set `appStoreLink` and
`playStoreLink` there so a "Get it on the App Store / Google Play" button shows
when the app isn't installed. If you do this, update the reviewer notes above
and section 4 of `privacy-policy.html` to mention the hand-off again.
