package com.readapp.quran

import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.DataInputStream
import java.io.EOFException
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.security.MessageDigest
import java.util.zip.InflaterInputStream

/**
 * Pure Kotlin streaming binary patcher implementing the `RAPATCH1` wire format.
 *
 * Wire format:
 * - Bytes `0..7`: ASCII magic `"RAPATCH1"`
 * - Bytes `8..15`: `oldSize` (uint64 LE)
 * - Bytes `16..23`: `newSize` (uint64 LE)
 * - Bytes `24..55`: `oldSha256` (32 raw bytes)
 * - Bytes `56..87`: `newSha256` (32 raw bytes)
 * - Bytes `88..EOF`: zlib stream of sequential opcodes:
 *   - `0x00`: EOF
 *   - `0x01`: COPY (`oldOffset` uint64 LE, `length` uint64 LE)
 *   - `0x02`: ADD (`length` uint64 LE, `length` literal bytes)
 */
object AppPatcher {
  private val MAGIC = "RAPATCH1".toByteArray(Charsets.US_ASCII)
  private const val OP_EOF = 0x00
  private const val OP_COPY = 0x01
  private const val OP_ADD = 0x02
  private const val BUFFER_SIZE = 256 * 1024
  private const val PROGRESS_INTERVAL_BYTES = 1024 * 1024L

  fun sha256Hex(file: File): String {
    val digest = MessageDigest.getInstance("SHA-256")
    val buffer = ByteArray(BUFFER_SIZE)
    FileInputStream(file).use { input ->
      while (true) {
        val read = input.read(buffer)
        if (read <= 0) break
        digest.update(buffer, 0, read)
      }
    }
    return digest.digest().toHexLower()
  }

