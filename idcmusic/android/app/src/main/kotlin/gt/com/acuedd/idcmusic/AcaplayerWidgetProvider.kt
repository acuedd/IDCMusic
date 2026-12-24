package gt.com.acuedd.idcmusic

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.net.Uri
import android.util.Log
import android.view.KeyEvent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Widget de inicio: logotipo, portada, mensaje del día con su cita y «ahora
 * suena» con anterior, reproducir/pausar y siguiente. Sin nada sonando,
 * reproducir abre la canción del día.
 *
 * Los datos los deja Flutter en SharedPreferences (`widget_daily` con 7 días
 * y `widget_now`, con la ruta local de la portada en `coverPath`); el widget
 * elige la entrada de hoy, así que cambia de día con `updatePeriodMillis`
 * aunque la app no corra.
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
        private const val TAG = "AcaplayerWidget"

        /** 72dp a ~3x: más no se nota y los RemoteViews tienen límite de memoria. */
        private const val COVER_PX = 216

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
            val now = parseObject(prefs.getString(KEY_NOW, null))?.takeIf { nullableString(it, "title") != null }

            if (today == null) {
                // App nunca abierta (o más de 7 días sin abrir).
                views.setTextViewText(R.id.widget_message, context.getString(R.string.widget_empty))
                views.setViewVisibility(R.id.widget_source, View.GONE)
            } else {
                views.setTextViewText(R.id.widget_message, today.optString("text"))
                val source = today.optString("source")
                views.setTextViewText(R.id.widget_source, source)
                views.setViewVisibility(R.id.widget_source, if (source.isEmpty()) View.GONE else View.VISIBLE)
            }

            // Portada: la de lo que suena, si no la de la canción del día, si no el emblema.
            val coverPath = now?.let { nullableString(it, "coverPath") } ?: today?.let { nullableString(it, "coverPath") }
            val cover = cover(context, coverPath)
            if (cover != null) {
                views.setImageViewBitmap(R.id.widget_cover, cover)
            } else {
                views.setImageViewResource(R.id.widget_cover, R.drawable.widget_emblem)
            }
            bindNotes(views, now?.optBoolean("playing", false) == true, cover != null)

            if (now != null) {
                bindNow(context, views, now)
            } else {
                bindIdle(context, views, today)
            }
            return views
        }

        /** Algo en la sesión: controles multimedia como en la notificación. */
        private fun bindNow(context: Context, views: RemoteViews, now: JSONObject) {
            val playing = now.optBoolean("playing", false)
            views.setTextViewText(
                R.id.widget_now_title,
                context.getString(R.string.widget_now_playing, nullableString(now, "title")),
            )
            views.setOnClickPendingIntent(R.id.widget_now_title, openApp(context))
            views.setViewVisibility(R.id.widget_prev, View.VISIBLE)
            views.setViewVisibility(R.id.widget_next, View.VISIBLE)
            views.setImageViewResource(
                R.id.widget_play_pause,
                if (playing) R.drawable.ic_widget_pause_dark else R.drawable.ic_widget_play_dark,
            )
            views.setContentDescription(
                R.id.widget_play_pause,
                context.getString(if (playing) R.string.widget_pause else R.string.widget_play),
            )
            views.setOnClickPendingIntent(R.id.widget_prev, mediaButton(context, KeyEvent.KEYCODE_MEDIA_PREVIOUS))
            views.setOnClickPendingIntent(R.id.widget_play_pause, mediaButton(context, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE))
            views.setOnClickPendingIntent(R.id.widget_next, mediaButton(context, KeyEvent.KEYCODE_MEDIA_NEXT))
        }

        /**
         * Nada sonando: reproducir abre la canción del día (o la app si aún no
         * hay). Anterior y siguiente quedan INVISIBLE para no mover el botón.
         */
        private fun bindIdle(context: Context, views: RemoteViews, today: JSONObject?) {
            views.setViewVisibility(R.id.widget_prev, View.INVISIBLE)
            views.setViewVisibility(R.id.widget_next, View.INVISIBLE)
            views.setImageViewResource(R.id.widget_play_pause, R.drawable.ic_widget_play_dark)

            val songId = today?.let { nullableString(it, "songId") }
            val songTitle = today?.let { nullableString(it, "songTitle") }
            if (songId != null && songTitle != null) {
                val open = openSong(context, songId)
                views.setTextViewText(R.id.widget_now_title, context.getString(R.string.widget_song_of_day, songTitle))
                views.setOnClickPendingIntent(R.id.widget_now_title, open)
                views.setOnClickPendingIntent(R.id.widget_play_pause, open)
                views.setContentDescription(R.id.widget_play_pause, context.getString(R.string.widget_play_song))
            } else {
                views.setTextViewText(R.id.widget_now_title, "")
                views.setOnClickPendingIntent(R.id.widget_play_pause, openApp(context))
                views.setContentDescription(R.id.widget_play_pause, context.getString(R.string.widget_open_app))
            }
        }

        /**
         * Notas animadas solo mientras suena: sobre el emblema si no hay
         * portada, o pequeñas junto al logotipo si la hay. En pausa ambos
         * ViewFlipper quedan GONE y no animan.
         */
        private fun bindNotes(views: RemoteViews, playing: Boolean, hasCover: Boolean) {
            val big = playing && !hasCover
            views.setViewVisibility(R.id.widget_notes_big, if (big) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_cover, if (big) View.INVISIBLE else View.VISIBLE)
            views.setViewVisibility(R.id.widget_notes_small, if (playing && hasCover) View.VISIBLE else View.GONE)
        }

        /** Portada cuadrada con esquinas redondeadas, a lo sumo [COVER_PX]; `null` sin archivo. */
        private fun cover(context: Context, path: String?): Bitmap? {
            val size = min(COVER_PX, (72 * context.resources.displayMetrics.density).roundToInt())
            val source = path?.let { decodeScaled(it, size) } ?: return null
            return rounded(source, size, size * 14f / 72f)
        }

        /** `inSampleSize` para no cargar en memoria una portada grande entera. */
        private fun decodeScaled(path: String, size: Int): Bitmap? = try {
            if (!File(path).isFile) {
                null
            } else {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(path, bounds)
                var sample = 1
                while (min(bounds.outWidth, bounds.outHeight) / (sample * 2) >= size) sample *= 2
                BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
            }
        } catch (e: Exception) {
            Log.w(TAG, "portada ilegible: $path", e)
            null
        }

        /** Recorta al centro a un cuadrado de [size] con esquinas de [radius]. */
        private fun rounded(source: Bitmap, size: Int, radius: Float): Bitmap {
            val side = min(source.width, source.height)
            val square = Bitmap.createBitmap(source, (source.width - side) / 2, (source.height - side) / 2, side, side)
            val scaled = Bitmap.createScaledBitmap(square, size, size, true)
            val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = BitmapShader(scaled, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
            }
            Canvas(out).drawRoundRect(RectF(0f, 0f, size.toFloat(), size.toFloat()), radius, radius, paint)
            return out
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
