package id.pradha.sajadah

import android.icu.text.SimpleDateFormat
import android.icu.util.Calendar
import android.icu.util.IslamicCalendar
import android.icu.util.TimeZone
import android.icu.util.ULocale
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Hijri dates from Android's ICU Umm al-Qura calendar, the same calendar the website asks the browser for.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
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
            val labels = ArrayList<String>()
            val heads = LinkedHashSet<String>()
            while (day.get(Calendar.MONTH) == month - 1) {
                islamic.timeInMillis = day.timeInMillis
                days.add(islamic.get(Calendar.DAY_OF_MONTH))
                labels.add(full.format(day.time))
                heads.add(head.format(day.time))
                day.add(Calendar.DAY_OF_MONTH, 1)
            }
            result.success(mapOf("days" to days, "labels" to labels, "title" to heads.joinToString(" – ")))
        }
        // Opens our own web pages (privacy, terms) in the phone's browser, and gives the app's version for About.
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
                "version" -> result.success(packageManager.getPackageInfo(packageName, 0).versionName)
                else -> result.notImplemented()
            }
        }
    }
}
