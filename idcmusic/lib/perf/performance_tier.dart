import 'package:flutter/foundation.dart';

/// Nivel de rendimiento del teléfono, de más a menos capaz.
enum PerformanceTier {
  high,
  medium,
  low;

  /// Un nivel por debajo; el bajo se queda en bajo.
  PerformanceTier get lowered => values[(index + 1).clamp(0, values.length - 1)];

  /// El menos capaz de los dos.
  PerformanceTier orLower(PerformanceTier other) => index >= other.index ? this : other;
}

/// Lo que el sistema cuenta del teléfono. Todo es opcional: Android e iOS no
/// dan los mismos datos y la sonda puede no responder.
@immutable
class DeviceSignals {
  /// Android lo marca como dispositivo de poca memoria (Android Go).
  final bool? lowRam;
  final int? totalMemMb;

  /// Memoria que Android concede a cada app.
  final int? memoryClassMb;
  final int? processors;
  final int? sdk;

  /// Modo de bajo consumo de iOS; cambia sin reiniciar, no puntúa.
  final bool? lowPower;

  /// Estado térmico de iOS: `nominal`, `fair`, `serious` o `critical`.
  final String? thermal;

  const DeviceSignals({
    this.lowRam,
    this.totalMemMb,
    this.memoryClassMb,
    this.processors,
    this.sdk,
    this.lowPower,
    this.thermal,
  });

  /// Una clave ausente o de otro tipo queda en `null`.
  factory DeviceSignals.fromMap(Map<Object?, Object?> m) {
    int? number(String key) => switch (m[key]) { final num n => n.toInt(), _ => null };
    bool? flag(String key) => switch (m[key]) { final bool b => b, _ => null };
    return DeviceSignals(
      lowRam: flag('lowRam'),
      totalMemMb: number('totalMemMb'),
      memoryClassMb: number('memoryClassMb'),
      processors: number('processors'),
      sdk: number('sdk'),
      lowPower: flag('lowPower'),
      thermal: switch (m['thermal']) { final String s => s, _ => null },
    );
  }

  /// Sin ningún dato con el que clasificar.
  bool get isEmpty =>
      lowRam == null && totalMemMb == null && memoryClassMb == null && processors == null && sdk == null;

  int get _memoryPoints => switch (totalMemMb) {
        null => 0,
        < 3072 => 2,
        < 4096 => 1,
        _ => 0,
      };

  int get _processorPoints => _atMost(processors, 4);

  int get _points => _memoryPoints + _processorPoints + _atMost(memoryClassMb, 128) + _atMost(sdk, 26);

  static int _atMost(int? value, int limit) => value != null && value <= limit ? 1 : 0;
}

/// Nivel que corresponde a las señales de hardware. El bajo consumo y la
/// temperatura no cuentan aquí: son estados pasajeros que aplica
/// `PerformanceModel` encima.
PerformanceTier tierFor(DeviceSignals s) {
  if (s.lowRam == true) return PerformanceTier.low;
  return switch (s._points) {
    >= 3 => PerformanceTier.low,
    >= 1 => PerformanceTier.medium,
    _ => PerformanceTier.high,
  };
}

/// Texto del nivel con los datos que lo explican («Gama baja · 2 GB · 4
/// núcleos»): la memoria y los núcleos solo salen si restaron.
String describeTier(PerformanceTier tier, DeviceSignals s) {
  if (s.isEmpty) return 'Sin datos del dispositivo';
  return [
    switch (tier) {
      PerformanceTier.high => 'Gama alta',
      PerformanceTier.medium => 'Gama media',
      PerformanceTier.low => 'Gama baja',
    },
    if (s._memoryPoints > 0) _gigabytes(s.totalMemMb!),
    if (s._processorPoints > 0) '${s.processors} ${s.processors == 1 ? 'núcleo' : 'núcleos'}',
  ].join(' · ');
}

/// Redondea a medio giga: un teléfono «de 2 GB» informa unos 1900 MB.
String _gigabytes(int mb) {
  final halves = (mb / 512).round();
  return halves.isEven ? '${halves ~/ 2} GB' : '${halves ~/ 2},5 GB';
}

/// Cuándo se pide por adelantado algo de la siguiente pista.
enum PrefetchPolicy { always, wifiOnly, never }

/// Lo que la app se permite gastar en cada nivel. El alto reproduce los
/// valores de siempre.
@immutable
class PerformanceProfile {
  /// Topes de la caché de imágenes decodificadas.
  final int imageCacheBytes;
  final int imageCacheEntries;

  /// Ancho máximo, en píxeles físicos, al decodificar una portada.
  final int coverMaxPx;

  /// Cada cuánto informa el motor de la posición.
  final Duration positionPeriod;
  final bool crossfadeAllowed;

  /// Cada cuánto se corrige la deriva entre voces del mezclador y cuánta se admite.
  final Duration rehearsalTick;
  final Duration rehearsalTolerance;

  /// Tope de la cola que arma «Aleatorio».
  final int shuffleMax;
  final bool animations;

  /// Segundos de audio que el motor guarda por delante.
  final int audioBufferSeconds;

  /// Decodificar la portada de la siguiente pista antes de que suene.
  final bool precacheNextCover;
  final PrefetchPolicy nextLyricsPolicy;

  const PerformanceProfile._({
    required this.imageCacheBytes,
    required this.imageCacheEntries,
    required this.coverMaxPx,
    required this.positionPeriod,
    required this.crossfadeAllowed,
    required this.rehearsalTick,
    required this.rehearsalTolerance,
    required this.shuffleMax,
    required this.animations,
    required this.audioBufferSeconds,
    required this.precacheNextCover,
    required this.nextLyricsPolicy,
  });

  static const _high = PerformanceProfile._(
    imageCacheBytes: 40 << 20,
    imageCacheEntries: 400,
    coverMaxPx: 1440,
    positionPeriod: Duration(milliseconds: 250),
    crossfadeAllowed: true,
    rehearsalTick: Duration(milliseconds: 500),
    rehearsalTolerance: Duration(milliseconds: 40),
    shuffleMax: 300,
    animations: true,
    audioBufferSeconds: 50,
    precacheNextCover: true,
    nextLyricsPolicy: PrefetchPolicy.always,
  );

  static const _medium = PerformanceProfile._(
    imageCacheBytes: 30 << 20,
    imageCacheEntries: 300,
    coverMaxPx: 1080,
    positionPeriod: Duration(milliseconds: 250),
    crossfadeAllowed: true,
    rehearsalTick: Duration(milliseconds: 500),
    rehearsalTolerance: Duration(milliseconds: 40),
    shuffleMax: 300,
    animations: true,
    audioBufferSeconds: 30,
    precacheNextCover: true,
    nextLyricsPolicy: PrefetchPolicy.always,
  );

  static const _low = PerformanceProfile._(
    imageCacheBytes: 20 << 20,
    imageCacheEntries: 200,
    coverMaxPx: 720,
    positionPeriod: Duration(milliseconds: 500),
    crossfadeAllowed: false,
    rehearsalTick: Duration(milliseconds: 1000),
    rehearsalTolerance: Duration(milliseconds: 80),
    shuffleMax: 150,
    animations: false,
    audioBufferSeconds: 15,
    precacheNextCover: false,
    nextLyricsPolicy: PrefetchPolicy.wifiOnly,
  );

  static PerformanceProfile forTier(PerformanceTier tier) => switch (tier) {
        PerformanceTier.high => _high,
        PerformanceTier.medium => _medium,
        PerformanceTier.low => _low,
      };
}
