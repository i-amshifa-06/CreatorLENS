package com.creatorlens.app

import com.creatorlens.app.camera.SafDocumentHelper
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test
import java.io.ByteArrayInputStream

class SafDocumentHelperTest {
    @Test
    fun `validateCubeExtension accepts cube case insensitively and rejects others`() {
        SafDocumentHelper.validateCubeExtension("CREATORLENS_Cinematic_One_33.cube")
        SafDocumentHelper.validateCubeExtension("My Space Look 33.CUBE")

        assertThrows(IllegalArgumentException::class.java) {
            SafDocumentHelper.validateCubeExtension("photo.jpg")
        }
        assertThrows(IllegalArgumentException::class.java) {
            SafDocumentHelper.validateCubeExtension("notes.txt")
        }
    }

    @Test
    fun `decodeValidatedText strips UTF8 BOM and rejects binary payloads`() {
        val withBom = "\uFEFFTITLE \"Cinema\"\nLUT_3D_SIZE 33\n".toByteArray(Charsets.UTF_8)
        val decoded = SafDocumentHelper.decodeValidatedText(withBom, "Cinema 33.cube")
        assertEquals("TITLE \"Cinema\"\nLUT_3D_SIZE 33\n", decoded)

        val binary = byteArrayOf(0x00, 0x01, 0x02, 0x41)
        assertThrows(IllegalArgumentException::class.java) {
            SafDocumentHelper.decodeValidatedText(binary, "corrupt.cube")
        }

        assertThrows(IllegalArgumentException::class.java) {
            SafDocumentHelper.decodeValidatedText(ByteArray(0), "empty.cube")
        }
    }

    @Test
    fun `readBoundedBytes enforces size limit cleanly`() {
        val sample = "LUT_3D_SIZE 17\n".repeat(10).toByteArray(Charsets.UTF_8)
        val read = SafDocumentHelper.readBoundedBytes(ByteArrayInputStream(sample), maxBytes = 1024)
        assertEquals(sample.size, read.size)

        assertThrows(IllegalArgumentException::class.java) {
            SafDocumentHelper.readBoundedBytes(ByteArrayInputStream(sample), maxBytes = 32)
        }
    }
}
