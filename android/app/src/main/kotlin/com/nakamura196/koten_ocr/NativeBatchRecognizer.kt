package com.nakamura196.koten_ocr

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import kotlinx.coroutines.*
import java.io.File
import java.nio.FloatBuffer
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Native batch recognizer that runs the full recognition pipeline
 * (crop → preprocess → inference) in parallel using Kotlin coroutines.
 */
class NativeBatchRecognizer {

    private var env: OrtEnvironment? = null
    private var session: OrtSession? = null
    private var charList: List<Char> = emptyList()
    private var inputWidth: Int = 384
    private var inputHeight: Int = 32

    fun loadModel(modelPath: String, charsetPath: String, width: Int, height: Int) {
        env = OrtEnvironment.getEnvironment()
        val opts = OrtSession.SessionOptions()
        opts.setIntraOpNumThreads(1) // Minimize per-session threads to maximize parallelism
        session = env!!.createSession(modelPath, opts)
        charList = loadCharset(charsetPath)
        inputWidth = width
        inputHeight = height
    }

    /**
     * Full pipeline: crop regions from RGBA image, preprocess, and recognize in parallel.
     * [rgbaPixels] - Full image as RGBA bytes.
     * [imageWidth], [imageHeight] - Image dimensions.
     * [boxes] - List of [x1, y1, x2, y2] bounding boxes.
     * [concurrency] - Number of parallel tasks.
     */
    fun recognizeRegions(
        rgbaPixels: ByteArray,
        imageWidth: Int,
        imageHeight: Int,
        boxes: List<IntArray>,
        concurrency: Int = 4
    ): List<String> {
        val sess = session ?: throw IllegalStateException("Model not loaded")
        val ortEnv = env ?: throw IllegalStateException("Environment not initialized")

        @OptIn(ExperimentalCoroutinesApi::class)
        val dispatcher = Dispatchers.Default.limitedParallelism(concurrency)

        return runBlocking {
            boxes.map { box ->
                async(dispatcher) {
                    val tensor = cropAndPreprocess(rgbaPixels, imageWidth, imageHeight, box)
                    recognizeSingle(ortEnv, sess, tensor)
                }
            }.awaitAll()
        }
    }

    private fun cropAndPreprocess(
        rgbaPixels: ByteArray,
        imgW: Int,
        imgH: Int,
        box: IntArray
    ): FloatArray {
        val x = box[0].coerceIn(0, imgW - 1)
        val y = box[1].coerceIn(0, imgH - 1)
        val w = (box[2] - box[0]).coerceIn(1, imgW - x)
        val h = (box[3] - box[1]).coerceIn(1, imgH - y)

        // Crop region from RGBA image
        val cropped = ByteArray(w * h * 4)
        for (row in 0 until h) {
            val srcOffset = ((y + row) * imgW + x) * 4
            val dstOffset = row * w * 4
            System.arraycopy(rgbaPixels, srcOffset, cropped, dstOffset, w * 4)
        }

        // Preprocess for PARSeq
        return preprocessPARSeq(cropped, w, h)
    }

    private fun preprocessPARSeq(rgbaPixels: ByteArray, width: Int, height: Int): FloatArray {
        var pixels = rgbaPixels
        var w = width
        var h = height

        // Rotate 90 CCW if taller than wide (vertical text)
        if (h > w) {
            val result = rotatePixels90CCW(pixels, w, h)
            pixels = result.first
            w = result.second
            h = result.third
        }

        // Resize to inputWidth x inputHeight
        val resized = resizeRGBA(pixels, w, h, inputWidth, inputHeight)

        // Normalize to [-1, 1] and convert to NCHW
        val pixelCount = inputWidth * inputHeight
        val tensor = FloatArray(3 * pixelCount)

        for (y2 in 0 until inputHeight) {
            for (x2 in 0 until inputWidth) {
                val pixelIdx = (y2 * inputWidth + x2) * 4
                val tensorBase = y2 * inputWidth + x2
                for (c in 0..2) {
                    val value = (resized[pixelIdx + c].toInt() and 0xFF).toFloat()
                    tensor[c * pixelCount + tensorBase] = value / 127.5f - 1.0f
                }
            }
        }

        return tensor
    }

