# CreatorLENS Signing, Build & Release Guide

## 1. Android Release Build (Windows / macOS / Linux)

1. Generate an upload keystore (do **not** commit `.jks` / `key.properties` to git):
   ```powershell
   keytool -genkey -v -keystore android/upload-keystore.jks -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Create `android/key.properties`:
   ```properties
   storePassword=<YOUR_STORE_PASS>
   keyPassword=<YOUR_KEY_PASS>
   keyAlias=upload
   storeFile=../upload-keystore.jks
   ```
3. Configure `signingConfigs.release` in `android/app/build.gradle.kts` to read `key.properties` when present (keeps debug signing as fallback for CI verification).
4. Build APK / App Bundle:
   ```powershell
   flutter build apk --release
   flutter build appbundle --release
   ```

## 2. iOS Commands to Run on macOS

Because iOS compilation requires macOS + Xcode:
1. Pull repo onto a Mac with Xcode 15+ and CocoaPods/Flutter installed.
2. Regenerate platform pods & run analyzer/tests:
   ```bash
   flutter pub get
   flutter analyze
   flutter test
   ```
3. Build and archive for iOS:
   ```bash
   open ios/Runner.xcworkspace
   # Select your Apple Developer Team in Signing & Capabilities, then build on a physical iPhone
   flutter build ios --release --no-codesign   # CI / unsigned verification
   flutter build ipa --release                 # Signed App Store archive
   ```
4. Execute physical iPhone QA checks in `docs/DEVICE_TEST_PLAN.md` Section 10 and update `docs/STATUS.md`.
