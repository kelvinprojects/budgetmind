package com.kelvinprojects.budgetmind

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val METHOD_CHANNEL = "com.budgetmind.app/notifications"
    private val EVENT_CHANNEL = "com.budgetmind.app/notification_events"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Method Channel for checks, permission intents, and app/SIM Toolkit launching
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkPermission" -> {
                    result.success(isNotificationServiceEnabled())
                }
                "requestPermission" -> {
                    try {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("PERMISSION_ERROR", e.message, null)
                    }
                }
                "launchApp" -> {
                    val pkgName = call.argument<String>("packageName") ?: ""
                    try {
                        var launchIntent = packageManager.getLaunchIntentForPackage(pkgName)
                        if (launchIntent == null && pkgName == "com.android.stk") {
                            // Try standard SIM Toolkit intent
                            launchIntent = Intent("android.intent.action.MAIN")
                            launchIntent.addCategory("android.intent.category.LAUNCHER")
                            launchIntent.component = ComponentName("com.android.stk", "com.android.stk.StkLauncherActivity")
                        }
                        if (launchIntent != null) {
                            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(launchIntent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (e: Exception) {
                        result.error("LAUNCH_ERROR", e.message, null)
                    }
                }
                "dialUssd" -> {
                    val ussdCode = call.argument<String>("ussdCode") ?: ""
                    try {
                        val encoded = Uri.encode(ussdCode)
                        val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$encoded"))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("DIAL_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // Event Channel for real-time notification streams
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    BudgetNotificationListenerService.eventSink = events
                    // Flush any pending notifications that arrived before Flutter was ready
                    val pending = ArrayList(BudgetNotificationListenerService.pendingNotifications)
                    BudgetNotificationListenerService.pendingNotifications.clear()
                    for (item in pending) {
                        events?.success(item)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    BudgetNotificationListenerService.eventSink = null
                }
            }
        )
    }

    private fun isNotificationServiceEnabled(): Boolean {
        val pkgName = packageName
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
        if (!TextUtils.isEmpty(flat)) {
            val names = flat.split(":".toRegex()).dropLastWhile { it.isEmpty() }.toTypedArray()
            for (name in names) {
                val cn = ComponentName.unflattenFromString(name)
                if (cn != null && TextUtils.equals(pkgName, cn.packageName)) {
                    return true
                }
            }
        }
        return false
    }
}
