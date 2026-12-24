package gt.com.acuedd.idcmusic

import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {

    companion object {
        private const val CHANNEL = "gt.com.acuedd.idcmusic/playback_controls"
        private const val WIDGET_CHANNEL = "gt.com.acuedd.idcmusic/widget"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(status(call.argument<String>("channelId")))
                "openNotificationSettings" -> result.success(openNotificationSettings())
                "openChannelSettings" -> result.success(openChannelSettings(call.argument<String>("channelId")))
                "openBatterySettings" -> result.success(openBatterySettings())
                else -> result.notImplemented()
            }
        }
        // Widget de inicio: Flutter avisa tras escribir los datos en preferencias.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "refresh" -> {
                    AcaplayerWidgetProvider.updateAll(this)
                    result.success(true)
                }
                "canPin" -> result.success(canPinWidget())
                "pin" -> result.success(pinWidget())
                else -> result.notImplemented()
            }
        }
    }

    /** Anclar widgets desde la app existe desde Android 8 y depende del lanzador. */
    private fun canPinWidget(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return AppWidgetManager.getInstance(this).isRequestPinAppWidgetSupported
    }

    /** Abre el diálogo de anclar de Android; el resultado lo gestiona el sistema. */
    private fun pinWidget(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(this)
        if (!manager.isRequestPinAppWidgetSupported) return false
        val provider = ComponentName(this, AcaplayerWidgetProvider::class.java)
        return manager.requestPinAppWidget(provider, null, null)
    }

    /** Estado de lo que One UI y Android necesitan para mostrar los controles de reproducción. */
    private fun status(channelId: String?): Map<String, Any?> {
        val enabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
        var channelExists = false
        var channelBlocked = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && channelId != null) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = nm.getNotificationChannel(channelId)
            channelExists = channel != null
            channelBlocked = channel != null && channel.importance == NotificationManager.IMPORTANCE_NONE
        }
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return mapOf(
            "notificationsEnabled" to enabled,
            "channelExists" to channelExists,
            "channelBlocked" to channelBlocked,
            "batteryUnrestricted" to pm.isIgnoringBatteryOptimizations(packageName),
            "manufacturer" to (Build.MANUFACTURER ?: ""),
            "sdkInt" to Build.VERSION.SDK_INT,
        )
    }

    private fun openNotificationSettings(): Boolean {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            appDetailsIntent()
        }
        return startSafely(intent) || startSafely(appDetailsIntent())
    }

    private fun openChannelSettings(channelId: String?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || channelId == null) return openNotificationSettings()
        val intent = Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            .putExtra(Settings.EXTRA_CHANNEL_ID, channelId)
        return startSafely(intent) || openNotificationSettings()
    }

    /** Lista del sistema de apps con batería optimizada; no requiere permiso. */
    private fun openBatterySettings(): Boolean {
        return startSafely(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) || startSafely(appDetailsIntent())
    }

    private fun appDetailsIntent(): Intent =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))

    private fun startSafely(intent: Intent): Boolean = try {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
        true
    } catch (e: Exception) {
        false
    }
}
