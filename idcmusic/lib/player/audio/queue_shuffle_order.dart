import 'dart:math';

import 'package:just_audio/just_audio.dart';

/// Orden aleatorio de la cola con dos reglas que el `DefaultShuffleOrder`
/// no garantiza:
///
/// * lo que se inserta con [insertAfter] fijado queda justo después de esa
///   pista en el orden de reproducción ("reproducir a continuación");
/// * cualquier otra inserción va al final del orden, no a una posición al
///   azar, para que la cola visible sea predecible.
class QueueShuffleOrder extends ShuffleOrder {
  final Random _random;

  @override
  final indices = <int>[];

  /// Índice real de la pista tras la cual debe entrar la próxima inserción,
  /// o `null` para añadir al final del orden.
  int? insertAfter;

  QueueShuffleOrder({Random? random}) : _random = random ?? Random();

  @override
  void shuffle({int? initialIndex}) {
    if (indices.length <= 1) return;
    indices.shuffle(_random);
    if (initialIndex == null || !indices.contains(initialIndex)) return;
    // La pista inicial va al frente.
    final swapPos = indices.indexOf(initialIndex);
    final first = indices[0];
    indices[0] = initialIndex;
    indices[swapPos] = first;
  }

  @override
  void insert(int index, int count) {
    // Dónde está el pivote en el orden antes de desplazar nada.
    final pivot = insertAfter;
    final pivotPos = pivot == null ? -1 : indices.indexOf(pivot);
    for (var i = 0; i < indices.length; i++) {
      if (indices[i] >= index) indices[i] += count;
    }
    final newIndices = List<int>.generate(count, (i) => index + i);
    final at = pivotPos >= 0 ? pivotPos + 1 : indices.length;
    indices.insertAll(at, newIndices);
  }

  @override
  void removeRange(int start, int end) {
    final count = end - start;
    indices.removeWhere((i) => i >= start && i < end);
    for (var i = 0; i < indices.length; i++) {
      if (indices[i] >= end) indices[i] -= count;
    }
  }

  @override
  void clear() => indices.clear();
}
