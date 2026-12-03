import 'linha.dart';
import 'repositorio_linhas.dart';
import 'veiculo.dart';

/// Nível de confiança da informação de chegada (ideia do estudo do Moovit,
/// implementação própria).
enum Confianca {
  aoVivo('ao vivo'),
  tabela('previsto pela tabela'),
  semHorario('sem horário');

  const Confianca(this.rotulo);
  final String rotulo;
}

class Chegada {
  const Chegada({
    required this.passagem,
    required this.confianca,
    this.minutos = const [],
    this.intervalo,
  });

  final Passagem passagem;
  final Confianca confianca;

  /// Minutos até cada ônibus ao vivo chegar (os 2 mais próximos).
  final List<int> minutos;

  /// Intervalo da tabela, em minutos (só quando a confiança é "tabela").
  final int? intervalo;

  Linha get linha => passagem.linha;
  Sentido get sentido => passagem.dadosSentido;
}

/// Velocidade média usada na estimativa, em metros por minuto.
/// Ônibus urbano: 15 km/h; VLT: ~16 km/h; BRT: 24 km/h; Metrô: ~35 km/h.
double velocidadeMedia(Linha l) => switch (l.tipo) {
  TipoLinha.metro => 580,
  TipoLinha.brt => 400,
  TipoLinha.vlt => 270,
  TipoLinha.onibus => 250,
};

/// Distância máxima entre o ônibus e o traçado para considerar que ele está no
/// percurso deste sentido.
const _toleranciaTracado = 80.0;

/// Calcula as próximas chegadas de cada linha que passa na parada.
///
/// Ao vivo: projeta cada ônibus da linha sobre o traçado do sentido, mede quantos
/// metros faltam até a parada e divide pela velocidade média. Sem ônibus ao vivo:
/// usa o intervalo da tabela (Rio). Sem tabela: "sem horário" (Niterói).
List<Chegada> calcularChegadas(
  List<Passagem> passagens,
  List<Veiculo> Function(Linha) veiculosDaLinha,
  DateTime agora,
) {
  final saida = <Chegada>[];
  for (final p in passagens) {
    final sentido = p.dadosSentido;
    final posParada = sentido.posicaoParadas[p.ordem];
    final minutos = <int>[];
    for (final v in veiculosDaLinha(p.linha)) {
      // Niterói informa o sentido ("Ida"/"Volta"); quando houver, precisa bater.
      if (p.linha.cidade == Cidade.niteroi &&
          v.sentido != null &&
          !sentido.destino.toLowerCase().startsWith(v.sentido!.toLowerCase())) {
        continue;
      }
      final proj = sentido.medidor.projetar(v.posicao);
      if (proj.distancia > _toleranciaTracado) continue;
      final falta = posParada - proj.posicao;
      if (falta < -30) continue; // já passou da parada
      minutos.add(
        (falta.clamp(0, double.infinity) / velocidadeMedia(p.linha)).ceil(),
      );
    }
    minutos.sort();
    if (minutos.isNotEmpty) {
      saida.add(
        Chegada(
          passagem: p,
          confianca: Confianca.aoVivo,
          minutos: minutos.take(2).toList(),
        ),
      );
    } else if (sentido.janelaAgora(agora) case final j?) {
      saida.add(
        Chegada(
          passagem: p,
          confianca: Confianca.tabela,
          intervalo: j.intervalo,
        ),
      );
    } else {
      saida.add(Chegada(passagem: p, confianca: Confianca.semHorario));
    }
  }
  saida.sort((a, b) {
    final c = a.confianca.index.compareTo(b.confianca.index);
    if (c != 0) return c;
    if (a.confianca == Confianca.aoVivo) {
      return a.minutos.first.compareTo(b.minutos.first);
    }
    if (a.confianca == Confianca.tabela) {
      return a.intervalo!.compareTo(b.intervalo!);
    }
    return a.linha.numero.compareTo(b.linha.numero);
  });
  return saida;
}
