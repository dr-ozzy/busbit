import 'package:busbit/dados/veiculo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('converte ônibus do Gêmeo Digital de Niterói', () {
    final v = Veiculo.doGemeo({
      'attributes': {
        'uuid': 'abc',
        'linha': '33',
        'nomeLinha': 'JURUJUBA X TERMINAL RODOVIARIO',
        'angle': 356.8,
        'sentido': 'Ida',
        'isInJam': true,
      },
      'geometry': {'x': -43.12, 'y': -22.89},
    })!;
    expect(v.linha, '33');
    expect(v.posicao.latitude, -22.89);
    expect(v.posicao.longitude, -43.12);
    expect(v.engarrafado, isTrue);
    expect(v.fonte, FonteVeiculo.niteroi);
  });

  test('converte BRT do Rio e limpa o nome do trajeto', () {
    final v = Veiculo.doBrtRio({
      'codigo': '901008',
      'linha': '22',
      'latitude': -23.0,
      'longitude': -43.32,
      'sentido': 'ida',
      'trajeto': '22 - ALVORADA X JARDIM OCEANICO (PARADOR) [IDA]',
      'direcao': 114,
    })!;
    expect(v.nomeLinha, 'ALVORADA X JARDIM OCEANICO (PARADOR)');
    expect(v.fonte, FonteVeiculo.rioBrt);
  });

  test('ignora BRT sem linha ou com posição antiga', () {
    final agora = DateTime(2026, 11, 16, 12);
    Map<String, dynamic> item(String linha, Duration idade) => {
      'linha': linha,
      'latitude': -23.0,
      'longitude': -43.3,
      'dataHora': agora.subtract(idade).millisecondsSinceEpoch,
    };
    expect(Veiculo.doBrtRio(item('0', Duration.zero), agora: agora), isNull);
    expect(
      Veiculo.doBrtRio(item('22', const Duration(hours: 1)), agora: agora),
      isNull,
    );
    expect(
      Veiculo.doBrtRio(item('22', const Duration(minutes: 2)), agora: agora),
      isNotNull,
    );
  });

  test('ignora item sem posição', () {
    expect(Veiculo.doGemeo({'attributes': {}, 'geometry': {}}), isNull);
    expect(Veiculo.doBrtRio({'linha': '10'}), isNull);
  });
}
