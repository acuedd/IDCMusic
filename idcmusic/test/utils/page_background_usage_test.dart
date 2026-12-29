import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _root = 'lib/ui/page/';

/// Pantallas que no llevan el fondo ambiental, cada una con su motivo. Añadir
/// una es una decisión de diseño, no la forma de poner la prueba en verde.
const _exceptions = {
  // Arranque: el logotipo va sobre el fondo de la pantalla de lanzamiento.
  'splash_page.dart',
  // Arranque: solo hace de puente hacia el aviso inicial.
  'after_fist_layout.dart',
  // Contenedor de las pestañas: pone el fondo de todas con `ShellBackground`.
  'tab/tab_navigator.dart',
  // El reproductor inmersivo lleva la portada a pantalla completa; el
  // enmarcado sí usa el fondo ambiental.
  'player_page.dart',
  // Sin uso: ninguna pantalla la abre.
  'tab/download_page.dart',
  // Visor de partituras a pantalla completa: fondo oscuro fijo en ambos temas.
  'rehearsal/sheet_music_page.dart',
};

final _comment = RegExp(r'^\s*//.*$', multiLine: true);
final _scaffold = RegExp(r'\bScaffold\(');
final _background = RegExp(r'\b(AmbientBackground|PageBackground|AmbientPage|SettingsScaffold)\(');
final _materialBar = RegExp(r'\b(Sliver)?AppBar\(');

/// De [sources] (ruta → código), las pantallas que declaran un `Scaffold` sin
/// fondo ambiental o que usan el `AppBar` de Material, salvo [exceptions].
List<String> findUnmigrated(Map<String, String> sources, {Set<String> exceptions = const {}}) => [
      for (final MapEntry(key: name, value: source) in sources.entries)
        if (!exceptions.contains(name) && _isUnmigrated(source.replaceAll(_comment, ''))) name,
    ];

bool _isUnmigrated(String code) =>
    (_scaffold.hasMatch(code) && !_background.hasMatch(code)) || _materialBar.hasMatch(code);

void main() {
  group('TC-005: findUnmigrated', () {
    List<String> check(String source, {Set<String> exceptions = const {}}) =>
        findUnmigrated({'nueva_page.dart': source}, exceptions: exceptions);

    test('un Scaffold sin fondo ambiental es infractor', () {
      expect(check('return Scaffold(body: ListView());'), ['nueva_page.dart']);
    });

    test('con cualquiera de los fondos de la app no lo es', () {
      for (final background in ['AmbientBackground', 'PageBackground', 'AmbientPage', 'SettingsScaffold']) {
        expect(check('return Scaffold(body: $background(child: ListView()));'), isEmpty, reason: background);
      }
    });

    test('nombrar el fondo en un comentario no basta', () {
      expect(check('// Pendiente: AmbientPage(child: …)\nreturn Scaffold(body: ListView());'), ['nueva_page.dart']);
    });

    test('la barra de Material es infractora aunque haya fondo', () {
      expect(check('Scaffold(appBar: AppBar(), body: AmbientBackground(child: x))'), ['nueva_page.dart']);
      expect(check('AmbientPage(child: CustomScrollView(slivers: [SliverAppBar()]))'), ['nueva_page.dart']);
      expect(check('AmbientPage(child: BottomAppBar())'), isEmpty);
    });

    test('un archivo sin Scaffold o en la lista de excepciones no se reporta', () {
      expect(check('return ListView();'), isEmpty);
      expect(check('return Scaffold();', exceptions: {'nueva_page.dart'}), isEmpty);
    });
  });

  test('TC-004: todas las pantallas usan el fondo ambiental', () {
    final sources = {
      for (final file in Directory(_root).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart')) file.path.substring(_root.length): file.readAsStringSync(),
    };
    expect(sources.keys, containsAll(_exceptions), reason: 'una excepción apunta a un archivo que ya no existe');
    expect(findUnmigrated(sources, exceptions: _exceptions), isEmpty,
        reason: 'usa AmbientPage, AmbientBackground o PageBackground, y GlassTitleBar en vez de AppBar');
  });
}
