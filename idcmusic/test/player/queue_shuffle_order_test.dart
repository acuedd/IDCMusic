import 'dart:math';

import 'package:church_of_christ/player/audio/queue_shuffle_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  QueueShuffleOrder make(int n) {
    final o = QueueShuffleOrder(random: Random(7))..insert(0, n);
    return o;
  }

  test('al crearse mantiene el orden de la lista', () {
    expect(make(4).indices, [0, 1, 2, 3]);
  });

  test('shuffle deja la pista inicial al frente y es una permutación', () {
    final o = make(6)..shuffle(initialIndex: 3);
    expect(o.indices.first, 3);
    expect(o.indices.toSet(), {0, 1, 2, 3, 4, 5});
  });

  test('insertar con insertAfter coloca la nueva pista tras la actual', () {
    final o = make(4)..indices.setAll(0, [2, 0, 3, 1]);
    // Actual: índice real 0 (posición 1). Se inserta en la lista en 1.
    o.insertAfter = 0;
    o.insert(1, 1);
    // Los índices >= 1 se corren: [3,0,4,2]; el nuevo (1) va tras el 0.
    expect(o.indices, [3, 0, 1, 4, 2]);
  });

  test('insertar sin insertAfter añade al final del orden', () {
    final o = make(3)..indices.setAll(0, [1, 2, 0]);
    o.insert(3, 2);
    expect(o.indices, [1, 2, 0, 3, 4]);
  });

  test('insertar en medio sin pivote corre los índices y añade al final', () {
    final o = make(3)..indices.setAll(0, [2, 0, 1]);
    o.insert(0, 1);
    expect(o.indices, [3, 1, 2, 0]);
  });

  test('removeRange quita y corre los índices', () {
    final o = make(5)..indices.setAll(0, [4, 1, 3, 0, 2]);
    o.removeRange(1, 3); // quita 1 y 2
    expect(o.indices, [2, 1, 0]);
  });

  test('clear vacía el orden', () {
    expect((make(3)..clear()).indices, isEmpty);
  });
}
