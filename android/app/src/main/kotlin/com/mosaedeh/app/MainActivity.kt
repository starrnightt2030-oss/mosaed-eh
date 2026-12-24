package com.mosaedeh.app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class ShareProvider : FileProvider()

class MainActivity : FlutterActivity() {
    private val whatsApps = listOf("com.whatsapp", "com.whatsapp.w4b")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mosaed/whatsapp")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "installed" -> result.success(whatsApps.filter(::isInstalled))
                        "openChat" -> {
                            val text = call.argument<String>("text").orEmpty()
                            val uri = Uri.Builder().scheme("https").authority("wa.me")
                                .appendPath(call.argument<String>("phone")!!)
                                .apply { if (text.isNotEmpty()) appendQueryParameter("text", text) }
                                .build()
                            startActivity(
                                Intent(Intent.ACTION_VIEW, uri)
                                    .setPackage(call.argument<String>("package")!!)
                            )
                            result.success(null)
                        }
                        "shareImage" -> {
                            val uri = FileProvider.getUriForFile(
                                this, "$packageName.share", File(call.argument<String>("path")!!)
                            )
                            startActivity(
                                Intent(Intent.ACTION_SEND)
                                    .setType(contentResolver.getType(uri) ?: "image/*")
                                    .putExtra(Intent.EXTRA_STREAM, uri)
                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    .setPackage(call.argument<String>("package")!!)
                            )
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: ActivityNotFoundException) {
                    result.error("not_found", e.message, null)
                } catch (e: Exception) {
                    result.error("failed", e.message, null)
                }
            }
    }

    private fun isInstalled(name: String) = try {
        packageManager.getPackageInfo(name, 0)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }
}