  fun applyPatch(
    oldFile: File,
    patchFile: File,
    outputFile: File,
    onProgress: ((Double) -> Unit)? = null,
  ): String {
    require(oldFile.exists() && oldFile.isFile) { "Old file does not exist: ${oldFile.path}" }
    require(patchFile.exists() && patchFile.isFile) { "Patch file does not exist: ${patchFile.path}" }

    val parentDir = outputFile.parentFile ?: throw IllegalArgumentException("Output file has no parent directory: ${outputFile.path}")
    if (!parentDir.exists()) {
      parentDir.mkdirs()
    }
    val partFile = File(parentDir, "${outputFile.name}.part")
    if (partFile.exists()) {
      partFile.delete()
    }

    var completed = false
    try {
      FileInputStream(patchFile).use { rawPatchIn ->
        val header = ByteArray(88)
        DataInputStream(rawPatchIn).readFully(header)

        for (i in MAGIC.indices) {
          if (header[i] != MAGIC[i]) {
            throw IllegalStateException("Invalid patch magic header")
          }
        }

        val oldSize = readUint64Le(header, 8)
        val newSize = readUint64Le(header, 16)
        if (oldSize < 0 || newSize < 0) {
          throw IllegalStateException("Invalid negative size in patch header")
        }

        val expectedOldSha256 = header.copyOfRange(24, 56).toHexLower()
        val expectedNewSha256 = header.copyOfRange(56, 88).toHexLower()

        val actualOldSize = oldFile.length()
        if (actualOldSize != oldSize) {
          throw IllegalStateException("Base file size mismatch: expected=$oldSize actual=$actualOldSize")
        }

        val actualOldSha256 = sha256Hex(oldFile)
        if (actualOldSha256 != expectedOldSha256) {
          throw IllegalStateException("Base file SHA-256 mismatch: expected=$expectedOldSha256 actual=$actualOldSha256")
        }

        val outDigest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(BUFFER_SIZE)
        val u64Buf = ByteArray(8)
        var bytesWritten = 0L
        var lastReportedBytes = 0L

        RandomAccessFile(oldFile, "r").use { oldRaf ->
          InflaterInputStream(BufferedInputStream(rawPatchIn, BUFFER_SIZE)).use { inflaterIn ->
            val opIn = DataInputStream(BufferedInputStream(inflaterIn, BUFFER_SIZE))
            BufferedOutputStream(FileOutputStream(partFile), BUFFER_SIZE).use { out ->
              var sawEof = false
              while (true) {
                val opcode = opIn.read()
                if (opcode == -1) {
                  throw EOFException("Unexpected end of patch stream before EOF opcode")
                }
                when (opcode) {
                  OP_EOF -> {
                    sawEof = true
                    break
                  }
                  OP_COPY -> {
                    opIn.readFully(u64Buf)
                    val oldOffset = readUint64Le(u64Buf, 0)
                    opIn.readFully(u64Buf)
                    val length = readUint64Le(u64Buf, 0)
                    if (oldOffset < 0 || length < 0 || oldOffset > oldSize - length) {
                      throw IllegalStateException("Out-of-bounds COPY op: offset=$oldOffset length=$length oldSize=$oldSize")
                    }
                    if (bytesWritten > newSize - length) {
                      throw IllegalStateException("COPY op exceeds target size: written=$bytesWritten length=$length newSize=$newSize")
                    }
                    oldRaf.seek(oldOffset)
                    var remaining = length
                    while (remaining > 0) {
                      val toRead = minOf(remaining, buffer.size.toLong()).toInt()
                      val read = oldRaf.read(buffer, 0, toRead)
                      if (read <= 0) {
                        throw EOFException("Unexpected EOF reading old file during COPY at offset=$oldOffset")
                      }
                      out.write(buffer, 0, read)
                      outDigest.update(buffer, 0, read)
                      remaining -= read
                      bytesWritten += read
                      if (onProgress != null && newSize > 0 && bytesWritten - lastReportedBytes >= PROGRESS_INTERVAL_BYTES) {
                        lastReportedBytes = bytesWritten
                        onProgress((bytesWritten.toDouble() / newSize).coerceIn(0.0, 1.0))
                      }
                    }
                  }
                  OP_ADD -> {
                    opIn.readFully(u64Buf)
                    val length = readUint64Le(u64Buf, 0)
                    if (length < 0 || bytesWritten > newSize - length) {
                      throw IllegalStateException("ADD op exceeds target size: written=$bytesWritten length=$length newSize=$newSize")
                    }
                    var remaining = length
                    while (remaining > 0) {
                      val toRead = minOf(remaining, buffer.size.toLong()).toInt()
                      val read = opIn.read(buffer, 0, toRead)
                      if (read <= 0) {
                        throw EOFException("Unexpected EOF reading ADD payload")
                      }
                      out.write(buffer, 0, read)
                      outDigest.update(buffer, 0, read)
                      remaining -= read
                      bytesWritten += read
                      if (onProgress != null && newSize > 0 && bytesWritten - lastReportedBytes >= PROGRESS_INTERVAL_BYTES) {
                        lastReportedBytes = bytesWritten
                        onProgress((bytesWritten.toDouble() / newSize).coerceIn(0.0, 1.0))
                      }
                    }
                  }
                  else -> throw IllegalStateException("Unknown patch opcode: 0x${opcode.toString(16)}")
                }
              }

              if (!sawEof) {
                throw IllegalStateException("Patch stream terminated without EOF opcode")
              }
              out.flush()
            }
          }
        }

        if (bytesWritten != newSize) {
          throw IllegalStateException("Patched file size mismatch: expected=$newSize actual=$bytesWritten")
        }

        val actualNewSha256 = outDigest.digest().toHexLower()
        if (actualNewSha256 != expectedNewSha256) {
          throw IllegalStateException("Patched file SHA-256 mismatch: expected=$expectedNewSha256 actual=$actualNewSha256")
        }

        if (outputFile.exists() && !outputFile.delete()) {
          throw IllegalStateException("Failed to remove existing output file: ${outputFile.path}")
        }
        if (!partFile.renameTo(outputFile)) {
          partFile.copyTo(outputFile, overwrite = true)
          partFile.delete()
        }
        onProgress?.invoke(1.0)
        completed = true
        return actualNewSha256
      }
    } finally {
      if (!completed && partFile.exists()) {
        partFile.delete()
      }
    }
  }

  private fun readUint64Le(bytes: ByteArray, offset: Int): Long {
    var result = 0L
    for (i in 0 until 8) {
      result = result or ((bytes[offset + i].toLong() and 0xFFL) shl (8 * i))
    }
    return result
  }

  private fun ByteArray.toHexLower(): String {
    val hexChars = "0123456789abcdef".toCharArray()
    val out = CharArray(size * 2)
    for (i in indices) {
      val v = this[i].toInt() and 0xFF
      out[i * 2] = hexChars[v ushr 4]
      out[i * 2 + 1] = hexChars[v and 0x0F]
    }
    return String(out)
  }
}
