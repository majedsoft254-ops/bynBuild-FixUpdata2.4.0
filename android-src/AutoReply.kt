package com.raddad.raddad

import android.content.ContentProviderOperation
import android.content.Context
import android.net.Uri
import android.provider.ContactsContract
import java.util.Locale
import java.security.MessageDigest

object AutoReply {
    fun config(context: Context) = context.getSharedPreferences("raddad", Context.MODE_PRIVATE)
    private fun entries(context: Context, key: String): List<String> =
        config(context).getString(key, "").orEmpty().split(',', '\n', ';').map { it.trim() }.filter { it.isNotEmpty() }

    private fun normalize(s: String) = s.filter { it.isDigit() || it == '+' }.trimStart('+')

    private fun matches(entry: String, sender: String): Boolean {
        val a = normalize(entry)
        val b = normalize(sender)
        if (a.isNotEmpty() && b.isNotEmpty()) return b.endsWith(a) || a.endsWith(b)
        return entry.trim().equals(sender.trim(), ignoreCase = true)
    }

    fun shouldReply(context: Context, sender: String): Boolean {
        val p = config(context)
        if (entries(context, "ignored").any { matches(it, sender) }) return false
        if (p.getBoolean("allowOnly", false) && !entries(context, "allowed").any { matches(it, sender) }) return false
        return true
    }

    /**
     * WhatsApp can repost/update the same conversation notification several times.
     * Deduplicate by sender + message body for a short window, not by postTime/sbn.key.
     * A later message from the same person is handled as a new event.
     */
    fun isDuplicateWhatsApp(context: Context, sender: String, message: String): Boolean {
        val p = config(context)
        val identity = sender.trim().lowercase(Locale.ROOT) + "|" + message.trim().lowercase(Locale.ROOT)
        val digest = MessageDigest.getInstance("SHA-256").digest(identity.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }.take(32)
        val key = "wa_event_$digest"
        val now = System.currentTimeMillis()
        val previousAt = p.getLong(key, 0L)
        if (previousAt > 0L && now - previousAt < 60_000L) return true
        p.edit().putLong(key, now).apply()
        val editor = p.edit()
        p.all.filter { it.key.startsWith("wa_event_") && it.value is Long && now - (it.value as Long) > 24 * 60 * 60_000L }
            .keys.forEach { editor.remove(it) }
        editor.apply()
        return false
    }

    /** Manual takeover is stored per sender, so other customers remain automated. */
    private fun senderKey(sender: String) = sender.trim().lowercase(Locale.ROOT)
    fun isPausedForSender(context: Context, sender: String): Boolean =
        config(context).getStringSet("paused_senders", emptySet()).orEmpty().contains(senderKey(sender))

    fun pausedSenders(context: Context): Set<String> =
        config(context).getStringSet("paused_senders", emptySet()).orEmpty().toSet()

    fun pauseSender(context: Context, sender: String) {
        if (sender.isBlank()) return
        val p = config(context)
        val updated = p.getStringSet("paused_senders", emptySet()).orEmpty().toMutableSet()
        updated.add(senderKey(sender))
        p.edit().putStringSet("paused_senders", updated).apply()
    }

    fun resumeSender(context: Context, sender: String) {
        if (sender.isBlank()) return
        val p = config(context)
        val updated = p.getStringSet("paused_senders", emptySet()).orEmpty().toMutableSet()
        updated.remove(senderKey(sender))
        p.edit().putStringSet("paused_senders", updated).apply()
    }

    /** SMS broadcasts may be redelivered; timestamp distinguishes a new message. */
    fun isDuplicateSms(context: Context, sender: String, body: String, timestamp: Long): Boolean {
        val p = config(context)
        val key = "sms_event_" + (sender + "|" + timestamp + "|" + body).hashCode().toString()
        val now = System.currentTimeMillis()
        val previousAt = p.getLong(key, 0L)
        if (previousAt > 0L && now - previousAt < 24 * 60 * 60_000L) return true
        p.edit().putLong(key, now).apply()
        val editor = p.edit()
        p.all.filter { it.key.startsWith("sms_event_") && it.value is Long && now - (it.value as Long) > 48 * 60 * 60_000L }
            .keys.forEach { editor.remove(it) }
        editor.apply()
        return false
    }
    fun response(context: Context, message: String): String {
        val p = config(context)
        val fixed = p.getString("reply", "مرحباً! وصلتني رسالتك، سأرد عليك في أقرب وقت.") ?: "مرحباً!"
        if (p.getString("mode", "جاهز") != "ذكي") return fixed
        val m = message.lowercase(Locale.ROOT)
        return when {
            listOf("سلام", "مرحبا", "اهلا", "hello", "hi ").any { m.contains(it) } -> "وعليكم السلام، أهلاً بك! وصلتني رسالتك وسأرد عليك قريباً."
            listOf("شكرا", "شكراً", "thanks").any { m.contains(it) } -> "العفو، يسعدني خدمتك!"
            listOf("كيف", "how are").any { m.contains(it) } -> "بخير، شكراً لسؤالك! سأعود إليك بالتفصيل قريباً."
            else -> fixed
        }
    }
    fun saveUnknown(context: Context, number: String) {
        if (!config(context).getBoolean("saveUnknown", false)) return
        // WhatsApp notifications may expose a contact name rather than a phone number.
        if (number.count { it.isDigit() } < 6) return
        try {
            val cursor = context.contentResolver.query(ContactsContract.CommonDataKinds.Phone.CONTENT_FILTER_URI.buildUpon().appendPath(Uri.encode(number)).build(), arrayOf(ContactsContract.CommonDataKinds.Phone._ID), null, null, null)
            val exists = cursor?.use { it.moveToFirst() } ?: false
            if (!exists) {
                val ops = ArrayList<ContentProviderOperation>()
                ops.add(ContentProviderOperation.newInsert(ContactsContract.RawContacts.CONTENT_URI).withValue(ContactsContract.RawContacts.ACCOUNT_TYPE, null).withValue(ContactsContract.RawContacts.ACCOUNT_NAME, null).build())
                ops.add(ContentProviderOperation.newInsert(ContactsContract.Data.CONTENT_URI).withValueBackReference(ContactsContract.Data.RAW_CONTACT_ID, 0).withValue(ContactsContract.Data.MIMETYPE, ContactsContract.CommonDataKinds.StructuredName.CONTENT_ITEM_TYPE).withValue(ContactsContract.CommonDataKinds.StructuredName.DISPLAY_NAME, "رقم تلقائي $number").build())
                ops.add(ContentProviderOperation.newInsert(ContactsContract.Data.CONTENT_URI).withValueBackReference(ContactsContract.Data.RAW_CONTACT_ID, 0).withValue(ContactsContract.Data.MIMETYPE, ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE).withValue(ContactsContract.CommonDataKinds.Phone.NUMBER, number).withValue(ContactsContract.CommonDataKinds.Phone.TYPE, ContactsContract.CommonDataKinds.Phone.TYPE_MOBILE).build())
                context.contentResolver.applyBatch(ContactsContract.AUTHORITY, ops)
            }
        } catch (_: Exception) { }
    }
}
