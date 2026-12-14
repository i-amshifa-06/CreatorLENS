import AVFoundation
import Foundation
import UIKit
import VideoToolbox

final class CapabilityProbe {
  func probe() -> DeviceCapabilities {
    var notes: [String] = []
    let lenses = probeLenses(notes: &notes)
    let encoders = probeEncoders(notes: &notes)
    let audioInputs = probeAudioInputs(notes: &notes)

    let multiCam = AVCaptureMultiCamSession.isMultiCamSupported
    let (tier, reason) = estimateDualTier(lenses: lenses, encoders: encoders)
    let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"

    return DeviceCapabilities(
      platform: "ios",
      deviceModel: UIDevice.current.model,
      osVersion: "iOS \(UIDevice.current.systemVersion)",
      appVersion: appVersion,
      lenses: lenses,
      videoEncoders: encoders,
      audioInputs: audioInputs,
      supportsConcurrentCameras: multiCam,
      supportsPauseResume: true,
      probedDualTier: tier,
      dualTierVerifiedByDryRun: false,
      dualTierReason: reason,
      probeNotes: notes,
      probedAtEpochMs: Int64(Date().timeIntervalSince1970 * 1000)
    )
  }

  private func probeLenses(notes: inout [String]) -> [CameraLensInfo] {
    var deviceTypes: [AVCaptureDevice.DeviceType] = [
      .builtInUltraWideCamera,
      .builtInWideAngleCamera,
      .builtInTelephotoCamera,
    ]
    let backDiscovery = AVCaptureDevice.DiscoverySession(
      deviceTypes: deviceTypes,
      mediaType: .video,
      position: .back
    )
    let frontDiscovery = AVCaptureDevice.DiscoverySession(
      deviceTypes: [.builtInWideAngleCamera, .builtInTrueDepthCamera],
      mediaType: .video,
      position: .front
    )
    let devices = backDiscovery.devices + frontDiscovery.devices
    if devices.isEmpty {
      notes.append("No AVCaptureDevice instances returned by DiscoverySession.")
    }

    return devices.map { device in
      let facing: LensFacing = device.position == .front ? .front : .back
      let lensType: LensType
      switch device.deviceType {
      case .builtInUltraWideCamera:
        lensType = .ultraWide
      case .builtInTelephotoCamera:
        lensType = .telephoto
      case .builtInWideAngleCamera, .builtInTrueDepthCamera:
        lensType = .wide
      default:
        lensType = .unknown
      }

      var sizes: [SizeDto] = []
      var seenSizes = Set<String>()
      var fpsRanges: [FpsRangeDto] = []
      var highSpeedRanges: [FpsRangeDto] = []
      var supportsHdr10 = false
      var supportsAppleLog = false

      for format in device.formats {
        let dims = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        let key = "\(dims.width)x\(dims.height)"
        if !seenSizes.contains(key) {
          seenSizes.insert(key)
          sizes.append(SizeDto(width: Int64(dims.width), height: Int64(dims.height)))
        }
        for range in format.videoSupportedFrameRateRanges {
          let dto = FpsRangeDto(minFps: Int64(range.minFrameRate), maxFps: Int64(range.maxFrameRate))
          if range.maxFrameRate > 60.0 {
            highSpeedRanges.append(dto)
          } else {
            fpsRanges.append(dto)
          }
        }
        if #available(iOS 17.0, *) {
          if format.supportedColorSpaces.contains(.appleLog) {
            supportsAppleLog = true
          }
        }
        if format.supportedColorSpaces.contains(.HLG_BT2020) {
          supportsHdr10 = true
        }
      }

      let isoRange = RangeIntDto(
        min: Int64(device.activeFormat.minISO),
        max: Int64(device.activeFormat.maxISO)
      )
      let minDurationNs = Int64(CMTimeGetSeconds(device.activeFormat.minExposureDuration) * 1_000_000_000)
      let maxDurationNs = Int64(CMTimeGetSeconds(device.activeFormat.maxExposureDuration) * 1_000_000_000)

      return CameraLensInfo(
        id: device.uniqueID,
        facing: facing,
        lensType: lensType,
        hardwareLevel: .full,
        isLogicalMultiCam: device.isVirtualDevice,
        physicalCameraIds: device.constituentDevices.map { $0.uniqueID },
        supportedVideoSizes: sizes.sorted { ($0.width * $0.height) > ($1.width * $1.height) },
        supportedFpsRanges: fpsRanges,
        highSpeedFpsRanges: highSpeedRanges,
        supportsManualExposure: device.isExposureModeSupported(.custom),
        isoRange: isoRange,
        exposureTimeNsRange: RangeIntDto(min: minDurationNs, max: maxDurationNs),
        supportsManualFocus: device.isFocusModeSupported(.locked),
        minFocusDistanceDiopters: nil,
        supportsOis: device.activeFormat.isVideoStabilizationModeSupported(.cinematicExtended),
        supportsEis: device.activeFormat.isVideoStabilizationModeSupported(.standard),
        supportsAppleLog: supportsAppleLog,
        supportsHdr10Bit: supportsHdr10,
        zoomRange: RangeDoubleDto(
          min: Double(device.minAvailableVideoZoomFactor),
          max: Double(device.maxAvailableVideoZoomFactor)
        ),
        hasFlash: device.hasTorch,
        evRange: RangeDoubleDto(
          min: Double(device.minExposureTargetBias),
          max: Double(device.maxExposureTargetBias)
        )
      )
    }
  }

  private func probeEncoders(notes: inout [String]) -> [VideoEncoderCapability] {
    let hevcSupported = VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC)
    return [
      VideoEncoderCapability(
        codecName: "AVVideoCodecType.h264",
        mimeType: "video/avc",
        isHardwareAccelerated: true,
        maxWidth: 3840,
        maxHeight: 2160,
        maxFpsAt1080p: 60,
        maxFpsAt4k: 60,
        maxConcurrentInstances: 2
      ),
      VideoEncoderCapability(
        codecName: "AVVideoCodecType.hevc",
        mimeType: "video/hevc",
        isHardwareAccelerated: hevcSupported,
        maxWidth: 3840,
        maxHeight: 2160,
        maxFpsAt1080p: 60,
        maxFpsAt4k: 60,
        maxConcurrentInstances: 2
      ),
    ]
  }

  private func probeAudioInputs(notes: inout [String]) -> [AudioInputInfo] {
    let session = AVAudioSession.sharedInstance()
    guard let inputs = session.availableInputs else {
      return []
    }
    return inputs.map { port in
      let route: AudioRouteType
      switch port.portType {
      case .builtInMic:
        route = .builtIn
      case .headsetMic, .lineIn:
        route = .wired
      case .usbAudio:
        route = .usb
      case .bluetoothHFP, .bluetoothA2DP, .bluetoothLE:
        route = .bluetooth
      default:
        route = .unknown
      }
      return AudioInputInfo(
        id: port.uid,
        name: port.portName,
        routeType: route,
        isLowQualityCallAudio: port.portType == .bluetoothHFP,
        maxChannelCount: Int64(port.channels?.count ?? 1),
        supportedSampleRates: [48000]
      )
    }
  }

  private func estimateDualTier(
    lenses: [CameraLensInfo],
    encoders: [VideoEncoderCapability]
  ) -> (DualRecordingTier, String) {
    guard !lenses.isEmpty else {
      return (.tierD, "No video capture lenses reported.")
    }
    let has4k = lenses.contains { lens in
      lens.supportedVideoSizes.contains { $0.width >= 3840 && $0.height >= 2160 }
    }
    if has4k && encoders.contains(where: { $0.isHardwareAccelerated }) {
      return (.tierA, "Candidate 4K master + Metal 9:16 dual AVAssetWriter pipeline.")
    }
    return (.tierB, "Candidate 1080p master + native crop dual pipeline.")
  }
}
