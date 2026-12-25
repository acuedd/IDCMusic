package gt.com.acuedd.idcmusic

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.nio.ByteOrder
import kotlin.math.sqrt

/**
 * Forma de onda de un archivo de audio para el selector de fragmento del
 * estado: decodifica a PCM 16 bits con MediaExtractor + MediaCodec y devuelve
 * el RMS de cada uno de [buckets] tramos iguales de la duración, normalizado
 * al mayor (0..1). Bloquea: llamarlo fuera del hilo principal.
 */
object AudioWaveform {
    private const val TIMEOUT_US = 10_000L

    fun compute(path: String, buckets: Int): List<Double> {
        require(buckets > 0) { "buckets debe ser positivo" }
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        try {
            extractor.setDataSource(path)
            val trackIndex = (0 until extractor.trackCount).firstOrNull {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            } ?: throw IllegalArgumentException("el archivo no tiene pista de audio")
            extractor.selectTrack(trackIndex)
            val format = extractor.getTrackFormat(trackIndex)
            val durationUs = if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) else 0L
            if (durationUs <= 0L) throw IllegalStateException("duración desconocida")
            val dec = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
            decoder = dec
            dec.configure(format, null, null, 0)
            dec.start()

            val sums = DoubleArray(buckets)
            val counts = LongArray(buckets)
            var sampleRate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            val info = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false
            while (!outputDone) {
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
                val ox = dec.dequeueOutputBuffer(info, TIMEOUT_US)
                if (ox == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val out = dec.outputFormat
                    if (out.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                        out.getInteger(MediaFormat.KEY_PCM_ENCODING) != android.media.AudioFormat.ENCODING_PCM_16BIT
                    ) throw IllegalStateException("PCM no soportado")
                    sampleRate = out.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    channels = out.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                } else if (ox >= 0) {
                    if (info.size > 0) {
                        val shorts = dec.getOutputBuffer(ox)!!.order(ByteOrder.nativeOrder()).asShortBuffer()
                        val frames = shorts.remaining() / channels.coerceAtLeast(1)
                        for (f in 0 until frames) {
                            val us = info.presentationTimeUs + f * 1_000_000L / sampleRate
                            val b = (us * buckets / durationUs).toInt().coerceIn(0, buckets - 1)
                            val v = shorts.get(f * channels) / 32768.0
                            sums[b] += v * v
                            counts[b]++
                        }
                    }
                    dec.releaseOutputBuffer(ox, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outputDone = true
                }
            }
            val rms = DoubleArray(buckets) { if (counts[it] == 0L) 0.0 else sqrt(sums[it] / counts[it]) }
            val peak = rms.maxOrNull() ?: 0.0
            return rms.map { if (peak > 0.0) it / peak else 0.0 }
        } finally {
            try { decoder?.stop() } catch (_: Exception) {}
            decoder?.release()
            extractor.release()
        }
    }
}
