package com.creatorlens.app.camera

import android.content.ContentResolver
import android.net.Uri
import android.provider.OpenableColumns
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.charset.CharacterCodingException
import java.nio.charset.CodingErrorAction

/**
 * Result of reading a user-selected document or path safely for LUT import.
 */
data class PickedCubeDocument(
    val displayName: String,
    val uri: String,
    val content: String,
    val sizeBytes: Int,
)

/**
 * Storage Access Framework & scoped-storage-safe reader for `.cube` color presets.
 * Never requests broad storage permissions; reads user-granted `content://` URIs via ContentResolver.
 */
object SafDocumentHelper {
    const val MAX_CUBE_BYTES = 16 * 1024 * 1024 // 16 MB limit (65^3 text LUT is ~7-9 MB)

    fun readContentUri(contentResolver: ContentResolver, uri: Uri): PickedCubeDocument {
        val displayName = queryDisplayName(contentResolver, uri)
        validateCubeExtension(displayName)

        val bytes = contentResolver.openInputStream(uri)?.use { stream ->
            readBoundedBytes(stream)
        } ?: throw IllegalStateException("Unable to open \"$displayName\" from storage.")

        val content = decodeValidatedText(bytes, displayName)
        return PickedCubeDocument(
            displayName = displayName,
            uri = uri.toString(),
            content = content,
            sizeBytes = bytes.size,
        )
    }

    fun readPathOrUri(contentResolver: ContentResolver, pathOrUri: String): PickedCubeDocument {
        val trimmed = pathOrUri.trim()
        if (trimmed.isEmpty()) {
            throw IllegalArgumentException("Please enter a file path or choose a file using Browse Files.")
        }
        if (trimmed.startsWith("content://", ignoreCase = true)) {
            return readContentUri(contentResolver, Uri.parse(trimmed))
        }

        val normalizedPath = if (trimmed.startsWith("file://", ignoreCase = true)) {
            Uri.parse(trimmed).path ?: trimmed
        } else {
            trimmed
        }
        val file = File(normalizedPath)
        val displayName = file.name.ifBlank { "custom.cube" }
        validateCubeExtension(displayName)

        val looksLikeSharedStorage =
            normalizedPath.startsWith("/storage/") || normalizedPath.startsWith("/sdcard/")

        if (!file.exists()) {
            if (looksLikeSharedStorage) {
                throw SecurityException(
                    "Android blocks direct path access to shared folders for \"$displayName\". " +
                        "Tap \"Browse Files\" to select this .cube file.",
                )
            }
            throw IllegalStateException("Could not find a file at \"$trimmed\".")
        }

        if (!file.canRead()) {
            throw SecurityException(
                "Permission denied reading \"$displayName\". Tap \"Browse Files\" to open it.",
            )
        }

        val bytes = try {
            file.inputStream().use { readBoundedBytes(it) }
        } catch (se: SecurityException) {
            throw SecurityException(
                "Android blocks direct reading of \"$displayName\". Tap \"Browse Files\" to open it.",
                se,
            )
        }
        val content = decodeValidatedText(bytes, displayName)
        return PickedCubeDocument(
            displayName = displayName,
            uri = file.toURI().toString(),
            content = content,
            sizeBytes = bytes.size,
        )
    }

    fun queryDisplayName(contentResolver: ContentResolver, uri: Uri): String {
        runCatching {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) {
                            val name = cursor.getString(idx)?.trim()
                            if (!name.isNullOrEmpty()) return name
                        }
                    }
                }
        }
        val fallback = uri.lastPathSegment?.substringAfterLast('/')?.trim()
        return if (!fallback.isNullOrEmpty()) fallback else "custom.cube"
    }

    fun validateCubeExtension(fileName: String) {
        if (!fileName.lowercase().endsWith(".cube")) {
            throw IllegalArgumentException(
                "Unsupported file \"$fileName\". Please choose a .cube color preset file.",
            )
        }
    }

    fun readBoundedBytes(stream: java.io.InputStream, maxBytes: Int = MAX_CUBE_BYTES): ByteArray {
        val out = ByteArrayOutputStream()
        val buf = ByteArray(16 * 1024)
        var total = 0
        while (true) {
            val read = stream.read(buf)
            if (read <= 0) break
            total += read
            if (total > maxBytes) {
                throw IllegalArgumentException(
                    "This .cube file exceeds the 16 MB size limit.",
                )
            }
            out.write(buf, 0, read)
        }
        return out.toByteArray()
    }

    fun decodeValidatedText(bytes: ByteArray, displayName: String): String {
        if (bytes.isEmpty()) {
            throw IllegalArgumentException("The selected file \"$displayName\" is empty.")
        }
        val checkLen = bytes.size.coerceAtMost(4096)
        for (i in 0 until checkLen) {
            if (bytes[i] == 0.toByte()) {
                throw IllegalArgumentException(
                    "\"$displayName\" appears to be binary or corrupted, not a text .cube file.",
                )
            }
        }
        val decoder = Charsets.UTF_8.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT)
        val raw = try {
            decoder.decode(ByteBuffer.wrap(bytes)).toString()
        } catch (_: CharacterCodingException) {
            throw IllegalArgumentException(
                "\"$displayName\" is not valid UTF-8 text and could not be read as a .cube preset.",
            )
        }
        return stripUtf8Bom(raw)
    }

    fun stripUtf8Bom(text: String): String {
        return if (text.startsWith("\uFEFF")) text.substring(1) else text
    }
}
