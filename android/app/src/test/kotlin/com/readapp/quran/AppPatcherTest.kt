package com.readapp.quran

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.security.MessageDigest
import java.util.zip.Deflater

class AppPatcherTest {

  @get:Rule
  val tempFolder = TemporaryFolder()

  private fun sha256(bytes: ByteArray): ByteArray {
    return MessageDigest.getInstance("SHA-256").digest(bytes)
  }

  private fun sha256Hex(bytes: ByteArray): String {
    return sha256(bytes).joinToString("") { "%02x".format(it) }
  }

  private fun zlibCompress(raw: ByteArray): ByteArray {
    val deflater = Deflater(Deflater.DEFAULT_COMPRESSION)
    deflater.setInput(raw)
    deflater.finish()
    val out = ByteArrayOutputStream()
    val buf = ByteArray(1024)
    while (!deflater.finished()) {
      val count = deflater.deflate(buf)
      out.write(buf, 0, count)
    }
    deflater.end()
    return out.toByteArray()
  }

  private fun buildPatchBytes(
    oldData: ByteArray,
    newData: ByteArray,
    ops: ByteArray,
    oldShaOverride: ByteArray? = null,
    newShaOverride: ByteArray? = null,
    magic: String = "RAPATCH1",
  ): ByteArray {
    val header = ByteBuffer.allocate(88).order(ByteOrder.LITTLE_ENDIAN)
    header.put(magic.toByteArray(Charsets.US_ASCII))
    header.putLong(oldData.size.toLong())
    header.putLong(newData.size.toLong())
    header.put(oldShaOverride ?: sha256(oldData))
    header.put(newShaOverride ?: sha256(newData))
    val compressed = zlibCompress(ops)
    return header.array() + compressed
  }

  private fun encodeCopyOp(offset: Long, length: Long): ByteArray {
    return ByteBuffer.allocate(17).order(ByteOrder.LITTLE_ENDIAN)
      .put(0x01.toByte())
      .putLong(offset)
      .putLong(length)
      .array()
  }

  private fun encodeAddOp(data: ByteArray): ByteArray {
    return ByteBuffer.allocate(9 + data.size).order(ByteOrder.LITTLE_ENDIAN)
      .put(0x02.toByte())
      .putLong(data.size.toLong())
      .put(data)
      .array()
  }

  @Test
  fun applyPatch_reconstructsExactTargetAndVerifiesSha256() {
    val prefix = "HEADER_OLD_".repeat(50).toByteArray()
    val shared = ByteArray(250_000) { i -> ((i * 31) and 0xFF).toByte() }
    val suffix = "TAIL_NEW_DATA_".repeat(120).toByteArray()

    val oldData = prefix + shared
    val added = "NEW_HEADER_V2_".repeat(40).toByteArray()
    val newData = added + shared + suffix

    val ops = encodeAddOp(added) +
      encodeCopyOp(prefix.size.toLong(), shared.size.toLong()) +
      encodeAddOp(suffix) +
      byteArrayOf(0x00)

    val oldFile = tempFolder.newFile("old.apk").apply { writeBytes(oldData) }
    val patchFile = tempFolder.newFile("update.patch").apply {
      writeBytes(buildPatchBytes(oldData, newData, ops))
    }
    val outFile = File(tempFolder.root, "new.apk")

    val reportedSha = AppPatcher.applyPatch(oldFile, patchFile, outFile)

    assertEquals(sha256Hex(newData), reportedSha)
    assertArrayEquals(newData, outFile.readBytes())
    assertFalse(File(tempFolder.root, "new.apk.part").exists())
  }

  @Test
  fun applyPatch_rejectsWrongMagicAndLeavesNoTempFile() {
    val data = "hello world".toByteArray()
    val oldFile = tempFolder.newFile("old.apk").apply { writeBytes(data) }
    val patchFile = tempFolder.newFile("bad.patch").apply {
      writeBytes(buildPatchBytes(data, data, byteArrayOf(0x00), magic = "BADMAGIC"))
    }
    val outFile = File(tempFolder.root, "out.apk")

    var threw = false
    try {
      AppPatcher.applyPatch(oldFile, patchFile, outFile)
    } catch (e: IllegalStateException) {
      threw = true
    }
    assertTrue(threw)
    assertFalse(outFile.exists())
    assertFalse(File(tempFolder.root, "out.apk.part").exists())
  }

  @Test
  fun applyPatch_rejectsOldShaMismatch() {
    val oldData = "old-v1".toByteArray()
    val wrongOld = "old-v2".toByteArray()
    val patchFile = tempFolder.newFile("mismatch.patch").apply {
      writeBytes(
        buildPatchBytes(
          oldData,
          oldData,
          encodeCopyOp(0, oldData.size.toLong()) + byteArrayOf(0x00),
          oldShaOverride = sha256(wrongOld),
        ),
      )
    }
    val oldFile = tempFolder.newFile("old.apk").apply { writeBytes(oldData) }
    val outFile = File(tempFolder.root, "out.apk")

    var threw = false
    try {
      AppPatcher.applyPatch(oldFile, patchFile, outFile)
    } catch (e: IllegalStateException) {
      threw = true
    }
    assertTrue(threw)
    assertFalse(outFile.exists())
  }

  @Test
  fun applyPatch_rejectsOutOfBoundsCopyAndTargetShaMismatch() {
    val oldData = "abcdef".toByteArray()
    val newData = "abcdef".toByteArray()
    val oldFile = tempFolder.newFile("old.apk").apply { writeBytes(oldData) }

    val oobPatch = tempFolder.newFile("oob.patch").apply {
      writeBytes(
        buildPatchBytes(
          oldData,
          newData,
          encodeCopyOp(3, 10) + byteArrayOf(0x00),
        ),
      )
    }
    val outFile = File(tempFolder.root, "out1.apk")
    var oobThrew = false
    try {
      AppPatcher.applyPatch(oldFile, oobPatch, outFile)
    } catch (e: IllegalStateException) {
      oobThrew = true
    }
    assertTrue(oobThrew)
    assertFalse(outFile.exists())
    assertFalse(File(tempFolder.root, "out1.apk.part").exists())

    val badShaPatch = tempFolder.newFile("badsha.patch").apply {
      writeBytes(
        buildPatchBytes(
          oldData,
          newData,
          encodeCopyOp(0, oldData.size.toLong()) + byteArrayOf(0x00),
          newShaOverride = sha256("xyz123".toByteArray()),
        ),
      )
    }
    val outFile2 = File(tempFolder.root, "out2.apk")
    var badShaThrew = false
    try {
      AppPatcher.applyPatch(oldFile, badShaPatch, outFile2)
    } catch (e: IllegalStateException) {
      badShaThrew = true
    }
    assertTrue(badShaThrew)
    assertFalse(outFile2.exists())
    assertFalse(File(tempFolder.root, "out2.apk.part").exists())
  }

  @Test
  fun applyPatch_verifiesCrossLanguagePatchIfProvided() {
    val oldPath = System.getenv("RAPATCH_TEST_OLD") ?: return
    val patchPath = System.getenv("RAPATCH_TEST_PATCH") ?: return
    val expectedNewPath = System.getenv("RAPATCH_TEST_NEW") ?: return
    val outFile = File(tempFolder.root, "cross_lang.apk")

    val reportedSha = AppPatcher.applyPatch(File(oldPath), File(patchPath), outFile)
    val expectedBytes = File(expectedNewPath).readBytes()
    assertEquals(sha256Hex(expectedBytes), reportedSha)
    assertArrayEquals(expectedBytes, outFile.readBytes())
  }
}
