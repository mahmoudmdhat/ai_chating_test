package com.mesaco.ai_assistant

import android.content.Context
import android.net.Uri
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.Text
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/**
 * `recognizeText({path})` → `{text, blocks: [{text, left, top, width, height}]}` (SRS OC-3).
 * Runs on the device with ML Kit's bundled Latin model, so no internet is needed.
 */
class OcrHandler(private val context: Context) : MethodChannel.MethodCallHandler {
    private val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "recognizeText") {
            result.notImplemented()
            return
        }
        val path = call.argument<String>("path")
        if (path.isNullOrEmpty()) {
            result.error("bad_args", "Missing path", null)
            return
        }
        val file = File(path)
        val image = try {
            if (!file.exists()) throw IOException("No file")
            // Reads the EXIF rotation, so photos taken sideways still work.
            InputImage.fromFilePath(context, Uri.fromFile(file))
        } catch (e: IOException) {
            result.error("no_file", "Can't open the image", null)
            return
        }
        recognizer.process(image)
            .addOnSuccessListener { text -> result.success(text.toMap()) }
            .addOnFailureListener { result.error("failed", "Recognition failed", null) }
    }

    fun close() = recognizer.close()

    private fun Text.toMap(): Map<String, Any> = mapOf(
        "text" to text,
        "blocks" to textBlocks.map { block ->
            val box = block.boundingBox
            mapOf(
                "text" to block.text,
                "left" to (box?.left ?: 0),
                "top" to (box?.top ?: 0),
                "width" to (box?.width() ?: 0),
                "height" to (box?.height() ?: 0),
            )
        },
    )

    companion object {
        const val CHANNEL = "ai_assistant/ocr"
    }
}
