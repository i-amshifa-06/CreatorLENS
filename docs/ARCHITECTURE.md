# CreatorLENS Architecture

**Tagline:** *Shoot Once. Create Everywhere.*  
**Core Principle:** Simple to use. Professional in output. Powerful behind the scenes.

## 1. High-Level Stack & Trade-offs

| Layer | Choice | Alternatives Considered | Why Chosen / Trade-offs |
| --- | --- | --- | --- |
| **UI & App Shell** | Flutter (Dart 3) + Riverpod + `go_router` | Native Jetpack Compose + SwiftUI | Single codebase for creator workflows, overlays, teleprompter, grading UI, and library while keeping frame-critical pipelines strictly native. Trade-off: requires a clean Pigeon + `Texture` boundary so Dart never touches video frames. |
| **Local Persistence** | Drift (SQLite) | SharedPreferences, Hive, Isar | Strong relational schema for recording sessions, multi-output file metadata, crop paths, non-destructive color looks, LUT refs, presets, and cached device capabilities. Trade-off: requires code generation (`build_runner`). |
| **Native Bridge** | Pigeon (typed codegen) + `EventChannel` | Raw `MethodChannel` maps | Compile-time typed contracts across Dart, Kotlin, and Swift; eliminates dynamic map key typos. |
| **Preview Surface** | Flutter `Texture` widget backed by native GPU surface (`SurfaceTexture` / `CVPixelBuffer`) | PlatformViews (`AndroidView`/`UiKitView`) | Zero-copy GPU composition inside Flutter's widget tree, letting overlays (crop guide, safe areas, teleprompter, Pro Controls) render cleanly over live video at display resolution independent of capture resolution. |
| **Android Camera & GPU** | Kotlin + **Camera2** + **OpenGL ES 3.0** + `MediaCodec` + Media3 `1.9.2` `FragmentedMp4Muxer` | CameraX, FFmpeg | CameraX hides low-level manual exposure/ISO/focus/lens controls and dual-EGL-Surface fan-out. Camera2 + GL ES 3.0 gives direct OES `SurfaceTexture` fan-out to preview + two hardware encoder surfaces with zero CPU frame copies. `MuxerSink` aligns compile/runtime dependencies with `video_player_android` at Media3 `1.9.2` via `FragmentedMp4Muxer.Builder(Channels.newChannel(...))`. |
| **iOS Camera & GPU** | Swift + **AVFoundation** + **Metal** + `AVAssetWriter` | CoreImage only, FFmpeg | Single `AVCaptureSession` → `AVCaptureVideoDataOutput` (`32BGRA`) → Metal (`LutPipeline.swift` / `Shaders.metal`) → `CropTransform` (`CIContext` on Metal) → dual `AVAssetWriterInputPixelBufferAdaptor`s (`WriterPipeline.swift`). Does **not** use `AVCaptureMultiCamSession` (dual-format output is single-lens landscape + portrait crop, not simultaneous front+back capture). |
| **Post-Processing** | Platform-native (Media3 `1.9.2` Transformer + `HardwareGlTranscoder` GL/MediaCodec fallback on Android; `AVAssetReader`/`AVAssetWriter` on iOS) | FFmpeg | Avoids LGPL/GPL binary size and licensing risks in the recording path. When Media3 Transformer's `ExoPlayerAssetLoader` times out on fragmented MP4 audio or hits Mali GL OOM, `HardwareGlTranscoder` runs pure-Android `MediaExtractor` + `MediaCodec` + GLES 3.0 `ExternalTextureProgram` + `VideoEncoder` + zero-reencode AAC copy through `MuxerSink`. |

## 2. Strict Architectural Boundaries

1. **Dart Never Touches Video Frames:** All camera capture, shader transforms, LUT 3D texture lookups, histogram/peaking/zebra analysis, encoding, and muxing stay in native Kotlin/Swift + GPU.
2. **Capabilities Drive the UI:** On startup/camera change, the native `CapabilityProbe` returns a typed `DeviceCapabilities` payload (verified resolutions, FPS, codecs, manual sensor ranges, lens list, audio routes, and dual-recording tier). The Flutter UI hides or disables (with explicit reasons) anything the active device cannot execute.
3. **One Master Session, Two Independent Live Previews & Two Encoders:** Camera2 streams full-sensor 4:3 (`2304x1728` / `1920x1440` when 30fps-capable) into one OES `SurfaceTexture`. `GlRenderer` normalizes display orientation (`uDisplayRotationDeg`) before `uTexMatrix`, computes independent smooth `CropTransform` rects (`9:16` Portrait and `16:9` Landscape), renders both into dedicated Flutter `Texture` targets (`540x960` + `960x540`), and encodes each output cleanly at its target aspect ratio (`1920x1080` + `1080x1920`/`608x1080`).
4. **Shared Monotonic Audio/Video Clock:** Both video frame timestamps and `AudioRecord` / `AVCaptureAudioDataOutput` sample timestamps derive from a single monotonic clock domain (`System.nanoTime()` / `CLOCK_MONOTONIC` on Android, `CMClock` / `CMSampleBuffer` host time on iOS) to guarantee A/V sync across pause/resume and dual outputs.
5. **Non-Destructive Looks by Default:** Color adjustments and `.cube` LUTs are stored in Drift as parameters/references and rendered live in GPU preview; original files stay clean unless the user explicitly enables *Bake look into recording*.
6. **Crash Recovery First:** Writers use fragmented MP4 (`MediaCodec` / `Media3` fragmented muxing on Android; `movieFragmentInterval` on `AVAssetWriter` on iOS) and track active sessions in Drift with `status = recording`, scanning for recoverable interrupted files on next launch.

## 3. Color Grading, Playback & Export Architecture (Phases 7–10)

- **3D LUT & Grading Shaders:** `.cube` files (1D and 3D; sizes 17, 33, 65) are validated in Dart (`CubeLutParser`) and uploaded into a native `GL_TEXTURE_3D` (`LutProgram.kt` on Android) or Metal `MTLTexture` 3D texture (`LutPipeline.swift` on iOS). `ExternalTextureProgram` / `Shaders.metal` apply exposure, contrast, saturation, white balance, shadows/highlights, whites/blacks, sharpening, 3D LUT interpolation, and Before/After split wipes (`uSplitPos`) in a single GPU pass without allocating per-frame objects.
- **Timestamp-Accurate Pause/Resume:** `GlRenderer` accumulates paused durations (`pausedAccumulatedNs`) while `AudioEncoder` discards PCM buffers during pause without advancing `totalSamplesRead`, keeping monotonic A/V timestamps contiguous across pauses.
- **Native Playback & Export:** Media preview attaches an OS-decoded frame stream (`MediaPlayer` / `AVPlayer`) directly to a Flutter `Texture` (`PlaybackController`). Export supports zero-loss bit-exact copy or platform GPU-accelerated re-encoding (`Media3 Transformer` on Android, `AVAssetExportSession` / `AVAssetReader` + `AVAssetWriter` on iOS) with cancellation support and zero watermarks.

## 4. Repository Layout

See `docs/STATUS.md` for current implementation status of each module across `lib/`, `pigeons/`, `android/`, `ios/`, `docs/`, and `test/`.
