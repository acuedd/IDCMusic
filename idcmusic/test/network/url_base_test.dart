import 'package:church_of_christ/utils/url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const origin = 'https://www.acaplayer.info';

  test('en web la API se llama al origen de la página', () {
    expect(Url.resolveBase(isWeb: true, origin: origin, override: ''), origin);
  });

  test('API_BASE manda sobre el origen, también fuera de web', () {
    const mock = 'http://localhost:8787';
    expect(Url.resolveBase(isWeb: true, origin: origin, override: mock), mock);
    expect(Url.resolveBase(isWeb: false, origin: '', override: mock), mock);
  });

  test('fuera de web la base es el dominio de siempre', () {
    expect(Url.resolveBase(isWeb: false, origin: origin, override: ''), 'https://acaplayer.info');
    expect(Url.getURL(), 'https://acaplayer.info');
  });
}
