# CreatorLENS Privacy Policy

*Effective Date: Release 1.0*

CreatorLENS ("Shoot Once. Create Everywhere.") is built for creators who expect complete ownership of their video and audio with zero tracking, zero ads, and 100% on-device processing.

## 1. Local-Only Processing
- All camera capture, audio recording, dual-format cropping, GPU color grading, `.cube` LUT rendering, teleprompter display, playback, and MP4 export execute **strictly on your device**.
- CreatorLENS makes **no network calls** during recording, grading, playback, or export, and never uploads your videos, audio, LUT files, or scripts to external servers.

## 2. Permissions Requested and Purpose
- **Camera (`CAMERA` / `NSCameraUsageDescription`):** Used solely to display the live hardware viewfinder and record video streams. Requested only when entering the capture workflow.
- **Microphone (`RECORD_AUDIO` / `NSMicrophoneUsageDescription`):** Used solely to capture synced audio from built-in, wired, USB, or Bluetooth microphones during recording.
- **Media Gallery Write Access (Android Scoped Storage `MediaStore` / iOS `NSPhotoLibraryAddUsageDescription`):** Used strictly to save finalized recordings and exported clips to your system gallery without requesting broad access to unrelated library items.

## 3. Advertising & Analytics
- CreatorLENS bundles **no advertising SDKs** and **no default analytics telemetry**.
- If optional opt-in crash reporting is ever offered in a future update, it will be disabled by default and require explicit user consent.

## 4. On-Device Data Storage & Deletion
- Recording session metadata (output paths, resolutions, codecs, crop-path keyframes, look parameters), custom color presets, recording presets, and device capability probe cache live locally in an on-device SQLite database (`Drift`) and app-private storage.
- Renaming or deleting a session in Media Library updates or removes those local database entries and cleans up app-private temporary files. Uninstalling the app deletes all app-private data.
