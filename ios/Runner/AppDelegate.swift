import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var pigeonApiImpl: PigeonApiImpl?
  private var pendingPickerResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CreatorLensCamera") {
      let messenger = registrar.messenger()
      let eventApi = CameraEventFlutterApi(binaryMessenger: messenger)
      let impl = PigeonApiImpl(
        textureRegistry: registrar.textures(),
        eventApi: eventApi
      )
      self.pigeonApiImpl = impl
      CameraHostApiSetup.setUp(binaryMessenger: messenger, api: impl)

      let docChannel = FlutterMethodChannel(
        name: "com.creatorlens.app/document_picker",
        binaryMessenger: messenger
      )
      docChannel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else { return }
        switch call.method {
        case "pickCubeDocument":
          if self.pendingPickerResult != nil {
            result(FlutterError(code: "PICKER_ACTIVE", message: "A file picker is already open.", details: nil))
            return
          }
          guard let rootVc = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow })?.rootViewController ?? self.window?.rootViewController else {
            result(FlutterError(code: "PICKER_UNAVAILABLE", message: "No active view controller.", details: nil))
            return
          }
          self.pendingPickerResult = result
          let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
          picker.delegate = self
          picker.allowsMultipleSelection = false
          rootVc.present(picker, animated: true)

        case "readPathOrUri":
          guard let args = call.arguments as? [String: Any],
                let path = args["path"] as? String,
                !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            result(FlutterError(code: "READ_FAILED", message: "Please provide a valid file path.", details: nil))
            return
          }
          let url = path.hasPrefix("file://") ? URL(string: path) : URL(fileURLWithPath: path)
          guard let fileUrl = url, let content = try? String(contentsOf: fileUrl, encoding: .utf8) else {
            result(FlutterError(code: "READ_FAILED", message: "Unable to read this color preset file.", details: nil))
            return
          }
          result([
            "displayName": fileUrl.lastPathComponent,
            "uri": fileUrl.absoluteString,
            "content": content,
            "sizeBytes": content.utf8.count
          ])

        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let result = pendingPickerResult
    pendingPickerResult = nil
    guard let url = urls.first else {
      result?(nil)
      return
    }
    let accessed = url.startAccessingSecurityScopedResource()
    defer {
      if accessed { url.stopAccessingSecurityScopedResource() }
    }
    guard url.pathExtension.lowercased() == "cube" else {
      result?(FlutterError(code: "READ_FAILED", message: "Please choose a .cube color preset file.", details: nil))
      return
    }
    do {
      let content = try String(contentsOf: url, encoding: .utf8)
      result?([
        "displayName": url.lastPathComponent,
        "uri": url.absoluteString,
        "content": content,
        "sizeBytes": content.utf8.count
      ])
    } catch {
      result?(FlutterError(code: "READ_FAILED", message: "Unable to read the selected .cube file.", details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let result = pendingPickerResult
    pendingPickerResult = nil
    result?(nil)
  }
}
