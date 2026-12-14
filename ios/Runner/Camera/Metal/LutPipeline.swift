import CoreImage
import CoreVideo
import Foundation
import Metal

private struct ColorGradeUniformsBridge {
  var exposure: Float
  var contrast: Float
  var saturation: Float
  var temperature: Float
  var tint: Float
  var highlights: Float
  var shadows: Float
  var whites: Float
  var blacks: Float
  var sharpness: Float
  var lutIntensity: Float
  var splitPos: Float
  var hasLut: Int32
  var texelStepX: Float
  var texelStepY: Float
}

final class LutPipeline {
  private let lock = NSLock()
  private let device: MTLDevice?
  private let commandQueue: MTLCommandQueue?
  private var textureCache: CVMetalTextureCache?
  private var pipelineState: MTLRenderPipelineState?
  private var lutTexture: MTLTexture?
  private var fallbackLutTexture: MTLTexture?
  private var activeLook: ColorLookConfig?
  private var recordingLocked: Bool = false

  private var cachedPool: CVPixelBufferPool?
  private var cachedPoolWidth: Int = 0
  private var cachedPoolHeight: Int = 0

  init(device: MTLDevice? = MTLCreateSystemDefaultDevice()) {
    self.device = device
    self.commandQueue = device?.makeCommandQueue()
    if let device = device {
      CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &textureCache)
      self.pipelineState = Self.buildRenderPipeline(device: device)
      self.fallbackLutTexture = Self.makeDummy3DTexture(device: device)
    }
  }

  private static func buildRenderPipeline(device: MTLDevice) -> MTLRenderPipelineState? {
    guard let library = device.makeDefaultLibrary(),
          let vs = library.makeFunction(name: "creatorLensQuadVertex"),
          let fs = library.makeFunction(name: "creatorLensGradeFragment") else {
      return nil
    }
    let desc = MTLRenderPipelineDescriptor()
    desc.vertexFunction = vs
    desc.fragmentFunction = fs
    desc.colorAttachments[0].pixelFormat = .bgra8Unorm
    return try? device.makeRenderPipelineState(descriptor: desc)
  }

  private static func makeDummy3DTexture(device: MTLDevice) -> MTLTexture? {
    let desc = MTLTextureDescriptor()
    desc.textureType = .type3D
    desc.pixelFormat = .rgba8Unorm
    desc.width = 1
    desc.height = 1
    desc.depth = 1
    desc.usage = [.shaderRead]
    guard let tex = device.makeTexture(descriptor: desc) else { return nil }
    let pixel: [UInt8] = [0, 0, 0, 255]
    tex.replace(
      region: MTLRegionMake3D(0, 0, 0, 1, 1, 1),
      mipmapLevel: 0,
      slice: 0,
      withBytes: pixel,
      bytesPerRow: 4,
      bytesPerImage: 4
    )
    return tex
  }

  func setRecordingLocked(_ locked: Bool) {
    lock.lock()
    recordingLocked = locked
    lock.unlock()
  }

  var isRecordingLocked: Bool {
    lock.lock()
    defer { lock.unlock() }
    return recordingLocked
  }

  func updateLook(_ look: ColorLookConfig) throws {
    lock.lock()
    defer { lock.unlock() }
    guard !recordingLocked else {
      throw PigeonError(
        code: "RECORDING_ACTIVE",
        message: "Stop active recording before changing color preset or look.",
        details: nil
      )
    }
    self.activeLook = look
    guard let device = device,
          let data = look.lutRgbaBytes?.data,
          look.lutSize > 0 else {
      self.lutTexture = nil
      return
    }
    let size = Int(look.lutSize)
    guard data.count == size * size * size * 4 else {
      self.lutTexture = nil
      return
    }
    let desc = MTLTextureDescriptor()
    desc.textureType = .type3D
    desc.pixelFormat = .rgba8Unorm
    desc.width = size
    desc.height = size
    desc.depth = size
    desc.usage = [.shaderRead]

    guard let tex = device.makeTexture(descriptor: desc) else { return }
    data.withUnsafeBytes { rawPtr in
      if let base = rawPtr.baseAddress {
        tex.replace(
          region: MTLRegionMake3D(0, 0, 0, size, size, size),
          mipmapLevel: 0,
          slice: 0,
          withBytes: base,
          bytesPerRow: size * 4,
          bytesPerImage: size * size * 4
        )
      }
    }
    self.lutTexture = tex
  }

  var currentLook: ColorLookConfig? {
    lock.lock()
    defer { lock.unlock() }
    return activeLook
  }

  var shouldBakeRecording: Bool {
    lock.lock()
    defer { lock.unlock() }
    guard let look = activeLook, look.bakeIntoRecording else { return false }
    return hasEffectiveGradingLocked(look)
  }

  private func hasEffectiveGradingLocked(_ look: ColorLookConfig) -> Bool {
    if lutTexture != nil && abs(look.lutIntensity) > 1e-4 {
      return true
    }
    return abs(look.exposure) > 1e-4 ||
      abs(look.contrast) > 1e-4 ||
      abs(look.saturation) > 1e-4 ||
      abs(look.temperature) > 1e-4 ||
      abs(look.tint) > 1e-4 ||
      abs(look.highlights) > 1e-4 ||
      abs(look.shadows) > 1e-4 ||
      abs(look.whites) > 1e-4 ||
      abs(look.blacks) > 1e-4 ||
      look.sharpness > 0.01
  }

  func applyToPixelBuffer(
    _ source: CVPixelBuffer,
    into targetPool: CVPixelBufferPool? = nil,
    respectSplitPreview: Bool
  ) -> CVPixelBuffer {
    lock.lock()
    let look = activeLook
    let lutTex = lutTexture
    let dummyTex = fallbackLutTexture
    let cache = textureCache
    let pso = pipelineState
    let queue = commandQueue
    let shouldRun = look.map { hasEffectiveGradingLocked($0) } ?? false
    lock.unlock()

    guard shouldRun,
          let look = look,
          let cache = cache,
          let pso = pso,
          let queue = queue,
          (respectSplitPreview || look.bakeIntoRecording) else {
      return source
    }

    let width = CVPixelBufferGetWidth(source)
    let height = CVPixelBufferGetHeight(source)
    guard width > 0, height > 0 else { return source }

    guard let dest = allocateDestinationBuffer(width: width, height: height, externalPool: targetPool) else {
      return source
    }

    var srcMetalTex: CVMetalTexture?
    var dstMetalTex: CVMetalTexture?
    let srcStatus = CVMetalTextureCacheCreateTextureFromImage(
      kCFAllocatorDefault, cache, source, nil, .bgra8Unorm, width, height, 0, &srcMetalTex
    )
    let dstStatus = CVMetalTextureCacheCreateTextureFromImage(
      kCFAllocatorDefault, cache, dest, nil, .bgra8Unorm, width, height, 0, &dstMetalTex
    )
    guard srcStatus == kCVReturnSuccess,
          dstStatus == kCVReturnSuccess,
          let srcTex = srcMetalTex.flatMap({ CVMetalTextureGetTexture($0) }),
          let dstTex = dstMetalTex.flatMap({ CVMetalTextureGetTexture($0) }),
          let cmdBuf = queue.makeCommandBuffer() else {
      return source
    }

    let rpd = MTLRenderPassDescriptor()
    rpd.colorAttachments[0].texture = dstTex
    rpd.colorAttachments[0].loadAction = .dontCare
    rpd.colorAttachments[0].storeAction = .store

    guard let enc = cmdBuf.makeRenderCommandEncoder(descriptor: rpd) else {
      return source
    }
    enc.setRenderPipelineState(pso)
    enc.setFragmentTexture(srcTex, index: 0)
    enc.setFragmentTexture(lutTex ?? dummyTex, index: 1)

    var uniforms = ColorGradeUniformsBridge(
      exposure: Float(look.exposure),
      contrast: Float(look.contrast),
      saturation: Float(look.saturation),
      temperature: Float(look.temperature),
      tint: Float(look.tint),
      highlights: Float(look.highlights),
      shadows: Float(look.shadows),
      whites: Float(look.whites),
      blacks: Float(look.blacks),
      sharpness: Float(look.sharpness),
      lutIntensity: Float(look.lutIntensity),
      splitPos: respectSplitPreview ? Float(look.splitPreviewPosition) : 1.0,
      hasLut: lutTex != nil ? 1 : 0,
      texelStepX: 1.0 / Float(max(1, width)),
      texelStepY: 1.0 / Float(max(1, height))
    )
    enc.setFragmentBytes(&uniforms, length: MemoryLayout<ColorGradeUniformsBridge>.stride, index: 0)
    enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
    enc.endEncoding()

    cmdBuf.commit()
    cmdBuf.waitUntilCompleted()
    return dest
  }

  private func allocateDestinationBuffer(
    width: Int,
    height: Int,
    externalPool: CVPixelBufferPool?
  ) -> CVPixelBuffer? {
    var outBuffer: CVPixelBuffer?
    if let pool = externalPool {
      CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &outBuffer)
      if let b = outBuffer { return b }
    }
    lock.lock()
    if cachedPool == nil || cachedPoolWidth != width || cachedPoolHeight != height {
      let poolAttrs: [String: Any] = [
        kCVPixelBufferPoolMinimumBufferCountKey as String: 3
      ]
      let pixelAttrs: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height,
        kCVPixelBufferMetalCompatibilityKey as String: true,
        kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
      ]
      var newPool: CVPixelBufferPool?
      CVPixelBufferPoolCreate(kCFAllocatorDefault, poolAttrs as CFDictionary, pixelAttrs as CFDictionary, &newPool)
      cachedPool = newPool
      cachedPoolWidth = width
      cachedPoolHeight = height
    }
    let pool = cachedPool
    lock.unlock()
    if let pool = pool {
      CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &outBuffer)
    }
    return outBuffer
  }
}
