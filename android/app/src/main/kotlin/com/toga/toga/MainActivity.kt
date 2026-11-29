package com.toga.toga

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(
            messenger, "toga/study_storage", StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()
        ).setMethodCallHandler { call, result ->
            if (call.method != "flush") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            // flutter_secure_storage 10.3.4 schedules encrypted preference writes with apply().
            // A synchronous commit waits for those writes before Flutter reports a draft saved.
            val study = "toga.study"
            val preferences = listOf(
                "FlutterSecureKeyStorage:$study",
                "FlutterSecureStorageConfiguration:$study",
                study
            )
            val flushed = preferences.all { name ->
                applicationContext.getSharedPreferences(name, MODE_PRIVATE).edit().commit()
            }
            if (flushed) {
                result.success(null)
            } else {
                result.error("study_write_failed", "Study storage could not be saved.", null)
            }
        }
    }
}
