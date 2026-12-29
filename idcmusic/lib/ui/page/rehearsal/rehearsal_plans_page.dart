import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plan_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/plan_progress.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// «20/12»: fecha corta de ensayos y sesiones.
String shortDate(DateTime d) => '${d.day}/${d.month}';

const _weekdays = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// «dom 3 ene»: la fecha de un plan.
String planDate(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

/// Separa los planes en pendientes, por fecha ascendente, y terminados, del
/// más reciente al más antiguo. En los dos, los que no tienen fecha van al final.
({List<P> upcoming, List<P> finished}) splitPlans<P>(Iterable<P> plans,
    {required bool Function(P plan) isFinished, required DateTime? Function(P plan) dateOf}) {
  final upcoming = <P>[], finished = <P>[];
  for (final p in plans) {
    (isFinished(p) ? finished : upcoming).add(p);
  }
  int Function(P, P) byDate(int sign) => (a, b) => switch ((dateOf(a), dateOf(b))) {
        (final x?, final y?) => sign * x.compareTo(y),
        (null, null) => 0,
        (null, _) => 1,
        _ => -1,
      };
  // `List.sort` no conserva el orden de los que empatan.
  mergeSort(upcoming, compare: byDate(1));
  mergeSort(finished, compare: byDate(-1));
  return (upcoming: upcoming, finished: finished);
}

bool _isFinished(RehearsalPlan p) => p.items.isNotEmpty && p.doneCount == p.items.length;

/// Nombre y fecha opcional de un plan; null si se cancela.
Future<({String name, DateTime? date})?> askPlanDetails(BuildContext context,
    {String title = 'Nuevo plan', String action = 'Crear', String name = '', DateTime? date}) {
  final ctrl = TextEditingController(text: name);
  var picked = date;
  return showDialog<({String name, DateTime? date})>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'Nombre del plan')),
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.event, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(picked == null ? 'Sin fecha' : shortDate(picked!))),
            TextButton(
              onPressed: () async {
                final now = DateTime.now();
                final d = await showDatePicker(
                  context: ctx,
                  initialDate: picked ?? now,
                  firstDate: DateTime(now.year - 1),
                  lastDate: DateTime(now.year + 2),
                );
                if (d != null) setState(() => picked = d);
              },
              child: const Text('Elegir fecha'),
            ),
            if (picked != null)
              IconButton(tooltip: 'Quitar fecha', icon: const Icon(Icons.close), onPressed: () => setState(() => picked = null)),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          TextButton(
            onPressed: () {
              final n = ctrl.text.trim();
              if (n.isNotEmpty) Navigator.of(ctx).pop((name: n, date: picked));
            },
            child: Text(action),
          ),
        ],
      ),
    ),
  );
}

/// Planes de ensayo guardados en el teléfono, separados en próximos y
/// terminados, con su fecha y cuántos cantos van hechos.
class RehearsalPlansPage extends StatelessWidget {
  const RehearsalPlansPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(SlideLeftRouteBuilder(const RehearsalPlansPage()));

  Future<void> _create(BuildContext context) async {
    final plans = context.read<RehearsalPlansModel>();
    final r = await askPlanDetails(context);
    if (r == null || !context.mounted) return;
    final plan = await plans.create(r.name, date: r.date);
    if (context.mounted) await RehearsalPlanPage.open(context, plan.id);
  }

  Future<void> _edit(BuildContext context, RehearsalPlan plan) async {
    final plans = context.read<RehearsalPlansModel>();
    final r = await askPlanDetails(context, title: 'Editar plan', action: 'Guardar', name: plan.name, date: plan.date);
    if (r == null) return;
    await plans.rename(plan.id, r.name);
    await plans.setDate(plan.id, r.date);
  }

  Future<void> _delete(BuildContext context, RehearsalPlan plan) async {
    final plans = context.read<RehearsalPlansModel>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar el plan?'),
        content: Text('Se borra «${plan.name}» con sus cantos y su progreso.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true) await plans.delete(plan.id);
  }

  @override
  Widget build(BuildContext context) {
    final list = context.watch<RehearsalPlansModel>().plans;
    final (:upcoming, :finished) = splitPlans(list, isFinished: _isFinished, dateOf: (p) => p.date);
    // Encabezados y planes en una sola lista, que se construye al desplazarse.
    final rows = <Object>[
      if (upcoming.isNotEmpty) 'Próximos',
      ...upcoming,
      if (finished.isNotEmpty) 'Terminados',
      ...finished,
    ];
    return AmbientPage(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo plan'),
      ),
      child: Column(children: [
        const GlassTitleBar(title: 'Planes de ensayo'),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text('Crea un plan con los cantos del próximo ensayo',
                        textAlign: TextAlign.center, style: TextStyle(color: mutedOnAmbientOf(context))),
                  ),
                )
              // El margen se mide dentro de la página, y suma el botón flotante.
              : Builder(
                  builder: (context) => ListView.builder(
                    padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context) + 72),
                    itemCount: rows.length,
                    itemBuilder: (_, i) => switch (rows[i]) {
                      final RehearsalPlan p => _row(context, p),
                      final title => SettingsGroupTitle('$title'),
                    },
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, RehearsalPlan p) => Padding(
        key: ValueKey(p.id),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        child: _PlanCard(
          plan: p,
          onTap: () => RehearsalPlanPage.open(context, p.id),
          onEdit: () => _edit(context, p),
          onDelete: () => _delete(context, p),
        ),
      );
}

class _PlanCard extends StatelessWidget {
  final RehearsalPlan plan;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _PlanCard({required this.plan, required this.onTap, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final finished = _isFinished(plan);
    final color = finished ? AppPalette.successOf(context) : AppPalette.accentOnOf(context);
    return GlassSurface(
      // Detrás solo están las luces del fondo.
      blur: false,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 14),
          child: Row(children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: color.withValues(alpha: 0.18),
              child: Icon(finished ? Icons.task_alt : Icons.event_note_rounded, size: 22, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(plan.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                PlanProgress(
                    done: plan.doneCount,
                    total: plan.items.length,
                    date: plan.date == null ? null : planDate(plan.date!)),
              ]),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: 'Más opciones de ${plan.name}',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(value: onEdit, child: const Text('Renombrar o cambiar fecha')),
                PopupMenuItem(value: onDelete, child: const Text('Eliminar')),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}
