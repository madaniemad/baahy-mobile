package com.baahy.baahyapp

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    // «بزنس مع باهي» direct sharing (Emad 2026-12-16): the pictures go straight into one app instead of the
    // phone's share window. Every method answers false when the app is not installed; Dart then falls back.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "baahy/direct_share").setMethodCallHandler { call, result ->
            val files = call.argument<List<String>>("files") ?: emptyList()
            val target = call.argument<String>("target") ?: ""
            val ok = try {
                when (call.method) {
                    "send" -> send(target, files, call.argument<String>("text"))
                    "story" -> story(target, files.firstOrNull())
                    else -> false
                }
            } catch (e: Exception) {
                false
            }
            result.success(ok)
        }
    }

    private fun uri(path: String): Uri = FileProvider.getUriForFile(this, "$packageName.directshare", File(path))

    private val packages = mapOf(
        "facebook" to listOf("com.facebook.katana", "com.facebook.lite"),
        "whatsapp" to listOf("com.whatsapp", "com.whatsapp.w4b"),
        "instagram" to listOf("com.instagram.android"),
    )

    /** The app's own share screen with the pictures (WhatsApp keeps the text as the caption). */
    private fun send(target: String, files: List<String>, text: String?): Boolean {
        if (files.isEmpty()) return false
        val uris = ArrayList(files.map { uri(it) })
        for (pkg in packages[target] ?: return false) {
            val i = Intent(if (uris.size == 1) Intent.ACTION_SEND else Intent.ACTION_SEND_MULTIPLE).apply {
                type = "image/png"
                if (uris.size == 1) putExtra(Intent.EXTRA_STREAM, uris[0]) else putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                if (!text.isNullOrEmpty()) putExtra(Intent.EXTRA_TEXT, text)
                clipData = ClipData.newRawUri(null, uris[0]).also { c -> uris.drop(1).forEach { c.addItem(ClipData.Item(it)) } }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                setPackage(pkg)
            }
            try {
                startActivity(i)
                return true
            } catch (_: ActivityNotFoundException) {
            }
        }
        return false
    }

    /** Instagram / Facebook story editor with the 9:16 picture as its background (Meta «Sharing to Stories»). */
    private fun story(target: String, file: String?): Boolean {
        if (file == null) return false
        val appId = getString(R.string.facebook_app_id)
        val u = uri(file)
        val (action, pkg) = when (target) {
            "instagram" -> "com.instagram.share.ADD_TO_STORY" to "com.instagram.android"
            "facebook" -> "com.facebook.stories.ADD_TO_STORY" to "com.facebook.katana"
            else -> return false
        }
        val i = Intent(action).apply {
            setDataAndType(u, "image/png")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            setPackage(pkg)
            putExtra("source_application", appId)
            putExtra("com.facebook.platform.extra.APPLICATION_ID", appId)
        }
        grantUriPermission(pkg, u, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return try {
            startActivity(i)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }
}
