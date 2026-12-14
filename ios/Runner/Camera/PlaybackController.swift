import AVFoundation
import CoreVideo
import Flutter
import Foundation

final class PlaybackController: NSObject, FlutterTexture {
  private let textureRegistry: FlutterTextureRegistry
  private var textureId: Int64?
  private var player: AVPlayer?
  private var videoOutput: AVPlayerItemVideoOutput?
  private var displayLink: CADisplayLink?
  private let lock = NSLock()
  private var currentBuffer: CVPixelBuffer?

  init(textureRegistry: FlutterTextureRegistry) {
    self.textureRegistry = textureRegistry
    super.init()
  }

  func open(filePath: String) throws -> PlaybackSessionInfo {
    close()
    let url = URL(fileURLWithPath: filePath)
    let asset = AVURLAsset(url: url)
    let item = AVPlayerItem(asset: asset)
    let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
    ])
    item.add(output)
    let avPlayer = AVPlayer(playerItem: item)
    self.player = avPlayer
    self.videoOutput = output

    let regId = textureRegistry.register(self)
    self.textureId = regId
    avPlayer.play()

    let link = CADisplayLink(target: self, selector: #selector(onTick))
    link.add(to: .main, forMode: .common)
    self.displayLink = link

    let track = asset.tracks(withMediaType: .video).first
    let size = track?.naturalSize ?? CGSize(width: 1920, height: 1080)
    let durMs = Int64(CMTimeGetSeconds(asset.duration) * 1000.0)
    return PlaybackSessionInfo(
      textureId: regId,
      width: Int64(abs(size.width)),
      height: Int64(abs(size.height)),
      durationMs: max(0, durMs)
    )
  }

  @objc private func onTick() {
    guard let output = videoOutput, let item = player?.currentItem else { return }
    let time = item.currentTime()
    if output.hasNewPixelBuffer(forItemTime: time),
       let px = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil) {
      lock.lock()
      currentBuffer = px
      lock.unlock()
      if let id = textureId {
        textureRegistry.textureFrameAvailable(id)
      }
    }
  }

  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    lock.lock()
    defer { lock.unlock() }
    guard let px = currentBuffer else { return nil }
    return Unmanaged.passRetained(px)
  }

  func setPlaying(_ playing: Bool) {
    if playing {
      player?.play()
    } else {
      player?.pause()
    }
  }

  func seek(toMs: Int64) {
    let time = CMTime(value: toMs, timescale: 1000)
    player?.seek(to: time)
  }

  func close() {
    displayLink?.invalidate()
    displayLink = nil
    player?.pause()
    player = nil
    videoOutput = nil
    lock.lock()
    currentBuffer = nil
    lock.unlock()
    if let id = textureId {
      textureRegistry.unregisterTexture(id)
      textureId = nil
    }
  }
}
