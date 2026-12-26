import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/player/rehearsal/just_audio_rehearsal_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('tierFor', () {
    test('TC-001: «low RAM» de Android manda sobre el resto de señales', () {
      expect(tierFor(const DeviceSignals(lowRam: true, totalMemMb: 6000, processors: 8)), PerformanceTier.low);
    });

    test('TC-002: la puntuación separa gama baja, media y alta', () {
      expect(tierFor(const DeviceSignals(totalMemMb: 2048, processors: 4, memoryClassMb: 128, sdk: 29)),
          PerformanceTier.low);
      expect(tierFor(const DeviceSignals(totalMemMb: 3500, processors: 8, memoryClassMb: 256, sdk: 33)),
          PerformanceTier.medium);
      expect(tierFor(const DeviceSignals(totalMemMb: 8192, processors: 8, memoryClassMb: 512, sdk: 35)),
          PerformanceTier.high);
    });

    test('TC-002: los umbrales caen del lado que dice la regla', () {
      PerformanceTier of({int? mem, int? cores, int? heap, int? sdk}) =>
          tierFor(DeviceSignals(totalMemMb: mem, processors: cores, memoryClassMb: heap, sdk: sdk));
      expect(of(mem: 4096), PerformanceTier.high);
      expect(of(mem: 4095), PerformanceTier.medium);
      // 3072 suma 1 y 3071 suma 2: con un punto más, solo el segundo llega a 3.
      expect(of(mem: 3072, cores: 4), PerformanceTier.medium);
      expect(of(mem: 3071, cores: 4), PerformanceTier.low);
      expect(of(cores: 4), PerformanceTier.medium);
      expect(of(cores: 5), PerformanceTier.high);
      expect(of(heap: 128), PerformanceTier.medium);
      expect(of(heap: 129), PerformanceTier.high);
      expect(of(sdk: 26), PerformanceTier.medium);
      expect(of(sdk: 27), PerformanceTier.high);
    });

    test('TC-003: sin señales es gama alta, y el bajo consumo no puntúa', () {
      expect(tierFor(const DeviceSignals()), PerformanceTier.high);
      expect(tierFor(const DeviceSignals(lowPower: true)), PerformanceTier.high);
      expect(tierFor(const DeviceSignals(thermal: 'critical')), PerformanceTier.high);
    });
  });

  test('DeviceSignals.fromMap tolera claves ausentes y tipos inesperados', () {
    final s = DeviceSignals.fromMap(const {'totalMemMb': 2900.0, 'processors': 'ocho', 'lowRam': 1, 'thermal': 'fair'});
    expect(s.totalMemMb, 2900);
    expect(s.processors, isNull);
    expect(s.lowRam, isNull);
    expect(s.sdk, isNull);
    expect(s.thermal, 'fair');
  });

  group('TC-004, precarga-siguiente TC-001: PerformanceProfile.forTier', () {
    void check(PerformanceTier tier,
        {required int mb,
        required int entries,
        required int px,
        required int position,
        required bool crossfade,
        required int tick,
        required int tolerance,
        required int shuffle,
        required bool animations,
        required int buffer,
        required bool nextCover,
        required PrefetchPolicy nextLyrics}) {
      final p = PerformanceProfile.forTier(tier);
      expect(p.imageCacheBytes, mb << 20);
      expect(p.imageCacheEntries, entries);
      expect(p.coverMaxPx, px);
      expect(p.positionPeriod, Duration(milliseconds: position));
      expect(p.crossfadeAllowed, crossfade);
      expect(p.rehearsalTick, Duration(milliseconds: tick));
      expect(p.rehearsalTolerance, Duration(milliseconds: tolerance));
      expect(p.shuffleMax, shuffle);
      expect(p.animations, animations);
      expect(p.audioBufferSeconds, buffer);
      expect(p.precacheNextCover, nextCover);
      expect(p.nextLyricsPolicy, nextLyrics);
    }

    test('alto', () => check(PerformanceTier.high,
        mb: 40, entries: 400, px: 1440, position: 250, crossfade: true,
        tick: 500, tolerance: 40, shuffle: 300, animations: true,
        buffer: 50, nextCover: true, nextLyrics: PrefetchPolicy.always));
    test('medio', () => check(PerformanceTier.medium,
        mb: 30, entries: 300, px: 1080, position: 250, crossfade: true,
        tick: 500, tolerance: 40, shuffle: 300, animations: true,
        buffer: 30, nextCover: true, nextLyrics: PrefetchPolicy.always));
    test('bajo', () => check(PerformanceTier.low,
        mb: 20, entries: 200, px: 720, position: 500, crossfade: false,
        tick: 1000, tolerance: 80, shuffle: 150, animations: false,
        buffer: 15, nextCover: false, nextLyrics: PrefetchPolicy.wifiOnly));

    test('el alto coincide con los valores por defecto del motor, el mezclador y el aleatorio', () {
      final high = PerformanceProfile.forTier(PerformanceTier.high);
      final rehearsal = JustAudioRehearsalEngine();
      expect(high.positionPeriod, JustAudioEngine.defaultPositionPeriod);
      expect(high.audioBufferSeconds, JustAudioEngine.defaultBufferSeconds);
      expect(high.shuffleMax, SongModel.maxShuffleQueue);
      expect(high.rehearsalTick, rehearsal.tick);
      expect(high.rehearsalTolerance, rehearsal.tolerance);
    });
  });
}
