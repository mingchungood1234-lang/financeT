package com.financet.app

import android.app.Notification
import android.content.Context
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/**
 * Native Android NotificationListenerService for FinanceT.
 *
 * Security & Edge-Case Guarantees:
 * 1. Strictly allowlists only TNG, CIMB OCTO, HLB Connect, and Wise package names
 *    BEFORE inspecting any notification extras.
 * 2. Ignores Notification.FLAG_GROUP_SUMMARY to prevent duplicate phantom logs.
 * 3. Reads Notification.EXTRA_BIG_TEXT before EXTRA_TEXT so merchant names and
 *    reference numbers are never truncated.
 * 4. Persists events to a local SharedPreferences buffer if the Flutter isolate
 *    is detached, and forwards live events via NotificationEventBus when active.
 */
class FinanceNotificationListenerService : NotificationListenerService() {

    companion object {
        const val PREFS_NAME = "financet_native_queue"
        const val KEY_PENDING_EVENTS = "pending_notification_events"

        val ALLOWED_PACKAGES: Set<String> = setOf(
            "my.com.tngdigital.ewallet",
            "com.cimbmalaysia.octo",
            "my.com.cimb.octo",
            "my.com.hongleong.hlbconnect",
            "com.transferwise.android"
        )

        @Volatile
        var liveEventSink: ((Map<String, Any>) -> Unit)? = null

        fun drainPendingEvents(context: Context): List<Map<String, Any>> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_PENDING_EVENTS, null) ?: return emptyList()
            prefs.edit().remove(KEY_PENDING_EVENTS).apply()

            val result = mutableListOf<Map<String, Any>>()
            try {
                val arr = JSONArray(raw)
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    result.add(
                        mapOf(
                            "packageName" to obj.optString("packageName"),
                            "title" to obj.optString("title"),
                            "text" to obj.optString("text"),
                            "postedAt" to obj.optString("postedAt"),
                            "notificationKey" to obj.optString("notificationKey")
                        )
                    )
                }
            } catch (_: Exception) {
                // Ignore malformed buffer
            }
            return result
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return

        // 1. Strict package allowlist check BEFORE inspecting any notification payload
        val pkg = sbn.packageName ?: return
        if (!ALLOWED_PACKAGES.contains(pkg)) return

        val notification = sbn.notification ?: return

        // 2. Ignore group summary notifications to prevent duplicate phantom logs
        if ((notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) {
            return
        }

        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()

        // 3. Read EXTRA_BIG_TEXT before EXTRA_TEXT so merchant names & ref numbers are not truncated
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
        val regularText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()
        val bodyText = when {
            !bigText.isNullOrEmpty() -> bigText
            !regularText.isNullOrEmpty() -> regularText
            else -> return
        }

        val isoFormatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("UTC")
        }
        val postedAtIso = isoFormatter.format(Date(sbn.postTime))

        val payload: Map<String, Any> = mapOf(
            "packageName" to pkg,
            "title" to title,
            "text" to bodyText,
            "postedAt" to postedAtIso,
            "notificationKey" to (sbn.key ?: "${pkg}_${sbn.postTime}")
        )

        val sink = liveEventSink
        if (sink != null) {
            sink.invoke(payload)
        } else {
            persistToNativeQueue(payload)
        }
    }

    private fun persistToNativeQueue(payload: Map<String, Any>) {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val existingRaw = prefs.getString(KEY_PENDING_EVENTS, "[]") ?: "[]"
        val arr = try {
            JSONArray(existingRaw)
        } catch (_: Exception) {
            JSONArray()
        }

        val obj = JSONObject()
        payload.forEach { (k, v) -> obj.put(k, v) }
        arr.put(obj)

        prefs.edit().putString(KEY_PENDING_EVENTS, arr.toString()).apply()
    }
}
