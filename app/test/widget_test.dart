import 'package:bulut_spor_kulubum/api.dart';
import 'package:bulut_spor_kulubum/form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tarih yardımcıları', () {
    expect(tarihYaz(DateTime(2026, 3, 5)), '2026-03-05');
    expect(tarihGoster('2026-03-05'), '05.03.2026');
  });
  test('json yardımcıları', () {
    expect(jsonSatirlar([{'a': 1}, 'x']).length, 1);
    expect(jsonEvet('1'), true);
    expect(jsonEvet(0), false);
  });
}
