# CreatorLENS Implementation Status

Honest status ledger following Section 0.3:
- **Done:** Works on real hardware (when hardware-dependent) OR verified by automated test (for non-hardware logic/UI).
- **Unverified:** Implemented in code, compiles on Android (debug + release), awaiting real-device verification or macOS/Xcode build.
- **Not started:** Not yet built.

## Environment Snapshot
- **Host:** Windows 11 (`10.0.26300`), Flutter `3.47.7`, Dart `3.13.5`, JDK `17.0.20.1+1`
- **Android Toolchain:** `ANDROID_HOME=D:\Android`, `compileSdk 36`, `targetSdk 35`, `minSdk 29`, Build-Tools `36.0.0`, CMake `3.22.1`, NDK `28.2.13676358`
- **iOS Toolchain:** Not available on Windows (**Unverified: needs Xcode build and real iPhone**)
- **Attached Physical Devices:** Realme `RMX3780` (`XCQWMZIZCMAIXSI7`, Android) connected over ADB — live camera preview fix & diagnostics verified on device

## iOS Implementation Status Ledger
Status vocabulary for iOS: `Implemented`, `Build Verified`, `Simulator Verified`, `Real Device Verified`, `Unverified`.
*(No iOS feature is marked verified without actual macOS/Codemagic build or physical iPhone test evidence. See [IOS_TEST_PLAN.md](file:///d:/development/CreatorLENS/docs/IOS_TEST_PLAN.md).)*

| iOS Feature / Module | Implementation Files | Current Status | Notes |
| --- | --- | --- | --- |
| Xcode Project & CocoaPods Config | `ios/Runner.xcodeproj/project.pbxproj`, `ios/Podfile`, `ios/Flutter/*.xcconfig`, `codemagic.yaml` | `Implemented` / `Unverified` | Added all 17 Swift files + `Shaders.metal` to `project.pbxproj`, created `ios/Podfile` (`16.0`), included `Pods-Runner.*.xcconfig` in `Debug.xcconfig`/`Release.xcconfig` (fixes `diff: /Podfile.lock`), and updated `codemagic.yaml` (`xcrun --kill-cache`, `xcodebuild -showComponent MetalToolchain -json`, `xcrun --sdk macosx metal --version`, `set -euo pipefail`) after Xcode 27.2 downloaded MetalToolchain `27B47` (838.9 MB) but `xcrun -sdk iphoneos metal` missed it. Awaits Codemagic re-run. |
| AppDelegate, SceneDelegate & `.cube` Picker | `AppDelegate.swift`, `SceneDelegate.swift` | `Implemented` / `Unverified` | Fixed `UIScene` key-window lookup for `UIDocumentPickerViewController`; awaits Simulator/Real Device check. |
| Permissions (`Camera`, `Mic`, `Photos Add-Only`) | `Info.plist`, `PigeonApiImpl.swift`, `PhotoLibrarySaver.swift` | `Implemented` / `Unverified` | Usage descriptions present; requested on demand only. |
| Capability Probe (`AVCaptureDevice`, `VideoToolbox`, `AVAudioSession`) | `CapabilityProbe.swift` | `Implemented` / `Unverified` | Handles empty simulator camera list (`tierD`); hardware capabilities unverified. |
| Live Camera Preview & Manual Controls | `CaptureSessionController.swift`, `ManualControls.swift`, `Renderer.swift` | `Implemented` / `Unverified` | `setTargetFps` wrapped in `beginConfiguration`/`commitConfiguration` (`.inputPriority`); awaits real iPhone. |
| Metal Color Grading & 3D `.cube` LUT | `LutPipeline.swift`, `Shaders.metal` | `Implemented` / `Unverified` | Struct alignment & `default.metallib` target membership verified by inspection; runtime GPU pass unverified. |
| Dual-Format Recording & Live Portrait Crop | `RecordingCoordinator.swift`, `WriterPipeline.swift`, `CropTransform.swift` | `Implemented` / `Unverified` | Single `AVCaptureSession` + dual `AVAssetWriter`; **do not claim dual-format works on iOS without real-device verification.** |
| Audio Capture & A/V Sync | `AudioPipeline.swift`, `WriterPipeline.swift`, `RecordingCoordinator.swift` | `Implemented` / `Unverified` | Monotonic PTS + `pausedAccumulatedSec` compensation; real-device clap sync unverified. |
| Thermal & Storage Monitoring | `ThermalMonitor.swift`, `StorageMonitor.swift` | `Implemented` / `Unverified` | `ProcessInfo.thermalStateDidChangeNotification` & volume capacity checks; unverified on device. |
| Post-Crop Export, Video Export, Playback & Gallery | `PostCropExporter.swift`, `VideoExporter.swift`, `PlaybackController.swift`, `PhotoLibrarySaver.swift` | `Implemented` / `Unverified` | Awaits real-device verification. |

## Latest Verification Run Results
- `flutter analyze`: **Passed** (`No issues found!`)
- `flutter test`: **Passed** (full unit + widget suites including `user_facing_messages_test.dart`, `capability_evaluator_test.dart`, `cube_parser_test.dart`, `bitrate_and_session_test.dart`, `design_system_test.dart`, `navigation_skeleton_test.dart`, and `lut_import_dialog_test.dart`)
- `android/gradlew.bat :app:testDebugUnitTest`: **Passed** (`BUILD SUCCESSFUL`, including `SafDocumentHelperTest`)
- `flutter build apk --debug`: **Passed** (`build/app/outputs/flutter-apk/app-debug.apk`)
- `flutter build apk --release`: **Unverified since latest Media3 1.9.2 / HardwareGlTranscoder / SAF `.cube` import edits** (previously passed before latest changes; re-run before release)

## Official App Icon & Animated Splash Integration (Verified)
- **Official Brand Assets (`assets/branding/`):**
  - `creatorlens_icon.png`: Official `1254×1254` metallic lens icon.
  - `creatorlens_splash.mp4`: Mobile-optimized H.264 Main@L3.1 `478×850` `60 fps` MP4 (`5.50 s`, `418,718 bytes` / `409 KB`, `-movflags +faststart`, silent `-an`, trimmed trailing static hold while keeping full aperture reveal and `CREATORLENS` wordmark).
- **Android Icons & Stage 1 Native Splash:** Standard `mipmap-mdpi..xxxhdpi/ic_launcher.png`, safe-zone (`55%`) adaptive `ic_launcher_foreground.png` on `#000000` `ic_launcher_background`, Android 13+ monochrome `ic_launcher_monochrome.png`, `drawable/launch_background.xml`, and `values/styles.xml` / `values-night/styles.xml` / `values-v31/styles.xml` pure `#000000` launch + Android 12+ splash themes.
- **iOS Icons & Native Launch Screen (`Unverified: needs Xcode build and real iPhone`):** Populated all 15 `AppIcon.appiconset` RGB PNGs (`20x20`–`1024x1024`, no manual rounded corners), updated `LaunchImage.imageset`, and configured pure `#000000` `LaunchScreen.storyboard`.
- **Stage 2 Flutter Animated Splash & Navigation (`splash_screen.dart`, `onboarding_storage.dart`, `onboarding_screen.dart`):** Plays `creatorlens_splash.mp4` once muted (`setVolume(0.0)`, `setLooping(false)`) centered with `AspectRatio` on `#000000`, displays centered `creatorlens_icon.png` during video init/fallback, handles pause/resume lifecycle & controller disposal, holds final frame if startup checks are still pending, and routes once to Onboarding → Permissions → Camera without replaying on app resume.
- **Physical Device Verification (`Realme RMX3780`, `XCQWMZIZCMAIXSI7`):** Verified pure-black cold launch -> `creatorlens_splash.mp4` reveal & `CREATORLENS` wordmark -> automatic Onboarding/Permissions/Camera routing -> live dual `540×960` + `960×540` camera previews -> instant camera resume on `HOME` return without splash replay.

## UI Bug Fixes & Cleanup (Verified)
1. **Permissions Screen (`permissions_screen.dart`):** Replaced `Supported` / `Limited` / `Unsupported` `CreatorCapabilityBadge` with live permission state pills (**Allowed** when `PermissionState.granted`, interactive **Allow** button when not granted that triggers runtime permission requests / shows settings explanation when permanently denied, refreshing automatically on `AppLifecycleState.resumed`).
2. **Camera 9:16 Zoom Bar Overflow (`camera_screen.dart`):** Fixed the 42-pixel horizontal `RenderFlex` overflow inside the upper `9:16` framing bar (`1.0x`, `1.3x`, `1.6x`, `Center`), the bottom zoom pills row, and the startup landscape container (`SingleChildScrollView`). Verified zero `RenderFlex` overflows across `320dp`, `360dp`, `393dp`, `412dp` portrait and `640x360` landscape, and visually confirmed on `Realme RMX3780` (`XCQWMZIZCMAIXSI7`).
3. **Welcome Screen Cleanup (`splash_screen.dart`):** Removed the yellow `SkeletonStatusBanner` completely and rebalanced vertical spacing while retaining logo, title, **Get Started**, and **Open Camera**.
4. **Script Reader (`TeleprompterOverlay`) 75px Overflow & Mirror Check (`guides_overlay.dart`):**
   - **Root Cause:** Unconstrained `Text` in the `Row` header (`SCRIPT READER • PAUSED (Tap to Scroll / Drag)`) overflowed the narrow `9:16` preview pane by 75px; fixed `top` clamping (`4.0`) also placed the overlay behind the top `9:16` badge bar on compact viewports.
   - **Fix:** Made the header adaptive (`SCRIPT READER` / `PAUSED` stacked cleanly inside `Expanded` with `maxLines: 1, overflow: TextOverflow.ellipsis` below `240dp` inner width, single line above `240dp`), clamped overlay `boxHeight` and `top` below a `36px` top badge clearance inside `constraints`, added `HitTestBehavior.opaque`, wrapped script text in `SizedBox(width: double.infinity)` with `softWrap: true`, and applied `Transform.flip(flipX: true)` strictly when `widget.mirror == true` (`false` by default; independent of `mirrorFrontPreview` and never captured in recordings). Verified in `flutter test` (`41/41`) and visually confirmed on `Realme RMX3780` (`XCQWMZIZCMAIXSI7`) with live `PLAYING` → `PAUSED` toggle and zero logcat/UI overflow.

## Phase Progress (Phases 1–12)

| Phase | Scope | Status | Notes |
| --- | --- | --- | --- |
| **Phase 1** | Architecture, design system, clickable UI skeleton, docs | **Done** | Verified via `flutter analyze`, `flutter test`, `assembleRelease`. |
| **Phase 2** | Native setup, Pigeon bridge, permissions, live preview (`Texture`), Capability Probe v1 | **Done on Android (`RMX3780`) / Unverified on iOS** | Fixed OpenGL ES 3.0 `0x502` (`GL_INVALID_OPERATION`) black preview root cause; verified Rear camera preview, Front camera flip, lifecycle pause/resume, and continuous frames on `RMX3780`. iOS awaits Xcode + iPhone. |
| **Phase 3** | Basic single-format recording + audio + MediaStore/Photos save | **Done on Android (`RMX3780`) / Physical Clap Test Pending** | Verified with `ffprobe`: Single Landscape (`1920x1080`, `144` frames, `29.92 fps`, `4.813 s` video + `4.736 s` 48 kHz AAC) and Single Portrait (`608x1080`, `150` frames, `29.96 fps`, `5.007 s` video + `4.928 s` AAC). Physical hand-clap waveform sync test pending. |
| **Phase 4** | Verified resolution/fps/codec/bitrate controls | **Done (Logic & UI) / Unverified (Hardware FPS)** | `VideoFormatResolver`, non-silent clamping, high-speed restriction, and tests pass. |
| **Phase 5** | Pro controls + GPU analysis (histogram, peaking, zebras) | **Done (Logic & UI) / Unverified (Hardware Controls)** | `ManualControlMathTest.kt`, `AnalysisPrograms` (`160x90` FBO), and UI tests pass. |
| **Phase 6** | **Dual-format engine (Tiers A–D, 2s dry-run, live crop, Tier C, thermal)** | **Verified on Android `RMX3780` (Tier B Dual & Tier C) / Pending 2nd Device & Tier A** | Verified on `RMX3780`: 2s dual dry run passes Tier B (`1920x1080` + `608x1080`, `54` frames, `29.91 fps`); dual live recording (`18.204 s`, `518` frames on both encoders, `28.46 fps`, `48 kHz` AAC `18.133 s`); Tier C post-recording crop (`1920x1080` -> `608x1080`, `106` frames, `3.593 s` matching AAC/video duration); thermal warning verified. Second device & Tier A 4K device pending. |
| **Phase 7** | Color looks (10), 10 manual sliders, 1D/3D `.cube` LUTs (17/33/65), before/after split, non-destructive vs bake, presets | **Done on Android (`RMX3780`) for `.cube` SAF Import, Live GPU Preview & Restart Persistence / Pending Split Check & iOS** | `cube_parser_test.dart`, `lut_import_dialog_test.dart`, `SafDocumentHelperTest.kt`, Drift `ColorPresets` CRUD, `LutStorage`, `LutProgram.kt` (`GL_TEXTURE_3D`), `ExternalTextureProgram.kt`, `LutPipeline.swift`, `FiltersScreen`, `ColorGradingScreen` verified cleanly; live 33-size `.cube` SAF import from Downloads (with and without spaces), invalid LUT error handling, live preview LUT rendering (`RMX3780`), and cold-restart persistence verified on `RMX3780`. |
| **Phase 8** | Teleprompter overlay, countdown, pause/resume sync, safe-area guides, remote shutter, recording presets | **Done (UI & State) / Unverified (Hardware A/V Pause Sync & HID)** | `TeleprompterScreen`, `TeleprompterOverlay` (non-recorded), `SafeAreaOverlay`, `RecordingPresetsScreen`, monotonic pause compensation in `GlRenderer.kt`/`AudioEncoder.kt` & `RecordingCoordinator.swift`, `onKeyDown` shutter in `MainActivity.kt`. Physical pause/resume sync check pending (`DEVICE_TEST_PLAN.md` §8). |
| **Phase 9** | Media Library (rename/delete/share/recovery), Video Preview (`Texture`), Export Settings (bit-exact vs Media3/Metal re-encode) | **Done (DB, UI, Builds) / Unverified (Hardware Playback/Export/Share)** | `MediaLibraryScreen`, `VideoPreviewScreen`, `ExportSettingsScreen`, `PlaybackController.kt`/`.swift`, `VideoExporter.kt`/`.swift`, `FileProvider`, crash recovery scanner tested in widget suite (`navigation_skeleton_test.dart`). Hardware Media3 export & gallery share pending real phone (`DEVICE_TEST_PLAN.md` §9). |
| **Phase 10** | Battery monitor/low-battery warning, reduced-res analysis, buffer reuse, soak test plan | **Done (Monitor Logic & Docs) / Unverified (30+ Min Soak)** | `getBatteryPercent` / `batteryWarning`, <=15% UI banner, zero per-frame allocations in GL path; physical 30+ min soak test documented in `DEVICE_TEST_PLAN.md` §7. |
| **Phase 11** | Multi-device real-hardware pass & iOS hardware QA | **Unverified (Awaiting Hardware & macOS)** | No physical Android devices attached and no macOS/Xcode available on host; full test steps ready in `docs/DEVICE_TEST_PLAN.md`. |
| **Phase 12** | Production prep: manifest branding, privacy policy, store checklist, signing guide, release APK build | **Done (Docs & Release APK) / Pending (Store Icons & Upload Keystore)** | `AndroidManifest.xml` label updated to `CreatorLENS`; `PRIVACY_POLICY.md`, `STORE_CHECKLIST.md`, `SIGNING_AND_RELEASE.md` complete; `app-release.apk` (58.6 MB) builds cleanly. Replace default launcher icons & configure upload keystore before Play Console/App Store upload. |

## Feature Verification Matrix

| Feature / Module | Android | iOS | Automated Tests |
| --- | --- | --- | --- |
| `.cube` 1D/3D LUT Parser (17/33/65), SAF Import (`ACTION_OPEN_DOCUMENT`), & App-Private Persistence | **Done** (`RMX3780` SAF Downloads import + restart persistence + unit/widget/JUnit tests) | `AppDelegate.swift` `UIDocumentPickerViewController` **Unverified** (needs Xcode) | `cube_parser_test.dart`, `lut_import_dialog_test.dart`, `SafDocumentHelperTest.kt` |
| Color Grading UI (10 sliders, split preview, bake toggle, presets) & GL/Metal 3D LUT pipeline | Live `.cube` 3D LUT GPU preview **Done** (`RMX3780`); split preview & bake-to-MP4 hardware check pending | Swift `LutPipeline` + `Shaders.metal` **Unverified** (needs Xcode) | `navigation_skeleton_test.dart` + `lut_import_dialog_test.dart` |
| Teleprompter (editor, clipboard, speed/size/spacing/mirror/opacity, non-recorded overlay), Safe Areas, Countdown | **Done** in widget tests & APK | Same shared Flutter UI | `navigation_skeleton_test.dart` |
| Pause/Resume timestamp compensation & Remote HID shutter (`onKeyDown`) | Compiles & state flow tested; audio/video pause sync **Unverified** | `RecordingCoordinator.swift` **Unverified** (needs Xcode) | `navigation_skeleton_test.dart` |
| Crash Recovery (`status = recording` scan + `inspectVideoFile`), Library rename/delete/share | Recovery flow & DB tested; `FileProvider`/real MP4 **Unverified** | Same Dart flow; `shareFile` **Unverified** (needs Xcode) | `navigation_skeleton_test.dart` |
| Video Preview (`PlaybackController`) & Export (`VideoExporter` copy vs Media3/AVFoundation re-encode) | Compiles debug & release; playback/export on hardware **Unverified** | `PlaybackController.swift` + `VideoExporter.swift` **Unverified** (needs Xcode) | `navigation_skeleton_test.dart` + `assembleRelease` |
| Release Packaging & Documentation (`PRIVACY_POLICY.md`, `STORE_CHECKLIST.md`, `SIGNING_AND_RELEASE.md`) | `app-release.apk` built (58.6 MB) | Commands & signing steps documented | `flutter build apk --release` |

## Camera Engine FOV, Dual-Preview & Dual-Output Correction (Verified on `RMX3780`)
- **Excessive Zoom & Aspect Squash Root Cause:**
  1. `CameraSessionController` requested a `1920x1080` (16:9 cropped) stream on a 4:3 sensor (`4000x3000`) while `SurfaceTexture.getTransformMatrix(texMatrix)` swapped X/Y (`[0,-1;-1,0]`), producing a `9:16` portrait-oriented source stream that `GlRenderer` drew into `1920x1080` (`3.16x` horizontal stretch in encoded landscape video).
  2. Flutter wrapped a `1920x1080` `Texture` in `FittedBox(fit: BoxFit.cover)` inside a portrait container, cancelling the horizontal stretch in the center by cropping ~68% of sensor FOV (~`3.16x` magnifying-glass zoom).
- **Corrections Applied:**
  1. **Full 4:3 Optical FOV & Zoom Reset:** `CameraSessionController.choosePreviewSize()` now selects full-sensor 4:3 streams supporting `targetFps` (picking `2304x1728` at 30 fps on `RMX3780`), and `ManualControlsApplier` resets `SCALER_CROP_REGION` to `SENSOR_INFO_ACTIVE_ARRAY_SIZE` at `1.0x` zoom alongside `CONTROL_ZOOM_RATIO = 1.0f`.
  2. **Display-Rotation & Aspect-Accurate Crops:** `ExternalTextureProgram` applies `uDisplayRotationDeg` in upright normalized coordinates before `uTexMatrix`, and `GlRenderer` computes `computeUprightGeometry()` (`srcAspect = 0.750` in portrait on `RMX3780`) to drive **two independent `CropTransform` passes** (`9:16` Portrait & `16:9` Landscape) for both preview surfaces (`540x960`, `960x540`) and both encoders (`1920x1080` + `608x1080`).
  3. **Minimal Dual-Preview UI Redesign:** Pure `#000000` background, top aspect pill + Pro controls button, independent upper `9:16` + lower `16:9` live preview panes with per-pane drag & Reframe controls, zoom selector (`1x`, `2x`, `3x` based on hardware), and exact 5-item bottom controls (`Flash`, `Zoom`, `Record`, `Settings`, `Flip Camera`).
- **Physical Device Verification (`RMX3780`, `XCQWMZIZCMAIXSI7`):**
  - Dual live previews (`540x960` 9:16 + `960x540` 16:9) from `2304x1728` 4:3 stream verified at natural `1.0x` FOV on both `Cam 0 (Rear)` and `Cam 1 (Front)`.
  - Dual recording verified with `ffprobe` & `ffmpeg` contact sheets on pulled files (`CreatorLENS_1797046454911_landscape.mp4` & `_portrait.mp4`):
    - **Landscape MP4:** `1920x1080` H.264, `50.71 s`, `29.54 fps` avg (`1498` frames), `48 kHz` AAC (`50.65 s`), natural unstretched 16:9 framing.
    - **Portrait MP4 (Tier B):** `608x1080` H.264, `50.71 s`, `29.54 fps` avg (`1498` frames), `48 kHz` AAC (`50.65 s`), independent natural unstretched 9:16 framing.
## Media3 1.9.2 Alignment, Muxer Fix & Tier C Hardware Crop Fallback (Verified on `RMX3780`)
- **Root Cause (`FragmentedMp4Muxer$Builder.<init>(FileOutputStream)` `NoSuchMethodError`):**
  - `android/app/build.gradle.kts` compiled against `androidx.media3:media3-muxer:1.5.1` (`Builder(FileOutputStream)`), while `video_player_android` transitively resolved `media3-exoplayer:1.9.2` on `debugRuntimeClasspath`, upgrading runtime `media3-muxer` to `1.9.2` (whose `FragmentedMp4Muxer.Builder` accepts `WritableByteChannel` / `OutputStream`, `setSampleCopyingEnabled(boolean)`, and `androidx.media3.muxer.BufferInfo`).
  - Failed muxer startups during dry-run also cached `tierD` in `CapabilityCaches`, causing `"Your phone supports recording one format at a time"`, and raw `PlatformException`/`NoSuchMethodError` stacktraces surfaced in Flutter UI.
- **Fixes Implemented:**
  - Aligned `media3-muxer`, `media3-common`, `media3-transformer`, and `media3-effect` to `1.9.2` in `android/app/build.gradle.kts`.
  - Updated `MuxerSink.kt` to construct `FragmentedMp4Muxer.Builder(Channels.newChannel(fileStream)).setFragmentDurationMs(2_000L).setSampleCopyingEnabled(true).build()`, map `MediaCodec.BufferInfo` -> `androidx.media3.muxer.BufferInfo` with `C.BUFFER_FLAG_*`, safely guard channel/stream cleanup, and delete partial files on startup failure (`RecordingCoordinator.cleanupFailedStart`).
  - Bumped `CapabilityCacheRepository._cacheSchemaVersion` (`media3_192`) so stale pre-fix dry-run entries are invalidated, and ensured failed `tierD` results are not cached as passed.
  - Mapped raw `NoSuchMethodError` / `FragmentedMp4Muxer` / `PlatformException` / multi-line stacktraces in `UserFacingMessages.friendlyError` (and wired through `providers.dart`) to `"Unable to start recording. Please try again."` while preserving full `Log.e` stacktraces in Logcat.
  - Added `HardwareGlTranscoder.kt` (`MediaExtractor` + `MediaCodec` + GLES 3.0 `ExternalTextureProgram` + `VideoEncoder` + zero-reencode AAC copy -> `MuxerSink`) as an automatic fallback in `PostCropExporter.kt` and `VideoExporter.kt` (`setMaxDelayBetweenMuxerSamplesMs(3_000L)`) when Media3 `Transformer` stalls loading `FragmentedMp4Muxer` audio tracks (`ERROR_CODE_MUXING_TIMEOUT`) or hits Mali `glError: out of memory`.
- **Physical Device Verification (`Realme RMX3780`, `XCQWMZIZCMAIXSI7`, `ffprobe`):**
  - **Test A (Single Landscape):** `1920x1080` H.264 High (`12.19 Mbps`), `144` frames, `29.92 fps`, `4.813 s` video + `4.736 s` AAC LC 48 kHz mono (`start_time = 0.000000`).
  - **Test B (Single Portrait):** `608x1080` H.264 High (`6.03 Mbps`), `150` frames, `29.96 fps`, `5.007 s` video + `4.928 s` AAC LC 48 kHz mono (`start_time = 0.000000`).
  - **Test C (Dual Dry Run):** Tier B (`1920x1080` + `608x1080` @ `29.91 fps`, `54` frames) **Passed**; Tier A rejected cleanly (`MediaCodec.configure` `IllegalArgumentException`).
  - **Test D (Dual Live Recording):** `1920x1080` (`28.06 MB`) + `608x1080` (`14.24 MB`), both `518` frames at `28.46 fps`, `18.204 s` video + `18.133 s` AAC LC 48 kHz mono (`182.7 kbps`), verified via `ffmpeg` contact sheets.
  - **Test E (Tier C Post-Recording Export):** Master `1920x1080` (`5.36 MB`) -> `HardwareGlTranscoder` portrait `608x1080` (`2.77 MB`), both `106` frames at `29.50 fps`, identical `3.593456 s` video + `3.477333 s` AAC LC 48 kHz mono, verified via `ffmpeg` contact sheet.

## User-Friendly Terminology Update (Completed & Verified)
- **Scope:** Updated user-facing labels, tabs, descriptions, tooltips, empty states, permissions, and plain-language errors (`lib/core/utils/user_facing_messages.dart`, documented in [TERMINOLOGY_MAPPING.md](file:///d:/development/CreatorLENS/docs/TERMINOLOGY_MAPPING.md)) across all 13 Flutter screens without modifying any native Camera2/GL/MediaCodec/AVFoundation/database behavior or internal symbols.
- **Overflow & Responsive Audit:** Added `Flexible` truncation safeguards to `CreatorChip` (`lib/core/design_system/chips.dart`) and the dual-preview framing pill (`camera_screen.dart`), made `SplashScreen` scrollable on short landscape viewports (`640x360`), and verified live camera HUD layout on physical `Realme RMX3780` (`XCQWMZIZCMAIXSI7`).
- **Remaining:** Test all menus interactively across a second phone brand and macOS/Xcode for iOS.

## Color Preset (.cube) SAF Import & Persistence (Verified on `RMX3780`)
- **Root Cause (`Unable to read this color preset file`):**
  - `FiltersScreen` read shared storage paths (e.g. `/storage/emulated/0/Download/CREATORLENS_Cinematic_One_33.cube`) directly via `dart:io` `File.readAsString()`, which Android 11–15 scoped storage blocks (`targetSdk 35`, without broad storage permissions), and neither `FiltersScreen` nor `ColorGradeState` persisted `.cube` bytes across app restarts.
- **Fixes Implemented:**
  - Added Android SAF document picker & content reader (`SafDocumentHelper.kt`, `MainActivity.kt` `MethodChannel("com.creatorlens.app/document_picker")` using `Intent.ACTION_OPEN_DOCUMENT` + `ContentResolver`, no broad storage permission requested) and typed Dart bridge (`lib/platform/lut_file_picker.dart`); added structural iOS `UIDocumentPickerViewController` parity in `AppDelegate.swift` (**Unverified: needs Xcode**).
  - Updated `CubeLutParser` (`cube_parser.dart`) to strip leading UTF-8 BOM `\uFEFF`, preserve `{17, 33, 65}` 1D/3D LUT validation, validate `.cube` filenames, and derive clean titles.
  - Created `LutStorage` (`lut_storage.dart`), updated `ColorGradeState` (`activeLutFilePath`) and `CameraEngineNotifier` (`providers.dart`) to copy imported `.cube` files into app-private storage (`luts/`) and automatically restore the active `.cube` LUT + shader parameters on app startup.
  - Updated `FiltersScreen` (`Import Color Preset (.cube)` dialog) with a prominent **Browse Files** SAF picker button, selected filename + size preview before applying, clear error messages for invalid/non-`.cube` files, and retained manual file-path / paste-text options; updated `ColorGradingScreen` custom preset save/load to use persisted `.cube` file paths via `LutStorage`.
- **Automated Tests & Physical Device Verification (`Realme RMX3780`, `XCQWMZIZCMAIXSI7`):**
  - **Automated:** `SafDocumentHelperTest.kt` (`:app:testDebugUnitTest`), `cube_parser_test.dart`, and `lut_import_dialog_test.dart` passed.
  - **Valid 33-size `.cube` via SAF Downloads:** Verified importing `CREATORLENS_Cinematic_One_33.cube` (`970,394` bytes) and space-named `CreatorLENS Space Test 33.cube` (`772.1 KB`) through Android `ACTION_OPEN_DOCUMENT` (`com.google.android.documentsui`); confirmed filename + size preview before tapping **Check & Apply**.
  - **Invalid File Handling:** Verified selecting `CreatorLENS Invalid 16.cube` displays `"This color preset file is not valid: Unsupported LUT_3D_SIZE \"16\". Supported sizes: 17, 33, 65."` and rejects non-`.cube` extensions cleanly.
  - **Live Camera Preview & Restart Persistence:** Verified visually (`before_lut.png` vs `after_lut.png`) that the imported 33-size `.cube` LUT applies to both live 9:16 and 16:9 previews at 100% strength, and persists across `am force-stop com.creatorlens.app` + cold relaunch (`Color Look Strength 100%`, active `Warm Space Look / Custom Color Profile (33×33×33)`, saved looks preserved).
