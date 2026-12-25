import 'package:flutter/material.dart';

/// Deja que una pantalla dentro del shell cambie de pestaña.
class TabSwitcher extends InheritedWidget {
  final ValueChanged<int> _onGoTo;
  const TabSwitcher({super.key, required ValueChanged<int> onGoTo, required super.child}) : _onGoTo = onGoTo;

  /// Inicio, o Ensayo en modo ensayo.
  static const home = 0;

  static TabSwitcher? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TabSwitcher>();

  void goTo(int index) => _onGoTo(index);

  @override
  bool updateShouldNotify(TabSwitcher oldWidget) => false;
}

/// «Explorar el catálogo»: acción de los estados vacíos, lleva a Inicio.
///
/// Fuera del shell (la Biblioteca que Inicio abre encima) no hay
/// [TabSwitcher]: vuelve atrás, que es Inicio. Si tampoco hay a dónde volver,
/// no se muestra.
class ExploreCatalogButton extends StatelessWidget {
  const ExploreCatalogButton({super.key});

  @override
  Widget build(BuildContext context) {
    final tabs = TabSwitcher.maybeOf(context);
    if (tabs == null && !Navigator.canPop(context)) return const SizedBox.shrink();
    return FilledButton.tonalIcon(
      onPressed: () => tabs != null ? tabs.goTo(TabSwitcher.home) : Navigator.maybePop(context),
      icon: const Icon(Icons.explore_outlined),
      label: const Text('Explorar el catálogo'),
    );
  }
}
