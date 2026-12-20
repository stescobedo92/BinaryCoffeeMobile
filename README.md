# Binary Coffee Mobile

<p align="center">
  <img src="assets/images/app_icon.png" alt="Binary Coffee icon" width="112" />
</p>

Binary Coffee Mobile is a Flutter application for reading and interacting with
articles from [binarycoffee.dev](https://binarycoffee.dev). It uses the same
Binary Coffee GraphQL API as the website and runs on Android, iOS, macOS,
Windows, Linux, and the web.

The app is a technical reading client: the whole blog is available offline and
searchable, code is highlighted and easy to copy, and there are reading paths,
notes, text to speech, translation, a podcast player, and an editor for drafts.

## Screenshots

<p>
  <img src="docs/screenshots/home.png" alt="Home feed" width="220" />
  <img src="docs/screenshots/explore.png" alt="Article of the day and reading paths" width="220" />
  <img src="docs/screenshots/article-detail.png" alt="Article with highlighted code" width="220" />
</p>

<p>
  <img src="docs/screenshots/library.png" alt="Offline library" width="220" />
  <img src="docs/screenshots/podcast.png" alt="Podcast player" width="220" />
  <img src="docs/screenshots/launcher-icon.png" alt="Android launcher icon" width="220" />
</p>

## What It Does

**Read**

- Highlights code, detecting its language, and copies it with one tap.
- Opens links to other articles inside the app.
- Shows the outline of each article and resumes where you stopped.
- Keeps highlights and notes, and exports them as Markdown.
- Reads articles aloud with the voice of the system.
- Translates between Spanish and English on the device (Android and iOS) or in
  the browser (other platforms).

**Find**

- Downloads the whole blog and searches its full text, also offline.
- Filters by author and by several tags.
- Suggests an article of the day, articles published this week in other years,
  a random one, related articles, and reading paths such as "Docker from
  scratch". The paths live in `assets/data/reading_paths.json`.
- Sends a daily reminder (Android, iOS, macOS, Windows) and offers an Android
  home screen widget.

**Take part**

- Signs in with GitHub to like, comment, reply, and subscribe.
- Shows recent comments and tells when somebody answers where you commented.
- Writes drafts that are saved while you type, with tags, banner, and images,
  and stores them in the blog. Publishing is done from the website dashboard.
- Shows the statistics of all your articles.

**Listen**

- Plays the Espacio Binario podcast in the background, with speed control and
  skips, and resumes each episode.

The interface is available in English (default) and Spanish, with dark
(default) and light themes. The Android launcher icon follows the theme.

## Design

The UI follows the Binary Coffee identity and adapts it to mobile:

- Fira Code typography.
- Dark-first terminal/editorial layout.
- Binary Coffee green accents.
- Compact top and bottom navigation.
- Adaptive Android launcher icons for light and dark themes.
- Material 3 controls with platform-friendly behavior.

## Requirements

- Flutter 3.44.1, the version used by the workflows
- Dart SDK bundled with Flutter
- Android Studio or Android command line tools for Android builds
- Xcode and CocoaPods for macOS and iOS builds (iOS 15.5 or later)
- Linux: `clang make cmake ninja-build pkg-config libgtk-3-dev liblzma-dev
  libsecret-1-dev libmpv-dev`
- Windows: Visual Studio with the C++ desktop workload and C++ ATL, and
  [`nuget.exe`](https://www.nuget.org/downloads) in the `PATH`

Check your local setup with:

```bash
flutter doctor
```

## Installation

Clone the repository and install dependencies:

```bash
git clone <repository-url>
cd binary-coffee-mobile
flutter pub get
```

Run static analysis and tests:

```bash
flutter analyze
flutter test
```

Run the app on a connected device or emulator:

```bash
flutter run
```

Run on a specific Android emulator:

```bash
flutter devices
flutter run -d emulator-5554
```

## Android Emulator Notes

The app was tested with a Pixel emulator. If the emulator does not show a
software keyboard, enable it with:

```bash
adb shell settings put secure show_ime_with_hard_keyboard 1
```

The GitHub login opens inside an embedded WebView, so the emulator does not
need a Google account just to authenticate with GitHub.

## GitHub Authentication

Authentication uses the Binary Coffee dashboard GitHub provider flow:

- Android, iOS, and macOS open GitHub in an embedded WebView.
- Windows and Linux open the system browser, which returns the session token to
  a temporary address of the same computer (RFC 8252).
- The web version is redirected to GitHub and back.

Every sign in has a random address, and only the token that arrives there is
accepted. The token is kept in the secure storage of each system. On Linux
desktops without a keyring the session lasts until the app closes.

## Build Commands

Android APK and app bundle:

```bash
flutter build apk --release
flutter build appbundle --release
```

iOS (unsigned):

```bash
flutter build ios --release --no-codesign
```

Web:

```bash
flutter build web --release
```

macOS:

```bash
flutter build macos --release
```

Windows:

```bash
flutter build windows --release
```

Linux:

```bash
flutter build linux --release
bash linux/packaging/build-deb.sh
```

Desktop builds must be produced on their native operating system, and iOS
builds on macOS.

### Android Signing

Without a release key the build is signed with the debug key of the computer:
it can be installed, but not published, and it cannot update an app signed
elsewhere. Create a key once and keep it safe, because every future update
needs it:

```bash
keytool -genkey -v -keystore release.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias binarycoffee
```

Then write `android/key.properties`, which Git ignores:

```properties
storeFile=/path/to/release.jks
storePassword=...
keyAlias=binarycoffee
keyPassword=...
```

For GitHub Actions use the secrets `ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD`.

### iOS Signing

The workflow builds an unsigned `.ipa`. To install it on a device it must be
signed with an Apple Developer account.

### Web Links on Android

To open `https://binarycoffee.dev/post/...` in the app, the website must serve
`https://binarycoffee.dev/.well-known/assetlinks.json` as JSON, with the
SHA-256 fingerprint of the release key (`keytool -list -v -keystore
release.jks`):

```json
[
  {
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "dev.binarycoffee.binary_coffee_mobile",
      "sha256_cert_fingerprints": ["AA:BB:..."]
    }
  }
]
```

### macOS Gatekeeper

The macOS release artifact must be signed with an Apple Developer ID
certificate and notarized by Apple. If the signing secrets are not configured,
the workflow still produces a development DMG, but macOS Gatekeeper can show
`"Binary Coffee" Not Opened` after download.

For local testing of an unsigned development build, copy the app to
`/Applications` and remove the quarantine attribute:

```bash
sudo xattr -dr com.apple.quarantine "/Applications/Binary Coffee.app"
open "/Applications/Binary Coffee.app"
```

For public distribution, configure these GitHub Actions secrets:

- `MACOS_CERTIFICATE_BASE64`
- `MACOS_CERTIFICATE_PASSWORD`
- `MACOS_KEYCHAIN_PASSWORD`
- `APPLE_ID`
- `APPLE_APP_SPECIFIC_PASSWORD`
- `APPLE_TEAM_ID`

## Release Artifacts

GitHub Actions workflows are configured to build and package:

- Android `.apk` (universal and arm64) and `.aab`
- iOS `.ipa` (unsigned)
- macOS `.dmg`
- Windows `.zip` with the `.exe`
- Linux `.deb`
- Web `.zip`

Release workflows publish artifacts when a version tag is pushed.

## Project Structure

```text
lib/
  main.dart                  Entry point
  src/api/                   GraphQL API client
  src/content/               Markdown, code languages, translation of articles
  src/models/                Articles, drafts, comments, session
  src/services/              Platform features: audio, voice, reminders, login
  src/state/                 App state and local persistence
  src/ui/                    Screens and widgets

assets/data/                 Reading paths
assets/fonts/                Fira Code fonts
assets/images/               App icon, logo, fallback imagery

android/ ios/ macos/ windows/ linux/ web/
                             Platform runners and packaging
```

## Useful Development Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d emulator-5554
flutter build apk --debug
```

## Notes

- The app defaults to English, but users can switch to Spanish from the `EN/ES`
  button in the top bar.
- The default theme is dark.
- The text of every article is available offline. Images are stored when an
  article is opened.
- Likes are synchronised with the server when signing in and when the app
  starts.
- `flutter_local_notifications` stays on version 22 until the project moves to
  Android SDK 37, and `google_mlkit_translation` on 0.15, the last one built on
  the official CocoaPods of Google.
