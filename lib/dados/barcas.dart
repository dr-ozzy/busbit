import 'package:latlong2/latlong.dart';

import 'linha.dart';

/// Barcas da Baía de Guanabara (operadora: Consórcio Barcas Rio).
///
/// Não há dados abertos das barcas. Horários, tarifas e tempos de travessia foram
/// digitados a partir das páginas oficiais de cada linha em barcasrio.com.br,
/// consultadas em 23/11/2026. O site não diz de qual estação sai cada bloco de
/// horários; o sentido foi confirmado com a tabela de ilhadepaqueta.net
/// (Paquetá e Arariboia) e com a ordem dos nomes nos cabeçalhos do site (Charitas e
/// Cocotá). Posição das estações: OpenStreetMap (terminais com operador Barcas Rio).
/// Feriados usam a grade de domingo. Conferir a cada versão do app.
const fonteBarcas =
    'Barcas Rio (barcasrio.com.br), horários consultados em 23/11/2026';

class EstacaoBarca {
  const EstacaoBarca(this.id, this.nome, this.posicao);
  final String id;
  final String nome;
  final LatLng posicao;
}

const estacaoArariboia = EstacaoBarca(
  'arariboia',
  'Praça Arariboia (Niterói)',
  LatLng(-22.893638, -43.124371),
);
const estacaoPracaXV = EstacaoBarca(
  'pracaxv',
  'Praça XV (Rio)',
  LatLng(-22.902632, -43.171986),
);
const estacaoCharitas = EstacaoBarca(
  'charitas',
  'Charitas (Niterói)',
  LatLng(-22.932398, -43.099280),
);
const estacaoPaqueta = EstacaoBarca(
  'paqueta',
  'Paquetá (Rio)',
  LatLng(-22.762220, -43.107048),
);
const estacaoCocota = EstacaoBarca(
  'cocota',
  'Cocotá (Ilha do Governador)',
  LatLng(-22.804175, -43.178677),
);

const estacoesBarca = [
  estacaoArariboia,
  estacaoPracaXV,
  estacaoCharitas,
  estacaoPaqueta,
  estacaoCocota,
];

/// Uma saída: minutos desde 00:00 e se a viagem também leva carga.
class SaidaBarca {
  const SaidaBarca(this.minuto, {this.cargas = false});
  final int minuto;
  final bool cargas;
}

class LinhaBarca {
  const LinhaBarca({
    required this.id,
    required this.nome,
    required this.estacaoA,
    required this.estacaoB,
    required this.tarifa,
    required this.travessiaMin,
    required this.saidasDeA,
    required this.saidasDeB,
    this.aviso,
  });

  final String id;
  final String nome;
  final EstacaoBarca estacaoA;
  final EstacaoBarca estacaoB;
  final Tarifa tarifa;

  /// Tempo máximo de travessia informado pela operadora.
  final int travessiaMin;
  final Map<TipoDia, List<SaidaBarca>> saidasDeA;
  final Map<TipoDia, List<SaidaBarca>> saidasDeB;
  final String? aviso;

  bool get operaFimDeSemana =>
      (saidasDeA[TipoDia.sabado]?.isNotEmpty ?? false) ||
      (saidasDeA[TipoDia.domingo]?.isNotEmpty ?? false);

  EstacaoBarca origem(bool deA) => deA ? estacaoA : estacaoB;
  EstacaoBarca destino(bool deA) => deA ? estacaoB : estacaoA;

  List<SaidaBarca> saidas(bool deA, TipoDia dia) =>
      (deA ? saidasDeA : saidasDeB)[dia] ?? const [];

  /// Próximas saídas a partir de agora (só hoje; a saída de 00:00 conta como fim
  /// do dia).
  List<SaidaBarca> proximas(bool deA, DateTime agora, {int quantas = 3}) {
    final m = agora.hour * 60 + agora.minute;
    return [
      for (final s in saidas(deA, TipoDia.de(agora)))
        if (_minutoDoDia(s.minuto) >= m) s,
    ].take(quantas).toList();
  }
}

/// A saída de 00:00 é a última do dia (vale como 24:00).
int _minutoDoDia(int m) => m == 0 ? 1440 : m;

/// Minutos que faltam até a saída (00:00 conta como fim do dia).
int minutosAte(SaidaBarca s, DateTime agora) =>
    _minutoDoDia(s.minuto) - (agora.hour * 60 + agora.minute);

// ------------------------------------------------------------ construção da grade

