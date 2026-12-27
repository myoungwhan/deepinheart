package com.deepinheart.deepinheart

import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.deepinheart.deepinheart/install_source"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isInstalledFromPlayStore" -> result.success(isInstalledFromPlayStore())
                    else -> result.notImplemented()
                }
            }
    }

    /** Play Integrity only works for Play-distributed installs. */
    private fun isInstalledFromPlayStore(): Boolean {
        val pm = packageManager
        val installer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                pm.getInstallSourceInfo(packageName).installingPackageName
            } catch (_: Exception) {
                null
            }
        } else {
            @Suppress("DEPRECATION")
            pm.getInstallerPackageName(packageName)
        }
        return installer == "com.android.vending" ||
            installer == "com.google.android.feedback"
    }
}
