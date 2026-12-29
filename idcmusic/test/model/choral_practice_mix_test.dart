import 'dart:async';
import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/rehearsal/rehearsal_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'choral_practice_model_test.dart' show ChoralFakeEngine, tick;

/// Motor de mezcla falso: anota órdenes y volúmenes; `seek` emite la posición.
class FakeRehearsalEngine implements RehearsalEngine {
  final calls = <String>[];
  final volumes = <String, double>{};
  final offsets = <String, Duration>{};
  List<RehearsalVoice> loaded = const [];
  final _snaps = StreamController<RehearsalSnapshot>.broadcast();
  RehearsalSnapshot _current = const RehearsalSnapshot(duration: Duration(minutes: 3));
  bool disposed = false;

  void emit({bool? playing, Duration? at, bool completed = false}) {
    _current = RehearsalSnapshot(
        position: at ?? _current.position,
        duration: _current.duration,
        playing: playing ?? _current.playing,
        speed: _current.speed,
        completed: completed);
    _snaps.add(_current);
  }

  @override
  Stream<RehearsalSnapshot> get snapshots => _snaps.stream;
  @override
  RehearsalSnapshot get current => _current;
  @override
  Future<void> load(List<RehearsalVoice> voices) async {
    for (final v in voices) {
      if (v.path == null) throw RehearsalSourceMissing(v.id);
    }
    loaded = voices;
  }

  @override
  Future<void> play() async {
    calls.add('play');
    emit(playing: true);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    emit(playing: false);
  }

  @override
  Future<void> seek(Duration p) async {
    calls.add('seek:${p.inSeconds}');
    emit(at: p);
  }

  @override
  Future<void> setSpeed(double s) async => calls.add('speed:$s');
  @override
  Future<void> setPitch(double s) async => calls.add('pitch:$s');
  @override
  Future<void> setVolume(String id, double v) async => volumes[id] = v;
  @override
  Future<void> setOffset(String id, Duration d) async => offsets[id] = d;
  @override
  Future<void> dispose() async => disposed = true;
}

/// Descarga al instante todo lo que se le pide.
class _FillingDownloads extends DownloadModel {
  bool done = false;
  _FillingDownloads() : super(connectivityProbe: () async => true);
  @override
  Future<DownloadBatchResult> downloadMany(List<Song> songs) async {
    done = true;
    return const DownloadBatchResult();
  }
}

ChoralSong satb() => ChoralSongs.group([
      for (final (id, voice) in [(1, 'Soprano'), (2, 'Contralto'), (3, 'Tenor'), (4, 'Bajo')])
        Song(songid: id, title: '$voice vox estudio - Un día iré', idCollection: 113, url: 'u'),
    ]).single;

