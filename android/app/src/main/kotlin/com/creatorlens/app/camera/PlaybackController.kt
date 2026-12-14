package com.creatorlens.app.camera

import android.media.MediaPlayer
import android.view.Surface
import com.creatorlens.app.PlaybackSessionInfo
import io.flutter.view.TextureRegistry
import java.io.File

/**
 * Native MediaPlayer + Flutter Texture playback controller for recorded sessions
 * in VideoPreviewScreen.
 */
class PlaybackController(private val textureRegistry: TextureRegistry) {
    private var textureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var surface: Surface? = null
    private var mediaPlayer: MediaPlayer? = null

    fun open(filePath: String): PlaybackSessionInfo {
        close()
        val file = File(filePath)
        require(file.exists() && file.length() > 0L) {
            "Video file not found: $filePath"
        }

        val entry = textureRegistry.createSurfaceTexture()
        textureEntry = entry
        val surf = Surface(entry.surfaceTexture())
        surface = surf

        val player = MediaPlayer().apply {
            setDataSource(file.absolutePath)
            setSurface(surf)
            isLooping = true
            prepare()
            start()
        }
        mediaPlayer = player

        val w = player.videoWidth.coerceAtLeast(16)
        val h = player.videoHeight.coerceAtLeast(16)
        entry.surfaceTexture().setDefaultBufferSize(w, h)

        return PlaybackSessionInfo(
            textureId = entry.id(),
            width = w.toLong(),
            height = h.toLong(),
            durationMs = player.duration.toLong().coerceAtLeast(0L),
        )
    }

    fun setPlaying(playing: Boolean) {
        val player = mediaPlayer ?: return
        if (playing && !player.isPlaying) {
            player.start()
        } else if (!playing && player.isPlaying) {
            player.pause()
        }
    }

    fun seekTo(positionMs: Long) {
        mediaPlayer?.seekTo(positionMs.toInt())
    }

    fun close() {
        try {
            mediaPlayer?.stop()
        } catch (_: Throwable) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Throwable) {
        }
        mediaPlayer = null
        surface?.release()
        surface = null
        textureEntry?.release()
        textureEntry = null
    }
}
