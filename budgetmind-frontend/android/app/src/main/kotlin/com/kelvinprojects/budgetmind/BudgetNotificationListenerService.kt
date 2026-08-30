package com.kelvinprojects.budgetmind

import android.content.Intent
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.plugin.common.EventChannel

class BudgetNotificationListenerService : NotificationListenerService() {

    companion object {
        var eventSink: EventChannel.EventSink? = null
        val pendingNotifications = mutableListOf<Map<String, Any?>>()

        fun notifyFlutter(data: Map<String, Any?>) {
            if (eventSink != null) {
                eventSink?.success(data)
            } else {
                pendingNotifications.add(data)
            }
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        super.onNotificationPosted(sbn)
        if (sbn == null) return

        val extras = sbn.notification?.extras ?: return
        val packageName = sbn.packageName ?: ""
        val title = extras.getCharSequence("android.title")?.toString() ?: ""
        val text = extras.getCharSequence("android.text")?.toString() ?: ""
        val bigText = extras.getCharSequence("android.bigText")?.toString() ?: text

        val fullText = if (bigText.isNotEmpty()) bigText else text
        if (fullText.isEmpty()) return

        // Filter financial / carrier / banking notification senders
        val isFinancial = isLikelyFinancialNotification(packageName, title, fullText)
        if (!isFinancial) return

        val data = mapOf(
            "packageName" to packageName,
            "title" to title,
            "text" to fullText,
            "timestamp" to sbn.postTime
        )

        notifyFlutter(data)
    }

    private fun isLikelyFinancialNotification(pkg: String, title: String, body: String): Boolean {
        val lowerBody = body.lowercase()
        val lowerTitle = title.lowercase()
        val lowerPkg = pkg.lowercase()

        val keywords = listOf(
            "confirmed", "m-pesa", "mpesa", "ksh", "kes", "received", "sent to",
            "paid to", "bought", "withdrawn", "airtime", "balance", "debited",
            "credited", "transferred", "equity", "kcb", "co-op", "ncba", "stanbic",
            "absa", "dtb", "family bank", "fuliza", "m-shwari", "hustler fund"
        )

        return keywords.any { lowerBody.contains(it) || lowerTitle.contains(it) || lowerPkg.contains(it) }
    }
}