void main() {
  late ChoralFakeEngine songEngine;
  late SongModel songModel;
  late SharedPreferences prefs;
  late FakeRehearsalEngine mixer;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    StorageManager.sharedPreferences = prefs;
    StorageManager.documentsDirectory = Directory.systemTemp;
    songEngine = ChoralFakeEngine();
    songModel = SongModel(engine: songEngine);
    mixer = FakeRehearsalEngine();
  });

  Future<ChoralPracticeModel> started({String? Function(Song)? local}) async {
    final m = ChoralPracticeModel(
      songModel: songModel,
      song: satb(),
      prefs: prefs,
      localPathOf: local ?? (s) => '/m/${s.songid}',
      engineFactory: () => mixer,
    );
    await m.start();
    await tick();
    return m;
  }

  ChoralTrack voice(ChoralPracticeModel m, String v) => m.song.tracks.firstWhere((t) => t.voice == v);

  test('TC-005: con las 4 voces locales mezcla, pausa SongModel y carga 4 voces a 1,0', () async {
    songModel.setQueue([Song(songid: 99, title: 'Otra', url: 'u')]);
    await songModel.open(startIndex: 0);
    await tick();
    expect(songModel.isPlaying, isTrue);
    final m = await started();
    expect(m.mixing, isTrue);
    expect(songModel.isPlaying, isFalse);
    expect(mixer.loaded.map((v) => v.path), ['/m/1', '/m/2', '/m/3', '/m/4']);
    expect(m.mix, hasLength(4));
    expect(m.mix.every((l) => l.volume == 1.0 && !l.muted && !l.soloed), isTrue);
    expect(mixer.volumes.values, everyElement(1.0));
    expect(mixer.calls, contains('play'));
    // Elegir «Tu voz» no toca la mezcla ni SongModel.
    songEngine.calls.clear();
    await m.selectVoice(voice(m, 'Tenor'));
    expect(songEngine.calls, isEmpty);
    expect(mixer.volumes.values, everyElement(1.0));
    m.dispose();
    await tick();
    expect(mixer.disposed, isTrue);
  });

  test('TC-013: start(autoplay: false) prepara la mezcla sin reproducir; start() reproduce', () async {
    songModel.setQueue([Song(songid: 99, title: 'Otra', url: 'u')]);
    await songModel.open(startIndex: 0);
    await tick();
    for (final autoplay in [false, true]) {
      mixer = FakeRehearsalEngine();
      final m = ChoralPracticeModel(
        songModel: songModel,
        song: satb(),
        prefs: prefs,
        localPathOf: (s) => '/m/${s.songid}',
        engineFactory: () => mixer,
      );
      await (autoplay ? m.start() : m.start(autoplay: false));
      await tick();
      expect(m.mixing, isTrue);
      expect(songModel.isPlaying, isFalse, reason: 'la música anterior se detiene');
      expect(mixer.loaded, hasLength(4));
      expect(mixer.calls.contains('play'), autoplay);
      expect(m.isPlaying, autoplay);
      m.dispose();
      await tick();
    }
  });

  test('al descargar lo que faltaba, la práctica abierta en pausa sigue en pausa y la que suena sigue sonando', () async {
    for (final playing in [false, true]) {
      mixer = FakeRehearsalEngine();
      final downloads = _FillingDownloads();
      final m = ChoralPracticeModel(
        songModel: songModel,
        song: satb(),
        prefs: prefs,
        localPathOf: (s) => downloads.done ? '/m/${s.songid}' : null,
        engineFactory: () => mixer,
        downloads: downloads,
      );
      await m.start(autoplay: false);
      await tick();
      if (playing) await m.playOrPause();
      await tick();
      await m.downloadMissing();
      await tick();
      expect(m.mixing, isTrue);
      expect(m.isPlaying, playing);
      m.dispose();
      await tick();
    }
  });

  test('sonó en el primer intento: descarga parcial, pausar y reintentar deja la práctica en pausa', () async {
    final downloads = _FillingDownloads();
    final local = <int>{};
    final m = ChoralPracticeModel(
      songModel: songModel,
      song: satb(),
      prefs: prefs,
      localPathOf: (s) => local.contains(s.songid) ? '/m/${s.songid}' : null,
      engineFactory: () => mixer,
      downloads: downloads,
    );
    await m.start(autoplay: false);
    await m.playOrPause();
    await tick();
    local.addAll([1, 2, 3]);
    await m.downloadMissing();
    await tick();
    expect(m.mixing, isFalse);
    expect(m.isPlaying, isTrue);
    await m.pause();
    await tick();
    local.add(4);
    await m.downloadMissing();
    await tick();
    expect(m.mixing, isTrue);
    expect(m.isPlaying, isFalse);
    m.dispose();
    await tick();
  });

  test('TC-006: solo y silenciar', () async {
    final m = await started();
    await m.solo(voice(m, 'Tenor'));
    expect(mixer.volumes, {'1': 0.0, '2': 0.0, '3': 1.0, '4': 0.0});
    expect(m.mix.firstWhere((l) => l.track.voice == 'Tenor').soloed, isTrue);
    await m.solo(voice(m, 'Tenor'));
    expect(mixer.volumes.values, everyElement(1.0));
    await m.mute(voice(m, 'Bajo'));
    expect(mixer.volumes['4'], 0.0);
    expect(m.mix.last.muted, isTrue);
    expect(mixer.volumes['1'], 1.0);
    m.dispose();
  });

  test('modo de escucha: Mi voz / Sin mi voz / Todas, y sigue a «Tu voz»', () async {
    final m = await started();
    expect(m.listenMode, ListenMode.all);
    expect(m.current.voice, 'Soprano');

    await m.setListenMode(ListenMode.mine);
    expect(mixer.volumes, {'1': 1.0, '2': 0.0, '3': 0.0, '4': 0.0});
    expect(m.listenMode, ListenMode.mine);

    // Cambiar «Tu voz» en mezcla mueve el solo a la voz nueva.
    await m.selectVoice(voice(m, 'Tenor'));
    expect(mixer.volumes, {'1': 0.0, '2': 0.0, '3': 1.0, '4': 0.0});
    expect(m.listenMode, ListenMode.mine);

    await m.setListenMode(ListenMode.withoutMine);
    expect(mixer.volumes, {'1': 1.0, '2': 1.0, '3': 0.0, '4': 1.0});
    expect(m.listenMode, ListenMode.withoutMine);

    // Un silencio a mano deja la mezcla en «personalizada».
    await m.mute(voice(m, 'Bajo'));
    expect(m.listenMode, ListenMode.custom);

    await m.setListenMode(ListenMode.all);
    expect(mixer.volumes.values, everyElement(1.0));
    expect(m.mix.any((l) => l.muted || l.soloed), isFalse);
    m.dispose();
  });

  test('TC-007: volumen y desfase se restauran por canto', () async {
    final m = await started();
    await m.setVolume(voice(m, 'Bajo'), 0.6);
    await m.setOffset(voice(m, 'Bajo'), const Duration(milliseconds: 40));
    await m.setOffset(voice(m, 'Tenor'), const Duration(milliseconds: 900));
    expect(m.mix[2].offset, const Duration(milliseconds: 200), reason: 'tope ±200 ms');
    m.dispose();
    await tick();
    mixer = FakeRehearsalEngine();
    final again = await started();
    expect(again.mix.last.volume, 0.6);
    expect(again.mix.last.offset, const Duration(milliseconds: 40));
    expect(mixer.volumes['4'], 0.6);
    expect(mixer.offsets['4'], const Duration(milliseconds: 40));
    expect(prefs.getString('choral.mix.un dia ire'), contains('"offsetMs":40'));
    again.dispose();
  });

  test('TC-008: falta una voz → una voz por SongModel y missingVoices', () async {
    final m = await started(local: (s) => s.songid == 2 ? null : '/m/${s.songid}');
    expect(m.mixing, isFalse);
    expect(m.missingVoices.map((t) => t.voice), ['Contralto']);
    expect(mixer.loaded, isEmpty);
    expect(songModel.songs.map((s) => s.songid), [1]);
    expect(songEngine.calls, containsAllInOrder(['setQueue:1@0', 'play']));
    m.dispose();
  });

  test('TC-009: en mezcla el A–B vuelve a A en el motor', () async {
    final m = await started();
    m.repeat = 3;
    m.pauseBetween = Duration.zero;
    m.setA(const Duration(seconds: 10));
    m.setB(const Duration(seconds: 20));
    mixer.calls.clear();
    mixer.emit(playing: true, at: const Duration(seconds: 20));
    await tick();
    await tick();
    expect(mixer.calls, ['seek:10']);
    expect(songEngine.calls.where((c) => c.startsWith('seek')), isEmpty);
    expect(m.passesDone, 1);
    m.dispose();
  });

  test('en mezcla velocidad 0,5–1,5 y tono ±6 van al motor', () async {
    final m = await started();
    await m.setSpeed(3);
    expect(m.speed, 1.5);
    await m.setSemitones(-9);
    expect(mixer.calls, containsAll(['speed:1.5', 'pitch:-6.0']));
    expect(songEngine.calls.where((c) => c.startsWith('speed') || c.startsWith('pitch')), isEmpty);
    await m.skipBack();
    expect(mixer.calls.last, 'seek:0');
    m.dispose();
  });

  test('una voz → descargar lo que falta → mezcla; al salir se suelta la cola y se restaura el tono', () async {
    final local = <int>{1, 3, 4};
    final m = ChoralPracticeModel(
      songModel: songModel,
      song: satb(),
      prefs: prefs,
      localPathOf: (s) => local.contains(s.songid) ? '/m/${s.songid}' : null,
      engineFactory: () => mixer,
    );
    await m.start();
    await tick();
    expect(m.mixing, isFalse);
    expect(songModel.practiceLock, isTrue);
    await m.setSemitones(2);
    local.add(2);
    await m.start();
    await tick();
    expect(m.mixing, isTrue);
    expect(songModel.isPlaying, isFalse);
    expect(mixer.calls, contains('pitch:2.0'), reason: 'el tono sigue en la mezcla');
    songEngine.calls.clear();
    m.dispose();
    await tick();
    expect(mixer.disposed, isTrue);
    expect(songModel.practiceLock, isFalse);
    expect(songEngine.calls, contains('pitch:0.0'));
  });
}
