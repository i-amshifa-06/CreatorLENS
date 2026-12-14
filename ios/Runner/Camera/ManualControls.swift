import AVFoundation
import Foundation

final class ManualControlsApplier {
  static func apply(
    device: AVCaptureDevice,
    connection: AVCaptureConnection?,
    controls: ManualControlsConfig
  ) throws {
    try device.lockForConfiguration()
    defer { device.unlockForConfiguration() }

    // Zoom
    let clampedZoom = max(
      device.minAvailableVideoZoomFactor,
      min(device.maxAvailableVideoZoomFactor, CGFloat(controls.zoomRatio))
    )
    device.videoZoomFactor = clampedZoom

    // Torch
    if device.hasTorch {
      let desiredTorch: AVCaptureDevice.TorchMode = controls.torchEnabled ? .on : .off
      if device.isTorchModeSupported(desiredTorch) {
        device.torchMode = desiredTorch
      }
    }

    // Focus
    if !controls.autoFocus && device.isFocusModeSupported(.locked) {
      let lensPos = max(0.0, min(1.0, Float(controls.focusDistanceNormalized)))
      device.setFocusModeLocked(lensPosition: lensPos, completionHandler: nil)
    } else if controls.afLock && device.isFocusModeSupported(.locked) {
      device.focusMode = .locked
    } else if device.isFocusModeSupported(.continuousAutoFocus) {
      device.focusMode = .continuousAutoFocus
    }

    // Exposure
    if !controls.autoExposure && device.isExposureModeSupported(.custom) {
      let iso = max(device.activeFormat.minISO, min(device.activeFormat.maxISO, Float(controls.iso)))
      let sec = Double(controls.shutterNs) / 1_000_000_000.0
      let minSec = CMTimeGetSeconds(device.activeFormat.minExposureDuration)
      let maxSec = CMTimeGetSeconds(device.activeFormat.maxExposureDuration)
      let clampedSec = max(minSec, min(maxSec, sec))
      let duration = CMTime(seconds: clampedSec, preferredTimescale: 1_000_000_000)
      device.setExposureModeCustom(duration: duration, iso: iso, completionHandler: nil)
    } else {
      if controls.aeLock && device.isExposureModeSupported(.locked) {
        device.exposureMode = .locked
      } else if device.isExposureModeSupported(.continuousAutoExposure) {
        device.exposureMode = .continuousAutoExposure
      }
      let ev = max(device.minExposureTargetBias, min(device.maxExposureTargetBias, Float(controls.evCompensation)))
      device.setExposureTargetBias(ev, completionHandler: nil)
    }

    // White Balance
    switch controls.wbPreset {
    case .auto:
      if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
        device.whiteBalanceMode = .continuousAutoWhiteBalance
      }
    case .daylight, .cloudy, .tungsten, .fluorescent, .kelvin:
      let kelvin: Float
      switch controls.wbPreset {
      case .daylight: kelvin = 5500
      case .cloudy: kelvin = 6500
      case .tungsten: kelvin = 3200
      case .fluorescent: kelvin = 4200
      case .kelvin, .auto: kelvin = Float(controls.wbKelvin)
      }
      if device.isWhiteBalanceModeSupported(.locked) {
        let tempAndTint = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(
          temperature: kelvin,
          tint: 0
        )
        let gains = device.deviceWhiteBalanceGains(for: tempAndTint)
        let maxGain = device.maxWhiteBalanceGain
        let clampedGains = AVCaptureDevice.WhiteBalanceGains(
          redGain: max(1.0, min(maxGain, gains.redGain)),
          greenGain: max(1.0, min(maxGain, gains.greenGain)),
          blueGain: max(1.0, min(maxGain, gains.blueGain))
        )
        device.setWhiteBalanceModeLocked(with: clampedGains, completionHandler: nil)
      }
    }

    // Stabilization
    if let conn = connection, conn.isVideoStabilizationSupported {
      switch controls.stabilization {
      case .off:
        conn.preferredVideoStabilizationMode = .off
      case .eis:
        conn.preferredVideoStabilizationMode = .standard
      case .ois:
        conn.preferredVideoStabilizationMode = .cinematicExtended
      }
    }
  }

  static func triggerTapToFocus(device: AVCaptureDevice, normX: Double, normY: Double) throws {
    try device.lockForConfiguration()
    defer { device.unlockForConfiguration() }
    let point = CGPoint(
      x: max(0.0, min(1.0, normX)),
      y: max(0.0, min(1.0, normY))
    )
    if device.isFocusPointOfInterestSupported {
      device.focusPointOfInterest = point
      if device.isFocusModeSupported(.autoFocus) {
        device.focusMode = .autoFocus
      }
    }
    if device.isExposurePointOfInterestSupported {
      device.exposurePointOfInterest = point
      if device.isExposureModeSupported(.continuousAutoExposure) {
        device.exposureMode = .continuousAutoExposure
      }
    }
  }
}
