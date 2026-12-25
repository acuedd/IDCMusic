import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<RehearsalPlan> threeItems(RehearsalPlansModel m) async {
    final plan = await m.create('Sábado', date: DateTime(2026, 12, 26));
    for (final k in ['a', 'b', 'c']) {
      await m.addItem(plan.id, PlanItem(songKey: k, voice: 'Tenor', sections: const ['Coro']));
    }
    return m.byId(plan.id)!;
  }

  test('TC-004: toggleDone / nextPending / resetDone persisten', () async {
    final m = RehearsalPlansModel(prefs: prefs);
    var plan = await threeItems(m);
    expect(m.nextPending(plan)!.songKey, 'a');

    await m.toggleDone(plan.id, 0);
    plan = m.byId(plan.id)!;
    expect(plan.items.first.done, isTrue);
    expect(m.nextPending(plan)!.songKey, 'b');
    expect(plan.doneCount, 1);

    final again = RehearsalPlansModel(prefs: prefs);
    final restored = again.byId(plan.id)!;
    expect(restored.name, 'Sábado');
    expect(restored.date, DateTime(2026, 12, 26));
    expect(restored.items.map((i) => i.songKey), ['a', 'b', 'c']);
    expect(restored.items.first.sections, ['Coro']);
    expect(again.nextPending(restored)!.songKey, 'b');

    await again.resetDone(plan.id);
    expect(RehearsalPlansModel(prefs: prefs).nextPending(again.byId(plan.id)!)!.songKey, 'a');
  });

  test('TC-005: addItem con el mismo canto y voz no duplica', () async {
    final m = RehearsalPlansModel(prefs: prefs);
    final plan = await m.create('Ensayo');
    expect(await m.addItem(plan.id, const PlanItem(songKey: 'a', voice: 'Tenor')), isTrue);
    expect(await m.addItem(plan.id, const PlanItem(songKey: 'a', voice: 'Tenor')), isFalse);
    await m.addItem(plan.id, const PlanItem(songKey: 'a', voice: 'Bajo'));
    expect(m.byId(plan.id)!.items.length, 2);
  });

  test('renombrar, fecha, mover, quitar y borrar', () async {
    final m = RehearsalPlansModel(prefs: prefs);
    final plan = await threeItems(m);
    await m.rename(plan.id, '  Domingo ');
    await m.setDate(plan.id, null);
    await m.moveItem(plan.id, 0, 2);
    var p = m.byId(plan.id)!;
    expect(p.name, 'Domingo');
    expect(p.date, isNull);
    expect(p.items.map((i) => i.songKey), ['b', 'c', 'a']);
    await m.removeItem(plan.id, 1);
    p = m.byId(plan.id)!;
    expect(p.items.map((i) => i.songKey), ['b', 'a']);
    await m.toggleDone(plan.id, 0);
    await m.toggleDone(plan.id, 1);
    expect(m.nextPending(m.byId(plan.id)!), isNull);
    await m.delete(plan.id);
    expect(m.plans, isEmpty);
    expect(RehearsalPlansModel(prefs: prefs).plans, isEmpty);
  });
}
