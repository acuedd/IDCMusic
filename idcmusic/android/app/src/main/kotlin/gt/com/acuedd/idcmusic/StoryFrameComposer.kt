package gt.com.acuedd.idcmusic

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.drawable.Drawable
import androidx.core.content.ContextCompat
import kotlin.math.min

/**
 * Lo que se anima en el estado con audio: la portada (acercamiento lento) y la
 * mascota del widget. Todo en px de la tarjeta de 1080×1920; los rects llegan
 * de `StoryCard.coverRectFor` / `mascotRectFor` por el canal.
 */
class StoryAnimation(
    val context: Context,
    val cover: String?,
    val coverRect: IntArray?,
    val coverRadius: Int,
    val mascot: String,
    val mascotRect: IntArray?,
)

/**
 * Compone cada fotograma animado sobre la tarjeta base, solo en la zona que
 * cambia ([dirty]: unión de los rects de portada y mascota, alineada a pares
 * para el submuestreo 4:2:0). El resto del fotograma es el de la tarjeta.
 */
internal class StoryFrameComposer private constructor(
    private val base: Bitmap,
    private val cover: Bitmap?,
    private val coverRect: RectF?,
    private val coverRadius: Float,
    private val mascotFrames: List<Drawable>?,
    private val mascotAlphas: IntArray,
    private val mascotRect: Rect?,
    val dirty: Rect,
) {
    private val work: Bitmap = Bitmap.createBitmap(dirty.width(), dirty.height(), Bitmap.Config.ARGB_8888)
    private val canvas = Canvas(work)
    private val paint = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)
    private val coverClip: Path? = coverRect?.let { r ->
        Path().apply { addRoundRect(r, coverRadius, coverRadius, Path.Direction.CW) }
    }
    private val coverSrc: Rect? = cover?.let { centerCrop(it, coverRect!!) }
    private val mascotBg = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = MASCOT_BG }
    val pixels = IntArray(dirty.width() * dirty.height())

    /** Dibuja el fotograma [index] de [total] y deja sus píxeles en [pixels]. */
    fun draw(index: Int, total: Int): IntArray {
        canvas.save()
        canvas.translate(-dirty.left.toFloat(), -dirty.top.toFloat())
        canvas.drawBitmap(base, dirty, dirty, null)
        if (cover != null && coverRect != null && coverSrc != null) {
            val t = if (total > 1) index.toFloat() / (total - 1) else 0f
            val scale = 1f + ZOOM * t
            val w = coverRect.width() * scale
            val h = coverRect.height() * scale
            val dst = RectF(
                coverRect.centerX() - w / 2, coverRect.centerY() - h / 2,
                coverRect.centerX() + w / 2, coverRect.centerY() + h / 2,
            )
            canvas.save()
            canvas.clipPath(coverClip!!)
            canvas.drawBitmap(cover, coverSrc, dst, paint)
            canvas.restore()
        }
        if (mascotFrames != null && mascotRect != null) {
            val frame = ((index * FRAME_MS) / MASCOT_STEP_MS % mascotFrames.size).toInt()
            val radius = mascotRect.width() * BG_RADIUS
            canvas.drawRoundRect(RectF(mascotRect), radius, radius, mascotBg)
            val drawable = mascotFrames[frame]
            drawable.bounds = mascotRect
            drawable.alpha = mascotAlphas[frame]
            drawable.draw(canvas)
        }
        canvas.restore()
        work.getPixels(pixels, 0, dirty.width(), 0, 0, dirty.width(), dirty.height())
        return pixels
    }

    fun release() {
        work.recycle()
        cover?.recycle()
    }

    companion object {
        private const val ZOOM = 0.10f
        private const val FRAME_MS = 100L
        private const val MASCOT_STEP_MS = 450L
        /** Fondo y radio del recuadro de la mascota, los de `MascotPreview` (20 de 96). */
        private const val MASCOT_BG = 0xFF201D23.toInt()
        private const val BG_RADIUS = 20f / 96f
        private val EMBLEM_ALPHAS = IntArray(4) { ((0.35f + 0.65f * it / 3f) * 255).toInt() }
        private val OPAQUE = IntArray(4) { 255 }

        /** `null` si no hay nada que animar: el vídeo queda como la foto fija de siempre. */
        fun create(base: Bitmap, anim: StoryAnimation?): StoryFrameComposer? {
            if (anim == null) return null
            val bounds = Rect(0, 0, base.width, base.height)
            val coverRect = anim.coverRect?.let(::toRect)?.takeIf { anim.cover != null && Rect.intersects(it, bounds) }
            val cover = coverRect?.let { BitmapFactory.decodeFile(anim.cover) }
            val frames = mascotFrames(anim.context, anim.mascot)
            val mascotRect = anim.mascotRect?.let(::toRect)?.takeIf { frames != null && Rect.intersects(it, bounds) }
            val dirty = Rect()
            if (cover != null) dirty.union(coverRect)
            if (mascotRect != null) dirty.union(mascotRect)
            if (dirty.isEmpty || !dirty.intersect(bounds)) {
                cover?.recycle()
                return null
            }
            // Pares: cada muestra U/V cubre 2×2 píxeles.
            dirty.set(dirty.left and 1.inv(), dirty.top and 1.inv(),
                min(bounds.right, (dirty.right + 1) and 1.inv()), min(bounds.bottom, (dirty.bottom + 1) and 1.inv()))
            return StoryFrameComposer(
                base, cover, if (cover != null) RectF(coverRect) else null, anim.coverRadius.toFloat(),
                if (mascotRect != null) frames else null,
                if (anim.mascot == "emblem") EMBLEM_ALPHAS else OPAQUE,
                mascotRect, dirty,
            )
        }

        private fun toRect(v: IntArray): Rect? = if (v.size == 4 && v[2] > 0 && v[3] > 0) Rect(v[0], v[1], v[0] + v[2], v[1] + v[3]) else null

        /** Los mismos drawables del widget; `none` o desconocida: sin mascota. */
        private fun mascotFrames(context: Context, mascot: String): List<Drawable>? {
            val ids = when (mascot) {
                "voice" -> listOf(R.drawable.ic_mascot_voice_1, R.drawable.ic_mascot_voice_2, R.drawable.ic_mascot_voice_3, R.drawable.ic_mascot_voice_4)
                "choir" -> listOf(R.drawable.ic_mascot_choir_1, R.drawable.ic_mascot_choir_2, R.drawable.ic_mascot_choir_3, R.drawable.ic_mascot_choir_4)
                "emblem" -> List(4) { R.drawable.widget_emblem }
                else -> return null
            }
            // mutate(): el alfa del emblema no debe tocar el drawable compartido del widget.
            return ids.map { ContextCompat.getDrawable(context, it)?.mutate() ?: return null }
        }

        /** Recorte centrado de [bitmap] con el aspecto de [rect] (como `BoxFit.cover`). */
        private fun centerCrop(bitmap: Bitmap, rect: RectF): Rect {
            val aspect = rect.width() / rect.height()
            var w = bitmap.width
            var h = (w / aspect).toInt()
            if (h > bitmap.height) {
                h = bitmap.height
                w = (h * aspect).toInt()
            }
            val left = (bitmap.width - w) / 2
            val top = (bitmap.height - h) / 2
            return Rect(left, top, left + w, top + h)
        }
    }
}
