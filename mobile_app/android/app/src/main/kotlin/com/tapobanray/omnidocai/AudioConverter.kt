package com.tapobanray.omnidocai

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.floor

/**
 * Decodes any Android-supported audio container/codec (.mp3, .m4a, .aac, .ogg, .flac, .wav)
 * using platform MediaExtractor + MediaCodec and writes a 16 kHz mono 16-bit PCM WAV file
 * suitable for whisper.cpp without altering the original file.
 */
object AudioConverter {
    private const val TARGET_SAMPLE_RATE = 16000
    private const val TIMEOUT_US = 10_000L

    fun convertToWav16k(inputPath: String, outputPath: String) {
        val inputFile = File(inputPath)
        if (!inputFile.exists()) {
            throw IllegalArgumentException("Input audio file does not exist: $inputPath")
        }

        val outputFile = File(outputPath)
        outputFile.parentFile?.mkdirs()

        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        var pcmBytesWritten = 0L

        try {
            extractor.setDataSource(inputPath)
            val audioTrackIndex = findAudioTrackIndex(extractor)
            if (audioTrackIndex < 0) {
                throw IllegalArgumentException("No audio track found in $inputPath")
            }

            extractor.selectTrack(audioTrackIndex)
            val inputFormat = extractor.getTrackFormat(audioTrackIndex)
            val mime = inputFormat.getString(MediaFormat.KEY_MIME)
                ?: throw IllegalArgumentException("Audio track MIME type is missing")

            var sampleRate = inputFormat.getIntegerOrDefault(MediaFormat.KEY_SAMPLE_RATE, 44100)
            var channelCount = inputFormat.getIntegerOrDefault(MediaFormat.KEY_CHANNEL_COUNT, 1)
            var pcmEncoding = inputFormat.getIntegerOrDefault(
                MediaFormat.KEY_PCM_ENCODING,
                AudioFormat.ENCODING_PCM_16BIT
            )

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(inputFormat, null, null, 0)
            codec.start()

            val resampler = StreamingMonoResampler(sampleRate, TARGET_SAMPLE_RATE)

            BufferedOutputStream(FileOutputStream(outputFile)).use { bos ->
                // Write 44-byte placeholder WAV header
                bos.write(ByteArray(44))

                val bufferInfo = MediaCodec.BufferInfo()
                var sawInputEOS = false
                var sawOutputEOS = false
                val sampleOutBuf = ByteArray(2)

                while (!sawOutputEOS) {
                    if (!sawInputEOS) {
                        val inputIndex = codec.dequeueInputBuffer(TIMEOUT_US)
                        if (inputIndex >= 0) {
                            val inputBuffer = codec.getInputBuffer(inputIndex)
                            if (inputBuffer != null) {
                                val sampleSize = extractor.readSampleData(inputBuffer, 0)
                                if (sampleSize < 0) {
                                    codec.queueInputBuffer(
                                        inputIndex,
                                        0,
                                        0,
                                        0L,
                                        MediaCodec.BUFFER_FLAG_END_OF_STREAM
                                    )
                                    sawInputEOS = true
                                } else {
                                    codec.queueInputBuffer(
                                        inputIndex,
                                        0,
                                        sampleSize,
                                        extractor.sampleTime,
                                        0
                                    )
                                    extractor.advance()
                                }
                            }
                        }
                    }

                    val outputIndex = codec.dequeueOutputBuffer(bufferInfo, TIMEOUT_US)
                    when {
                        outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            val outFormat = codec.outputFormat
                            sampleRate = outFormat.getIntegerOrDefault(
                                MediaFormat.KEY_SAMPLE_RATE,
                                sampleRate
                            )
                            channelCount = outFormat.getIntegerOrDefault(
                                MediaFormat.KEY_CHANNEL_COUNT,
                                channelCount
                            )
                            pcmEncoding = outFormat.getIntegerOrDefault(
                                MediaFormat.KEY_PCM_ENCODING,
                                AudioFormat.ENCODING_PCM_16BIT
                            )
                            resampler.updateSourceRate(sampleRate)
                        }

                        outputIndex >= 0 -> {
                            val outputBuffer = codec.getOutputBuffer(outputIndex)
                            if (outputBuffer != null && bufferInfo.size > 0) {
                                val monoChunk = decodeToMonoFloats(
                                    buffer = outputBuffer,
                                    offset = bufferInfo.offset,
                                    size = bufferInfo.size,
                                    channels = channelCount.coerceAtLeast(1),
                                    pcmEncoding = pcmEncoding
                                )
                                resampler.processChunk(monoChunk) { sample ->
                                    writePcm16Sample(sample, sampleOutBuf, bos)
                                    pcmBytesWritten += 2
                                }
                            }

                            codec.releaseOutputBuffer(outputIndex, false)
                            if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                sawOutputEOS = true
                            }
                        }
                    }
                }

                resampler.flushTail { sample ->
                    writePcm16Sample(sample, sampleOutBuf, bos)
                    pcmBytesWritten += 2
                }
                bos.flush()
            }

            if (pcmBytesWritten == 0L) {
                throw IllegalStateException("Decoded audio produced 0 PCM bytes")
            }