    private fun rotatePixels90CCW(pixels: ByteArray, width: Int, height: Int): Triple<ByteArray, Int, Int> {
        val newWidth = height
        val newHeight = width
        val rotated = ByteArray(newWidth * newHeight * 4)

        for (y in 0 until height) {
            for (x in 0 until width) {
                val srcIdx = (y * width + x) * 4
                val newX = y
                val newY = width - 1 - x
                val dstIdx = (newY * newWidth + newX) * 4
                rotated[dstIdx] = pixels[srcIdx]
                rotated[dstIdx + 1] = pixels[srcIdx + 1]
                rotated[dstIdx + 2] = pixels[srcIdx + 2]
                rotated[dstIdx + 3] = pixels[srcIdx + 3]
            }
        }

        return Triple(rotated, newWidth, newHeight)
    }

    private fun resizeRGBA(src: ByteArray, srcW: Int, srcH: Int, dstW: Int, dstH: Int): ByteArray {
        val dst = ByteArray(dstW * dstH * 4)
        val xRatio = if (dstW > 1) (srcW - 1).toDouble() / (dstW - 1) else 0.0
        val yRatio = if (dstH > 1) (srcH - 1).toDouble() / (dstH - 1) else 0.0

        for (y in 0 until dstH) {
            val srcY = y * yRatio
            val y0 = srcY.toInt().coerceIn(0, srcH - 1)
            val y1 = (y0 + 1).coerceIn(0, srcH - 1)
            val fy = srcY - y0

            for (x in 0 until dstW) {
                val srcX = x * xRatio
                val x0 = srcX.toInt().coerceIn(0, srcW - 1)
                val x1 = (x0 + 1).coerceIn(0, srcW - 1)
                val fx = srcX - x0

                val dstIdx = (y * dstW + x) * 4
                val idx00 = (y0 * srcW + x0) * 4
                val idx10 = (y0 * srcW + x1) * 4
                val idx01 = (y1 * srcW + x0) * 4
                val idx11 = (y1 * srcW + x1) * 4

                for (c in 0..3) {
                    val v00 = (src[idx00 + c].toInt() and 0xFF).toDouble()
                    val v10 = (src[idx10 + c].toInt() and 0xFF).toDouble()
                    val v01 = (src[idx01 + c].toInt() and 0xFF).toDouble()
                    val v11 = (src[idx11 + c].toInt() and 0xFF).toDouble()

                    val top = v00 + (v10 - v00) * fx
                    val bottom = v01 + (v11 - v01) * fx
                    val value = top + (bottom - top) * fy

                    dst[dstIdx + c] = value.roundToInt().coerceIn(0, 255).toByte()
                }
            }
        }
        return dst
    }

    private fun recognizeSingle(ortEnv: OrtEnvironment, sess: OrtSession, tensorData: FloatArray): String {
        val shape = longArrayOf(1, 3, inputHeight.toLong(), inputWidth.toLong())
        val buffer = FloatBuffer.wrap(tensorData)
        val inputTensor = OnnxTensor.createTensor(ortEnv, buffer, shape)

        return inputTensor.use {
            val inputName = sess.inputNames.first()
            val results = sess.run(mapOf(inputName to inputTensor))
            results.use {
                val outputName = sess.outputNames.first()
                val output = results[outputName]
                if (output.isPresent) {
                    @Suppress("UNCHECKED_CAST")
                    val logits = output.get().value as Array<Array<FloatArray>>
                    greedyDecode(logits[0])
                } else {
                    ""
                }
            }
        }
    }

