package com.mesaco.ai_assistant

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var ocr: OcrHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val handler = OcrHandler(applicationContext)
        ocr = handler
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OcrHandler.CHANNEL)
            .setMethodCallHandler(handler)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OcrHandler.CHANNEL)
            .setMethodCallHandler(null)
        ocr?.close()
        ocr = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