int _hm(String t) {
  final p = t.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

List<SaidaBarca> _lista(String horarios, {Set<String> cargas = const {}}) => [
  for (final t in horarios.split(' '))
    if (t.isNotEmpty) SaidaBarca(_hm(t), cargas: cargas.contains(t)),
];

/// Saídas a cada [intervalo] minutos, de [inicio] a [fim] (inclusive).
List<SaidaBarca> _cada(String inicio, String fim, int intervalo) => [
  for (var m = _hm(inicio); m <= _hm(fim); m += intervalo) SaidaBarca(m),
];

List<SaidaBarca> _juntar(List<List<SaidaBarca>> partes) {
  final vistos = <int>{};
  final saida = [
    for (final p in partes)
      for (final s in p)
        if (vistos.add(s.minuto)) s,
  ]..sort((a, b) => _minutoDoDia(a.minuto).compareTo(_minutoDoDia(b.minuto)));
  return saida;
}

final linhasBarca = <LinhaBarca>[
  LinhaBarca(
    id: 'arariboia',
    nome: 'Praça Arariboia – Praça XV',
    estacaoA: estacaoArariboia,
    estacaoB: estacaoPracaXV,
    tarifa: const Tarifa(valor: 5.00, fonte: fonteBarcas),
    travessiaMin: 22,
    saidasDeA: {
      TipoDia.util: _juntar([
        _lista('05:40 06:00 06:15'),
        _cada('06:30', '10:00', 15),
        _cada('10:20', '16:20', 20),
        _cada('16:40', '20:00', 20),
        _cada('20:20', '21:40', 20),
        _lista('22:00 22:30 23:00 23:30'),
      ]),
      TipoDia.sabado: _cada('05:30', '23:30', 30),
      TipoDia.domingo: _cada('05:30', '23:30', 60),
    },
    saidasDeB: {
      TipoDia.util: _juntar([
        _lista('06:00'),
        _cada('06:30', '10:10', 20),
        _cada('10:30', '16:10', 20),
        _cada('16:30', '20:30', 15),
        _cada('20:50', '22:10', 20),
        _lista('22:30 23:00 23:30 00:00'),
      ]),
      TipoDia.sabado: _cada('06:00', '23:30', 30),
      TipoDia.domingo: _cada('06:00', '23:00', 60),
    },
  ),
  LinhaBarca(
    id: 'charitas',
    nome: 'Charitas – Praça XV',
    estacaoA: estacaoCharitas,
    estacaoB: estacaoPracaXV,
    tarifa: const Tarifa(valor: 7.70, fonte: fonteBarcas),
    travessiaMin: 28,
    aviso: 'Não funciona nos fins de semana e feriados.',
    saidasDeA: {
      TipoDia.util: _juntar([
        _cada('06:30', '10:30', 20),
        _lista('11:00 11:30 12:00 16:30'),
        _cada('17:10', '20:10', 20),
      ]),
    },
    saidasDeB: {
      TipoDia.util: _juntar([
        _cada('07:00', '10:00', 20),
        _lista('10:30 11:00 11:30 12:00 16:00 16:40'),
        _cada('17:00', '20:00', 20),
        _lista('20:30 21:00'),
      ]),
    },
  ),
  LinhaBarca(
    id: 'paqueta',
    nome: 'Paquetá – Praça XV',
    estacaoA: estacaoPaqueta,
    estacaoB: estacaoPracaXV,
    tarifa: const Tarifa(valor: 5.00, fonte: fonteBarcas),
    travessiaMin: 81,
    saidasDeA: {
      TipoDia.util: _lista(
        '05:30 06:30 07:50 09:30 11:30 13:00 15:00 17:00 18:50 19:50 21:20 23:10',
        cargas: {'05:30', '11:30', '15:00'},
      ),
      TipoDia.sabado: _paquetaFimDeSemanaDePaqueta,
      TipoDia.domingo: _paquetaFimDeSemanaDePaqueta,
    },
    saidasDeB: {
      TipoDia.util: _juntar([
        _lista(
          '05:10 06:30 08:10 10:00 11:30 13:30 15:30 17:30 18:30 20:00 22:15 00:00',
          cargas: {'06:30', '10:00', '13:30', '15:30'},
        ),
      ]),
      TipoDia.sabado: _paquetaFimDeSemanaDaPracaXV,
      TipoDia.domingo: _paquetaFimDeSemanaDaPracaXV,
    },
  ),
  LinhaBarca(
    id: 'cocota',
    nome: 'Cocotá – Praça XV',
    estacaoA: estacaoCocota,
    estacaoB: estacaoPracaXV,
    tarifa: const Tarifa(valor: 5.00, fonte: fonteBarcas),
    travessiaMin: 61,
    aviso:
        'Poucas viagens, só em dias úteis (manhã saindo de Cocotá, '
        'fim de tarde saindo da Praça XV).',
    saidasDeA: {TipoDia.util: _lista('07:00 08:00 09:20')},
    saidasDeB: {TipoDia.util: _lista('17:30 18:40 19:50')},
  ),
];

final _paquetaFimDeSemanaDePaqueta = _lista(
  '06:00 08:30 10:00 11:30 13:00 14:30 16:00 17:30 19:00 20:30 22:00 23:30',
  cargas: {'14:30'},
);

final _paquetaFimDeSemanaDaPracaXV = _juntar([
  _lista(
    '04:30 07:00 08:30 10:00 11:30 13:00 14:30 16:00 17:30 19:00 20:30 22:00 00:00',
    cargas: {'13:00'},
  ),
]);

/// Linhas que param numa estação, com o sentido de saída dali (true = sai de A).
List<(LinhaBarca, bool)> linhasDaEstacao(EstacaoBarca e) => [
  for (final l in linhasBarca)
    if (l.estacaoA.id == e.id)
      (l, true)
    else if (l.estacaoB.id == e.id)
      (l, false),
];
