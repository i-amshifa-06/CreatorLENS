import AVFoundation
import Foundation

final class AudioPipeline {
  private var lastEmitTime: CFAbsoluteTime = 0

  func computeLevelDbIfDue(from sampleBuffer: CMSampleBuffer) -> Double? {
    let now = CFAbsoluteTimeGetCurrent()
    guard now - lastEmitTime >= 0.1 else { return nil }
    lastEmitTime = now

    guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { return nil }
    var length = 0
    var dataPointer: UnsafeMutablePointer<Int8>?
    let status = CMBlockBufferGetDataPointer(
      blockBuffer,
      atOffset: 0,
      lengthAtOffsetOut: nil,
      totalLengthOut: &length,
      dataPointerOut: &dataPointer
    )
    guard status == kCMBlockBufferNoErr, let ptr = dataPointer, length >= 2 else { return nil }

    let sampleCount = length / 2
    let int16Ptr = UnsafeRawPointer(ptr).bindMemory(to: Int16.self, capacity: sampleCount)
    var sumSq = 0.0
    for i in 0..<sampleCount {
      let norm = Double(int16Ptr[i]) / 32768.0
      sumSq += norm * norm
    }
    let rms = sqrt(sumSq / Double(sampleCount))
    return rms <= 1e-6 ? -60.0 : min(0.0, max(-60.0, 20.0 * log10(rms)))
  }
}
