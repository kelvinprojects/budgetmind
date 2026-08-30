package com.kelvinprojects.budgetmind

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.telephony.SmsMessage

class SmsBroadcastReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context?, intent: Intent?) {
        if (intent?.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        val messages: Array<SmsMessage>? = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (messages.isNullOrEmpty()) return

        val fullMessageBody = StringBuilder()
        var sender = ""
        var timestamp = System.currentTimeMillis()

        for (sms in messages) {
            sender = sms.displayOriginatingAddress ?: ""
            fullMessageBody.append(sms.displayMessageBody)
            timestamp = sms.timestampMillis
        }

        val text = fullMessageBody.toString()
        if (text.isEmpty()) return

        val lowerSender = sender.lowercase()
        val lowerText = text.lowercase()

        val isFinancial = listOf("mpesa", "m-pesa", "equity", "kcb", "co-op", "ncba", "dtb", "absa", "stanbic", "fuliza")
            .any { lowerSender.contains(it) || lowerText.contains(it) }

        if (isFinancial) {
            val data = mapOf(
                "packageName" to "telephony.sms",
                "title" to sender,
                "text" to text,
                "timestamp" to timestamp
            )
            BudgetNotificationListenerService.notifyFlutter(data)
        }
    }
}
