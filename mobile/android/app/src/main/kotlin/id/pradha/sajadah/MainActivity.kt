package id.pradha.sajadah

import android.icu.text.SimpleDateFormat
import android.icu.util.Calendar
import android.icu.util.IslamicCalendar
import android.icu.util.TimeZone
import android.icu.util.ULocale
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/// Hijri dates from Android's ICU Umm al-Qura calendar, the same calendar the website asks the browser for.
class MainActivity : FlutterActivity() {
    private var place: Place? = null
    private var updates: Updates? = null
    private var alerts: AlertCalls? = null
    private var alertChannel: MethodChannel? = null

    override fun onCreate(saved: Bundle?) {
        super.onCreate(saved)
        // Android gives the same intent again when it restores the app or opens it from the recent apps.
        val again = saved != null || intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (intent.action == Alerts.OPEN && !again) alerts?.tapped = true
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action != Alerts.OPEN) return
        alerts?.tapped = true
        alertChannel?.invokeMethod("tapped", null)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        place?.onPermission(code)
        alerts?.onPermission(code)
    }

    override fun onDestroy() {
        place?.close()
        updates?.close()
        super.onDestroy()
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        place = Place(this).also { MethodChannel(engine.dartExecutor.binaryMessenger, "sajadah/place").setMethodCallHandler(it) }
        EventChannel(engine.dartExecutor.binaryMessenger, "sajadah/compass").setStreamHandler(Compass(this))
        updates = Updates(this, engine.dartExecutor.binaryMessenger)
        alerts = AlertCalls(this)
        alertChannel = MethodChannel(engine.dartExecutor.binaryMessenger, "sajadah/alerts").also { it.setMethodCallHandler(alerts) }
        MethodChannel(engine.dartExecutor.binaryMessenger, "sajadah/hijri").setMethodCallHandler { call, result ->
            if (call.method != "month") return@setMethodCallHandler result.notImplemented()
            val year = call.argument<Int>("year")!!
            val month = call.argument<Int>("month")!! // 1 to 12
            val lang = call.argument<String>("lang") ?: "en"
            val utc = TimeZone.getTimeZone("UTC")
            val locale = ULocale("$lang@calendar=islamic-umalqura")
            val islamic = IslamicCalendar(utc, locale).apply { calculationType = IslamicCalendar.CalculationType.ISLAMIC_UMALQURA }
            val full = SimpleDateFormat("d MMMM y G", locale).apply { calendar = islamic }
            val head = SimpleDateFormat("MMMM y G", locale).apply { calendar = islamic }
            val day = Calendar.getInstance(utc).apply { clear(); set(year, month - 1, 1) }
            val days = ArrayList<Int>()
            val months = ArrayList<Int>()
            val labels = ArrayList<String>()
            val heads = LinkedHashSet<String>()
            while (day.get(Calendar.MONTH) == month - 1) {
                islamic.timeInMillis = day.timeInMillis
                days.add(islamic.get(Calendar.DAY_OF_MONTH))
                months.add(islamic.get(Calendar.MONTH) + 1) // 9 is Ramadan
                labels.add(full.format(day.time))
                heads.add(head.format(day.time))
                day.add(Calendar.DAY_OF_MONTH, 1)
            }
            result.success(mapOf("days" to days, "months" to months, "labels" to labels, "title" to heads.joinToString(" – ")))
        }
        // Opens our own web pages (privacy, terms) in the phone's browser, shares an ayah's text, and gives the app's version for About.
        MethodChannel(engine.dartExecutor.binaryMessenger, "sajadah/system").setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    val url = call.argument<String>("url")!!
                    if (!url.startsWith("https://quran.pradha.id/")) return@setMethodCallHandler result.error("url", "not our site", null)
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "share" -> {
                    val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, call.argument<String>("text")!!)
                    try {
                        startActivity(Intent.createChooser(send, null))
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "version" -> result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                else -> result.notImplemented()
            }
        }
    }
}