    private fun greedyDecode(logits: Array<FloatArray>): String {
        val sb = StringBuilder()
        for (timestep in logits) {
            var maxIdx = 0
            var maxVal = Float.NEGATIVE_INFINITY
            for (i in timestep.indices) {
                if (timestep[i] > maxVal) {
                    maxVal = timestep[i]
                    maxIdx = i
                }
            }
            if (maxIdx == 0) break
            val charIdx = maxIdx - 1
            if (charIdx in charList.indices) {
                sb.append(charList[charIdx])
            }
        }
        return sb.toString()
    }

    private fun loadCharset(path: String): List<Char> {
        val content = File(path).readText(Charsets.UTF_8)
        val keyIndex = content.indexOf("charset_train:")
        if (keyIndex < 0) return emptyList()
        val afterKey = content.substring(keyIndex + "charset_train:".length)
        val firstQuote = afterKey.indexOf('"')
        if (firstQuote < 0) return emptyList()
        val afterFirstQuote = afterKey.substring(firstQuote + 1)
        val result = StringBuilder()
        var escaped = false
        for (ch in afterFirstQuote) {
            if (escaped) {
                when (ch) {
                    '"' -> result.append('"')
                    '\\' -> result.append('\\')
                    'n' -> result.append('\n')
                    't' -> result.append('\t')
                    else -> result.append(ch)
                }
                escaped = false
            } else if (ch == '\\') {
                escaped = true
            } else if (ch == '"') {
                break
            } else {
                result.append(ch)
            }
        }
        return result.toString().toList()
    }

    /**
     * Full pipeline from file: decode image, then crop+preprocess+recognize all regions in parallel.
     */
    /**
     * Recognize regions from file using Bitmap.createBitmap crop
     * to avoid full-image RGBA conversion (saves ~132MB for large images).
     */
    fun recognizeRegionsFromFile(
        filePath: String,
        boxes: List<IntArray>,
        concurrency: Int = 4
    ): List<String> {
        val sess = session ?: throw IllegalStateException("Model not loaded")
        val ortEnv = env ?: throw IllegalStateException("Environment not initialized")

        val bitmap = android.graphics.BitmapFactory.decodeFile(filePath)
            ?: throw IllegalArgumentException("Failed to decode: $filePath")

        @OptIn(ExperimentalCoroutinesApi::class)
        val dispatcher = Dispatchers.Default.limitedParallelism(concurrency)

        val results = runBlocking {
            boxes.map { box ->
                async(dispatcher) {
                    val x = box[0].coerceIn(0, bitmap.width - 1)
                    val y = box[1].coerceIn(0, bitmap.height - 1)
                    val w = (box[2] - box[0]).coerceIn(1, bitmap.width - x)
                    val h = (box[3] - box[1]).coerceIn(1, bitmap.height - y)

                    // Crop using Bitmap (efficient, no full-image conversion)
                    val cropped = android.graphics.Bitmap.createBitmap(bitmap, x, y, w, h)
                    val intPixels = IntArray(w * h)
                    cropped.getPixels(intPixels, 0, w, 0, 0, w, h)
                    cropped.recycle()

                    val rgba = ByteArray(w * h * 4)
                    for (i in intPixels.indices) {
                        val p = intPixels[i]
                        val idx = i * 4
                        rgba[idx] = ((p shr 16) and 0xFF).toByte()
                        rgba[idx + 1] = ((p shr 8) and 0xFF).toByte()
                        rgba[idx + 2] = (p and 0xFF).toByte()
                        rgba[idx + 3] = ((p shr 24) and 0xFF).toByte()
                    }

                    val tensor = preprocessPARSeq(rgba, w, h)
                    recognizeSingle(ortEnv, sess, tensor)
                }
            }.awaitAll()
        }

        bitmap.recycle()
        return results
    }

    fun close() {
        session?.close()
        session = null
        env?.close()
        env = null
    }
}
