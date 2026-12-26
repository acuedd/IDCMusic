import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/plan_song_picker.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plans_page.dart' show askPlanDetails, shortDate;
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Un plan de ensayo: sus cantos en orden, con la voz y las secciones a
/// trabajar. «Comenzar» abre la práctica del siguiente pendiente y, al
/// volver, lo marca hecho.
class RehearsalPlanPage extends StatefulWidget {
  final String planId;
  const RehearsalPlanPage({super.key, required this.planId});

  static Future<void> open(BuildContext context, String planId) =>
      Navigator.of(context).push(SlideLeftRouteBuilder(RehearsalPlanPage(planId: planId)));

  @override
  State<RehearsalPlanPage> createState() => _RehearsalPlanPageState();
}

class _RehearsalPlanPageState extends State<RehearsalPlanPage> {
  Catalog? _groupedFrom;
  Map<String, ChoralSong> _songs = const {};

  /// Cantos corales por clave, agrupados una vez por catálogo.
  Map<String, ChoralSong> _byKey(Catalog catalog) {
    if (!identical(catalog, _groupedFrom)) {
      _groupedFrom = catalog;
      _songs = {for (final s in ChoralSongs.group(catalog.choralSongs)) s.key: s};
    }
    return _songs;
  }

  /// La pista de la voz del ítem; si ya no existe, la del mismo grupo o la primera.
  static ChoralTrack _trackFor(ChoralSong song, String voice) =>
      song.tracks.where((t) => t.voice == voice).firstOrNull ??
      song.tracks.where((t) => t.voiceGroup.name == voice.toLowerCase()).firstOrNull ??
      song.tracks.first;

  Future<void> _start() async {
    final plans = context.read<RehearsalPlansModel>();
    final messenger = ScaffoldMessenger.of(context);
    final plan = plans.byId(widget.planId);
    if (plan == null) return;
    final index = plans.nextPendingIndex(plan);
    if (index < 0) return;
    final item = plan.items[index];
    final song = _songs[item.songKey];
    if (song == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Ese canto ya no está en el catálogo')));
      return;
    }
    await ChoralPracticePage.open(context, song, initial: _trackFor(song, item.voice));
    if (!mounted) return;
    await plans.setDone(widget.planId, index, true);
    final updated = plans.byId(widget.planId);
    final next = updated == null ? null : plans.nextPending(updated);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(next == null
        ? const SnackBar(content: Text('Plan terminado'))
        : SnackBar(
            content: Text('Siguiente: ${_songs[next.songKey]?.title ?? next.songKey}'),
            action: SnackBarAction(label: 'Siguiente', onPressed: _start),
          ));
  }

  Future<void> _add(List<ChoralSong> songs) async {
    final plans = context.read<RehearsalPlansModel>();
    final messenger = ScaffoldMessenger.of(context);
    final item = await pickPlanItem(context, songs);
    if (item == null) return;
    if (!await plans.addItem(widget.planId, item)) {
      messenger.showSnackBar(const SnackBar(content: Text('Ese canto ya está en el plan con esa voz')));
    }
  }

  Future<void> _edit(RehearsalPlan plan) async {
    final plans = context.read<RehearsalPlansModel>();
    final r = await askPlanDetails(context, title: 'Editar plan', action: 'Guardar', name: plan.name, date: plan.date);
    if (r == null) return;
    await plans.rename(plan.id, r.name);
    await plans.setDate(plan.id, r.date);
  }

  @override
  Widget build(BuildContext context) {
    final plans = context.watch<RehearsalPlansModel>();
    final plan = plans.byId(widget.planId);
    final catalog = context.select<HomeModel, Catalog>((h) => h.catalog);
    final songs = _byKey(catalog);
    final muted = AppPalette.mutedOf(context);
    if (plan == null) {
      return Scaffold(appBar: AppBar(), body: ReadableWidth(child: const Center(child: Text('Este plan ya no existe'))));
    }
    final pending = plans.nextPendingIndex(plan) >= 0;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(plan.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            [if (plan.date != null) shortDate(plan.date!), '${plan.doneCount}/${plan.items.length} hechos'].join(' · '),
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ]),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (v) => v == 'edit' ? _edit(plan) : plans.resetDone(plan.id),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Renombrar o cambiar fecha')),
              PopupMenuItem(value: 'reset', child: Text('Desmarcar todo')),
            ],
          ),
        ],
      ),
      body: ReadableWidth(child: plan.items.isEmpty
          ? Center(child: Text('Agrega los cantos de este ensayo', style: TextStyle(color: muted)))
          : ReorderableListView.builder(
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: plan.items.length,
              onReorder: (from, to) => plans.moveItem(plan.id, from, to > from ? to - 1 : to),
              itemBuilder: (context, i) {
                final item = plan.items[i];
                final song = songs[item.songKey];
                return Dismissible(
                  key: ValueKey('${item.songKey}|${item.voice}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: const Icon(Icons.delete_outline),
                  ),
                  onDismissed: (_) => plans.removeItem(plan.id, i),
                  child: CheckboxListTile(
                    controlAffinity: ListTileControlAffinity.leading,
                    value: item.done,
                    onChanged: (_) => plans.toggleDone(plan.id, i),
                    title: Text(song?.title ?? item.songKey, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text([item.voice, if (item.sections.isNotEmpty) item.sections.join(', ')].join(' · ')),
                  ),
                );
              },
            )),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: songs.isEmpty ? null : () => _add(songs.values.toList()),
                icon: const Icon(Icons.add),
                label: const Text('Agregar canto'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: pending ? _start : null,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Comenzar'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
