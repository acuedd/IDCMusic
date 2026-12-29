import 'dart:async';
import 'dart:io' show File;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:just_audio/just_audio.dart';

/// El sonido de un pulso.
abstract class MetronomeClick {
  Future<void> play({required bool accent});
  Future<void> dispose();
}

/// Clic con un reproductor propio por sonido. No pide el foco de audio: la
/// música que esté sonando no se pausa ni baja.
class JustAudioMetronomeClick implements MetronomeClick {
  /// Empieza a preparar los sonidos, para que el primer pulso no llegue tarde.
  JustAudioMetronomeClick() {
    unawaited(_prepare());
  }

  AudioPlayer? _accent;
  AudioPlayer? _normal;
  bool _disposed = false;

  Future<void> _prepare() async {
    try {
      final accent = await _load('metronomo_acento', 1600);
      _accent = accent;
      final normal = await _load('metronomo_pulso', 1000);
      _normal = normal;
    } catch (e) {
      debugPrint('MetronomeClick: no se pudo preparar el clic ($e)');
    }
    if (_disposed) await _release();
  }

  /// Fuera de web el WAV pasa por un archivo temporal: servir bytes en memoria
  /// usa en just_audio un servidor HTTP local, que Android bloquea en release.
  Future<AudioPlayer> _load(String name, double hz) async {
    final wav = metronomeClickWav(hz);
    final Uri uri;
    if (AppPlatform.isWeb) {
      uri = Uri.dataFromBytes(wav, mimeType: 'audio/wav');
    } else {
      final file = File('${StorageManager.temporaryDirectory.path}/$name.wav');
      await file.writeAsBytes(wav, flush: true);
      uri = file.uri;
    }
    final player = AudioPlayer(handleInterruptions: false, handleAudioSessionActivation: false);
    try {
      await player.setAudioSource(AudioSource.uri(uri));
    } catch (_) {
      await player.dispose();
      rethrow;
    }
    return player;
  }

  /// Si aún no está listo no suena: un clic tardío confundiría más.
  @override
  Future<void> play({required bool accent}) async {
    final player = accent ? _accent : _normal;
    if (player == null || _disposed) return;
    try {
      await player.seek(Duration.zero);
      // Tras el primer clic sigue «en marcha» y basta con volver al principio.
      if (!player.playing && !_disposed) await player.play();
    } catch (e) {
      debugPrint('MetronomeClick: $e');
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _release();
  }

  Future<void> _release() async {
    final players = [_accent, _normal];
    _accent = _normal = null;
    for (final p in players) {
      await p?.dispose();
    }
  }
}

/// Clic de 30 ms a [hz] que se apaga solo, en WAV mono de 16 bits.
Uint8List metronomeClickWav(double hz) {
  const rate = 44100;
  const samples = rate * 30 ~/ 1000;
  const dataBytes = samples * 2;
  final data = ByteData(44 + dataBytes);
  void tag(int at, String text) {
    for (var i = 0; i < 4; i++) {
      data.setUint8(at + i, text.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  data.setUint32(4, 36 + dataBytes, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // mono
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < samples; i++) {
    final t = i / rate;
    final value = 0.8 * math.exp(-t * 160) * math.sin(2 * math.pi * hz * t);
    data.setInt16(44 + i * 2, (value * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}
