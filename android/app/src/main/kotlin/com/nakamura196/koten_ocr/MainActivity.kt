package com.nakamura196.koten_ocr

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val recognizerChannel = "com.nakamura196.koten_ocr/native_recognizer"
    private val imageChannel = "com.nakamura196.koten_ocr/native_image"
    private var recognizer: NativeBatchRecognizer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Image processing channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, imageChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "decodeAndPreprocessRTMDet" -> {
                    try {
                        val filePath = call.argument<String>("filePath")!!
                        val inputSize = call.argument<Int>("inputSize") ?: 1024
                        val data = NativeImageProcessor.decodeAndPreprocessRTMDet(filePath, inputSize)
                        result.success(data)
                    } catch (e: Exception) {
                        result.error("PROCESS_ERROR", e.message, null)
                    }
                }
                "resizeForDisplay" -> {
                    try {
                        val filePath = call.argument<String>("filePath")!!
                        val maxDim = call.argument<Int>("maxDim") ?: 2000
                        val outputPath = call.argument<String>("outputPath")!!

                        val opts = android.graphics.BitmapFactory.Options()
                        opts.inJustDecodeBounds = true
                        android.graphics.BitmapFactory.decodeFile(filePath, opts)

                        var sampleSize = 1
                        val maxSide = maxOf(opts.outWidth, opts.outHeight)
                        while (maxSide / sampleSize > maxDim) sampleSize *= 2

                        opts.inJustDecodeBounds = false
                        opts.inSampleSize = sampleSize
                        val bitmap = android.graphics.BitmapFactory.decodeFile(filePath, opts)
                            ?: throw IllegalArgumentException("Failed to decode")

                        val out = java.io.FileOutputStream(outputPath)
                        bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG, 90, out)
                        out.close()
                        bitmap.recycle()

                        result.success(mapOf("width" to opts.outWidth, "height" to opts.outHeight))
                    } catch (e: Exception) {
                        result.error("RESIZE_ERROR", e.message, null)
                    }
                }
                "decodeAndPreprocessDEIM" -> {
                    try {
                        val filePath = call.argument<String>("filePath")!!
                        val inputSize = call.argument<Int>("inputSize") ?: 800
                        val data = NativeImageProcessor.decodeAndPreprocessDEIM(filePath, inputSize)
                        result.success(data)
                    } catch (e: Exception) {
                        result.error("PROCESS_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // Recognizer channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, recognizerChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "loadModel" -> {
                    try {
                        val modelPath = call.argument<String>("modelPath")!!
                        val charsetPath = call.argument<String>("charsetPath")!!
                        val width = call.argument<Int>("width")!!
                        val height = call.argument<Int>("height")!!
                        recognizer?.close()
                        recognizer = NativeBatchRecognizer()
                        recognizer!!.loadModel(modelPath, charsetPath, width, height)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("LOAD_ERROR", e.message, null)
                    }
                }
                "recognizeRegionsFromFile" -> {
                    try {
                        val filePath = call.argument<String>("filePath")!!
                        val boxesList = call.argument<List<List<Int>>>("boxes")!!
                        val concurrency = call.argument<Int>("concurrency") ?: 4
                        val boxes = boxesList.map { it.toIntArray() }
                        val texts = recognizer!!.recognizeRegionsFromFile(
                            filePath, boxes, concurrency
                        )
                        result.success(texts)
                    } catch (e: Exception) {
                        result.error("RECOGNIZE_ERROR", e.message, null)
                    }
                }
                "recognizeRegions" -> {
                    try {
                        val rgbaPixels = call.argument<ByteArray>("rgbaPixels")!!
                        val imageWidth = call.argument<Int>("imageWidth")!!
                        val imageHeight = call.argument<Int>("imageHeight")!!
                        val boxesList = call.argument<List<List<Int>>>("boxes")!!
                        val concurrency = call.argument<Int>("concurrency") ?: 4
                        val boxes = boxesList.map { it.toIntArray() }
                        val texts = recognizer!!.recognizeRegions(
                            rgbaPixels, imageWidth, imageHeight, boxes, concurrency
                        )
                        result.success(texts)
                    } catch (e: Exception) {
                        result.error("RECOGNIZE_ERROR", e.message, null)
                    }
                }
                "close" -> {
                    recognizer?.close()
                    recognizer = null
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}
