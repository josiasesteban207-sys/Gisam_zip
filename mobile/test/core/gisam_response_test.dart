import 'package:flutter_test/flutter_test.dart';
import 'package:gisam_app/core/gisam_response.dart';

void main() {
  group('GisamResponse.normalize', () {
    test('converts common inline LaTeX operators to readable symbols', () {
      expect(
        GisamResponse.normalize(r'$9 \times 2 = 18$'),
        '9 × 2 = 18',
      );
    });

    test('removes display math delimiters without losing the expression', () {
      expect(
        GisamResponse.normalize(r'\[23 - 67 = -44\]'),
        '23 - 67 = -44',
      );
    });

    test('keeps Markdown emphasis for the visual renderer', () {
      expect(
        GisamResponse.normalize('**Paso 1.** Resolver el paréntesis.'),
        '**Paso 1.** Resolver el paréntesis.',
      );
    });
  });
}
