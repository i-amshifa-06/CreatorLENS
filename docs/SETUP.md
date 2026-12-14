# CreatorLENS Setup & Build Instructions

## 1. Prerequisites

- **Flutter:** `3.47.7` (stable) or newer (`flutter doctor -v` clean for Android)
- **Java:** JDK 17 (Temurin 17 verified on Windows host)
- **Android SDK:** `minSdk 29`, `targetSdk 35`, `compileSdk 36`, build-tools `35.0.0`, NDK `28.2.13676358`
- **iOS (macOS only):** macOS with Xcode 15+, iOS 16.0+ SDK, CocoaPods / SwiftPM, physical iPhone for camera validation

## 2. Common Commands (Windows / macOS / Linux)

```bash
# 1. Install Dart/Flutter dependencies
flutter pub get

# 2. Generate Drift & Pigeon code (once schemas/pigeons are added in Phase 2+)
dart run build_runner build --delete-conflicting-outputs
dart run pigeon --input pigeons/camera_api.dart

# 3. Static analysis & automated tests
flutter analyze
flutter test

# 4. Build Android Debug APK
flutter build apk --debug
```

## 3. Android Real-Device Installation

```bash
adb devices -l
flutter run -d <android-device-id>
```

For release builds (Phase 12): see signing instructions to be added in `docs/SETUP.md`.

## 4. iOS Build & Verification Commands (Run on macOS / Codemagic)

> **Current Status:** Developed on Windows 11. iOS code is **`Implemented` / `Unverified`** (no local macOS/Xcode; prepared for Codemagic cloud macOS CI via `codemagic.yaml`).

### Codemagic Cloud macOS CI (`codemagic.yaml`)
The repository includes `codemagic.yaml` (`ios-unsigned-ci` workflow) for unsigned iOS compilation and simulator `XCTest` execution without requiring Apple signing credentials:
- Flutter `3.47.7`, Xcode `latest`, CocoaPods `default` on `mac_mini_m2`
- Runs `flutter pub get`, `flutter analyze`, `flutter test`, `pod install`, `xcodebuild test` (iOS Simulator), and `flutter build ios --release --no-codesign`
- Preserves `build/ios/iphoneos/*.app`, `build/logs/*.log`, and `ios/Podfile.lock`

### Local macOS Commands
```bash
cd ios
pod install
cd ..

# Build release iOS app without code signing (compile check)
flutter build ios --release --no-codesign

# Run Xcode unit tests on iOS Simulator
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO

# Deploy and run on a connected physical iPhone
flutter run -d <iphone-device-id>
```
