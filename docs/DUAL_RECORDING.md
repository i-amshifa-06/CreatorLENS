# Dual-Format Recording Engine (`DUAL_RECORDING.md`)

CreatorLENS records **landscape (16:9)** and **portrait (9:16)** outputs from **one camera session** without double compression.

## 1. Pipeline Topology

```text
Camera Sensor (16:9 Master Frame)
   │
   ▼  OES SurfaceTexture (Android) / CVPixelBuffer (iOS)
GPU Pipeline (OpenGL ES 3.0 / Metal)
   ├──► Consumer A: Flutter Preview Texture (display resolution, overlays excluded from encode)
   │       └── Optional reduced-res analysis pass (histogram, focus peaking, zebras)
   ├──► Consumer B: Landscape Encoder (full 16:9 master, unmodified unless "Bake look" enabled)
   └──► Consumer C: Portrait Encoder (9:16 crop window with live pan/zoom shader uniforms)
```

- **No Double Compression:** Both encoders receive the clean master GPU render pass directly in one encode pass per file.
- **Live Crop Reframing:** Dragging or zooming the portrait crop box updates per-frame shader uniforms (`CropTransform`) with eased smoothing. Every keyframed crop change is recorded to a JSON sidecar / DB crop-path field for review and Tier C / post-export parity.

## 2. Verified Capability Tiers

Tiers are selected automatically from `CapabilityProbe` + a **2-second automatic dry run** cached by `(deviceModel, osVersion, appVersion)`:

| Tier | Master Capture | Landscape Output | Portrait Output | Notes |
| --- | --- | --- | --- | --- |
| **Tier A** | 4K (3840×2160) | 4K 16:9 (HEVC or H.264) | 1080×1920 downsampled from 2160-high crop (1215×2160 → 1080×1920) | Target 30 fps; 60 fps enabled only if verified stable in dry run. |
| **Tier B** | 1080p (1920×1080) | 1080p 16:9 | Native crop resolution (~608×1080) | UI displays **"Effective portrait resolution: 608×1080"**. Upscaling to 1080×1920 is an opt-in toggle, OFF by default, explicitly labeled *"Upscaled"*. |
| **Tier C** | 4K or 1080p master | Master 16:9 recorded live | Generated after stopping via Media3 Transformer (Android) / `AVAssetReader`+`Writer` (iOS) | Fallback for devices whose hardware cannot sustain two simultaneous video encoders. Includes cancelable progress UI and replays saved crop-path keyframes. |
| **Tier D** | Single format only | Landscape **or** Portrait | — | Shown with a clear explanation of the hardware limitation. |

Additional modes:
- **Landscape only (16:9)**, **Portrait only (9:16)**, **Square (1:1)**, and **Custom aspect ratio** crop frame.
- **High-speed (>60 fps):** Runs exclusively in single-format mode; UI informs the user when selected.
- **Out of MVP:** Simultaneous front + back dual-camera capture (`AVCaptureMultiCamSession` / concurrent Camera2) is deferred to a future phase.

## 3. Dry-Run Verification & Thermal Safety

- **Dry Run (~2 s):** Opens the selected camera configuration, initializes both encoders, pushes frames for ~2 s, stops, and verifies non-empty valid MP4 headers/tracks before marking a dual tier `Supported`.
- **Thermal Listener:**
  - Android `PowerManager.OnThermalStatusChangedListener` / iOS `ProcessInfo.thermalStateDidChangeNotification`.
  - **Serious:** Warn user and offer one-tap tier downgrade (e.g., Tier A → Tier B or Tier C).
  - **Critical:** Stop recording safely, finalize both files, and show a clear explanation. Never throttle silently.
