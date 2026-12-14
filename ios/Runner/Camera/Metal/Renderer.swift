import CoreVideo
import Flutter
import Metal
import MetalKit

/// Bridges CVPixelBuffer frames through Metal into a FlutterTexture so Flutter's
/// Texture widget renders live camera output without Dart touching video frames.
final class MetalPreviewRenderer: NSObject, FlutterTexture {
  private let device: MTLDevice?
  private let commandQueue: MTLCommandQueue?
  private let lock = NSLock()
  private var latestPixelBuffer: CVPixelBuffer?
  private var textureCache: CVMetalTextureCache?

  override init() {
    self.device = MTLCreateSystemDefaultDevice()
    self.commandQueue = self.device?.makeCommandQueue()
    super.init()
    if let device = self.device {
      CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &textureCache)
    }
  }

  func updateFrame(_ pixelBuffer: CVPixelBuffer) {
    lock.lock()
    latestPixelBuffer = pixelBuffer
    lock.unlock()
  }

  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    lock.lock()
    defer { lock.unlock() }
    guard let buffer = latestPixelBuffer else {
      return nil
    }
    return Unmanaged.passRetained(buffer)
  }

  func clear() {
    lock.lock()
    latestPixelBuffer = nil
    lock.unlock()
  }
}
