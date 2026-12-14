import Foundation

final class StorageMonitor {
  static let lowSpaceBytes: Int64 = 500 * 1024 * 1024
  static let criticalSpaceBytes: Int64 = 150 * 1024 * 1024

  func recordingsDirectory() throws -> URL {
    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    let dir = docs.appendingPathComponent("recordings", isDirectory: true)
    if !FileManager.default.fileExists(atPath: dir.path) {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }
    return dir
  }

  func getStatus(totalBitrateBps: Int64) -> StorageStatus {
    let available = availableCapacityBytes()
    let usable = max(0, available - Self.criticalSpaceBytes)
    let remainingSeconds: Int64 = totalBitrateBps > 0 ? (usable * 8) / totalBitrateBps : 0
    return StorageStatus(
      availableBytes: available,
      estimatedRemainingSeconds: remainingSeconds,
      isLowSpace: available <= Self.lowSpaceBytes,
      isCriticalSpace: available <= Self.criticalSpaceBytes
    )
  }

  private func availableCapacityBytes() -> Int64 {
    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    let values = try? docs?.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    if let cap = values?.volumeAvailableCapacityForImportantUsage {
      return cap
    }
    let attrs = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
    return (attrs?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
  }
}
