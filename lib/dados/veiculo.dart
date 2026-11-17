import 'package:latlong2/latlong.dart';

/// De onde vem o dado do veículo. Cada fonte é citada na tela.
enum FonteVeiculo {
  niteroi('Gêmeo Digital de Niterói'),
  rioBrt('MOBILIDADE.RIO'),
  rioOnibus('MOBILIDADE.RIO');

  const FonteVeiculo(this.nome);
  final String nome;
}

/// Um ônibus em circulação, com a última posição conhecida.
class Veiculo {
  const Veiculo({
    required this.id,
    required this.linha,
    required this.nomeLinha,
    required this.posicao,
    required this.fonte,
    this.direcao,
    this.sentido,
    this.engarrafado = false,
    this.linhaId,
  });

  /// Identificador da linha no BusBit (igual a `Linha.id`), quando a fonte
  /// permite saber. O BRT do Rio não informa; a ligação é feita pelo número.
  final String? linhaId;

  final String id;
  final String linha;
  final String nomeLinha;
  final LatLng posicao;
  final FonteVeiculo fonte;

  /// Graus, 0 = norte. Nulo quando a fonte não informa.
  final double? direcao;
  final String? sentido;
  final bool engarrafado;

  /// Converte um item do evento `bus-update` do Gêmeo Digital de Niterói.
  static Veiculo? doGemeo(Map<String, dynamic> item) {
    final a = item['attributes'];
    final g = item['geometry'];
    if (a is! Map || g is! Map) return null;
    final x = _numero(g['x']);
    final y = _numero(g['y']);
    if (x == null || y == null) return null;
    return Veiculo(
      id: 'nit-${a['uuid'] ?? a['tripId'] ?? '$x,$y'}',
      linha: '${a['linha'] ?? '?'}',
      nomeLinha: '${a['nomeLinha'] ?? a['headsign'] ?? ''}',
      posicao: LatLng(y, x),
      fonte: FonteVeiculo.niteroi,
      direcao: _numero(a['angle']),
      sentido: a['sentido']?.toString(),
      engarrafado: a['isInJam'] == true,
      linhaId: a['linha'] == null ? null : 'nit-${a['linha']}',
    );
  }

  /// Converte um item da lista `veiculos` do GPS do BRT do Rio.
  /// Ignora veículos fora de operação: linha "0" (sem linha) ou posição com mais
  /// de 10 minutos (medido em 2026-11-16: 514 de 863 tinham mais de 1 hora).
  static Veiculo? doBrtRio(Map<String, dynamic> v, {DateTime? agora}) {
    final lat = _numero(v['latitude']);
    final lon = _numero(v['longitude']);
    if (lat == null || lon == null) return null;
    if ('${v['linha']}' == '0') return null;
    final hora = _numero(v['dataHora']);
    if (hora != null) {
      final idade = (agora ?? DateTime.now()).difference(
        DateTime.fromMillisecondsSinceEpoch(hora.toInt()),
      );
      if (idade > const Duration(minutes: 10)) return null;
    }
    final trajeto = '${v['trajeto'] ?? ''}';
    // O trajeto vem como "22 - ALVORADA X JARDIM OCEANICO (PARADOR) [IDA]".
    final nome = trajeto
        .replaceFirst(RegExp(r'^\S+\s*-\s*'), '')
        .replaceFirst(RegExp(r'\s*\[[^\]]*\]$'), '');
    return Veiculo(
      id: 'brt-${v['codigo'] ?? '$lat,$lon'}',
      linha: '${v['linha'] ?? '?'}',
      nomeLinha: nome,
      posicao: LatLng(lat, lon),
      fonte: FonteVeiculo.rioBrt,
      direcao: _numero(v['direcao']),
      sentido: v['sentido']?.toString(),
    );
  }
}

/// Lê um número que pode vir como número ou como texto ("-22.9" ou "-22,9").
double? _numero(Object? valor) => switch (valor) {
  num n => n.toDouble(),
  String t => double.tryParse(t.replaceAll(',', '.')),
  _ => null,
};
