import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:yirfo_health_queue/features/screens/presentation/screen_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('screen catalogue exposes every reference screen exactly once', () {
    final ids = screenCatalog.map((screen) => screen.id).toList();

    expect(ids, hasLength(58));
    expect(ids.toSet(), hasLength(ids.length));
    expect(screenById('p1')?.title, 'Accueil patient');
    expect(screenById('sa6')?.role, ScreenRole.superAdmin);
    expect(screenById('unknown'), isNull);
  });

  test('bundles light and dark HTML for every catalogue screen', () async {
    final source = await rootBundle.loadString('assets/reference_screens.json');
    final references = jsonDecode(source) as Map<String, dynamic>;
    final expected = {
      for (final screen in screenCatalog) ...[
        '${screen.id}:light',
        '${screen.id}:dark',
      ],
    };

    expect(references.keys.toSet(), expected);
    expect(references['2:light'], contains('<html'));
    expect(references['2:dark'], contains('<html'));
  });
}
