import 'package:busbit/telas/cena_pixel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('linhas de cada desenho têm a mesma largura', () {
    for (final desenho in [spriteOnibus, spriteBarca]) {
      final largura = desenho.first.length;
      for (final linha in desenho) {
        expect(linha.length, largura, reason: linha);
      }
    }
  });

  test('período do dia pela hora', () {
    expect(periodoDe(DateTime(2026, 1, 1, 3)), Periodo.noite);
    expect(periodoDe(DateTime(2026, 1, 1, 6)), Periodo.amanhecer);
    expect(periodoDe(DateTime(2026, 1, 1, 12)), Periodo.dia);
    expect(periodoDe(DateTime(2026, 1, 1, 18)), Periodo.entardecer);
    expect(periodoDe(DateTime(2026, 1, 1, 22)), Periodo.noite);
  });

  testWidgets('cena desenha sem erro em todos os períodos', (tester) async {
    for (final h in [3, 6, 12, 18]) {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 200,
            child: CenaPixel(agora: DateTime(2026, 1, 1, h)),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    }
  });
}
