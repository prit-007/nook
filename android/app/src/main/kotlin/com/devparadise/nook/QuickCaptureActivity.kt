package com.devparadise.nook

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Floating quick-write card.
 *
 * Runs in its own Flutter engine on top of a translucent window so a thought
 * can be captured straight from the home screen, an app shortcut or the
 * quick-settings tile — without dragging the full Nook UI into view.
 */
class QuickCaptureActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getLaunchArgs" -> result.success(launchArgs())
                "launch" -> {
                    val uri = call.argument<String>("uri")
                    if (uri.isNullOrBlank()) {
                        result.error("bad_args", "uri is required", null)
                    } else {
                        openInMainApp(uri)
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Hands a `nook://` deep link to the main app and closes the card. */
    private fun openInMainApp(uri: String) {
        val intent = Intent(this, MainActivity::class.java).apply {
            data = Uri.parse(uri)
            action = Intent.ACTION_VIEW
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        startActivity(intent)
        finish()
    }

    private fun launchArgs(): Map<String, Any?> {
        val args = mutableMapOf<String, Any?>()
        val source = intent?.getStringExtra(EXTRA_SOURCE)
        if (source != null) args["source"] = source

        val data = intent?.data
        if (data != null && data.scheme == NookWidgetContract.URI_SCHEME) {
            when (data.host) {
                NookWidgetContract.HOST_CAPTURE -> {
                    args["type"] = data.getQueryParameter("type")
                        ?: NookWidgetContract.CAPTURE_TYPE_TEXT
                    args.putIfAbsent("source", "widget")
                }

                NookWidgetContract.HOST_NOTE -> {
                    if (data.pathSegments.isNotEmpty()) {
                        args["noteId"] = data.pathSegments.first()
                        args.putIfAbsent("source", "widget")
                    }
                }
            }
        }

        intent?.getStringExtra(NookWidgetContract.EXTRA_CAPTURE_TYPE)?.let {
            args["type"] = it
            args.putIfAbsent("source", "shortcut")
        }

        intent?.getStringExtra(EXTRA_NOTE_ID)?.let {
            args["noteId"] = it
            args.putIfAbsent("source", "shortcut")
        }

        return args
    }

    companion object {
        const val CHANNEL = "com.nook/quick_capture"
        const val EXTRA_SOURCE = "nook_capture_source"
        const val EXTRA_NOTE_ID = "nook_capture_note_id"
    }
}
