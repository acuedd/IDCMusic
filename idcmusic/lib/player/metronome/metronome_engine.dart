import 'dart:async';

import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/utils/music_theory.dart';

/// Un pulso: su lugar en el compás, desde 0, y si es el acentuado.
class MetronomeBeat {
  final int index;
  final bool accent;
  const MetronomeBeat(this.index, {required this.accent});
}

/// Marca el pulso de un compás. Cada pulso se programa para su instante exacto
/// contado desde el arranque (o desde el último cambio de tempo), así que el
/// retraso de un temporizador no se arrastra a los siguientes.
class MetronomeEngine {
  /// [clock] da el tiempo transcurrido y nunca retrocede.
  MetronomeEngine({Duration Function()? clock}) : _clock = clock ?? _stopwatch();

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  final Duration Function() _clock;
  // Síncrono: el aviso sale en el mismo instante que el pulso.
  final _beats = StreamController<MetronomeBeat>.broadcast(sync: true);
  Timer? _timer;

  int _bpm = 72;
  TimeSignature _meter = TimeSignature.fourFour;

  /// Instante desde el que se cuentan los pulsos y cuántos van desde él.
  Duration _anchor = Duration.zero;
  int _count = 0;

  /// Lugar en el compás del próximo pulso.
  int _index = 0;

  Stream<MetronomeBeat> get beats => _beats.stream;
  bool get running => _timer != null;
  int get bpm => _bpm;
  TimeSignature get meter => _meter;

  /// Se ajusta a 40–208. En marcha vale desde el último pulso.
  set bpm(int value) {
    final next = value.clamp(SongMusicData.minBpm, SongMusicData.maxBpm);
    if (next == _bpm) return;
    final last = _instantOf(_count);
    _bpm = next;
    if (!running) return;
    _anchor = last;
    _count = 0;
    // Con el tempo nuevo el pulso ya tocaba: sale ahora, y no cuenta como perdido.
    final now = _clock();
    if (_instantOf(1) < now) _anchor += now - _instantOf(1);
    _schedule(now);
  }

  /// El próximo pulso es el primero del compás nuevo.
  set meter(TimeSignature value) {
    if (value == _meter) return;
    _meter = value;
    _index = 0;
  }

  /// Emite ya el primer pulso.
  void start() {
    if (running) return;
    _index = 0;
    _count = 0;
    _anchor = _clock();
    _schedule(_anchor);
    _emit();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    stop();
    _beats.close();
  }

  Duration _instantOf(int n) =>
      _anchor + Duration(microseconds: (n * Duration.microsecondsPerMinute / _bpm).round());

  void _schedule(Duration now) {
    _timer?.cancel();
    final wait = _instantOf(_count + 1) - now;
    _timer = Timer(wait.isNegative ? Duration.zero : wait, _tick);
  }

  void _tick() {
    final now = _clock();
    // El temporizador puede adelantarse una fracción al reloj.
    if (now < _instantOf(_count + 1)) return _schedule(now);
    _count++;
    // Tras una pausa larga del sistema, los pulsos perdidos se cuentan pero no suenan.
    while (_instantOf(_count + 1) <= now) {
      _count++;
      _index = (_index + 1) % _meter.beats;
    }
    _schedule(now);
    _emit();
  }

  void _emit() {
    final index = _index;
    _index = (index + 1) % _meter.beats;
    _beats.add(MetronomeBeat(index, accent: index == 0));
  }
}
