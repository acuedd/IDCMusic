import 'package:church_of_christ/model/rehearsal_progress_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  final at = DateTime(2026, 12, 20, 18, 30);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('TC-001: recordSession acumula; sesiones de menos de 30 s no cuentan', () async {
    final m = RehearsalProgressModel(prefs: prefs, now: () => at);
    await m.recordSession('c:101', 'Tenor', const Duration(minutes: 3));
    await m.recordSession('c:101', 'Tenor', const Duration(minutes: 3));
    var p = m.of('c:101', 'Tenor');
    expect(p.sessions, 2);
    expect(p.seconds, 360);
    expect(p.lastAt, at);

    await m.recordSession('c:101', 'Tenor', const Duration(seconds: 10));
    p = m.of('c:101', 'Tenor');
    expect(p.sessions, 2);
    expect(p.seconds, 360);
    expect(m.of('c:101', 'Bajo').sessions, 0);
  });

  test('summaryOf suma las voces y toma la última vez', () async {
    var now = at;
    final m = RehearsalProgressModel(prefs: prefs, now: () => now);
    await m.recordSession('k', 'Tenor', const Duration(minutes: 1));
    now = at.add(const Duration(days: 1));
    await m.recordSession('k', 'Bajo', const Duration(minutes: 1));
    await m.recordSession('otro', 'Bajo', const Duration(minutes: 1));
    final s = m.summaryOf('k');
    expect(s.sessions, 2);
    expect(s.lastAt, now);
    expect(m.summaryOf('nada').sessions, 0);
    expect(m.summaryOf('nada').lastAt, isNull);
  });

  test('TC-002: el progreso y las secciones dominadas persisten', () async {
    final m = RehearsalProgressModel(prefs: prefs, now: () => at);
    await m.recordSession('c:101', 'Tenor', const Duration(minutes: 2));
    await m.setSectionMastered('c:101', 'Tenor', 'Coro', true);
    expect(m.isMastered('c:101', 'Tenor', 'Coro'), isTrue);

    final again = RehearsalProgressModel(prefs: prefs);
    final p = again.of('c:101', 'Tenor');
    expect(p.sessions, 1);
    expect(p.seconds, 120);
    expect(p.lastAt, at);
    expect(p.mastered, ['Coro']);

    await again.setSectionMastered('c:101', 'Tenor', 'Coro', false);
    expect(RehearsalProgressModel(prefs: prefs).of('c:101', 'Tenor').mastered, isEmpty);
  });

  test('datos corruptos en prefs no rompen la carga', () async {
    SharedPreferences.setMockInitialValues({RehearsalProgressModel.kPref: '{no json'});
    final p = await SharedPreferences.getInstance();
    expect(RehearsalProgressModel(prefs: p).of('k', 'Tenor').sessions, 0);
  });
}
