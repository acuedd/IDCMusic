package gt.com.acuedd.idcmusic

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Rect
import android.media.Image
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.SystemClock
import java.io.File
import java.nio.ByteBuffer
import kotlin.math.max
import kotlin.math.min

/**
 * Crea el MP4 del estado con audio: la tarjeta PNG como fotograma (H.264
 * 1080×1920, 10 fps) y un tramo del canto recodificado a AAC, solo con
 * MediaExtractor, MediaCodec y MediaMuxer del sistema. Con [StoryAnimation]
 * la portada se acerca y la mascota canta; solo esa zona se reconvierte a YUV
 * en cada fotograma ([StoryFrameComposer]).
 *
 * Cada pista se codifica completa en memoria (20 s caben de sobra) y después
 * se mezclan por tiempo en el muxer; así el muxer no arranca hasta conocer el
 * formato de las dos pistas. Bloquea el hilo que lo llama: nunca el principal.
 */
object StoryVideoEncoder {
    private const val WIDTH = 1080
    private const val HEIGHT = 1920
    private const val FPS = 10
    private const val FRAME_US = 1_000_000L / FPS
    private const val VIDEO_BITRATE = 4_000_000
    private const val AUDIO_BITRATE = 128_000
    private const val TIMEOUT_US = 10_000L
    private const val DEADLINE_MS = 90_000L

    private class Sample(val data: ByteArray, val ptsUs: Long, val flags: Int)

    private class Track(val format: MediaFormat, val samples: List<Sample>, val durationUs: Long)

    fun encode(
        png: String,
        audio: String,
        startMs: Long,
        durationMs: Long,
        out: String,
        animation: StoryAnimation? = null,
    ): String {
        require(durationMs > 0) { "duración inválida" }
        val target = File(out)
        target.delete()
        val source = BitmapFactory.decodeFile(png) ?: throw IllegalArgumentException("no se pudo leer la tarjeta")
        val bitmap = if (source.width == WIDTH && source.height == HEIGHT) source
        else Bitmap.createScaledBitmap(source, WIDTH, HEIGHT, true)
        var composer: StoryFrameComposer? = null
        try {
            val deadline = SystemClock.elapsedRealtime() + DEADLINE_MS
            val audioTrack = transcodeAudio(audio, startMs * 1000, durationMs * 1000, deadline)
            // El vídeo dura lo que el audio: si el canto es más corto, no se rellena con silencio.
            val frames = max(1, ((audioTrack.durationUs + FRAME_US - 1) / FRAME_US).toInt())
            composer = StoryFrameComposer.create(bitmap, animation)
            val videoTrack = encodeVideo(bitmap, frames, deadline, composer)
            mux(out, videoTrack, audioTrack)
            return out
        } catch (e: Exception) {
            target.delete()
            throw e
        } finally {
            composer?.release()
            if (bitmap !== source) bitmap.recycle()
            source.recycle()
        }
    }

    // ---------------------------------------------------------------- audio

