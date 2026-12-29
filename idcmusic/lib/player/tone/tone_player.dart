// StreamAudioSource es la única fuente en memoria de just_audio.
// ignore_for_file: experimental_member_use
import 'dart:async';
import 'dart:typed_data';

import 'package:church_of_christ/player/tone/tone_generator.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:flutter/foundation.dart' show debugPrint;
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

/// [TonePlayer] con un WAV en memoria. No pide el foco de audio ni atiende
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
      await player.setAudioSource(_sourceOf(wav));
      if (turn != _turn) return;
      await player.play();
    } catch (e) {
      debugPrint('TonePlayer: no se pudo reproducir la nota ($e)');
    }
  }

  /// En Android va como URI `data:`: la fuente en memoria de just_audio pasa
  /// por un servidor HTTP local, y la versión de Play bloquea el HTTP plano.
  static AudioSource _sourceOf(Uint8List wav) => AppPlatform.isAndroid
      ? AudioSource.uri(Uri.dataFromBytes(wav, mimeType: 'audio/wav'))
      : _WavSource(wav);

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

class _WavSource extends StreamAudioSource {
  final Uint8List _wav;
  _WavSource(this._wav);

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final from = start ?? 0, to = end ?? _wav.length;
    return StreamAudioResponse(
      sourceLength: _wav.length,
      contentLength: to - from,
      offset: from,
      stream: Stream.value(Uint8List.sublistView(_wav, from, to)),
      contentType: 'audio/wav',
    );
  }
}
