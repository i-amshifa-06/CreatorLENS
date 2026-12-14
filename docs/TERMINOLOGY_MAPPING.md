# CreatorLENS User-Facing Terminology Mapping

This document maps developer/technical UI copy across all CreatorLENS Flutter screens to plain, friendly language understandable to everyday smartphone users and creators. Internal symbol names, API contracts, database schemas, and native Camera2/OpenGL/MediaCodec/AVFoundation pipelines remain unchanged.

## 1. Camera & Controls Terminology

| Screen(s) | Previous Copy | Updated User-Friendly Copy |
|---|---|---|
| Camera, Pro Controls | `Pro Controls` / `Pro Settings` | `Advanced Camera Settings` |
| Camera, Pro Controls | `Capture Aspect & Output Mode` | `Recording Formats` |
| Camera, Pro Controls | `Dual 16:9 + 9:16` / `Dual Recording` | `Record Both Formats` |
| Camera, Pro Controls | `Landscape 16:9` | `YouTube Format (16:9)` |
| Camera, Pro Controls | `Portrait 9:16` | `Reels & Shorts Format (9:16)` |
| Camera, Pro Controls | `Square 1:1` | `Square Format (1:1)` |
| Camera, Pro Controls | `Custom Crop` / `Custom Aspect Ratio` | `Custom Frame` / `Custom Frame Shape` |
| Camera Preview | `Reframe` | `Frame` (narrow preview) / `Adjust Framing` (wide preview) |
| Camera Preview | `Crop Window` / `Crop Window Zoom` | `Adjust Video Frame` / `Frame Zoom` |
| Camera Bottom Bar | `Torch` / `Toggle flash/torch` | `Flash` / `Continuous Light` |
| Camera Bottom Bar | `Zoom` / `Zoom Selector` | `Zoom In / Out` |
| Pro Controls | `ISO` | `Light Sensitivity (ISO)` — *"Controls how sensitive your camera is to light."* |
| Pro Controls | `Shutter Speed` | `Motion & Light` — *"Controls how movement and light appear in your video."* |
| Pro Controls | `Exposure Comp (EV)` | `Brightness` — *"Make the video lighter or darker."* |
| Pro Controls | `Manual Exposure (ISO / Shutter)` | `Manual Brightness & Speed` |
| Pro Controls | `AE Lock` / `AF Lock` | `Lock Brightness` / `Lock Focus` |
| Pro Controls | `Manual Focus` / `Focus Distance` | `Focus Control` — *"Slide between far scenes and close-ups."* |
| Pro Controls | `AF` | `Auto Focus` |
| Pro Controls | `White Balance` / `Color Temp` | `Color Temperature` — *"Make your video look warmer or cooler."* |
| Pro Controls | `Stabilization` / `OIS` / `EIS` | `Reduce Camera Shake` / `Optical Stabilization` / `Electronic Stabilization` |
| Pro Controls | `Grid` (`Thirds`, `Center`, `Golden`) | `Composition Guide` (`Rule of Thirds`, `Center Cross`, `Golden Ratio`) |
| Pro Controls | `Horizon Level` | `Straight Horizon Guide` |
| Pro Controls | `Mirror Front Preview` | `Mirror Selfie Preview` |
| Pro Controls | `Histogram` | `Light & Exposure Guide` |
| Pro Controls | `Focus Peaking` | `Focus Highlight` |
| Pro Controls | `Zebras (92%)` | `Overexposure Warning` |
| Pro Controls | `Safe-Area Guides & Shoot Timer` | `Social Safe Areas & Timer` |
| Pro Controls | `Countdown` (`Timer 3s`...) | `Recording Timer` |
| Pro Controls | `Remote Shutter (Volume / HID)` | `Volume Button & Bluetooth Remote` |

## 2. Video Quality, Resolution & Dual Recording Tier Copy

