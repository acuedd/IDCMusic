import 'package:flutter/material.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

class RefreshFooter extends StatelessWidget {
  const RefreshFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return const ClassicFooter(
      idleText: 'Desliza para cargar más',
      loadingText: 'Cargando…',
      noDataText: 'No hay más',
      failedText: 'No se pudo cargar',
      canLoadingText: 'Suelta para cargar más',
    );
  }
}
