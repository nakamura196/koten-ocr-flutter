package com.nakamura196.koten_ocr

import android.graphics.BitmapFactory
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Native image processing: decode + preprocess for detection models.
 * Subsamples large images to avoid OOM. Writes tensor to file to avoid
 * method channel size limits.
 */
class NativeImageProcessor {
    companion object {

        fun decodeAndPreprocessRTMDet(filePath: String, inputSize: Int = 1024): Map<String, Any> {
            val origDims = getImageDimensions(filePath)

            // Subsample if much larger than needed
            var sampleSize = 1
            val maxDim = max(origDims.first, origDims.second)
            while (maxDim / sampleSize > inputSize * 2) sampleSize *= 2

            val opts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            val bitmap = BitmapFactory.decodeFile(filePath, opts)
                ?: throw IllegalArgumentException("Failed to decode: $filePath")

            val w = bitmap.width
            val h = bitmap.height
            val rgbaPixels = bitmapToRGBA(bitmap)
            bitmap.recycle()

            val tensor = buildRTMDetTensor(rgbaPixels, w, h, inputSize)
            val tensorFile = File("$filePath.rtmdet_tensor")
            tensorFile.writeBytes(tensor)

            // Return original dimensions for coordinate scaling
            return mapOf("width" to origDims.first, "height" to origDims.second, "tensorPath" to tensorFile.absolutePath)
        }

        fun decodeAndPreprocessDEIM(filePath: String, inputSize: Int = 800): Map<String, Any> {
            val origDims = getImageDimensions(filePath)

            var sampleSize = 1
            val maxDim = max(origDims.first, origDims.second)
            while (maxDim / sampleSize > inputSize * 2) sampleSize *= 2

            val opts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            val bitmap = BitmapFactory.decodeFile(filePath, opts)
                ?: throw IllegalArgumentException("Failed to decode: $filePath")

            val w = bitmap.width
            val h = bitmap.height
            val rgbaPixels = bitmapToRGBA(bitmap)
            bitmap.recycle()

            val tensor = buildDEIMTensor(rgbaPixels, w, h, inputSize)
            val tensorFile = File("$filePath.deim_tensor")
            tensorFile.writeBytes(tensor)

            return mapOf("width" to origDims.first, "height" to origDims.second, "tensorPath" to tensorFile.absolutePath)
        }

        private fun getImageDimensions(filePath: String): Pair<Int, Int> {
            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(filePath, opts)
            return Pair(opts.outWidth, opts.outHeight)
        }

        private fun bitmapToRGBA(bitmap: android.graphics.Bitmap): ByteArray {
            val w = bitmap.width
            val h = bitmap.height
            val intPixels = IntArray(w * h)
            bitmap.getPixels(intPixels, 0, w, 0, 0, w, h)
            val rgba = ByteArray(w * h * 4)
            for (i in intPixels.indices) {
                val p = intPixels[i]
                val idx = i * 4
                rgba[idx] = ((p shr 16) and 0xFF).toByte()
                rgba[idx + 1] = ((p shr 8) and 0xFF).toByte()
                rgba[idx + 2] = (p and 0xFF).toByte()
                rgba[idx + 3] = ((p shr 24) and 0xFF).toByte()
            }
            return rgba
        }

        private fun buildRTMDetTensor(rgba: ByteArray, srcW: Int, srcH: Int, inputSize: Int): ByteArray {
            val maxWH = max(srcW, srcH)
            val drawW = (srcW.toFloat() * inputSize / maxWH).roundToInt()
            val drawH = (srcH.toFloat() * inputSize / maxWH).roundToInt()
            val resized = resizeRGBA(rgba, srcW, srcH, drawW, drawH)

            val means = floatArrayOf(123.675f, 116.28f, 103.53f)
            val stds = floatArrayOf(58.395f, 57.12f, 57.375f)
            val padValues = FloatArray(3) { -means[it] / stds[it] }
            val pixelCount = inputSize * inputSize
            val buf = ByteBuffer.allocate(3 * pixelCount * 4).order(ByteOrder.LITTLE_ENDIAN)

            for (c in 0..2) {
                for (y in 0 until inputSize) {
                    for (x in 0 until inputSize) {
                        if (x < drawW && y < drawH) {
                            val v = (resized[(y * drawW + x) * 4 + c].toInt() and 0xFF).toFloat()
                            buf.putFloat((v - means[c]) / stds[c])
                        } else {
                            buf.putFloat(padValues[c])
                        }
                    }
                }
            }
            return buf.array()
        }

        private fun buildDEIMTensor(rgba: ByteArray, srcW: Int, srcH: Int, inputSize: Int): ByteArray {
            val maxWH = max(srcW, srcH)
            val ratio = inputSize.toFloat() / maxWH
            val scaledW = max(1, (srcW * ratio).roundToInt())
            val scaledH = max(1, (srcH * ratio).roundToInt())
            val resized = resizeRGBA(rgba, srcW, srcH, scaledW, scaledH)

            val means = floatArrayOf(0.485f, 0.456f, 0.406f)
            val stds = floatArrayOf(0.229f, 0.224f, 0.225f)
            val padValues = FloatArray(3) { -means[it] / stds[it] }
            val pixelCount = inputSize * inputSize
            val buf = ByteBuffer.allocate(3 * pixelCount * 4).order(ByteOrder.LITTLE_ENDIAN)

            for (c in 0..2) {
                for (y in 0 until inputSize) {
                    for (x in 0 until inputSize) {
                        if (x < scaledW && y < scaledH) {
                            val v = (resized[(y * scaledW + x) * 4 + c].toInt() and 0xFF).toFloat() / 255f
                            buf.putFloat((v - means[c]) / stds[c])
                        } else {
                            buf.putFloat(padValues[c])
                        }
                    }
                }
            }
            return buf.array()
        }

        private fun resizeRGBA(src: ByteArray, srcW: Int, srcH: Int, dstW: Int, dstH: Int): ByteArray {
            val dst = ByteArray(dstW * dstH * 4)
            val xR = if (dstW > 1) (srcW - 1).toDouble() / (dstW - 1) else 0.0
            val yR = if (dstH > 1) (srcH - 1).toDouble() / (dstH - 1) else 0.0
            for (y in 0 until dstH) {
                val sy = y * yR; val y0 = sy.toInt().coerceIn(0, srcH - 1); val y1 = (y0 + 1).coerceIn(0, srcH - 1); val fy = sy - y0
                for (x in 0 until dstW) {
                    val sx = x * xR; val x0 = sx.toInt().coerceIn(0, srcW - 1); val x1 = (x0 + 1).coerceIn(0, srcW - 1); val fx = sx - x0
                    val di = (y * dstW + x) * 4
                    val i00 = (y0 * srcW + x0) * 4; val i10 = (y0 * srcW + x1) * 4; val i01 = (y1 * srcW + x0) * 4; val i11 = (y1 * srcW + x1) * 4
                    for (c in 0..3) {
                        val v00 = (src[i00 + c].toInt() and 0xFF).toDouble(); val v10 = (src[i10 + c].toInt() and 0xFF).toDouble()
                        val v01 = (src[i01 + c].toInt() and 0xFF).toDouble(); val v11 = (src[i11 + c].toInt() and 0xFF).toDouble()
                        dst[di + c] = ((v00 + (v10 - v00) * fx) + ((v01 + (v11 - v01) * fx) - (v00 + (v10 - v00) * fx)) * fy).roundToInt().coerceIn(0, 255).toByte()
                    }
                }
            }
            return dst
        }
    }
}
