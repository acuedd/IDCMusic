import 'dart:ui';

import 'package:church_of_christ/utils/app_scroll_behavior.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final standard = const MaterialScrollBehavior().dragDevices;

  test('en web se arrastra también con ratón y panel táctil', () {
    expect(const AppScrollBehavior(web: true).dragDevices,
        {...standard, PointerDeviceKind.mouse, PointerDeviceKind.trackpad});
  });

  test('fuera de web queda el arrastre de Material', () {
    expect(const AppScrollBehavior(web: false).dragDevices, standard);
  });
}
