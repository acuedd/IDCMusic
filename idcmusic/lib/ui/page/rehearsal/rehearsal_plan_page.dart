import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/plan_song_picker.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plans_page.dart' show askPlanDetails, planDate;
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/bottom_action_bar.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:church_of_christ/ui/widgets/plan_progress.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Un plan de ensayo: sus cantos en orden, con la voz y las secciones a
/// trabajar. «Comenzar» abre la práctica del siguiente pendiente y, al
/// volver, lo marca hecho; con todo hecho, «Repasar» abre el primero.
class RehearsalPlanPage extends StatefulWidget {
  final String planId;
  const RehearsalPlanPage({super.key, required this.planId});

  static Future<void> open(BuildContext context, String planId) =>
      Navigator.of(context).push(SlideLeftRouteBuilder(RehearsalPlanPage(planId: planId)));

  @override
  State<RehearsalPlanPage> createState() => _RehearsalPlanPageState();
}

class _RehearsalPlanPageState extends State<RehearsalPlanPage> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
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

  void _notify(SnackBar bar) => _messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(bar);

  /// Abre la práctica de [item]; false si no se pudo o se cerró el plan mientras tanto.
  Future<bool> _practice(PlanItem item) async {
    final song = _songs[item.songKey];
    if (song == null) {
      _notify(const SnackBar(content: Text('Ese canto ya no está en el catálogo')));
      return false;
    }
    await ChoralPracticePage.open(context, song, initial: _trackFor(song, item.voice));
    return mounted;
  }

  Future<void> _start() async {
    final plans = context.read<RehearsalPlansModel>();
    final plan = plans.byId(widget.planId);
    if (plan == null) return;
    final index = plans.nextPendingIndex(plan);
    if (index < 0 || !await _practice(plan.items[index])) return;
    await plans.setDone(widget.planId, index, true);
    final updated = plans.byId(widget.planId);
    final next = updated == null ? null : plans.nextPending(updated);
    _notify(next == null
        ? const SnackBar(content: Text('Plan terminado'))
        : SnackBar(
            content: Text('Siguiente: ${_titleOf(next)}'),
            action: SnackBarAction(label: 'Siguiente', onPressed: _start),
          ));
  }

  String _titleOf(PlanItem item) => _songs[item.songKey]?.title ?? item.songKey;

  Future<void> _add(List<ChoralSong> songs) async {
    final plans = context.read<RehearsalPlansModel>();
    final item = await pickPlanItem(context, songs);
    if (item == null) return;
    if (!await plans.addItem(widget.planId, item)) {
      _notify(const SnackBar(content: Text('Ese canto ya está en el plan con esa voz')));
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
    final songs = _byKey(context.select<HomeModel, Catalog>((h) => h.catalog));
    final muted = mutedOnAmbientOf(context);
    if (plan == null) {
      return AmbientPage(
        child: Column(children: [
          const GlassTitleBar(title: 'Plan'),
          Expanded(child: Center(child: Text('Este plan ya no existe', style: TextStyle(color: muted)))),
        ]),
      );
    }
    final next = plans.nextPending(plan);
    final add = LabeledActionButton(
      icon: Icons.add,
      label: 'Agregar canto',
      // Sin nada más que hacer, es la acción principal.
      filled: plan.items.isEmpty,
      onPressed: songs.isEmpty ? null : () => _add(songs.values.toList()),
    );
    return AmbientPage(
      child: Column(children: [
        GlassTitleBar(
          title: plan.name,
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
        Expanded(
          child: ActionBarBody(
            messengerKey: _messenger,
            bar: plan.items.isEmpty
                ? BottomActionBar(primary: add)
                : BottomActionBar(
                    secondary: add,
                    primary: next == null
                        ? LabeledActionButton(
                            icon: Icons.replay_rounded,
                            label: 'Repasar',
                            filled: true,
                            onPressed: () => _practice(plan.items.first),
                          )
                        : LabeledActionButton(
                            icon: Icons.play_arrow_rounded, label: 'Comenzar', filled: true, onPressed: _start),
                  ),
            child: plan.items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Agrega los cantos de este ensayo',
                          textAlign: TextAlign.center, style: TextStyle(color: muted)),
                    ),
                  )
                // La cabecera se va con el desplazamiento y el panel ocupa el resto.
                : NestedScrollView(
                    headerSliverBuilder: (_, __) => [
                      SliverToBoxAdapter(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          _Summary(plan: plan, next: next == null ? null : _titleOf(next)),
                          const SettingsGroupTitle('Cantos de este ensayo'),
                        ]),
                      ),
                    ],
                    body: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: GlassSurface(
                        blur: false,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                        child: Builder(builder: (context) => _list(context, plan, next)),
                      ),
                    ),
                  ),
          ),
        ),
      ]),
    );
  }

  Widget _list(BuildContext context, RehearsalPlan plan, PlanItem? next) {
    final plans = context.read<RehearsalPlansModel>();
    final accent = AppPalette.accentOnOf(context);
    final muted = AppPalette.mutedOf(context);
    return ReorderableListView.builder(
      primary: true,
      padding: EdgeInsets.only(top: 6, bottom: AmbientPage.bottomPadding(context)),
      itemCount: plan.items.length,
      onReorder: (from, to) => plans.moveItem(plan.id, from, to > from ? to - 1 : to),
      itemBuilder: (context, i) {
        final item = plan.items[i];
        final title = _titleOf(item);
        final colors = Theme.of(context).colorScheme;
        return Dismissible(
          key: ValueKey('${item.songKey}|${item.voice}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            color: colors.errorContainer,
            child: Icon(Icons.delete_outline, color: colors.onErrorContainer),
          ),
          onDismissed: (_) => plans.removeItem(plan.id, i),
          child: InkWell(
            onTap: () => plans.toggleDone(plan.id, i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(children: [
                Checkbox(
                  value: item.done,
                  semanticLabel: title,
                  onChanged: (_) => plans.toggleDone(plan.id, i),
                ),
                CoverArt(imageUrl: _songs[item.songKey]?.pic, label: title, seed: item.songKey, size: 44, radius: 12),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w800, color: identical(item, next) ? accent : null)),
                    Text([item.voice, if (item.sections.isNotEmpty) item.sections.join(', ')].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted)),
                  ]),
                ),
                IconButton(
                  tooltip: 'Quitar $title del plan',
                  icon: Icon(Icons.close_rounded, size: 20, color: muted),
                  onPressed: () => plans.removeItem(plan.id, i),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Fecha, cuánto va hecho y el canto que sigue, si queda alguno.
class _Summary extends StatelessWidget {
  final RehearsalPlan plan;
  final String? next;
  const _Summary({required this.plan, required this.next});

  @override
  Widget build(BuildContext context) {
    final date = plan.date;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: GlassSurface(
        layer: GlassLayer.raised,
        blur: false,
        borderRadius: BorderRadius.circular(26),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (date != null)
            Text(planDate(date), style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
          PlanProgress(
              done: plan.doneCount,
              total: plan.items.length,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          if (next != null) ...[
            const SizedBox(height: 10),
            Text('Siguiente: $next',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppPalette.accentOnOf(context))),
          ],
        ]),
      ),
    );
  }
}
