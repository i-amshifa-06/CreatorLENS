# CreatorLENS App Store & Play Store Checklist

## Shared Requirements
- [ ] Real-device QA pass signed off in `docs/DEVICE_TEST_PLAN.md` and `docs/STATUS.md`.
- [ ] Confirm app name (`CreatorLENS`) and bundle/application ID (`com.creatorlens.app` / iOS bundle ID).
- [ ] Generate release launcher icons across all densities (`mdpi`..`xxxhdpi`, iOS `AppIcon.appiconset`) — replace default Flutter placeholder icons before store submission.
- [ ] Capture authentic store screenshots on real hardware (showing live dual 16:9 + 9:16 crop viewfinder, Pro Controls, Color Grading/LUT split preview, and Media Library).
- [ ] Host `docs/PRIVACY_POLICY.md` at a public HTTPS URL for Play Console & App Store Connect.

## Google Play Store (Android)
- **Target API:** `compileSdk 36`, `targetSdk 35` (meets Play Store API requirements), `minSdk 29`.
- **Permissions Declaration:**
  - `CAMERA` and `RECORD_AUDIO` justified for primary video camera functionality.
  - No `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE` legacy permissions requested (uses scoped `MediaStore`).
- **Data Safety Form:**
  - Declare "No data collected" and "No data shared with third parties" (zero analytics SDKs, 100% on-device).
- **Artifact Format:** Android App Bundle (`flutter build appbundle --release`).

## Apple App Store (iOS)
- **Minimum iOS:** `16.0+`.
- **Usage Descriptions (`ios/Runner/Info.plist`):**
  - `NSCameraUsageDescription`
  - `NSMicrophoneUsageDescription`
  - `NSPhotoLibraryAddUsageDescription`
- **App Privacy Details:** Declare "Data Not Collected".
- **Build & Upload:** Requires macOS with Xcode; run `flutter build ipa --release` and upload via Transporter / Xcode Organizer.
