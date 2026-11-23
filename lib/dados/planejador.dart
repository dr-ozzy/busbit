import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'barcas.dart';
import 'chegadas.dart';
import 'linha.dart';
import 'repositorio_linhas.dart';
import 'veiculo.dart';

/// Preferências de caminhada (ideia do estudo do Moovit, implementação própria).
class PreferenciasViagem extends ChangeNotifier {
  PreferenciasViagem._() {
    _carregar();
  }
  static final instancia = PreferenciasViagem._();

  static const opcoesMinutos = [5, 10, 15, 20];

  /// Tempo máximo de caminhada em cada trecho a pé.
  int maxCaminhadaMin = 15;

  /// Ritmo lento: dobra o tempo de cada trecho a pé.
  bool ritmoLento = false;

  /// Metros por minuto a pé (4,5 km/h; ritmo lento: metade).
  double get velocidadeCaminhada => ritmoLento ? 37.5 : 75;

  Future<void> _carregar() async {
    try {
      final p = await SharedPreferences.getInstance();
      maxCaminhadaMin = p.getInt('viagem_max_caminhada') ?? maxCaminhadaMin;
      ritmoLento = p.getBool('viagem_ritmo_lento') ?? ritmoLento;
      notifyListeners();
    } catch (e) {
      debugPrint('BusBit preferências: $e');
    }
  }

  Future<void> definir({int? maxMinutos, bool? lento}) async {
    if (maxMinutos != null) maxCaminhadaMin = maxMinutos;
    if (lento != null) ritmoLento = lento;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('viagem_max_caminhada', maxCaminhadaMin);
    await p.setBool('viagem_ritmo_lento', ritmoLento);
  }
}

/// Uma opção de trajeto: a pé até a parada, um ônibus (ou uma barca), a pé até o
/// destino. Sem [passagem] e sem [barca], a opção é ir a pé.
class OpcaoViagem {
  const OpcaoViagem({
    required this.origem,
    required this.destino,
    required this.caminhadaInicialMin,
    this.passagem,
    this.ordemDesembarque,
    this.caminhadaFinalMin = 0,
    this.viagemMin = 0,
    this.espera,
    this.barca,
    this.barcaSaiDeA = true,
    this.saidaBarca,
  });

  /// Linha de barca (quando a opção é por barca, em vez de ônibus).
  final LinhaBarca? barca;
  final bool barcaSaiDeA;

  /// Primeira saída que dá tempo de pegar depois da caminhada; nula se não há mais
  /// barcas hoje.
  final SaidaBarca? saidaBarca;

  final LatLng origem;
  final LatLng destino;
  final Passagem? passagem;
  final int? ordemDesembarque;
  final int caminhadaInicialMin;
  final int caminhadaFinalMin;
  final int viagemMin;

  /// Chegada do ônibus na parada de embarque (com o nível de confiança).
  final Chegada? espera;

  bool get aPe => passagem == null && barca == null;
  bool get porBarca => barca != null;
  Linha? get linha => passagem?.linha;
  Sentido? get sentido => passagem?.dadosSentido;
  Parada? get embarque =>
      passagem == null ? null : sentido!.paradas[passagem!.ordem];
  Parada? get desembarque =>
      ordemDesembarque == null ? null : sentido!.paradas[ordemDesembarque!];
  int get pontos =>
      ordemDesembarque == null ? 0 : ordemDesembarque! - passagem!.ordem;

  /// Minutos de espera usados na soma: ao vivo, o tempo até o ônibus chegar (mas
  /// nunca menos que a caminhada até a parada); pela tabela, metade do intervalo.
  int? get esperaMin {
    if (barca != null) {
      final s = saidaBarca;
      if (s == null) return null;
      return math.max(0, minutosAte(s, DateTime.now()) - caminhadaInicialMin);
    }
    final e = espera;
    if (e == null) return aPe ? 0 : null;
    return switch (e.confianca) {
      Confianca.aoVivo => math.max(0, e.minutos.first - caminhadaInicialMin),
      Confianca.tabela => (e.intervalo! / 2).ceil(),
      Confianca.semHorario => null,
    };
  }

  /// Tempo total estimado. Sem informação de espera, soma só caminhada e viagem.
  int get totalMin =>
      caminhadaInicialMin + (esperaMin ?? 0) + viagemMin + caminhadaFinalMin;

  /// Trecho do traçado entre o embarque e o desembarque, para desenhar no mapa.
  List<LatLng> trechoOnibus() {
    final s = sentido;
    if (s == null) return const [];
    final ini = s.posicaoParadas[passagem!.ordem];
    final fim = s.posicaoParadas[ordemDesembarque!];
    final pontos = <LatLng>[embarque!.posicao];
    for (final p in s.tracado) {
      final pos = s.medidor.projetar(p).posicao;
      if (pos > ini && pos < fim) pontos.add(p);
    }
    pontos.add(desembarque!.posicao);
    return pontos;
  }
}

const _distancia = Distance();

