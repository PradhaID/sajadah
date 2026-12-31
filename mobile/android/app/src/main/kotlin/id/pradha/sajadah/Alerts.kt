package id.pradha.sajadah

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/// Prayer time notifications, and the daily reminder of the khatam plan. The app saves about two months of them; only the next one is set as an alarm, and it
/// sets the one after it. Nothing here needs the internet or the app to be open.
object Alerts {
    /// The action of a tapped notification: the app opens on Prayer Times.
    const val OPEN = "id.pradha.sajadah.PRAYER_TIMES"

    const val PRAYER = "prayer"
    const val KHATAM = "khatam"

    /// An alarm later than this is no longer useful. The reminder is for the whole evening.
    private fun late(kind: String) = if (kind == KHATAM) 3 * 3600_000L else 30 * 60_000L

    /// Lists saved before the khatam plan have no kind. The kind is also the name of the notification channel.
    private fun kind(a: JSONObject) = if (a.optString("kind") == KHATAM) KHATAM else PRAYER

    private fun store(c: Context) = c.getSharedPreferences("alerts", Context.MODE_PRIVATE)
    private fun alarms(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private fun notices(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun read(c: Context): List<JSONObject> = try {
        val a = JSONArray(store(c).getString("list", "[]"))
        List(a.length()) { a.getJSONObject(it) }
    } catch (e: Exception) {
        emptyList()
    }

    private fun write(c: Context, list: List<JSONObject>) = store(c).edit().putString("list", JSONArray(list).toString()).commit()

    fun save(c: Context, channel: String, khatam: String, list: List<JSONObject>) {
        // One that is due but whose alarm is late would be lost with the old list.
        if (list.isNotEmpty()) showDue(c)
        store(c).edit().putString("channel", channel).putString("khatamChannel", khatam).commit()
        write(c, list)
        next(c)
    }

    /// Shows the latest one of each kind that is due, and forgets all that have passed.
    fun showDue(c: Context) {
        val now = System.currentTimeMillis()
        val (past, coming) = read(c).partition { it.getLong("at") <= now }
        if (past.isEmpty()) return
        write(c, coming)
        for ((kind, due) in past.groupBy(::kind)) {
            val last = due.last()
            if (now - last.getLong("at") <= late(kind)) show(c, last, kind)
        }
    }

    fun next(c: Context) {
        val intent = PendingIntent.getBroadcast(
            c, 0, Intent(c, AlertReceiver::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val now = System.currentTimeMillis()
        val at = read(c).firstOrNull { it.getLong("at") > now }?.getLong("at") ?: return alarms(c).cancel(intent)
        if (exact(c)) {
            try {
                return alarms(c).setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
            } catch (e: SecurityException) {
                // Taken away in between: the other kind below still works, only less punctual.
            }
        }
        alarms(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
    }

    fun exact(c: Context) = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms(c).canScheduleExactAlarms()

    fun allowed(c: Context, kind: String = PRAYER): Boolean {
        if (!notices(c).areNotificationsEnabled()) return false
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            notices(c).getNotificationChannel(kind)?.importance != NotificationManager.IMPORTANCE_NONE
    }

    private fun show(c: Context, a: JSONObject, kind: String) {
        val prayer = kind == PRAYER
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val name = store(c).getString(if (prayer) "channel" else "khatamChannel", null) ?: "Sajadah"
            val importance = if (prayer) NotificationManager.IMPORTANCE_HIGH else NotificationManager.IMPORTANCE_DEFAULT
            notices(c).createNotificationChannel(NotificationChannel(kind, name, importance))
            Notification.Builder(c, kind)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(c).setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL)
        }
        // A prayer opens Prayer Times; the reminder only opens the app, where Home shows today's pages.
        val open = PendingIntent.getActivity(
            c, 0, Intent(if (prayer) OPEN else Intent.ACTION_MAIN, null, c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE,
        )
        notices(c).notify(
            if (prayer) 1 else 2,
            builder.setSmallIcon(R.drawable.ic_prayer)
                .setColor(0xFF064E3B.toInt())
                .setContentTitle(a.getString("title"))
                .setContentText(a.getString("text"))
                .setWhen(a.getLong("at"))
                .setShowWhen(true)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setContentIntent(open)
                .setAutoCancel(true)
                .build(),
        )
    }
}

/// The alarm itself, and the moments when Android forgets alarms: a restart, an app update, a changed clock.
class AlertReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, intent: Intent) {
        Alerts.showDue(c)
        Alerts.next(c)
    }
}

/// What the screens ask: permission, and saving the list.
class AlertCalls(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var waiting: MethodChannel.Result? = null
    private var asked = Alerts.PRAYER

    private fun kind(call: MethodCall) = call.argument<String>("kind") ?: Alerts.PRAYER

    /// A notification was tapped, and the app has not shown Prayer Times for it yet.
    var tapped = false

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "state" -> result.success(mapOf("allowed" to Alerts.allowed(activity, kind(call)), "exact" to Alerts.exact(activity)))
            "tapped" -> {
                result.success(tapped)
                tapped = false
            }
            "ask" -> {
                if (Alerts.allowed(activity, kind(call)) || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                    return result.success(Alerts.allowed(activity, kind(call)))
                }
                if (waiting != null) return result.success(false)
                waiting = result
                asked = kind(call)
                activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST)
            }
            "save" -> {
                val at = call.argument<List<Long>>("at")!!
                val title = call.argument<List<String>>("title")!!
                val text = call.argument<List<String>>("text")!!
                val kind = call.argument<List<String>>("kind")!!
                Alerts.save(
                    activity.applicationContext,
                    call.argument<String>("channel")!!,
                    call.argument<String>("khatamChannel")!!,
                    at.indices.map { JSONObject().put("at", at[it]).put("title", title[it]).put("text", text[it]).put("kind", kind[it]) },
                )
                result.success(null)
            }
            "settings" -> result.success(open(notificationSettings()))
            "exactSettings" -> result.success(
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    open(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${activity.packageName}"))),
            )
            else -> result.notImplemented()
        }
    }

    fun onPermission(code: Int) {
        if (code != REQUEST) return
        waiting?.success(Alerts.allowed(activity, asked))
        waiting = null
    }

    private fun notificationSettings() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
    } else {
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${activity.packageName}"))
    }

    private fun open(i: Intent) = try {
        activity.startActivity(i)
        true
    } catch (e: Exception) {
        false
    }

    private companion object {
        const val REQUEST = 7302
    }
}
