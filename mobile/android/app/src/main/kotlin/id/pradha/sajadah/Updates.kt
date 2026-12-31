package id.pradha.sajadah

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.util.Log
import com.google.android.play.core.appupdate.AppUpdateInfo
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallException
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallErrorCode
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Asks Google Play for a newer version. Play downloads it while the reader goes on; it is only installed when the
 * reader says so. Works for installs from Play only.
 */
class Updates(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "sajadah/updates")
    private val manager = AppUpdateManagerFactory.create(activity)
    private val listener = InstallStateUpdatedListener { state -> step(state.installStatus())?.let { channel.invokeMethod("step", it) } }

    init {
        channel.setMethodCallHandler(this)
        manager.registerListener(listener)
    }

    fun close() {
        manager.unregisterListener(listener)
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "check" -> manager.appUpdateInfo
                .addOnSuccessListener { result.success(step(it)) }
                .addOnFailureListener { fail(it, result) }
            "start" -> manager.appUpdateInfo
                .addOnSuccessListener { start(it, result) }
                .addOnFailureListener { fail(it, result) }
            "install" -> manager.completeUpdate()
                .addOnSuccessListener { result.success(null) }
                .addOnFailureListener { fail(it, result) }
            "store" -> {
                val play = Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=${activity.packageName}"))
                try {
                    activity.startActivity(play)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("failed", e.message, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun step(info: AppUpdateInfo): String = step(info.installStatus()).takeIf { it == "ready" || it == "downloading" }
        ?: if (info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE) "available" else "none"

    private fun step(status: Int): String? = when (status) {
        InstallStatus.PENDING, InstallStatus.DOWNLOADING -> "downloading"
        InstallStatus.DOWNLOADED -> "ready"
        InstallStatus.FAILED -> "failed"
        InstallStatus.CANCELED -> "available"
        else -> null
    }

    /** Google Play shows its own question first. */
    private fun start(info: AppUpdateInfo, result: MethodChannel.Result) {
        val now = step(info)
        if (now != "available") return result.success(now)
        if (!info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE)) return result.error("elsewhere", null, null)
        manager.startUpdateFlow(info, activity, AppUpdateOptions.defaultOptions(AppUpdateType.FLEXIBLE))
            .addOnSuccessListener { answer -> result.success(if (answer == Activity.RESULT_OK) "downloading" else "available") }
            .addOnFailureListener { fail(it, result) }
    }

    private fun fail(error: Exception, result: MethodChannel.Result) {
        val code = (error as? InstallException)?.errorCode
        Log.i("Updates", "Google Play: ${error.message}")
        // Trying again doesn't help with these; the app's page in Google Play may.
        val elsewhere = code == InstallErrorCode.ERROR_APP_NOT_OWNED ||
            code == InstallErrorCode.ERROR_PLAY_STORE_NOT_FOUND ||
            code == InstallErrorCode.ERROR_INSTALL_NOT_ALLOWED
        result.error(if (elsewhere) "elsewhere" else "failed", error.message, null)
    }
}
