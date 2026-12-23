import 'package:church_of_christ/utils/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mayor, igual y menor', () {
    expect(AppVersion.isNewer('3.6.1', '3.6.0'), isTrue);
    expect(AppVersion.isNewer('3.7.0', '3.6.9'), isTrue);
    expect(AppVersion.isNewer('4.0.0', '3.99.99'), isTrue);
    expect(AppVersion.isNewer('3.6.0', '3.6.0'), isFalse);
    expect(AppVersion.isNewer('3.5.8', '3.6.0'), isFalse);
  });

  test('ignora build y sufijos, completa partes que faltan', () {
    expect(AppVersion.isNewer('3.6.1+50', '3.6.0+47'), isTrue);
    expect(AppVersion.isNewer('3.6', '3.5.8'), isTrue);
    expect(AppVersion.isNewer('3.6.0', '3.6'), isFalse);
    expect(AppVersion.isNewer(' 3.6.1 ', '3.6.0-beta'), isTrue);
  });

  test('con datos ilegibles nunca pide actualizar', () {
    expect(AppVersion.isNewer(null, '3.6.0'), isFalse);
    expect(AppVersion.isNewer('', '3.6.0'), isFalse);
    expect(AppVersion.isNewer('abc', '3.6.0'), isFalse);
    expect(AppVersion.isNewer('3.6.1', null), isFalse);
  });
}
