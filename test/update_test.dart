import 'package:flutter_test/flutter_test.dart';
import 'package:goblins_client/update/update_service.dart';

void main() {
  const json = {
    'version': '0.2.0',
    'build': 3,
    'apkUrl': 'https://example.com/app.apk',
    'notes': 'Cambios',
    'force': false,
    'minBuild': 2,
  };

  test('hay actualización si el build publicado es mayor', () {
    final u = UpdateInfo.parse(json, 2);
    expect(u, isNotNull);
    expect(u!.version, '0.2.0');
    expect(u.force, isFalse);
  });

  test('sin actualización si ya tienes el mismo build o uno mayor', () {
    expect(UpdateInfo.parse(json, 3), isNull);
    expect(UpdateInfo.parse(json, 9), isNull);
  });

  test('obligatoria si tu build es menor que minBuild', () {
    expect(UpdateInfo.parse(json, 1)!.force, isTrue);
  });

  test('JSON incompleto no rompe', () {
    expect(UpdateInfo.parse({'build': 5}, 1), isNull); // sin apkUrl
    expect(UpdateInfo.parse(<String, dynamic>{}, 1), isNull);
  });
}
