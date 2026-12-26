import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plan_page.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// «20/12»: fecha corta de ensayos y sesiones.
String shortDate(DateTime d) => '${d.day}/${d.month}';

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

/// Planes de ensayo guardados en el teléfono: nombre, fecha y cuántos cantos
/// van hechos. Crear, renombrar y borrar.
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

  @override
  Widget build(BuildContext context) {
    final model = context.watch<RehearsalPlansModel>();
    final muted = AppPalette.mutedOf(context);
    final list = model.plans;
    return Scaffold(
      appBar: AppBar(title: const Text('Planes de ensayo')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo plan'),
      ),
      body: ReadableWidth(child: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('Crea un plan con los cantos del próximo ensayo',
                    textAlign: TextAlign.center, style: TextStyle(color: muted)),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 20, endIndent: 20),
              itemBuilder: (context, i) {
                final plan = list[i];
                final total = plan.items.length;
                return Dismissible(
                  key: ValueKey(plan.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: const Icon(Icons.delete_outline),
                  ),
                  onDismissed: (_) => model.delete(plan.id),
                  child: ListTile(
                    leading: Icon(total > 0 && plan.doneCount == total ? Icons.task_alt : Icons.event_note_rounded),
                    title: Text(plan.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text([
                      if (plan.date != null) shortDate(plan.date!),
                      total == 0 ? 'Sin cantos' : '${plan.doneCount}/$total hechos',
                    ].join(' · ')),
                    onTap: () => RehearsalPlanPage.open(context, plan.id),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Más opciones',
                      onSelected: (v) => v == 'edit' ? _edit(context, plan) : model.delete(plan.id),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Renombrar o cambiar fecha')),
                        PopupMenuItem(value: 'delete', child: Text('Borrar')),
                      ],
                    ),
                  ),
                );
              },
            )),
    );
  }
}
