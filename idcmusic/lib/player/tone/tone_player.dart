import 'dart:async';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/player/tone/tone_generator.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:just_audio/just_audio.dart';

/// Hace sonar notas de referencia. Es independiente del reproductor y de la
/// mezcla coral: suena encima de ellos sin pausarlos.
abstract class TonePlayer {
  /// Suena [midi] a la vez y corta lo que estuviera sonando.
  Future<void> playNotes(List<int> midi, {double a4 = 440});
  Future<void> stop();
  Future<void> dispose();
}

/// Si el generador puede dar esa nota (50–2000 Hz): las muy graves o agudas,
/// que aparecen al transponer, no tienen sonido.
bool isPlayableNote(int midi, {double a4 = 440}) {
  final hz = frequencyOf(midi, a4: a4);
  return hz >= minToneHz && hz <= maxToneHz;
}

/// Dónde abre el reproductor el tono de la orden [turn]. Fuera de web es un
/// archivo temporal: servir bytes en memoria usa en just_audio un servidor HTTP
/// local, que Android bloquea en release. Los nombres se alternan para no pisar
/// el que aún está abierto, y se reutilizan para no acumular archivos.
@visibleForTesting
Future<Uri> toneUri(Uint8List wav, int turn) async {
  if (AppPlatform.isWeb) return Uri.dataFromBytes(wav, mimeType: 'audio/wav');
  final file = File('${StorageManager.temporaryDirectory.path}/nota_referencia_${turn % 3}.wav');
  await file.writeAsBytes(wav, flush: true);
  return file.uri;
}

/// [TonePlayer] con un WAV sintetizado. No pide el foco de audio ni atiende
/// interrupciones: eso cortaría la mezcla que está sonando.
class JustAudioTonePlayer implements TonePlayer {
  /// Basta para el tercer armónico de la nota más aguda y cuesta la mitad.
  static const _sampleRate = 22050;

  AudioPlayer? _player;

  /// Cada orden invalida las anteriores que sigan cargando.
  int _turn = 0;

  @override
  Future<void> playNotes(List<int> midi, {double a4 = 440}) async {
    final turn = ++_turn;
    final wav = buildToneWav([for (final n in midi) frequencyOf(n, a4: a4)], sampleRate: _sampleRate);
    final player = _player ??= AudioPlayer(handleInterruptions: false, handleAudioSessionActivation: false);
    try {
      await player.stop();
      if (turn != _turn) return;
      final uri = await toneUri(wav, turn);
      if (turn != _turn) return;
      await player.setAudioSource(AudioSource.uri(uri));
      if (turn != _turn) return;
      await player.play();
    } catch (e) {
      debugPrint('TonePlayer: no se pudo reproducir la nota ($e)');
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    await _player?.stop();
  }

  @override
  Future<void> dispose() async {
    _turn++;
    final player = _player;
    _player = null;
    await player?.dispose();
  }
}
