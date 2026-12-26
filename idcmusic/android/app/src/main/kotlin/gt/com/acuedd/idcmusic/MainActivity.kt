package gt.com.acuedd.idcmusic

import android.app.ActivityManager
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
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : AudioServiceActivity() {

    companion object {
        private const val CHANNEL = "gt.com.acuedd.idcmusic/playback_controls"
        private const val WIDGET_CHANNEL = "gt.com.acuedd.idcmusic/widget"
        private const val STORY_CHANNEL = "gt.com.acuedd.idcmusic/story"
        private const val FILES_CHANNEL = "gt.com.acuedd.idcmusic/files"
        private const val DEVICE_CHANNEL = "gt.com.acuedd.idcmusic/device"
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
        // Modo rendimiento: datos del teléfono para elegir el nivel; no salen de la app.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "signals") result.success(deviceSignals()) else result.notImplemented()
        }
        // Partituras: abre el archivo con la app del sistema; false si no hay visor.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "open") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            result.success(openFile(call.argument<String>("path"), call.argument<String>("mime") ?: "*/*"))
        }
        // Estado con audio: el MP4 se codifica en un hilo propio y la respuesta vuelve al principal.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, STORY_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "waveform") {
                val path = call.argument<String>("path")
                val buckets = call.argument<Number>("buckets")?.toInt() ?: 240
                if (path == null) {
                    result.error("waveform", "falta la ruta", null)
                    return@setMethodCallHandler
                }
                thread(name = "story-waveform") {
                    try {
                        val values = AudioWaveform.compute(path, buckets)
                        runOnUiThread { result.success(values) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("waveform", e.message ?: e.javaClass.simpleName, null) }
                    }
                }
                return@setMethodCallHandler
            }
            if (call.method != "encode") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val png = call.argument<String>("png")
            val audio = call.argument<String>("audio")
            val out = call.argument<String>("out")
            val startMs = call.argument<Number>("startMs")?.toLong() ?: 0L
            val durationMs = call.argument<Number>("durationMs")?.toLong() ?: 0L
            if (png == null || audio == null || out == null) {
                result.error("encode_failed", "faltan argumentos", null)
                return@setMethodCallHandler
            }
            // Claves de la animación: opcionales; sin ellas el vídeo es la foto fija.
            val animation = StoryAnimation(
                context = applicationContext,
                cover = call.argument<String>("cover"),
                coverRect = call.argument<List<Number>>("coverRect")?.map { it.toInt() }?.toIntArray(),
                coverRadius = call.argument<Number>("coverRadius")?.toInt() ?: 0,
                mascot = call.argument<String>("mascot") ?: "none",
                mascotRect = call.argument<List<Number>>("mascotRect")?.map { it.toInt() }?.toIntArray(),
                coverMotion = call.argument<String>("coverMotion") ?: "zoom",
            )
            thread(name = "story-video") {
                try {
                    val path = StoryVideoEncoder.encode(png, audio, startMs, durationMs, out, animation)
                    runOnUiThread { result.success(path) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("encode_failed", e.message ?: e.javaClass.simpleName, null) }
                }
            }
        }
    }

    /** ACTION_VIEW con permiso de lectura temporal sobre el content:// del FileProvider. */
    private fun openFile(path: String?, mime: String): Boolean {
        val file = path?.let { File(it) } ?: return false
        if (!file.exists()) return false
        val uri = try {
            FileProvider.getUriForFile(this, "$packageName.files", file)
        } catch (e: IllegalArgumentException) {
            return false
        }
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, mime)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        // startSafely atrapa ActivityNotFoundException: sin visor devuelve false.
        return startSafely(intent)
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

    private fun deviceSignals(): Map<String, Any?> {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memory = ActivityManager.MemoryInfo().also(am::getMemoryInfo)
        return mapOf(
            "lowRam" to am.isLowRamDevice,
            "totalMemMb" to (memory.totalMem / (1024 * 1024)).toInt(),
            "memoryClassMb" to am.memoryClass,
            "processors" to Runtime.getRuntime().availableProcessors(),
            "sdk" to Build.VERSION.SDK_INT,
        )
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