            patchWavHeader(outputFile, pcmBytesWritten, TARGET_SAMPLE_RATE)
        } catch (t: Throwable) {
            if (outputFile.exists()) {
                outputFile.delete()
            }
            throw t
        } finally {
            try {
                codec?.stop()
            } catch (_: Throwable) {
            }
            try {
                codec?.release()
            } catch (_: Throwable) {
            }
            try {
                extractor.release()
            } catch (_: Throwable) {
            }
        }
    }

    private fun findAudioTrackIndex(extractor: MediaExtractor): Int {
        for (i in 0 until extractor.trackCount) {
            val format = extractor.getTrackFormat(i)
            val mime = format.getString(MediaFormat.KEY_MIME)
            if (mime != null && mime.startsWith("audio/")) {
                return i
            }
        }
        return -1
    }

    private fun MediaFormat.getIntegerOrDefault(key: String, defaultValue: Int): Int {
        return if (containsKey(key)) getInteger(key) else defaultValue
    }

    private fun decodeToMonoFloats(
        buffer: ByteBuffer,
        offset: Int,
        size: Int,
        channels: Int,
        pcmEncoding: Int
    ): FloatArray {
        val slice = buffer.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        slice.position(offset)
        slice.limit(offset + size)

        val bytesPerSample = when (pcmEncoding) {
            AudioFormat.ENCODING_PCM_8BIT -> 1
            AudioFormat.ENCODING_PCM_FLOAT -> 4
            else -> 2
        }
        val frameBytes = bytesPerSample * channels
        val frameCount = if (frameBytes > 0) size / frameBytes else 0
        val mono = FloatArray(frameCount)

        for (frame in 0 until frameCount) {
            var sum = 0f
            for (ch in 0 until channels) {
                val sample = when (pcmEncoding) {
                    AudioFormat.ENCODING_PCM_8BIT -> {
                        val unsigned = slice.get().toInt() and 0xFF
                        (unsigned - 128) / 128.0f
                    }
                    AudioFormat.ENCODING_PCM_FLOAT -> {
                        slice.float.coerceIn(-1.0f, 1.0f)
                    }
                    else -> {
                        slice.short / 32768.0f
                    }
                }
                sum += sample
            }
            mono[frame] = (sum / channels).coerceIn(-1.0f, 1.0f)
        }
        return mono
    }

    private fun writePcm16Sample(
        sample: Float,
        scratch: ByteArray,
        out: BufferedOutputStream
    ) {
        val clamped = sample.coerceIn(-1.0f, 1.0f)
        val pcm16 = (clamped * 32767.0f).toInt().coerceIn(-32768, 32767)
        scratch[0] = (pcm16 and 0xFF).toByte()
        scratch[1] = ((pcm16 ushr 8) and 0xFF).toByte()
        out.write(scratch, 0, 2)
    }

    private fun patchWavHeader(file: File, dataBytes: Long, sampleRate: Int) {
        val channels = 1
        val bitsPerSample = 16
        val byteRate = sampleRate * channels * (bitsPerSample / 8)
        val blockAlign = channels * (bitsPerSample / 8)
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)

        header.put('R'.code.toByte())
        header.put('I'.code.toByte())
        header.put('F'.code.toByte())
        header.put('F'.code.toByte())
        header.putInt((36L + dataBytes).toInt())
        header.put('W'.code.toByte())
        header.put('A'.code.toByte())
        header.put('V'.code.toByte())
        header.put('E'.code.toByte())

        header.put('f'.code.toByte())
        header.put('m'.code.toByte())
        header.put('t'.code.toByte())
        header.put(' '.code.toByte())
        header.putInt(16)
        header.putShort(1) // PCM
        header.putShort(channels.toShort())
        header.putInt(sampleRate)
        header.putInt(byteRate)
        header.putShort(blockAlign.toShort())
        header.putShort(bitsPerSample.toShort())

        header.put('d'.code.toByte())
        header.put('a'.code.toByte())
        header.put('t'.code.toByte())
        header.put('a'.code.toByte())
        header.putInt(dataBytes.toInt())

        RandomAccessFile(file, "rw").use { raf ->
            raf.seek(0)
            raf.write(header.array())
        }
    }

    private class StreamingMonoResampler(
        srcRate: Int,
        private val dstRate: Int
    ) {
        private var step: Double = srcRate.toDouble() / dstRate.toDouble()
        private var prevSample: Float = 0f
        private var hasPrev: Boolean = false
        private var phase: Double = 0.0

        fun updateSourceRate(newRate: Int) {
            if (newRate > 0) {
                step = newRate.toDouble() / dstRate.toDouble()
            }
        }

        inline fun processChunk(samples: FloatArray, onSample: (Float) -> Unit) {
            val n = samples.size
            if (n == 0) return

            if (!hasPrev) {
                prevSample = samples[0]
                hasPrev = true
                phase = 0.0
            }

            while (phase < n.toDouble()) {
                val idx = floor(phase).toInt()
                val nextIdx = idx + 1
                if (nextIdx >= n) {
                    break
                }
                val frac = (phase - idx).toFloat()
                val s0 = if (idx < 0) prevSample else samples[idx]
                val s1 = if (nextIdx < 0) prevSample else samples[nextIdx]
                onSample(s0 + (s1 - s0) * frac)
                phase += step
            }

            prevSample = samples[n - 1]
            phase -= n.toDouble()
        }

        inline fun flushTail(onSample: (Float) -> Unit) {
            if (hasPrev && phase <= 0.0) {
                onSample(prevSample)
            }
        }
    }
}
