package com.raddad.raddad

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.telephony.SmsManager
import android.telephony.SmsMessage

class SmsReceiver : BroadcastReceiver() {
    @Suppress("DEPRECATION")
    private fun decode(pdu: ByteArray, format: String?): SmsMessage = if (android.os.Build.VERSION.SDK_INT >= 23) SmsMessage.createFromPdu(pdu, format) else SmsMessage.createFromPdu(pdu)

    override fun onReceive(context: Context, intent: Intent) {
        val p = AutoReply.config(context)
        if (!p.getBoolean("enabled", false) || !p.getBoolean("sms", true)) return
        val extras = intent.extras ?: return
        val pdus = extras.get("pdus") as? Array<*> ?: return
        val format = extras.getString("format")
        val messages = linkedMapOf<String, StringBuilder>()
        val timestamps = linkedMapOf<String, Long>()
        pdus.forEach { raw ->
            try {
                val sms = decode(raw as ByteArray, format)
                val sender = sms.originatingAddress ?: return@forEach
                messages.getOrPut(sender) { StringBuilder() }.append(sms.messageBody ?: "")
                timestamps[sender] = maxOf(timestamps[sender] ?: 0L, sms.timestampMillis)
            } catch (_: Exception) { }
        }
        messages.forEach { (sender, body) ->
            try {
                val content = body.toString()
                if (!AutoReply.shouldReply(context, sender) || AutoReply.isPausedForSender(context, sender)) return@forEach
                if (AutoReply.isDuplicateSms(context, sender, content, timestamps[sender] ?: 0L)) return@forEach
                AutoReply.saveUnknown(context, sender)
                val text = AutoReply.response(context, content)
                val manager = SmsManager.getDefault()
                manager.sendMultipartTextMessage(sender, null, manager.divideMessage(text), null, null)
            } catch (_: Exception) { }
        }
    }
}
