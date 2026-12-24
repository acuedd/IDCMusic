import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quita el encabezado Letra, separa estrofas y conserva secciones', () {
    final blocks = parseLyrics('## Letra\n\nSublime gracia\\ndel Señor;\n\n### Coro\n**Cuán** dulce fue\n\n');
    expect(blocks.length, 3);
    expect(blocks[0].lines, ['Sublime gracia', 'del Señor;']);
    expect(blocks[1].isHeading, isTrue);
    expect(blocks[1].text, 'Coro');
    expect(blocks[2].lines, ['Cuán dulce fue']);
    expect(lyricsAsPlainText(blocks), 'Sublime gracia\ndel Señor;\n\nCORO\n\nCuán dulce fue');
  });

  test('un encabezado que no es Letra se conserva aunque vaya primero', () {
    final blocks = parseLyrics('# Estrofa 1\nHola');
    expect(blocks.first.isHeading, isTrue);
    expect(blocks.first.text, 'Estrofa 1');
  });

  test('texto vacío da lista vacía', () {
    expect(parseLyrics('## Letra\n\n  \n'), isEmpty);
  });
}