    private fun transcodeAudio(path: String, startUs: Long, durationUs: Long, deadline: Long): Track {
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        var encoder: MediaCodec? = null
        try {
            extractor.setDataSource(path)
            val trackIndex = (0 until extractor.trackCount).firstOrNull {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            } ?: throw IllegalArgumentException("el archivo no tiene pista de audio")
            extractor.selectTrack(trackIndex)
            val inFormat = extractor.getTrackFormat(trackIndex)
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            val dec = MediaCodec.createDecoderByType(inFormat.getString(MediaFormat.KEY_MIME)!!)
            decoder = dec
            dec.configure(inFormat, null, null, 0)
            dec.start()

            val samples = ArrayList<Sample>()
            var outFormat: MediaFormat? = null
            val pending = ArrayDeque<ByteArray>()
            var pendingOffset = 0
            var sampleRate = 0
            var channels = 0
            var budgetBytes = 0L
            var queuedBytes = 0L
            var fedBytes = 0L
            var inputDone = false
            var decodeDone = false
            var eosSent = false
            var encoderDone = false
            val decInfo = MediaCodec.BufferInfo()
            val encInfo = MediaCodec.BufferInfo()

            fun startEncoder(format: MediaFormat) {
                if (format.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                    format.getInteger(MediaFormat.KEY_PCM_ENCODING) != android.media.AudioFormat.ENCODING_PCM_16BIT
                ) throw IllegalStateException("PCM no soportado")
                sampleRate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                val frameBytes = 2L * channels
                budgetBytes = durationUs * sampleRate / 1_000_000 * frameBytes
                val aac = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, sampleRate, channels).apply {
                    setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                    setInteger(MediaFormat.KEY_BIT_RATE, AUDIO_BITRATE)
                    setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 64 * 1024)
                }
                val enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
                encoder = enc
                enc.configure(aac, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                enc.start()
            }

            while (!encoderDone) {
                if (SystemClock.elapsedRealtime() > deadline) throw IllegalStateException("el audio tardó demasiado")
                // 1. Extractor → decodificador.
                if (!inputDone) {
                    val ix = dec.dequeueInputBuffer(TIMEOUT_US)
                    if (ix >= 0) {
                        val size = extractor.readSampleData(dec.getInputBuffer(ix)!!, 0)
                        if (size < 0) {
                            dec.queueInputBuffer(ix, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            dec.queueInputBuffer(ix, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
                // 2. Decodificador → PCM pendiente, recortado al tramo pedido.
                if (!decodeDone) {
                    val ox = dec.dequeueOutputBuffer(decInfo, TIMEOUT_US)
                    if (ox == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        if (encoder == null) startEncoder(dec.outputFormat)
                    } else if (ox >= 0) {
                        if (encoder == null) startEncoder(dec.outputFormat)
                        val buf = dec.getOutputBuffer(ox)!!
                        var skip = 0
                        if (decInfo.presentationTimeUs < startUs) {
                            skip = ((startUs - decInfo.presentationTimeUs) * sampleRate / 1_000_000 * 2 * channels)
                                .coerceAtMost(decInfo.size.toLong()).toInt()
                        }
                        val take = min((decInfo.size - skip).toLong(), budgetBytes - queuedBytes).toInt()
                        if (take > 0) {
                            val chunk = ByteArray(take)
                            buf.position(decInfo.offset + skip)
                            buf.get(chunk)
                            pending.addLast(chunk)
                            queuedBytes += take
                        }
                        dec.releaseOutputBuffer(ox, false)
                        if (queuedBytes >= budgetBytes && budgetBytes > 0) {
                            decodeDone = true
                            inputDone = true
                        }
                        if (decInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) decodeDone = true
                    }
                }
                val enc = encoder
                if (enc == null) {
                    if (decodeDone) throw IllegalStateException("no se pudo decodificar el audio")
                    continue
                }
                // 3. PCM → codificador AAC, con tiempos derivados de las muestras.
                while (pending.isNotEmpty()) {
                    val ix = enc.dequeueInputBuffer(0)
                    if (ix < 0) break
                    val input = enc.getInputBuffer(ix)!!
                    input.clear()
                    val head = pending.first()
                    val n = min(input.remaining(), head.size - pendingOffset)
                    input.put(head, pendingOffset, n)
                    val pts = fedBytes * 1_000_000 / (sampleRate.toLong() * 2 * channels)
                    enc.queueInputBuffer(ix, 0, n, pts, 0)
                    fedBytes += n
                    pendingOffset += n
                    if (pendingOffset >= head.size) {
                        pending.removeFirst()
                        pendingOffset = 0
                    }
                }
                if (decodeDone && pending.isEmpty() && !eosSent) {
                    val ix = enc.dequeueInputBuffer(0)
                    if (ix >= 0) {
                        val pts = fedBytes * 1_000_000 / (sampleRate.toLong() * 2 * channels)
                        enc.queueInputBuffer(ix, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        eosSent = true
                    }
                }
                encoderDone = drain(enc, encInfo, samples) { outFormat = it }
            }
            if (fedBytes == 0L || samples.isEmpty()) throw IllegalStateException("el tramo de audio está vacío")
            val format = outFormat ?: throw IllegalStateException("el codificador de audio no dio formato")
            val durationUs = fedBytes * 1_000_000 / (sampleRate.toLong() * 2 * channels)
            return Track(format, samples, durationUs)
        } finally {
            releaseQuietly(decoder)
            releaseQuietly(encoder)
            extractor.release()
        }
    }

    // ---------------------------------------------------------------- vídeo

    private fun encodeVideo(bitmap: Bitmap, frames: Int, deadline: Long, composer: StoryFrameComposer?): Track {
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, WIDTH, HEIGHT).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            setInteger(MediaFormat.KEY_BIT_RATE, VIDEO_BITRATE)
            setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        try {
            codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            codec.start()
            val yuv = toI420(bitmap)
            // Tras llenar el primer fotograma se copian los planos tal cual quedaron
            // (con sus saltos de fila y de píxel) para repetirlos de un golpe; con
            // animación, encima se reescribe solo la zona que cambia.
            var snapshots: List<PlaneSnapshot>? = null
            val samples = ArrayList<Sample>()
            var outFormat: MediaFormat? = null
            val info = MediaCodec.BufferInfo()
            var queued = 0
            var eosSent = false
            var done = false
            while (!done) {
                if (SystemClock.elapsedRealtime() > deadline) throw IllegalStateException("el vídeo tardó demasiado")
                if (!eosSent) {
                    val ix = codec.dequeueInputBuffer(TIMEOUT_US)
                    if (ix >= 0) {
                        val pts = queued * FRAME_US
                        if (queued >= frames) {
                            codec.queueInputBuffer(ix, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            eosSent = true
                        } else {
                            val capacity = codec.getInputBuffer(ix)!!.capacity()
                            val image = codec.getInputImage(ix)
                                ?: throw IllegalStateException("el codificador no acepta imágenes YUV")
                            if (composer != null) {
                                toI420Region(composer.draw(queued, frames), composer.dirty, yuv)
                            }
                            snapshots = fillFrame(image, yuv, snapshots, composer?.dirty)
                            codec.queueInputBuffer(ix, 0, capacity, pts, 0)
                            queued++
                        }
                    }
                }
                done = drain(codec, info, samples) { outFormat = it }
            }
            val fmt = outFormat ?: throw IllegalStateException("el codificador de vídeo no dio formato")
            return Track(fmt, samples, frames * FRAME_US)
        } finally {
            releaseQuietly(codec)
        }
    }

    private class Yuv(val y: ByteArray, val u: ByteArray, val v: ByteArray)

    private class PlaneSnapshot(val rowStride: Int, val pixelStride: Int, val bytes: ByteArray)

    /** RGB → YUV 4:2:0 (BT.601, rango limitado), una sola vez por vídeo. */
    private fun toI420(bitmap: Bitmap): Yuv {
        val pixels = IntArray(WIDTH * HEIGHT)
        bitmap.getPixels(pixels, 0, WIDTH, 0, 0, WIDTH, HEIGHT)
        val y = ByteArray(WIDTH * HEIGHT)
        val cw = WIDTH / 2
        val u = ByteArray(cw * (HEIGHT / 2))
        val v = ByteArray(cw * (HEIGHT / 2))
        for (row in 0 until HEIGHT) {
            for (col in 0 until WIDTH) {
                val p = pixels[row * WIDTH + col]
                val r = (p shr 16) and 0xff
                val g = (p shr 8) and 0xff
                val b = p and 0xff
                y[row * WIDTH + col] = (((66 * r + 129 * g + 25 * b + 128) shr 8) + 16).toByte()
                if (row % 2 == 0 && col % 2 == 0) {
                    val i = (row / 2) * cw + col / 2
                    u[i] = (((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128).toByte()
                    v[i] = (((112 * r - 94 * g - 18 * b + 128) shr 8) + 128).toByte()
                }
            }
        }
        return Yuv(y, u, v)
    }

    /**
     * Reescribe en [yuv] la zona [dirty] (alineada a pares) con [pixels], que
     * trae solo esa zona, fila a fila.
     */
    private fun toI420Region(pixels: IntArray, dirty: Rect, yuv: Yuv) {
        val w = dirty.width()
        val cw = WIDTH / 2
        for (r in 0 until dirty.height()) {
            val row = dirty.top + r
            for (c in 0 until w) {
                val col = dirty.left + c
                val p = pixels[r * w + c]
                val red = (p shr 16) and 0xff
                val g = (p shr 8) and 0xff
                val b = p and 0xff
                yuv.y[row * WIDTH + col] = (((66 * red + 129 * g + 25 * b + 128) shr 8) + 16).toByte()
                if (row % 2 == 0 && col % 2 == 0) {
                    val i = (row / 2) * cw + col / 2
                    yuv.u[i] = (((-38 * red - 74 * g + 112 * b + 128) shr 8) + 128).toByte()
                    yuv.v[i] = (((112 * red - 94 * g - 18 * b + 128) shr 8) + 128).toByte()
                }
            }
        }
    }

    /**
     * Llena [image] con [yuv]. Si los planos coinciden con [previous] se
     * copian de un golpe y, con [dirty], se reescribe encima solo esa zona.
     */
    private fun fillFrame(image: Image, yuv: Yuv, previous: List<PlaneSnapshot>?, dirty: Rect?): List<PlaneSnapshot> {
        val planes = image.planes
        val reusable = previous != null && planes.size == 3 && planes.indices.all {
            val p = planes[it]
            val s = previous[it]
            p.rowStride == s.rowStride && p.pixelStride == s.pixelStride && p.buffer.remaining() == s.bytes.size
        }
        if (reusable) {
            planes.forEachIndexed { i, p ->
                val buf = p.buffer
                buf.rewind()
                buf.put(previous[i].bytes)
            }
            if (dirty != null) {
                fillRegion(planes[0], yuv.y, WIDTH, dirty.left, dirty.top, dirty.right, dirty.bottom)
                val l = dirty.left / 2
                val t = dirty.top / 2
                fillRegion(planes[1], yuv.u, WIDTH / 2, l, t, dirty.right / 2, dirty.bottom / 2)
                fillRegion(planes[2], yuv.v, WIDTH / 2, l, t, dirty.right / 2, dirty.bottom / 2)
            }
            return previous
        }
        fillPlane(planes[0], yuv.y, WIDTH, HEIGHT)
        fillPlane(planes[1], yuv.u, WIDTH / 2, HEIGHT / 2)
        fillPlane(planes[2], yuv.v, WIDTH / 2, HEIGHT / 2)
        return planes.map { p ->
            val buf = p.buffer
            buf.rewind()
            val bytes = ByteArray(buf.remaining())
            buf.get(bytes)
            buf.rewind()
            PlaneSnapshot(p.rowStride, p.pixelStride, bytes)
        }
    }

    private fun fillPlane(plane: Image.Plane, src: ByteArray, w: Int, h: Int) {
        val buf: ByteBuffer = plane.buffer
        val rowStride = plane.rowStride
        val pixelStride = plane.pixelStride
        for (row in 0 until h) {
            val base = row * rowStride
            if (pixelStride == 1) {
                buf.position(base)
                buf.put(src, row * w, w)
            } else {
                for (col in 0 until w) buf.put(base + col * pixelStride, src[row * w + col])
            }
        }
    }

    /** Como [fillPlane], solo las columnas [left, right) de las filas [top, bottom). */
    private fun fillRegion(plane: Image.Plane, src: ByteArray, w: Int, left: Int, top: Int, right: Int, bottom: Int) {
        val buf: ByteBuffer = plane.buffer
        val rowStride = plane.rowStride
        val pixelStride = plane.pixelStride
        for (row in top until bottom) {
            val base = row * rowStride
            if (pixelStride == 1) {
                buf.position(base + left)
                buf.put(src, row * w + left, right - left)
            } else {
                for (col in left until right) buf.put(base + col * pixelStride, src[row * w + col])
            }
        }
    }

    // ---------------------------------------------------------------- comunes

    /** Vacía la salida disponible de [codec]; `true` al llegar al fin de flujo. */
    private fun drain(
        codec: MediaCodec,
        info: MediaCodec.BufferInfo,
        samples: MutableList<Sample>,
        onFormat: (MediaFormat) -> Unit,
    ): Boolean {
        while (true) {
            val ox = codec.dequeueOutputBuffer(info, TIMEOUT_US)
            when {
                ox == MediaCodec.INFO_TRY_AGAIN_LATER -> return false
                ox == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> onFormat(codec.outputFormat)
                ox >= 0 -> {
                    val isConfig = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                    if (!isConfig && info.size > 0) {
                        val buf = codec.getOutputBuffer(ox)!!
                        buf.position(info.offset)
                        val data = ByteArray(info.size)
                        buf.get(data)
                        val flags = info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME
                        samples.add(Sample(data, info.presentationTimeUs, flags))
                    }
                    codec.releaseOutputBuffer(ox, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return true
                }
            }
        }
    }

    /** Mezcla las dos pistas por tiempo de presentación. */
    private fun mux(out: String, video: Track, audio: Track) {
        val muxer = MediaMuxer(out, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var started = false
        try {
            val vt = muxer.addTrack(video.format)
            val at = muxer.addTrack(audio.format)
            muxer.start()
            started = true
            val info = MediaCodec.BufferInfo()
            var vi = 0
            var ai = 0
            while (vi < video.samples.size || ai < audio.samples.size) {
                val takeVideo = ai >= audio.samples.size ||
                    (vi < video.samples.size && video.samples[vi].ptsUs <= audio.samples[ai].ptsUs)
                val (track, sample) = if (takeVideo) vt to video.samples[vi++] else at to audio.samples[ai++]
                info.set(0, sample.data.size, sample.ptsUs, sample.flags)
                muxer.writeSampleData(track, ByteBuffer.wrap(sample.data), info)
            }
        } finally {
            try {
                if (started) muxer.stop()
            } finally {
                muxer.release()
            }
        }
    }

    private fun releaseQuietly(codec: MediaCodec?) {
        if (codec == null) return
        try {
            codec.stop()
        } catch (e: IllegalStateException) {
            // Ya detenido o nunca arrancado: basta con liberar.
        }
        codec.release()
    }
}