/// Fator para transformar distância em linha reta em distância a pé pelas ruas.
const fatorRuas = 1.3;

int minutosAPe(LatLng a, LatLng b, double metrosPorMinuto) =>
    (_distancia.as(LengthUnit.Meter, a, b) * fatorRuas / metrosPorMinuto)
        .ceil();

/// Calcula opções de trajeto com no máximo um ônibus.
///
/// 1. Paradas perto da origem e do destino: as que ficam dentro do tempo máximo de
///    caminhada.
/// 2. Para cada linha que passa numa parada perto da origem, procura, mais adiante no
///    mesmo sentido, uma parada perto do destino.
/// 3. Soma: caminhada até a parada + espera (ao vivo ou pela tabela) + viagem
///    (distância no traçado ÷ velocidade média) + caminhada até o destino.
/// 4. Fica a melhor combinação de paradas para cada linha e sentido; ordena pelo total.
List<OpcaoViagem> planejarViagem({
  required LatLng origem,
  required LatLng destino,
  required Map<String, IndiceParada> paradas,
  required List<Veiculo> Function(Linha) veiculosDaLinha,
  required PreferenciasViagem preferencias,
  DateTime? agora,
  int maxOpcoes = 8,
}) {
  final quando = agora ?? DateTime.now();
  final vel = preferencias.velocidadeCaminhada;
  final maxMin = preferencias.maxCaminhadaMin;

  final perto = <(IndiceParada, int)>[];
  final pertoDestino = <String, int>{};
  for (final p in paradas.values) {
    final aOrigem = minutosAPe(origem, p.parada.posicao, vel);
    if (aOrigem <= maxMin) perto.add((p, aOrigem));
    final aDestino = minutosAPe(p.parada.posicao, destino, vel);
    if (aDestino <= maxMin) pertoDestino[p.parada.id] = aDestino;
  }

  final melhores = <String, OpcaoViagem>{};
  for (final (indice, caminhada1) in perto) {
    for (final passagem in indice.passagens) {
      final s = passagem.dadosSentido;
      for (var j = passagem.ordem + 1; j < s.paradas.length; j++) {
        final caminhada2 = pertoDestino[s.paradas[j].id];
        if (caminhada2 == null) continue;
        final metros = s.posicaoParadas[j] - s.posicaoParadas[passagem.ordem];
        if (metros <= 0) continue;
        final opcao = OpcaoViagem(
          origem: origem,
          destino: destino,
          passagem: passagem,
          ordemDesembarque: j,
          caminhadaInicialMin: caminhada1,
          caminhadaFinalMin: caminhada2,
          viagemMin: (metros / velocidadeMedia(passagem.linha)).ceil(),
        );
        final chave = '${passagem.linha.id}|${passagem.sentido}';
        final atual = melhores[chave];
        if (atual == null || opcao.totalMin < atual.totalMin) {
          melhores[chave] = opcao;
        }
      }
    }
  }

  // A espera é calculada só para as melhores combinações (é a parte mais cara).
  final comEspera = [
    for (final o in melhores.values)
      OpcaoViagem(
        origem: o.origem,
        destino: o.destino,
        passagem: o.passagem,
        ordemDesembarque: o.ordemDesembarque,
        caminhadaInicialMin: o.caminhadaInicialMin,
        caminhadaFinalMin: o.caminhadaFinalMin,
        viagemMin: o.viagemMin,
        espera: calcularChegadas([o.passagem!], veiculosDaLinha, quando).first,
      ),
  ];

  // Barcas: a pé até uma estação, barca, a pé até o destino.
  for (final l in linhasBarca) {
    for (final deA in const [true, false]) {
      final ida = minutosAPe(origem, l.origem(deA).posicao, vel);
      final volta = minutosAPe(l.destino(deA).posicao, destino, vel);
      if (ida > maxMin || volta > maxMin) continue;
      final saida = l
          .proximas(deA, quando, quantas: 20)
          .where((s) => minutosAte(s, quando) >= ida)
          .firstOrNull;
      comEspera.add(
        OpcaoViagem(
          origem: origem,
          destino: destino,
          caminhadaInicialMin: ida,
          caminhadaFinalMin: volta,
          viagemMin: l.travessiaMin,
          barca: l,
          barcaSaiDeA: deA,
          saidaBarca: saida,
        ),
      );
    }
  }

  final aPe = minutosAPe(origem, destino, vel);
  if (aPe <= maxMin * 2) {
    comEspera.add(
      OpcaoViagem(origem: origem, destino: destino, caminhadaInicialMin: aPe),
    );
  }

  // Linhas sem nenhuma informação de horário vão para o fim da lista.
  comEspera.sort((a, b) {
    final semInfoA = a.esperaMin == null ? 1 : 0;
    final semInfoB = b.esperaMin == null ? 1 : 0;
    if (semInfoA != semInfoB) return semInfoA - semInfoB;
    return a.totalMin.compareTo(b.totalMin);
  });
  return comEspera.take(maxOpcoes).toList();
}
