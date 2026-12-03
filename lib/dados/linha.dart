import 'package:latlong2/latlong.dart';

import 'geometria.dart';

enum Cidade {
  niteroi('Niterói'),
  rio('Rio');

  const Cidade(this.nome);
  final String nome;
}

enum TipoLinha { onibus, brt, metro, vlt }

enum TipoDia {
  util('Dia útil'),
  sabado('Sábado'),
  domingo('Domingo');

  const TipoDia(this.nome);
  final String nome;

  static TipoDia de(DateTime d) => switch (d.weekday) {
    DateTime.saturday => sabado,
    DateTime.sunday => domingo,
    _ => util,
  };
}

class Parada {
  const Parada({required this.id, required this.nome, required this.posicao});
  final String id;
  final String nome;
  final LatLng posicao;
}

/// Período em que a linha passa com intervalo fixo. Minutos desde 00:00;
/// pode passar de 1440 (viagens depois da meia-noite).
class Janela {
  const Janela(this.inicio, this.fim, this.intervalo);
  final int inicio;
  final int fim;
  final int intervalo;
}

class Sentido {
  Sentido({
    required this.destino,
    required this.tracado,
    required this.paradas,
    this.horarios = const {},
  });

  final String destino;
  final List<LatLng> tracado;
  final List<Parada> paradas;
  final Map<TipoDia, List<Janela>> horarios;

  /// Medidor de posições ao longo do traçado, criado só quando usado.
  late final medidor = MedidorTracado(tracado);

  /// Posição (metros desde o início do traçado) de cada parada, na mesma ordem.
  late final List<double> posicaoParadas = [
    for (final p in paradas) medidor.projetar(p.posicao).posicao,
  ];

  /// Janela de horário que vale no momento, ou nula se a linha não circula.
  Janela? janelaAgora(DateTime agora) {
    final lista = horarios[TipoDia.de(agora)] ?? const <Janela>[];
    final m = agora.hour * 60 + agora.minute;
    for (final j in lista) {
      if ((m >= j.inicio && m < j.fim) ||
          (m + 1440 >= j.inicio && m + 1440 < j.fim)) {
        return j;
      }
    }
    return null;
  }
}

/// Preço da passagem de uma linha.
class Tarifa {
  const Tarifa({
    required this.valor,
    required this.fonte,
    this.valorBilheteUnico,
    this.integracaoMin,
    this.pagarAntes = false,
    this.observacao,
  });

  /// Valor cheio (em dinheiro), em reais.
  final double valor;

  /// Valor com bilhete eletrônico, quando diferente do valor cheio.
  final double? valorBilheteUnico;

  /// Minutos em que uma troca de ônibus não paga nova passagem (integração).
  final int? integracaoMin;

  /// Paga na estação, antes de embarcar (BRT).
  final bool pagarAntes;

  final String fonte;
  final String? observacao;

  /// Menor valor possível (com bilhete, quando houver).
  double get menorValor => valorBilheteUnico ?? valor;
}

/// "R$ 5,00".
String reais(double v) {
  final c = (v * 100).round();
  return 'R\$ ${c ~/ 100},${(c % 100).toString().padLeft(2, '0')}';
}

/// Texto curto do preço, para mostrar na tela.
String textoTarifa(Tarifa t) {
  final partes = <String>[
    if (t.valorBilheteUnico case final b?)
      '${reais(b)} com Bilhete Único · ${reais(t.valor)} em dinheiro'
    else
      reais(t.valor),
    if (t.integracaoMin case final m?)
      'integração: 1 troca em até ${m ~/ 60 > 0 && m % 60 == 0 ? '${m ~/ 60} h' : '$m min'}',
    if (t.pagarAntes) 'pago na estação',
  ];
  return partes.join(' · ');
}

/// Tarifa dos ônibus municipais de Niterói. Digitada a partir da página oficial da
/// Prefeitura de Niterói publicada em 04/07/2025 (vigente desde 06/07/2025): R$ 5,60
/// em dinheiro e R$ 4,45 com o Bilhete Único Municipal. Conferir a cada versão.
const tarifaNiteroi = Tarifa(
  valor: 5.60,
  valorBilheteUnico: 4.45,
  fonte: 'Prefeitura de Niterói (página de 04/07/2025)',
  observacao: 'Valores de julho de 2025',
);

class Linha {
  Linha({
    required this.id,
    required this.numero,
    required this.nome,
    required this.cidade,
    required this.tipo,
    required this.sentidos,
    required this.fonte,
    this.cor,
    this.tarifa,
  });

  final Tarifa? tarifa;

  final String id;
  final String numero;
  final String nome;
  final Cidade cidade;
  final TipoLinha tipo;
  final List<Sentido> sentidos;
  final String fonte;

  /// Cor oficial da linha (só o Rio informa), no formato 0xFFRRGGBB.
  final int? cor;

  bool get temHorarios => sentidos.any((s) => s.horarios.isNotEmpty);

  /// Texto em minúsculas e sem acentos, para a busca.
  late final String textoBusca = semAcentos('$numero $nome').toLowerCase();
}

String semAcentos(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
  const para = 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC';
  final saida = StringBuffer();
  for (final c in texto.split('')) {
    final i = de.indexOf(c);
    saida.write(i >= 0 ? para[i] : c);
  }
  return saida.toString();
}

/// "05:00", "23:30"; minutos acima de 1440 voltam para o dia seguinte.
String horaMinuto(int minutos) {
  final m = minutos % 1440;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}
