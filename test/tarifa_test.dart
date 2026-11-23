import 'dart:io';

import 'package:busbit/dados/linha.dart';
import 'package:busbit/dados/repositorio_linhas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formata reais', () {
    expect(reais(5), r'R$ 5,00');
    expect(reais(24.85), r'R$ 24,85');
    expect(reais(4.45), r'R$ 4,45');
  });

  test('texto da tarifa de Niterói mostra os dois valores', () {
    expect(
      textoTarifa(tarifaNiteroi),
      r'R$ 4,45 com Bilhete Único · R$ 5,60 em dinheiro',
    );
  });

  test('linhas do Rio trazem o preço e a integração', () {
    final linhas = lerRio(File('assets/dados/rio.dados').readAsBytesSync());
    final comPreco = linhas.where((l) => l.tarifa != null).length;
    expect(comPreco, greaterThan(480));
    final brt = linhas.firstWhere(
      (l) => l.numero == '22' && l.tipo == TipoLinha.brt,
    );
    expect(brt.tarifa!.valor, 5.0);
    expect(textoTarifa(brt.tarifa!), contains('pago na estação'));
    final comum = linhas.firstWhere((l) => l.tarifa?.integracaoMin != null);
    expect(textoTarifa(comum.tarifa!), contains('1 troca em até 3 h'));
  });
}
