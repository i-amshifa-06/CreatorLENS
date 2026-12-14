import Foundation
import Photos

final class PhotoLibrarySaver {
  static func saveVideoToPhotos(fileUrl: URL) async throws -> String {
    let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
    let finalStatus: PHAuthorizationStatus
    if status == .notDetermined {
      finalStatus = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    } else {
      finalStatus = status
    }

    guard finalStatus == .authorized || finalStatus == .limited else {
      throw PigeonError(
        code: "PHOTOS_PERMISSION_DENIED",
        message: "Photos Add-Only permission is required to save to library.",
        details: nil
      )
    }

    var localIdentifier: String?
    try await PHPhotoLibrary.shared().performChanges {
      let request = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileUrl)
      localIdentifier = request?.placeholderForCreatedAsset?.localIdentifier
    }
    return localIdentifier ?? fileUrl.lastPathComponent
  }
}
