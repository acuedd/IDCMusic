import 'dart:math' as math;

import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/tab/tab_navigator.dart';
import 'package:church_of_christ/ui/widgets/app_bottom_bar.dart';
import 'package:church_of_christ/ui/widgets/app_side_nav.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'content_tabs_harness.dart';

const _phones = [Size(360, 640), Size(390, 844)];
const _tabs = ['Inicio', 'Biblioteca', 'Favoritas', 'Listas', 'General'];

RenderParagraph _paragraph(WidgetTester tester, Finder text) =>
    tester.renderObject(find.descendant(of: text, matching: find.byType(RichText)));

Color _colorOf(WidgetTester tester, Finder text) => _paragraph(tester, text).text.style!.color!;

/// Contraste mínimo de cada tema y los textos que no llegan.
class _Report {
  final _worst = <bool, (double, String)>{};
  final low = <String>[];

  /// Compara el color de cada texto con todos los píxeles que tiene detrás:
  /// captura la pantalla con esos textos transparentes y los devuelve a su color.
  Future<void> check(WidgetTester tester, Map<String, Finder> texts, bool dark, String look) async {
    final spans = {for (final text in texts.values) _paragraph(tester, text): _paragraph(tester, text).text};
    for (final MapEntry(key: paragraph, value: span) in spans.entries) {
      paragraph.text = TextSpan(
          style: span.style!.copyWith(color: Colors.transparent), text: span.toPlainText());
    }
    await tester.pump();
    final (data, width) = (await tester.runAsync(() async {
      final view = tester.binding.renderViews.first;
      final image = await (view.debugLayer! as OffsetLayer).toImage(Offset.zero & view.size);
      final shot = ((await image.toByteData())!, image.width);
      image.dispose();
      return shot;
    }))!;
    spans.forEach((paragraph, span) => paragraph.text = span);
    await tester.pump();

    for (final MapEntry(key: name, value: text) in texts.entries) {
      final color = _colorOf(tester, text);
      final rect = tester.getRect(text);
      final behind = {
        for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++)
          for (var x = rect.left.ceil(); x < rect.right.floor(); x++) data.getUint32((y * width + x) * 4) >> 8,
      };
      final ratio = behind.map((rgb) => contrastRatio(color, Color(0xFF000000 | rgb))).reduce(math.min);
      if (ratio < (_worst[dark]?.$1 ?? 99)) _worst[dark] = (ratio, '$look, $name');
      if (ratio < 4.5) low.add('$look, $name ${ratio.toStringAsFixed(2)}');
    }
  }

  void expectReadable(String title) {
    for (final MapEntry(key: dark, value: (ratio, where)) in _worst.entries) {
      debugPrint('$title ${dark ? 'oscuro' : 'claro'}: mínimo ${ratio.toStringAsFixed(2)} ($where)');
    }
    expect(_worst, hasLength(2), reason: 'se miden los dos temas');
    expect(low, isEmpty, reason: 'texto secundario por debajo de 4,5:1 sobre el píxel pintado');
  }
}

/// El texto secundario con Vidrio se lee con todos los acentos, medido sobre lo
/// que se pinta: las luces del fondo cambian lo que hay detrás.
void main() {
  late ContentTabs t;

  setUp(() async {
    t = ContentTabs();
    await t.setUp();
    t.streakOf(12);
    t.catalog = Catalog(collections: [
      Collection(id: 1, name_collection: 'Himnos del alba', fullname: 'Coro', release_date: '2024-01-01'),
    ], songs: [
      ...makeSongs(30, album: 'Himnos del alba'),
      for (final (i, voice) in ['Soprano', 'Contralto', 'Tenor', 'Bajo'].indexed)
        Song(songid: 500 + i, title: '$voice vox estudio - Sublime gracia', url: 'https://x/$i.mp3'),
    ]);
    t.favorites = makeSongs(20);
    t.play();
  });
  tearDown(() => t.tearDown());

  /// Abre el shell con cada tema y cada acento de Ajustes.
  Future<void> forEachLook(
      WidgetTester tester, Size size, Future<void> Function(bool dark, String look) body) async {
    for (final dark in [false, true]) {
      for (final (i, accent) in ThemeModel.accentChoices.indexed) {
        t.theme.switchTheme(useDarkMode: dark, color: accent);
        await t.pump(tester, const Tabnavigator(), size: size);
        await body(dark, '${dark ? 'oscuro' : 'claro'}, acento $i');
      }
    }
    await t.close(tester);
  }

  for (final size in _phones) {
    testWidgets('las pestañas sin elegir de la barra inferior ($size)', (tester) async {
      final report = _Report();
      await forEachLook(tester, size, (dark, look) async {
        for (final open in _tabs) {
          await t.openTab(tester, open);
          await report.check(tester, {
            for (final label in _tabs.where((l) => l != open))
              label: find.descendant(of: find.byType(AppBottomBar), matching: find.text(label)),
          }, dark, '$look, en $open');
        }
      });
      report.expectReadable('barra inferior $size');
    });

    testWidgets('el subtítulo de Ensayo sobre el fondo ambiental ($size)', (tester) async {
      await t.mode.setMode(AppMode.rehearsal);
      final report = _Report();
      await forEachLook(tester, size, (dark, look) async {
        await report.check(tester, {'subtítulo': find.text('1 canto con voces separadas')}, dark, look);
      });
      report.expectReadable('subtítulo $size');
    });
  }

  for (final size in const [Size(820, 1180), landscapeTablet]) {
    testWidgets('lo no elegido de la navegación lateral ($size)', (tester) async {
      final report = _Report();
      await forEachLook(tester, size, (dark, look) async {
        await report.check(tester, {
          for (final label in [..._tabs.skip(1), if (size == landscapeTablet) 'Buscar'])
            label: find.descendant(of: find.byType(AppSideNav), matching: find.text(label)),
        }, dark, look);
      });
      report.expectReadable('navegación lateral $size');
    });
  }

  testWidgets('con Vidrio pesa menos que el texto principal; con Clásico no cambia', (tester) async {
    await t.mode.setMode(AppMode.rehearsal);
    for (final (style, dark, classic) in [
      (VisualStyle.classic, true, const Color(0xFFA49C96)),
      (VisualStyle.classic, false, const Color(0xFF7A716B)),
      (VisualStyle.glass, true, null),
      (VisualStyle.glass, false, null),
    ]) {
      t.theme
        ..setVisualStyle(style)
        ..switchTheme(useDarkMode: dark);
      await t.pump(tester, const Tabnavigator());
      final tab = find.descendant(of: find.byType(AppBottomBar), matching: find.text('Listas'));
      final subtitle = find.text('1 canto con voces separadas');
      if (classic != null) {
        expect(_colorOf(tester, tab), classic);
        expect(_colorOf(tester, subtitle), classic);
        continue;
      }
      final background = dark ? glassBgDark : glassBgLight;
      final principal = contrastRatio(dark ? AppPalette.text : AppPalette.textLight, background);
      expect(contrastRatio(_colorOf(tester, tab), background), lessThan(principal * 0.6));
      if (dark) expect(contrastRatio(_colorOf(tester, subtitle), background), lessThan(principal * 0.6));
    }
    await t.close(tester);
  });
}
