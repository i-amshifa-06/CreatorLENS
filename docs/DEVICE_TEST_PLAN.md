# Real-Device Test Plan (`DEVICE_TEST_PLAN.md`)

Emulators and simulators **cannot** validate Camera2/AVFoundation hardware capabilities, dual-encoder concurrency, OIS/EIS, thermal throttling, or A/V sync. Execute every check below on physical devices (target: low-end, mid-range, and flagship devices across at least two Android OEMs + physical iPhone) and log results in `docs/STATUS.md`.

## Tools Needed on Host
- `adb` (Android Debug Bridge)
- `ffprobe` (from FFmpeg) or `MediaInfo` CLI/GUI to verify container tracks, codecs, resolution, SAR/DAR, fps, and duration

## 1. Permissions & Lifecycle (Phases 2–3, 9)
- [ ] Fresh install: grant Camera & Microphone permissions when prompted -> preview starts.
- [ ] Deny Camera once -> rationale UI explains why and offers retry.
- [ ] Permanently deny Camera/Mic -> button routes to system App Settings; returning updates state.
- [ ] Revoke Camera/Mic permission from OS settings while recording -> app finalizes file safely and notifies user.
- [ ] Incoming phone call / backgrounding during recording -> files finalize cleanly and remain playable.

## 2. Capability Probe & Camera Switching (Phases 2, 4–5)
- [ ] Open Device Compatibility screen -> verify every listed lens, resolution, fps, codec, stabilization, and dual tier matches actual device hardware.
- [ ] Switch front <-> rear camera and ultra-wide <-> wide <-> tele (where exposed); verify no crash or frozen frame.
- [ ] Verify unsupported options (e.g., 4K60 or LOG on unsupported devices) are hidden or disabled with an explicit reason.

## 3. Single-Format Recording & A/V Sync Clap Test (Phase 3)
- [x] *(`RMX3780` Verified)* Record single 1080p30 landscape (`1920x1080`, `144` frames, `29.92 fps`, `4.813 s` video + `4.736 s` 48 kHz AAC) and single portrait (`608x1080`, `150` frames, `29.96 fps`, `5.007 s` video + `4.928 s` AAC) clips -> verified in `/sdcard/Movies/CreatorLENS/` via `ffprobe` (`start_time = 0.000000` on audio & video).
- [ ] Clap hands visibly in front of camera at t=3 s and t=25 s; inspect recorded file waveform vs video frame -> A/V offset within ±1 frame (<33 ms at 30 fps).
- [ ] Verify with `ffprobe`:
  ```bash
  ffprobe -v error -show_format -show_streams <output.mp4>
  ```
  Confirm expected width/height, codec (`h264` or `hevc`), frame rate, AAC audio track, and non-zero duration.

## 4. Dual-Format Recording (Phase 6 — Critical Milestone)
- [x] *(`RMX3780` Verified)* Run 2s dual-recording dry run -> Tier A rejected cleanly by `MediaCodec`; Tier B (`1920x1080` + `608x1080`, `54` frames, `29.91 fps`) verified and cached.
- [x] *(`RMX3780` Verified)* Record dual session (`18.204 s`) and inspect with `ffprobe` + `ffmpeg` contact sheets -> Landscape `1920x1080` (`28.46 fps`, `518` frames) + Portrait `608x1080` (`28.46 fps`, `518` frames), matching duration (`18.204156 s`) & `48 kHz` AAC audio (`18.133333 s`), natural unstretched framing.
- [x] *(`RMX3780` Verified)* Test Tier C post-stop export -> Master `1920x1080` (`3.593 s`, `106` frames) -> `HardwareGlTranscoder` portrait `608x1080` (`3.593 s`, `106` frames, `29.50 fps`, bit-exact `3.477 s` AAC audio), verified via `ffprobe` + `ffmpeg` contact sheets. Test cancellation during longer clip export.
- [ ] Verify dual-format output on a **second Android device** (including a **Tier A 4K + 1080x1920** flagship device) and physical **iPhone**.
- [ ] Record 60 s dual session while panning/reframing Portrait crop frame & verify crop-path keyframes match exported post-crop output.
- [ ] On Tier B, verify upscale toggle (OFF by default) vs native `608x1080` output.

## 5. Audio Routes (Phase 3, 7)
- [ ] Built-in mic, wired 3.5mm/USB-C mic, USB audio interface, and Bluetooth headset.
- [ ] Verify Bluetooth SCO low-quality call-audio warning appears when active.

## 6. Color, LUTs & Teleprompter (Phases 7–8)
- [ ] Import valid 17/33/65 `.cube` LUT and malformed `.cube` file (verify rejection message).
- [ ] Compare LUT preview against reference image; verify non-destructive default keeps original recording clean, and *Bake look* bakes shader output.
- [ ] Record with Teleprompter active -> verify teleprompter text **never** appears in saved video files.

## 7. Reliability, Storage, Thermal & Soak (Phases 6, 9–10)
- [ ] **Kill-app recovery:** Force-stop app mid-recording (`adb shell am force-stop com.creatorlens.app`), relaunch -> verify fragmented MP4 detection & recovery prompt restores playable video.
- [ ] **Low storage:** Test near low-space threshold -> verify early warning and graceful stop + file finalization before disk full.
- [ ] **30+ minute thermal soak:** Record continuously for 30+ min while logging battery % and thermal state (`adb shell dumpsys thermalservice`). Verify Serious warning offers tier drop, battery <=15% warning banner triggers, and Critical stops + finalizes safely.

## 8. Pause/Resume, Countdown & Remote Shutter (Phase 8)
- [ ] Record 20 s clip with a 3-second countdown, pause for 10 seconds mid-take, resume for 10 seconds, then clap and stop. Verify total file duration is ~20 s (no 10 s freeze/gap) and A/V sync stays tight.
- [ ] Trigger record start & stop using device Volume Up/Down and a paired Bluetooth HID camera shutter remote.
- [ ] Verify Safe-Area guides (Reels/Shorts, YouTube) and Teleprompter scroll stay strictly in preview and never burn into recorded video.

## 9. Library, Playback & Export (Phase 9)
- [ ] Rename and delete a shoot in Media Library; share actual MP4 file via Android/iOS system share sheet.
- [ ] Open Dual session in Video Preview; toggle between Landscape and Portrait files, play/pause, seek, and verify metadata.
- [ ] Run Export Settings: (a) Bit-Exact Copy completes rapidly without re-encode and produces identical resolution/codec; (b) Custom Re-encode with "Apply Saved Color Look" produces graded MP4 without watermark; test mid-export cancellation.

## 10. iOS Verification (Run on macOS with Xcode & Physical iPhone)
- [ ] Open `ios/Runner.xcworkspace` in Xcode, configure code signing team, and run on physical iPhone (iOS 16+).
- [ ] Execute Sections 1–9 above on iPhone, verify Apple Log / HDR / MultiCam probe output, and update `docs/STATUS.md`.
