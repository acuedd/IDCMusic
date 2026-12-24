package gt.com.acuedd.idcmusic

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Widget de inicio: mensaje del día con su cita, canción del día y «ahora
 * suena» con anterior, reproducir/pausar y siguiente.
 *
 * Los datos los deja Flutter en SharedPreferences (`widget_daily` con 7 días
 * y `widget_now`); el widget elige la entrada de hoy, así que cambia de día
 * con `updatePeriodMillis` aunque la app no corra.
 */
class AcaplayerWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = build(context)
        for (id in ids) manager.updateAppWidget(id, views)
    }

    companion object {
        private const val PREFS = "FlutterSharedPreferences"
        private const val KEY_DAILY = "flutter.widget_daily"
        private const val KEY_NOW = "flutter.widget_now"
        private const val SHARE_URL = "https://acaplayer.info/s/"
        private const val AUDIO_RECEIVER = "com.ryanheise.audioservice.MediaButtonReceiver"

        /** Vuelve a pintar todos los widgets añadidos (canal `refresh`). */
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, AcaplayerWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val views = build(context)
            for (id in ids) manager.updateAppWidget(id, views)
        }

        private fun build(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_acaplayer)
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
            views.setOnClickPendingIntent(R.id.widget_message, openApp(context))

            val today = todayEntry(prefs.getString(KEY_DAILY, null))
            if (today == null) {
                // App nunca abierta (o más de 7 días sin abrir).
                views.setTextViewText(R.id.widget_message, context.getString(R.string.widget_empty))
                views.setViewVisibility(R.id.widget_source, View.GONE)
                views.setViewVisibility(R.id.widget_song, View.GONE)
                views.setViewVisibility(R.id.widget_now_row, View.GONE)
                return views
            }
            views.setTextViewText(R.id.widget_message, today.optString("text"))
            val source = today.optString("source")
            views.setTextViewText(R.id.widget_source, source)
            views.setViewVisibility(R.id.widget_source, if (source.isEmpty()) View.GONE else View.VISIBLE)

            val songId = nullableString(today, "songId")
            val songTitle = nullableString(today, "songTitle")
            if (songId != null && songTitle != null) {
                views.setTextViewText(R.id.widget_song, context.getString(R.string.widget_song_of_day, songTitle))
                views.setOnClickPendingIntent(R.id.widget_song, openSong(context, songId))
                views.setViewVisibility(R.id.widget_song, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_song, View.GONE)
            }

            bindNow(context, views, parseObject(prefs.getString(KEY_NOW, null)))
            return views
        }

        private fun bindNow(context: Context, views: RemoteViews, now: JSONObject?) {
            val title = now?.let { nullableString(it, "title") }
            if (now == null || title == null) {
                views.setViewVisibility(R.id.widget_now_row, View.GONE)
                return
            }
            val playing = now.optBoolean("playing", false)
            views.setViewVisibility(R.id.widget_now_row, View.VISIBLE)
            views.setTextViewText(R.id.widget_now_title, context.getString(R.string.widget_now_playing, title))
            views.setImageViewResource(
                R.id.widget_play_pause,
                if (playing) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
            )
            views.setContentDescription(
                R.id.widget_play_pause,
                context.getString(if (playing) R.string.widget_pause else R.string.widget_play),
            )
            views.setOnClickPendingIntent(R.id.widget_prev, mediaButton(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS))
            views.setOnClickPendingIntent(R.id.widget_play_pause, mediaButton(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE))
            views.setOnClickPendingIntent(R.id.widget_next, mediaButton(context, KeyEvent.KEYCODE_MEDIA_NEXT))
        }

        /** Entrada cuyo `day` es hoy en la zona local, igual que `dayKey` en Dart. */
        private fun todayEntry(raw: String?): JSONObject? {
            if (raw == null) return null
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            return try {
                val list = JSONArray(raw)
                (0 until list.length()).map { list.getJSONObject(it) }.firstOrNull { it.optString("day") == today }
            } catch (e: Exception) {
                null
            }
        }

        private fun parseObject(raw: String?): JSONObject? = try {
            raw?.let { JSONObject(it) }
        } catch (e: Exception) {
            null
        }

        /** `optString` devuelve "null" para un null de JSON; aquí es `null`. */
        private fun nullableString(o: JSONObject, key: String): String? =
            if (o.isNull(key)) null else o.optString(key).ifEmpty { null }

        private fun openApp(context: Context): PendingIntent {
            val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        /** El enlace `/s/<id>` lo atiende el deep link de la app y abre la canción. */
        private fun openSong(context: Context, songId: String): PendingIntent {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(SHARE_URL + Uri.encode(songId)))
                .setPackage(context.packageName)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return PendingIntent.getActivity(context, 1, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        /**
         * Botón multimedia hacia el receptor de audio_service, que lo pasa a la
         * sesión. El código de tecla va como requestCode porque dos intents que
         * solo difieren en extras se consideran el mismo PendingIntent.
         */
        private fun mediaButton(context: Context, keyCode: Int): PendingIntent {
            val intent = Intent(Intent.ACTION_MEDIA_BUTTON)
                .setComponent(ComponentName(context.packageName, AUDIO_RECEIVER))
                .putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
            return PendingIntent.getBroadcast(context, keyCode, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
    }
}
