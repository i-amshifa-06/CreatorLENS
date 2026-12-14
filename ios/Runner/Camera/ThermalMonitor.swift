import Foundation

final class ThermalMonitor {
  private var observer: NSObjectProtocol?
  private let onThermalChanged: (ThermalLevel) -> Void

  init(onThermalChanged: @escaping (ThermalLevel) -> Void) {
    self.onThermalChanged = onThermalChanged
  }

  func currentLevel() -> ThermalLevel {
    return Self.mapState(ProcessInfo.processInfo.thermalState)
  }

  func start() {
    guard observer == nil else { return }
    observer = NotificationCenter.default.addObserver(
      forName: ProcessInfo.thermalStateDidChangeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      guard let self = self else { return }
      self.onThermalChanged(Self.mapState(ProcessInfo.processInfo.thermalState))
    }
  }

  func stop() {
    if let obs = observer {
      NotificationCenter.default.removeObserver(obs)
      observer = nil
    }
  }

  static func mapState(_ state: ProcessInfo.ThermalState) -> ThermalLevel {
    switch state {
    case .nominal, .fair:
      return .nominal
    case .serious:
      return .serious
    case .critical:
      return .critical
    @unknown default:
      return .nominal
    }
  }
}
