import 'package:busbit/dados/barcas.dart';
import 'package:busbit/dados/linha.dart';
import 'package:flutter_test/flutter_test.dart';

String hm(int m) => horaMinuto(m);

void main() {
  final arariboia = linhasBarca.firstWhere((l) => l.id == 'arariboia');

  test('grade de Arariboia em dias úteis segue a página oficial', () {
    final deNiteroi = arariboia
        .saidas(true, TipoDia.util)
        .map((s) => hm(s.minuto));
    expect(deNiteroi.take(5), ['05:40', '06:00', '06:15', '06:30', '06:45']);
    expect(deNiteroi, contains('10:00'));
    expect(deNiteroi, contains('10:20'));
    expect(deNiteroi.last, '23:30');
    final doRio = arariboia
        .saidas(false, TipoDia.util)
        .map((s) => hm(s.minuto));
    expect(doRio.first, '06:00');
    expect(doRio, contains('16:45'));
    expect(doRio.last, '00:00');
  });

  test('próximas saídas a partir de um horário', () {
    final agora = DateTime(2026, 11, 23, 10, 5); // segunda-feira
    final p = arariboia.proximas(true, agora);
    expect(p.map((s) => hm(s.minuto)), ['10:20', '10:40', '11:00']);
    expect(minutosAte(p.first, agora), 15);
  });

  test('Charitas e Cocotá não operam no fim de semana', () {
    for (final id in ['charitas', 'cocota']) {
      final l = linhasBarca.firstWhere((x) => x.id == id);
      expect(l.operaFimDeSemana, isFalse);
      expect(l.saidas(true, TipoDia.domingo), isEmpty);
    }
  });

  test('a saída de 00:00 é a última do dia', () {
    final paqueta = linhasBarca.firstWhere((l) => l.id == 'paqueta');
    final agora = DateTime(2026, 11, 23, 23, 0);
    final p = paqueta.proximas(false, agora);
    expect(p.map((s) => hm(s.minuto)), ['00:00']);
    expect(minutosAte(p.single, agora), 60);
  });
}
