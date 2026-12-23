package com.snapcallabs.snapcal

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val playIntegrity by lazy { PlayIntegrity(applicationContext) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Small platform calls without adding plugins: opening HTTPS URLs
        // (Manage subscription, copied from FitPix and trimmed) and the Play
        // Integrity token.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "snapcal/platform").setMethodCallHandler { call, result ->
            when (call.method) {
                "openUrl" -> {
                    val raw = call.arguments as? String
                    val uri = raw?.let { Uri.parse(it) }
                    if (uri == null ||
                        !uri.scheme.equals("https", ignoreCase = true) ||
                        uri.host.isNullOrBlank()
                    ) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, uri))
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        result.success(false)
                    } catch (_: SecurityException) {
                        result.success(false)
                    }
                }
                "integrityToken" -> playIntegrity.token(call, result)
                else -> result.notImplemented()
            }
        }
    }
}
