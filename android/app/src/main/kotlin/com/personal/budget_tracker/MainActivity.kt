package com.personal.budget_tracker

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Goes along with a bug report, see lib/ui/report_bug.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "budget_tracker/phone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "name" -> result.success(
                        "${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE}",
                    )
                    else -> result.notImplemented()
                }
            }
    }
}
