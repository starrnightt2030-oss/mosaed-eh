package com.mosaedeh.app

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.SoundPool
import android.net.Uri
import android.provider.ContactsContract
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class ShareProvider : FileProvider()

class MainActivity : FlutterActivity() {
    private val whatsApps = listOf("com.whatsapp", "com.whatsapp.w4b")

    private val contactsRequest = 71
    private var contactsAnswer: MethodChannel.Result? = null
    private var pool: SoundPool? = null
    private val sounds = HashMap<String, Int>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setUpContacts(flutterEngine)
        setUpSounds(flutterEngine)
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

    private fun setUpContacts(engine: FlutterEngine) {
        val book = PhoneBook(this)
        MethodChannel(engine.dartExecutor.binaryMessenger, "mosaed/contacts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "access" -> askForContacts(result)
                    "settings" -> {
                        startActivity(
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null))
                        )
                        result.success(null)
                    }
                    "allowed" -> result.success(hasContacts())
                    "open" -> openContacts(book, call.argument<String>("phone"), result)
                    "places", "save", "remove", "gone" -> {
                        val items = call.argument<List<Map<String, Any?>>>("items")!!
                        val place = call.argument<String>("type")
                            ?.let { PhoneBook.Place(it, call.argument<String>("name").orEmpty()) }
                        thread {
                            val answer = runCatching {
                                when (call.method) {
                                    "places" -> book.places(items, place)
                                    "save" -> book.save(items, place, call.argument<Boolean>("move") == true)
                                    "remove" -> { book.remove(items); null }
                                    else -> book.gone(items)
                                }
                            }
                            runOnUiThread {
                                answer.fold(result::success) { result.error("failed", it.message, null) }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** Shows one contact, or the whole list, in the phone's own contacts app. */
    private fun openContacts(book: PhoneBook, phone: String?, result: MethodChannel.Result) {
        val uri = if (phone == null) ContactsContract.Contacts.CONTENT_URI else book.page(phone)
        if (uri == null) return result.success(false)
        try {
            startActivity(Intent(Intent.ACTION_VIEW, uri))
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        }
    }

    private val contactsPermissions =
        arrayOf(Manifest.permission.READ_CONTACTS, Manifest.permission.WRITE_CONTACTS)

    private fun hasContacts() = contactsPermissions.all {
        checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
    }

    private fun askForContacts(result: MethodChannel.Result) {
        if (hasContacts()) {
            result.success("granted")
        } else if (contactsAnswer != null) {
            result.success("denied")
        } else {
            contactsAnswer = result
            requestPermissions(contactsPermissions, contactsRequest)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != contactsRequest) return
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        contactsAnswer?.success(
            when {
                granted -> "granted"
                // Android no longer shows the question, so only its settings can help.
                grantResults.isNotEmpty() &&
                    !shouldShowRequestPermissionRationale(Manifest.permission.WRITE_CONTACTS) -> "blocked"
                else -> "denied"
            }
        )
        contactsAnswer = null
    }

    private fun setUpSounds(engine: FlutterEngine) {
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        val sp = SoundPool.Builder().setMaxStreams(3).setAudioAttributes(attributes).build()
        pool = sp
        val files = mapOf(
            "tap" to R.raw.tap, "scan" to R.raw.scan, "found" to R.raw.found,
            "saved" to R.raw.saved, "sent" to R.raw.sent, "delivered" to R.raw.delivered,
            "failed" to R.raw.failed, "removed" to R.raw.removed, "done" to R.raw.done,
        )
        files.forEach { (name, file) -> sounds[name] = sp.load(this, file, 1) }
        MethodChannel(engine.dartExecutor.binaryMessenger, "mosaed/sounds")
            .setMethodCallHandler { call, result ->
                sounds[call.method]?.let { sp.play(it, 1f, 1f, 1, 0, 1f) }
                result.success(null)
            }
    }

    override fun onDestroy() {
        pool?.release()
        pool = null
        super.onDestroy()
    }

    private fun isInstalled(name: String) = try {
        packageManager.getPackageInfo(name, 0)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }
}