| Screen(s) | Previous Copy | Updated User-Friendly Copy |
|---|---|---|
| Pro Controls, Compat | `Resolution (Verified)` / `4K`, `2K`, `1080p`, `720p` | `Video Resolution` / `Ultra HD (4K)`, `Quad HD (2K)`, `Full HD (1080p)`, `HD (720p)` |
| Pro Controls | `Frame Rate (Verified)` / `24 fps`, `30 fps`, `60 fps` | `Video Smoothness` / `Cinematic (24 FPS)`, `Standard (30 FPS)`, `Smooth (60 FPS)`, `Slow Motion (120/240 FPS)` |
| Pro Controls | `Codec (Hardware Encoders)` / `H.264` / `HEVC` | `Video Format` / `Standard Video (H.264)` / `High-Efficiency Video (HEVC)` |
| Pro Controls | `Custom Video Bitrate` / `Bitrate (Auto/Custom)` | `Video Quality Level` — *"Choose how much detail your recorded video keeps."* |
| Pro Controls | `Dual-Format Tier & Crop` / `Tier A`–`Tier D` | `Record Both Formats & Frame Position` (`Best (4K + 1080p)`, `Standard (1080p)`, `After Shoot (Post)`, `Single Format Only`) |
| Pro Controls, Compat | `2s Dual Dry-Run` / `Run Capability Probe` | `Run Camera Compatibility Check` / `Check My Phone` |
| Pro Controls | `Upscale Portrait to 1080x1920` | `Upscale Reels & Shorts to 1080×1920` |
| Pro Controls | `Effective portrait resolution` | `Actual Reels & Shorts Resolution` |
| Phone Capabilities | `Device Compatibility` | `Phone Capabilities` |

## 3. Color, Filters, Script Reader, Library & Save Video Copy

| Screen(s) | Previous Copy | Updated User-Friendly Copy |
|---|---|---|
| Tools Menu, Color | `Color Grading` | `Adjust Colors` |
| Color, Filters | `Before / After Split Preview` | `Compare Original & Edited` |
| Adjust Colors | `Contrast` | `Light & Dark Balance` |
| Adjust Colors | `Saturation` | `Color Intensity` |
| Adjust Colors | `Temperature` / `Tint` | `Warmth` / `Color Tone` |
| Adjust Colors | `Highlights` / `Shadows` | `Bright Areas` / `Dark Areas` |
| Adjust Colors | `Sharpness` | `Detail` |
| Adjust Colors | `Bake look into recording` | `Save look permanently into video` |
| Adjust Colors | `Save Color Preset` | `Save My Look` |
| Filters & Presets | `Filters & .cube LUTs` / `Import .cube LUT` | `Color Looks & Presets` / `Import Color Preset (.cube)` |
| Filters & Presets | `3D GPU Texture LUT` | `Custom Color Profile` |
| Script Reader | `Teleprompter` | `Script Reader` |
| Saved Camera Settings | `Recording Presets` | `Saved Camera Settings` |
| My Videos | `Media Library` | `My Videos` |
| Video Preview | `Video Preview` / `Session Metadata` | `Watch Video` / `Video Details` |
| Save Video | `Export Settings` / `Export Bit-Exact Copy` | `Save Video` / `Fast Original Copy (No Quality Loss)` |
| Save Video | `Apply Saved Color Look` / `Render & Export` | `Apply Saved Color Look` / `Apply & Save Video` |

## 4. Plain-Language Errors & Onboarding / Permissions Copy
- Replaced Splash "Phase 1 UI Skeleton..." banner with a clean creator intro (`Record YouTube & Reels/Shorts simultaneously, completely on your phone.`).
- Replaced Camera2 / MediaCodec / MediaStore / AVFoundation technical terms in Permissions & Onboarding with plain explanations (e.g., *"Used to save your videos directly to your phone's gallery."*, *"Unable to start the camera. Please close other camera apps and try again."*).
- Developer diagnostics (`Log.i` / `Log.e` tags `CreatorLensCam`, `CreatorLensGL`, `CreatorLensEnc`) are completely untouched.
