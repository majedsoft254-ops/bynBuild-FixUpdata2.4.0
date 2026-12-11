package com.raddad.raddad

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channel = "app.raddad/control"
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel).setMethodCallHandler { call, result ->
            val prefs = getSharedPreferences("raddad", MODE_PRIVATE)
            when (call.method) {
                "getConfig" -> result.success(mapOf("enabled" to prefs.getBoolean("enabled", false), "sms" to prefs.getBoolean("sms", true), "whatsapp" to prefs.getBoolean("whatsapp", true), "saveUnknown" to prefs.getBoolean("saveUnknown", false), "allowOnly" to prefs.getBoolean("allowOnly", false), "allowed" to prefs.getString("allowed", ""), "mode" to prefs.getString("mode", "جاهز"), "reply" to prefs.getString("reply", "مرحباً! وصلتني رسالتك، سأرد عليك في أقرب وقت."), "ignored" to prefs.getString("ignored", ""), "darkMode" to prefs.getBoolean("darkMode", false), "brightness" to prefs.getFloat("brightness", 0.85f), "pausedSenders" to AutoReply.pausedSenders(this).toList()))
                "pauseSender" -> {
                    val sender = (call.arguments as? String).orEmpty().trim()
                    if (sender.isBlank()) result.error("INVALID_SENDER", "أدخل اسم العميل أو رقمه", null)
                    else { AutoReply.pauseSender(this, sender); result.success(AutoReply.pausedSenders(this).toList()) }
                }
                "resumeSender" -> {
                    val sender = (call.arguments as? String).orEmpty().trim()
                    if (sender.isBlank()) result.error("INVALID_SENDER", "أدخل اسم العميل أو رقمه", null)
                    else { AutoReply.resumeSender(this, sender); result.success(AutoReply.pausedSenders(this).toList()) }
                }
                "saveAppearance" -> {
                    val map = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    prefs.edit().putBoolean("darkMode", map["darkMode"] as? Boolean ?: false)
                        .putFloat("brightness", (map["brightness"] as? Number)?.toFloat() ?: 0.85f).apply()
                    result.success(true)
                }
                "setBrightness" -> {
                    val map = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    val value = ((map["value"] as? Number)?.toFloat() ?: 0.85f).coerceIn(0.25f, 1.0f)
                    val params = window.attributes
                    params.screenBrightness = value
                    window.attributes = params
                    result.success(true)
                }
                "openDeveloperWhatsApp" -> {
                    val uri = Uri.parse("https://wa.me/967783857897")
                    val intent = Intent(Intent.ACTION_VIEW, uri)
                    startActivity(intent)
                    result.success(true)
                }
                "saveConfig" -> {
                    val map = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    prefs.edit().putBoolean("enabled", map["enabled"] as? Boolean ?: false).putBoolean("sms", map["sms"] as? Boolean ?: true).putBoolean("whatsapp", map["whatsapp"] as? Boolean ?: true).putBoolean("saveUnknown", map["saveUnknown"] as? Boolean ?: false).putBoolean("allowOnly", map["allowOnly"] as? Boolean ?: false).putString("allowed", map["allowed"] as? String ?: "").putString("mode", map["mode"] as? String ?: "جاهز").putString("reply", map["reply"] as? String ?: "").putString("ignored", map["ignored"] as? String ?: "").apply()
                    result.success(true)
                }
                "requestSmsPermissions" -> {
                    val permissions = arrayOf(Manifest.permission.RECEIVE_SMS, Manifest.permission.SEND_SMS)
                    ActivityCompat.requestPermissions(this, permissions, 401)
                    result.success(true)
                }
                "requestNotificationPermission" -> {
                    if (Build.VERSION.SDK_INT >= 33) {
                        ActivityCompat.requestPermissions(this, arrayOf("android.permission.POST_NOTIFICATIONS"), 403)
                    }
                    result.success(true)
                }
                "getPermissionStatus" -> {
                    val smsGranted = ActivityCompat.checkSelfPermission(this, Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED && ActivityCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED
                    val contactsGranted = ActivityCompat.checkSelfPermission(this, Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED && ActivityCompat.checkSelfPermission(this, Manifest.permission.WRITE_CONTACTS) == PackageManager.PERMISSION_GRANTED
                    val notificationListener = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")?.contains(packageName) == true
                    val postGranted = Build.VERSION.SDK_INT < 33 || ActivityCompat.checkSelfPermission(this, "android.permission.POST_NOTIFICATIONS") == PackageManager.PERMISSION_GRANTED
                    result.success(mapOf("sms" to smsGranted, "contacts" to contactsGranted, "notificationListener" to notificationListener, "notifications" to postGranted))
                }
                "requestContactsPermission" -> {
                    ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.READ_CONTACTS, Manifest.permission.WRITE_CONTACTS), 402)
                    result.success(true)
                }
                "openNotificationSettings" -> { startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)); result.success(true) }
                else -> result.notImplemented()
            }
        }
    }
}
