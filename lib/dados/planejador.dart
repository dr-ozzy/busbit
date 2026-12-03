import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'barcas.dart';
import 'chegadas.dart';
import 'linha.dart';
import 'nitbike.dart';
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

  /// Incluir bicicletas NitBike nas opções de viagem (desative em dias de chuva).
  bool usarNitBike = true;

  /// Metros por minuto a pé (4,5 km/h; ritmo lento: metade).
  double get velocidadeCaminhada => ritmoLento ? 37.5 : 75;

  Future<void> _carregar() async {
    try {
      final p = await SharedPreferences.getInstance();
      maxCaminhadaMin = p.getInt('viagem_max_caminhada') ?? maxCaminhadaMin;
      ritmoLento = p.getBool('viagem_ritmo_lento') ?? ritmoLento;
      usarNitBike = p.getBool('viagem_usar_nitbike') ?? usarNitBike;
      notifyListeners();
    } catch (e) {
      debugPrint('BusBit preferências: $e');
    }
  }

  Future<void> definir({int? maxMinutos, bool? lento, bool? nitBike}) async {
    if (maxMinutos != null) maxCaminhadaMin = maxMinutos;
    if (lento != null) ritmoLento = lento;
    if (nitBike != null) usarNitBike = nitBike;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('viagem_max_caminhada', maxCaminhadaMin);
    await p.setBool('viagem_ritmo_lento', ritmoLento);
    await p.setBool('viagem_usar_nitbike', usarNitBike);
  }
}

/// Um trecho motorizado, aquaviário ou de bicicleta de uma viagem (ônibus, BRT,
/// metrô, VLT, barca ou NitBike).
class TrechoViagem {
  const TrechoViagem({
    this.passagem,
    this.ordemDesembarque,
    this.viagemMin = 0,
    this.espera,
    this.barca,
    this.barcaSaiDeA = true,
    this.saidaBarca,
    this.nitBikeOrigem,
    this.nitBikeDestino,
  });

  final Passagem? passagem;
  final int? ordemDesembarque;
  final int viagemMin;
  final Chegada? espera;
  final LinhaBarca? barca;
  final bool barcaSaiDeA;
  final SaidaBarca? saidaBarca;
  final EstacaoNitBike? nitBikeOrigem;
  final EstacaoNitBike? nitBikeDestino;

  bool get porBarca => barca != null;
  bool get porNitBike => nitBikeOrigem != null && nitBikeDestino != null;
  Linha? get linha => passagem?.linha;
  Sentido? get sentido => passagem?.dadosSentido;

  Parada get embarque => porNitBike
      ? Parada(
          id: 'nitbike-${nitBikeOrigem!.numero}',
          nome: 'NitBike ${nitBikeOrigem!.nome}',
          posicao: nitBikeOrigem!.posicao,
        )
      : barca != null
      ? Parada(
          id: 'barca-${barca!.origem(barcaSaiDeA).id}',
          nome: barca!.origem(barcaSaiDeA).nome,
          posicao: barca!.origem(barcaSaiDeA).posicao,
        )
      : sentido!.paradas[passagem!.ordem];

  Parada get desembarque => porNitBike
      ? Parada(
          id: 'nitbike-${nitBikeDestino!.numero}',
          nome: 'NitBike ${nitBikeDestino!.nome}',
          posicao: nitBikeDestino!.posicao,
        )
      : barca != null
      ? Parada(
          id: 'barca-${barca!.destino(barcaSaiDeA).id}',
          nome: barca!.destino(barcaSaiDeA).nome,
          posicao: barca!.destino(barcaSaiDeA).posicao,
        )
      : sentido!.paradas[ordemDesembarque!];

  int get pontos =>
      ordemDesembarque == null ? 0 : ordemDesembarque! - passagem!.ordem;

  Tarifa? get tarifa => barca?.tarifa ?? linha?.tarifa;

  int? esperaEm(DateTime agora, int chegadaNaParadaMin) {
    if (porNitBike) return 0;
    if (barca != null) {
      final s = saidaBarca;
      if (s == null) return null;
      return math.max(0, minutosAte(s, agora) - chegadaNaParadaMin);
    }
    final e = espera;
    if (e == null) return null;
    return switch (e.confianca) {
      Confianca.aoVivo => math.max(0, e.minutos.first - chegadaNaParadaMin),
      Confianca.tabela => (e.intervalo! / 2).ceil(),
      Confianca.semHorario => null,
    };
  }

  List<LatLng> pontosTrajeto() {
    if (porNitBike) {
      return [nitBikeOrigem!.posicao, nitBikeDestino!.posicao];
    }
    if (barca != null) {
      return [
        barca!.origem(barcaSaiDeA).posicao,
        barca!.destino(barcaSaiDeA).posicao,
      ];
    }
    final s = sentido;
    if (s == null) return const [];
    final ini = s.posicaoParadas[passagem!.ordem];
    final fim = s.posicaoParadas[ordemDesembarque!];
    final pts = <LatLng>[embarque.posicao];
    for (final p in s.tracado) {
      final pos = s.medidor.projetar(p).posicao;
      if (pos > ini && pos < fim) pts.add(p);
    }
    pts.add(desembarque.posicao);
    return pts;
  }
}

/// Uma opção de trajeto: a pé, viagem direta ou viagem com baldeações.
class OpcaoViagem {
  OpcaoViagem({
    required this.origem,
    required this.destino,
    required this.caminhadaInicialMin,
    Passagem? passagem,
    int? ordemDesembarque,
    this.caminhadaFinalMin = 0,
    int viagemMin = 0,
    Chegada? espera,
    LinhaBarca? barca,
    bool barcaSaiDeA = true,
    SaidaBarca? saidaBarca,
    List<TrechoViagem>? trechos,
    this.caminhadasEntreMin = const [],
    DateTime? referenciaAgora,
  }) : trechos =
           trechos ??
           [
             if (passagem != null || barca != null)
               TrechoViagem(
                 passagem: passagem,
                 ordemDesembarque: ordemDesembarque,
                 viagemMin: viagemMin,
                 espera: espera,
                 barca: barca,
                 barcaSaiDeA: barcaSaiDeA,
                 saidaBarca: saidaBarca,
               ),
           ],
       _agora = referenciaAgora;

  final LatLng origem;
  final LatLng destino;
  final int caminhadaInicialMin;
  final int caminhadaFinalMin;
  final List<TrechoViagem> trechos;

  /// Caminhada (em minutos) entre o trecho `i` e o trecho `i + 1`.
  final List<int> caminhadasEntreMin;
  final DateTime? _agora;

  bool get aPe => trechos.isEmpty;
  bool get temTroca => trechos.length > 1;
  bool get porBarca => trechos.length == 1 && trechos.first.porBarca;
  bool get porNitBike => trechos.length == 1 && trechos.first.porNitBike;

  TrechoViagem? get _primeiro => trechos.isEmpty ? null : trechos.first;
  Passagem? get passagem => _primeiro?.passagem;
  int? get ordemDesembarque => _primeiro?.ordemDesembarque;
  Linha? get linha => _primeiro?.linha;
  Sentido? get sentido => _primeiro?.sentido;
  Chegada? get espera => _primeiro?.espera;
  LinhaBarca? get barca => _primeiro?.barca;
  bool get barcaSaiDeA => _primeiro?.barcaSaiDeA ?? true;
  SaidaBarca? get saidaBarca => _primeiro?.saidaBarca;

  Parada? get embarque => _primeiro?.embarque;
  Parada? get desembarque => trechos.isEmpty ? null : trechos.last.desembarque;
  int get pontos => trechos.fold(0, (s, t) => s + t.pontos);
  int get viagemMin => trechos.fold(0, (s, t) => s + t.viagemMin);
  int get caminhadaEntreTotalMin =>
      caminhadasEntreMin.fold(0, (s, m) => s + m);

  int? get esperaMin {
    if (aPe) return 0;
    final agora = _agora ?? DateTime.now();
    var tempo = caminhadaInicialMin;
    var somaEspera = 0;
    var algumaConhecida = false;
    for (var i = 0; i < trechos.length; i++) {
      final e = trechos[i].esperaEm(agora, tempo);
      if (e != null) {
        algumaConhecida = true;
        somaEspera += e;
        tempo += e;
      }
      tempo += trechos[i].viagemMin;
      if (i < caminhadasEntreMin.length) tempo += caminhadasEntreMin[i];
    }
    return algumaConhecida ? somaEspera : null;
  }

  /// Tempo total estimado. Sem informação de espera, soma caminhadas e viagem.
  int get totalMin =>
      caminhadaInicialMin +
      (esperaMin ?? 0) +
      viagemMin +
      caminhadaEntreTotalMin +
      caminhadaFinalMin;

  /// Trecho do primeiro ônibus/metrô/VLT, para manter compatibilidade com os testes.
  List<LatLng> trechoOnibus() =>
      trechos.isEmpty ? const [] : trechos.first.pontosTrajeto();
}

const _distancia = Distance();

/// Fator para transformar distância em linha reta em distância a pé pelas ruas.
const fatorRuas = 1.3;

int minutosAPe(LatLng a, LatLng b, double metrosPorMinuto) =>
    (_distancia.as(LengthUnit.Meter, a, b) * fatorRuas / metrosPorMinuto)
        .ceil();

int minutosDeBicicleta(LatLng a, LatLng b) =>
    (_distancia.as(LengthUnit.Meter, a, b) * fatorRuas / 200.0).ceil().clamp(
      1,
      999,
    );

int _tempoTrecho(Passagem p, int ordemDesembarque) {
  final metros =
      p.dadosSentido.posicaoParadas[ordemDesembarque] -
      p.dadosSentido.posicaoParadas[p.ordem];
  return (metros / velocidadeMedia(p.linha)).ceil();
}

TrechoViagem _criarTrecho(
  Passagem passagem,
  int ordemDesembarque,
  List<Veiculo> Function(Linha) veiculosDaLinha,
  DateTime quando, {
  required bool usarAoVivo,
}) {
  final viagem = _tempoTrecho(passagem, ordemDesembarque);
  Chegada espera;
  if (usarAoVivo) {
    espera = calcularChegadas([passagem], veiculosDaLinha, quando).first;
  } else {
    final j = passagem.dadosSentido.janelaAgora(quando);
    espera = j != null
        ? Chegada(
            passagem: passagem,
            confianca: Confianca.tabela,
            intervalo: j.intervalo,
          )
        : Chegada(passagem: passagem, confianca: Confianca.semHorario);
  }
  return TrechoViagem(
    passagem: passagem,
    ordemDesembarque: ordemDesembarque,
    viagemMin: viagem,
    espera: espera,
  );
}

/// Calcula opções de trajeto: a pé, direto (ônibus, BRT, metrô, VLT ou barca),
/// com 1 baldeação (entre linhas) e travessias combinando ônibus/metrô/VLT + barca.
List<OpcaoViagem> planejarViagem({
  required LatLng origem,
  required LatLng destino,
  required Map<String, IndiceParada> paradas,
  required List<Veiculo> Function(Linha) veiculosDaLinha,
  required PreferenciasViagem preferencias,
  List<EstacaoNitBike> nitBike = const [],
  DateTime? agora,
  int maxOpcoes = 10,
}) {
  final quando = agora ?? DateTime.now();
  final vel = preferencias.velocidadeCaminhada;
  final maxMin = preferencias.maxCaminhadaMin;
  final bikes = preferencias.usarNitBike ? nitBike : const <EstacaoNitBike>[];

  final pertoOrigem = <(IndiceParada, int)>[];
  final pertoDestino = <String, int>{};
  for (final p in paradas.values) {
    final aOrigem = minutosAPe(origem, p.parada.posicao, vel);
    if (aOrigem <= maxMin) pertoOrigem.add((p, aOrigem));
    final aDestino = minutosAPe(p.parada.posicao, destino, vel);
    if (aDestino <= maxMin) pertoDestino[p.parada.id] = aDestino;
  }

  // 1. Diretas (1 linha).
  final diretas = <String, OpcaoViagem>{};
  for (final (indice, caminhada1) in pertoOrigem) {
    for (final passagem in indice.passagens) {
      final s = passagem.dadosSentido;
      for (var j = passagem.ordem + 1; j < s.paradas.length; j++) {
        final caminhada2 = pertoDestino[s.paradas[j].id];
        if (caminhada2 == null) continue;
        final metros = s.posicaoParadas[j] - s.posicaoParadas[passagem.ordem];
        if (metros <= 0) continue;
        final viagem = (metros / velocidadeMedia(passagem.linha)).ceil();
        final opcao = OpcaoViagem(
          origem: origem,
          destino: destino,
          caminhadaInicialMin: caminhada1,
          caminhadaFinalMin: caminhada2,
          viagemMin: viagem,
          passagem: passagem,
          ordemDesembarque: j,
          referenciaAgora: quando,
        );
        final chave = '${passagem.linha.id}|${passagem.sentido}';
        final atual = diretas[chave];
        if (atual == null || opcao.totalMin < atual.totalMin) {
          diretas[chave] = opcao;
        }
      }
    }
  }

  final candidatos = <OpcaoViagem>[
    for (final o in diretas.values)
      OpcaoViagem(
        origem: o.origem,
        destino: o.destino,
        caminhadaInicialMin: o.caminhadaInicialMin,
        caminhadaFinalMin: o.caminhadaFinalMin,
        trechos: [
          _criarTrecho(
            o.passagem!,
            o.ordemDesembarque!,
            veiculosDaLinha,
            quando,
            usarAoVivo: true,
          ),
        ],
        referenciaAgora: quando,
      ),
  ];

  // 2. Barcas diretas e combinadas (até 3 trechos: ex. ônibus/NitBike + barca + metrô/ônibus).
  _adicionarOpcoesBarca(
    candidatos: candidatos,
    origem: origem,
    destino: destino,
    pertoOrigem: pertoOrigem,
    pertoDestino: pertoDestino,
    paradas: paradas,
    nitBike: bikes,
    veiculosDaLinha: veiculosDaLinha,
    quando: quando,
    vel: vel,
    maxMin: maxMin,
  );

  // 3. Baldeações em terra (2 trechos: ônibus/metrô/VLT + ônibus/metrô/VLT).
  _adicionarBaldeacoesDuplas(
    candidatos: candidatos,
    origem: origem,
    destino: destino,
    pertoOrigem: pertoOrigem,
    pertoDestino: pertoDestino,
    paradas: paradas,
    veiculosDaLinha: veiculosDaLinha,
    quando: quando,
    vel: vel,
    maxMin: maxMin,
  );

  // 4. NitBike (direto ou combinado com ônibus), quando ativado.
  final aPe = minutosAPe(origem, destino, vel);
  if (bikes.isNotEmpty) {
    _adicionarOpcoesNitBike(
      candidatos: candidatos,
      origem: origem,
      destino: destino,
      pertoOrigem: pertoOrigem,
      pertoDestino: pertoDestino,
      paradas: paradas,
      nitBike: bikes,
      veiculosDaLinha: veiculosDaLinha,
      quando: quando,
      vel: vel,
      maxMin: maxMin,
      aPeTotal: aPe,
    );
  }

  // 5. A pé (quando razoável).
  if (aPe <= maxMin * 2) {
    candidatos.add(
      OpcaoViagem(
        origem: origem,
        destino: destino,
        caminhadaInicialMin: aPe,
        referenciaAgora: quando,
      ),
    );
  }

  // Linhas diretas têm leve prioridade sobre baldeações de mesmo tempo;
  // opções sem horário vão para o fim.
  int chaveOrdem(OpcaoViagem o) {
    final base = o.totalMin + (o.trechos.length - 1) * 4;
    if (!o.aPe && o.esperaMin == null) return 100000 + base;
    return base;
  }

  candidatos.sort((a, b) => chaveOrdem(a).compareTo(chaveOrdem(b)));

  // Evita repetir combinações idênticas de linhas.
  final vistos = <String>{};
  final saida = <OpcaoViagem>[];
  for (final o in candidatos) {
    final assinatura = o.aPe
        ? 'ape'
        : o.trechos
              .map(
                (t) => t.porNitBike
                    ? 'nb:${t.nitBikeOrigem!.numero}->${t.nitBikeDestino!.numero}'
                    : t.porBarca
                    ? 'b:${t.barca!.id}:${t.barcaSaiDeA}'
                    : 'l:${t.linha!.id}:${t.passagem!.sentido}',
              )
              .join('->');
    if (!vistos.add(assinatura)) continue;
    saida.add(o);
    if (saida.length >= maxOpcoes) break;
  }
  return saida;
}

void _adicionarOpcoesBarca({
  required List<OpcaoViagem> candidatos,
  required LatLng origem,
  required LatLng destino,
  required List<(IndiceParada, int)> pertoOrigem,
  required Map<String, int> pertoDestino,
  required Map<String, IndiceParada> paradas,
  required List<EstacaoNitBike> nitBike,
  required List<Veiculo> Function(Linha) veiculosDaLinha,
  required DateTime quando,
  required double vel,
  required int maxMin,
}) {
  // Índice espacial rápido só para estações de barca (distâncias até ~1 km).
  final paradasLista = paradas.values.toList();

  for (final l in linhasBarca) {
    for (final deA in const [true, false]) {
      final estA = l.origem(deA);
      final estB = l.destino(deA);
      final idaAPe = minutosAPe(origem, estA.posicao, vel);
      final voltaAPe = minutosAPe(estB.posicao, destino, vel);

      // Caminhos até estA: a pé ou top 3 linhas saindo de pertoOrigem.
      final preOpcoes =
          <({TrechoViagem? trecho, int walkIni, int walkEstA, int tempoEstA})>[
            if (idaAPe <= maxMin)
              (trecho: null, walkIni: idaAPe, walkEstA: 0, tempoEstA: idaAPe),
          ];

      if (idaAPe > maxMin) {
        final pertoEstA = <String, int>{};
        for (final p in paradasLista) {
          final w = minutosAPe(p.parada.posicao, estA.posicao, vel);
          if (w <= maxMin) pertoEstA[p.parada.id] = w;
        }
        final melhoresPre =
            <
              String,
              ({TrechoViagem trecho, int walkIni, int walkEstA, int tempoEstA})
            >{};
        for (final (indice, wIni) in pertoOrigem) {
          for (final pass in indice.passagens) {
            final s = pass.dadosSentido;
            for (var j = pass.ordem + 1; j < s.paradas.length; j++) {
              final wEstA = pertoEstA[s.paradas[j].id];
              if (wEstA == null) continue;
              final metros =
                  s.posicaoParadas[j] - s.posicaoParadas[pass.ordem];
              if (metros <= 0) continue;
              final t = _criarTrecho(
                pass,
                j,
                veiculosDaLinha,
                quando,
                usarAoVivo: true,
              );
              final esp = t.esperaEm(quando, wIni) ?? 12;
              final totalA = wIni + esp + t.viagemMin + wEstA;
              final k = '${pass.linha.id}|${pass.sentido}';
              final cur = melhoresPre[k];
              if (cur == null || totalA < cur.tempoEstA) {
                melhoresPre[k] = (
                  trecho: t,
                  walkIni: wIni,
                  walkEstA: wEstA,
                  tempoEstA: totalA,
                );
              }
            }
          }
        }
        final listaPre = melhoresPre.values.toList()
          ..sort((a, b) => a.tempoEstA.compareTo(b.tempoEstA));
        for (final p in listaPre.take(3)) {
          preOpcoes.add((
            trecho: p.trecho,
            walkIni: p.walkIni,
            walkEstA: p.walkEstA,
            tempoEstA: p.tempoEstA,
          ));
        }
        if (nitBike.isNotEmpty) {
          final bikePre = _melhorNitBikeEntre(
            origem,
            estA.posicao,
            nitBike,
            vel,
            maxMin,
          );
          if (bikePre != null) {
            preOpcoes.add((
              trecho: bikePre.trecho,
              walkIni: bikePre.walkIni,
              walkEstA: bikePre.walkFim,
              tempoEstA: bikePre.totalMin,
            ));
          }
        }
      }

      if (preOpcoes.isEmpty) continue;

      // Caminhos saindo de estB até destino: a pé ou top 5 linhas (priorizando metrô/VLT/ônibus).
      final postOpcoes =
          <({TrechoViagem? trecho, int walkEstB, int walkFim, int custoTempo})>[
            if (voltaAPe <= maxMin)
              (
                trecho: null,
                walkEstB: 0,
                walkFim: voltaAPe,
                custoTempo: voltaAPe,
              ),
          ];

      if (voltaAPe > maxMin) {
        final melhoresPost =
            <
              String,
              ({
                Passagem pass,
                int ordemDes,
                int walkEstB,
                int walkFim,
                int custoTempo,
              })
            >{};
        for (final p in paradasLista) {
          final wEstB = minutosAPe(estB.posicao, p.parada.posicao, vel);
          if (wEstB > maxMin) continue;
          for (final pass in p.passagens) {
            final s = pass.dadosSentido;
            for (var j = pass.ordem + 1; j < s.paradas.length; j++) {
              final wFim = pertoDestino[s.paradas[j].id];
              if (wFim == null) continue;
              final metros =
                  s.posicaoParadas[j] - s.posicaoParadas[pass.ordem];
              if (metros <= 0) continue;
              final viagem = (metros / velocidadeMedia(pass.linha)).ceil();
              final jTab = s.janelaAgora(quando);
              final esp = jTab != null ? (jTab.intervalo / 2).ceil() : 12;
              final custo = wEstB + esp + viagem + wFim;
              final k = '${pass.linha.id}|${pass.sentido}';
              final cur = melhoresPost[k];
              if (cur == null || custo < cur.custoTempo) {
                melhoresPost[k] = (
                  pass: pass,
                  ordemDes: j,
                  walkEstB: wEstB,
                  walkFim: wFim,
                  custoTempo: custo,
                );
              }
            }
          }
        }
        final listaPost = melhoresPost.values.toList()
          ..sort((a, b) => a.custoTempo.compareTo(b.custoTempo));
        for (final p in listaPost.take(5)) {
          final t = _criarTrecho(
            p.pass,
            p.ordemDes,
            veiculosDaLinha,
            quando,
            usarAoVivo: false,
          );
          postOpcoes.add((
            trecho: t,
            walkEstB: p.walkEstB,
            walkFim: p.walkFim,
            custoTempo: p.custoTempo,
          ));
        }
        if (nitBike.isNotEmpty) {
          final bikePost = _melhorNitBikeEntre(
            estB.posicao,
            destino,
            nitBike,
            vel,
            maxMin,
          );
          if (bikePost != null) {
            postOpcoes.add((
              trecho: bikePost.trecho,
              walkEstB: bikePost.walkIni,
              walkFim: bikePost.walkFim,
              custoTempo: bikePost.totalMin,
            ));
          }
        }
      }

      if (postOpcoes.isEmpty) continue;

      for (final pre in preOpcoes) {
        final saida = l
            .proximas(deA, quando, quantas: 30)
            .where((s) => minutosAte(s, quando) >= pre.tempoEstA)
            .firstOrNull;
        if (pre.trecho != null && saida == null) continue;
        final trechoBarca = TrechoViagem(
          barca: l,
          barcaSaiDeA: deA,
          saidaBarca: saida,
          viagemMin: l.travessiaMin,
        );
        for (final post in postOpcoes) {
          final trechos = <TrechoViagem>[
            ?pre.trecho,
            trechoBarca,
            ?post.trecho,
          ];
          final entre = <int>[
            if (pre.trecho != null) pre.walkEstA,
            if (post.trecho != null) post.walkEstB,
          ];
          final wIni = pre.walkIni;
          final wFim = post.trecho == null ? voltaAPe : post.walkFim;
          candidatos.add(
            OpcaoViagem(
              origem: origem,
              destino: destino,
              caminhadaInicialMin: wIni,
              caminhadaFinalMin: wFim,
              trechos: trechos,
              caminhadasEntreMin: entre,
              referenciaAgora: quando,
            ),
          );
        }
      }
    }
  }
}

typedef _PernaChegada = ({
  Passagem pass,
  int ordemDes,
  int walkIni,
  int tempoAteAqui,
});
typedef _PernaSaida = ({
  Passagem pass,
  int ordemDes,
  int walkFim,
  int tempoAteFim,
});

void _adicionarBaldeacoesDuplas({
  required List<OpcaoViagem> candidatos,
  required LatLng origem,
  required LatLng destino,
  required List<(IndiceParada, int)> pertoOrigem,
  required Map<String, int> pertoDestino,
  required Map<String, IndiceParada> paradas,
  required List<Veiculo> Function(Linha) veiculosDaLinha,
  required DateTime quando,
  required double vel,
  required int maxMin,
}) {
  if (pertoOrigem.isEmpty || pertoDestino.isEmpty) return;

  const escala = 300.0;
  const maxTrocaMetros = 400.0;
  int celula(int gx, int gy) => (gx & 0xFFFF) | ((gy & 0xFFFF) << 16);

  // 1. Pernas alcançáveis a partir da origem.
  final melhoresOrigem = <String, (Passagem, int)>{};
  for (final (indice, wIni) in pertoOrigem) {
    for (final p in indice.passagens) {
      final k = '${p.linha.id}|${p.sentido}';
      final cur = melhoresOrigem[k];
      if (cur == null || p.ordem < cur.$1.ordem) {
        melhoresOrigem[k] = (p, wIni);
      }
    }
  }

  final saidasDeOrigem = <_PernaChegada>[];
  for (final (pass, wIni) in melhoresOrigem.values) {
    final s = pass.dadosSentido;
    final jTab = s.janelaAgora(quando);
    final esp = jTab != null ? (jTab.intervalo / 2).ceil() : 10;
    for (var j = pass.ordem + 1; j < s.paradas.length; j++) {
      final tMin = _tempoTrecho(pass, j);
      saidasDeOrigem.add((
        pass: pass,
        ordemDes: j,
        walkIni: wIni,
        tempoAteAqui: wIni + esp + tMin,
      ));
    }
  }

  // 2. Pernas que chegam perto do destino (indexadas em grade espacial).
  final melhoresDestino = <String, (Passagem, int)>{};
  for (final entry in pertoDestino.entries) {
    final indice = paradas[entry.key];
    if (indice == null) continue;
    for (final p in indice.passagens) {
      final k = '${p.linha.id}|${p.sentido}';
      final cur = melhoresDestino[k];
      if (cur == null || p.ordem > cur.$1.ordem) {
        melhoresDestino[k] = (p, entry.value);
      }
    }
  }

  final gradeDestino = <int, List<_PernaSaida>>{};
  for (final (passFim, wFim) in melhoresDestino.values) {
    final s = passFim.dadosSentido;
    final jTab = s.janelaAgora(quando);
    final esp = jTab != null ? (jTab.intervalo / 2).ceil() : 10;
    for (var i = 0; i < passFim.ordem; i++) {
      final pEmbarque = Passagem(passFim.linha, passFim.sentido, i);
      final tMin = _tempoTrecho(pEmbarque, passFim.ordem);
      final pos = s.paradas[i].posicao;
      final c = celula((pos.latitude * escala).floor(), (pos.longitude * escala).floor());
      gradeDestino.putIfAbsent(c, () => []).add((
        pass: pEmbarque,
        ordemDes: passFim.ordem,
        walkFim: wFim,
        tempoAteFim: esp + tMin + wFim,
      ));
    }
  }

  // 3. Conecta pontos de troca próximos (<= 400 m) mantendo a melhor por par de linhas.
  final melhoresPares =
      <String, ({_PernaChegada a, _PernaSaida b, int walkEntre, int estimativa})>{};
  for (final a in saidasDeOrigem) {
    final posA = a.pass.dadosSentido.paradas[a.ordemDes].posicao;
    final gx = (posA.latitude * escala).floor();
    final gy = (posA.longitude * escala).floor();
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        final listaB = gradeDestino[celula(gx + dx, gy + dy)];
        if (listaB == null) continue;
        for (final b in listaB) {
          if (a.pass.linha.id == b.pass.linha.id) continue;
          final posB = b.pass.dadosSentido.paradas[b.pass.ordem].posicao;
          final distM = _distancia.as(LengthUnit.Meter, posA, posB);
          if (distM > maxTrocaMetros) continue;
          final walkEntre = distM < 25 ? 0 : minutosAPe(posA, posB, vel);
          if (walkEntre > maxMin) continue;
          final total = a.tempoAteAqui + walkEntre + b.tempoAteFim;
          final chave =
              '${a.pass.linha.id}|${a.pass.sentido}->${b.pass.linha.id}|${b.pass.sentido}';
          final cur = melhoresPares[chave];
          if (cur == null || total < cur.estimativa) {
            melhoresPares[chave] = (
              a: a,
              b: b,
              walkEntre: walkEntre,
              estimativa: total,
            );
          }
        }
      }
    }
  }

  final top = melhoresPares.values.toList()
    ..sort((x, y) => x.estimativa.compareTo(y.estimativa));
  for (final par in top.take(10)) {
    final t1 = _criarTrecho(
      par.a.pass,
      par.a.ordemDes,
      veiculosDaLinha,
      quando,
      usarAoVivo: true,
    );
    final t2 = _criarTrecho(
      par.b.pass,
      par.b.ordemDes,
      veiculosDaLinha,
      quando,
      usarAoVivo: false,
    );
    candidatos.add(
      OpcaoViagem(
        origem: origem,
        destino: destino,
        caminhadaInicialMin: par.a.walkIni,
        caminhadaFinalMin: par.b.walkFim,
        trechos: [t1, t2],
        caminhadasEntreMin: [par.walkEntre],
        referenciaAgora: quando,
      ),
    );
  }
}

({TrechoViagem trecho, int walkIni, int walkFim, int totalMin})?
_melhorNitBikeEntre(
  LatLng a,
  LatLng b,
  List<EstacaoNitBike> nitBike,
  double vel,
  int maxMin,
) {
  final pertoA = <(EstacaoNitBike, int)>[];
  final pertoB = <(EstacaoNitBike, int)>[];
  for (final e in nitBike) {
    if (e.bicicletas > 0) {
      final wA = minutosAPe(a, e.posicao, vel);
      if (wA <= maxMin) pertoA.add((e, wA));
    }
    if (e.vagas > 0) {
      final wB = minutosAPe(e.posicao, b, vel);
      if (wB <= maxMin) pertoB.add((e, wB));
    }
  }
  if (pertoA.isEmpty || pertoB.isEmpty) return null;

  ({TrechoViagem trecho, int walkIni, int walkFim, int totalMin})? melhor;
  for (final (ea, wA) in pertoA) {
    for (final (eb, wB) in pertoB) {
      if (ea.numero == eb.numero) continue;
      final bikeMin = minutosDeBicicleta(ea.posicao, eb.posicao);
      final total = wA + bikeMin + wB;
      if (melhor == null || total < melhor.totalMin) {
        melhor = (
          trecho: TrechoViagem(
            nitBikeOrigem: ea,
            nitBikeDestino: eb,
            viagemMin: bikeMin,
          ),
          walkIni: wA,
          walkFim: wB,
          totalMin: total,
        );
      }
    }
  }
  return melhor;
}

void _adicionarOpcoesNitBike({
  required List<OpcaoViagem> candidatos,
  required LatLng origem,
  required LatLng destino,
  required List<(IndiceParada, int)> pertoOrigem,
  required Map<String, int> pertoDestino,
  required Map<String, IndiceParada> paradas,
  required List<EstacaoNitBike> nitBike,
  required List<Veiculo> Function(Linha) veiculosDaLinha,
  required DateTime quando,
  required double vel,
  required int maxMin,
  required int aPeTotal,
}) {
  // 1. NitBike direto.
  final direto = _melhorNitBikeEntre(origem, destino, nitBike, vel, maxMin);
  if (direto != null && direto.totalMin < aPeTotal) {
    candidatos.add(
      OpcaoViagem(
        origem: origem,
        destino: destino,
        caminhadaInicialMin: direto.walkIni,
        caminhadaFinalMin: direto.walkFim,
        trechos: [direto.trecho],
        referenciaAgora: quando,
      ),
    );
  }

  // 2. NitBike até parada de ônibus (última milha inicial) ou ônibus + NitBike.
  final estComBike = [
    for (final e in nitBike)
      if (e.bicicletas > 0) (e, minutosAPe(origem, e.posicao, vel)),
  ].where((x) => x.$2 <= maxMin).toList();
  final estComVaga = [
    for (final e in nitBike)
      if (e.vagas > 0) (e, minutosAPe(e.posicao, destino, vel)),
  ].where((x) => x.$2 <= maxMin).toList();
  if (estComBike.isEmpty && estComVaga.isEmpty) return;

  final paradasLista = paradas.values.toList();

  // NitBike + Ônibus
  if (estComBike.isNotEmpty && pertoDestino.isNotEmpty) {
    final estDestinoBike = [
      for (final e in nitBike)
        if (e.vagas > 0) e,
    ];
    ({
      TrechoViagem tBike,
      Passagem pass,
      int ordemDes,
      int walkIni,
      int walkEntre,
      int walkFim,
      int total,
    })?
    melhorNB;
    for (final p in paradasLista) {
      if (p.passagens.every((x) => x.linha.cidade != Cidade.niteroi)) continue;
      for (final eb in estDestinoBike) {
        final walkEntre = minutosAPe(eb.posicao, p.parada.posicao, vel);
        if (walkEntre > 5) continue;
        for (final (ea, wIni) in estComBike) {
          if (ea.numero == eb.numero) continue;
          final bikeMin = minutosDeBicicleta(ea.posicao, eb.posicao);
          for (final pass in p.passagens) {
            if (pass.linha.cidade != Cidade.niteroi) continue;
            final s = pass.dadosSentido;
            for (var j = pass.ordem + 1; j < s.paradas.length; j++) {
              final wFim = pertoDestino[s.paradas[j].id];
              if (wFim == null) continue;
              final busMin = _tempoTrecho(pass, j);
              final total = wIni + bikeMin + walkEntre + 10 + busMin + wFim;
              if (melhorNB == null || total < melhorNB.total) {
                melhorNB = (
                  tBike: TrechoViagem(
                    nitBikeOrigem: ea,
                    nitBikeDestino: eb,
                    viagemMin: bikeMin,
                  ),
                  pass: pass,
                  ordemDes: j,
                  walkIni: wIni,
                  walkEntre: walkEntre,
                  walkFim: wFim,
                  total: total,
                );
              }
            }
          }
        }
      }
    }
    if (melhorNB != null) {
      final tBus = _criarTrecho(
        melhorNB.pass,
        melhorNB.ordemDes,
        veiculosDaLinha,
        quando,
        usarAoVivo: false,
      );
      candidatos.add(
        OpcaoViagem(
          origem: origem,
          destino: destino,
          caminhadaInicialMin: melhorNB.walkIni,
          caminhadaFinalMin: melhorNB.walkFim,
          trechos: [melhorNB.tBike, tBus],
          caminhadasEntreMin: [melhorNB.walkEntre],
          referenciaAgora: quando,
        ),
      );
    }
  }

  // Ônibus + NitBike
  if (estComVaga.isNotEmpty && pertoOrigem.isNotEmpty) {
    final estOrigemBike = [
      for (final e in nitBike)
        if (e.bicicletas > 0) e,
    ];
    ({
      Passagem pass,
      int ordemDes,
      TrechoViagem tBike,
      int walkIni,
      int walkEntre,
      int walkFim,
      int total,
    })?
    melhorBN;
    for (final (indice, wIni) in pertoOrigem) {
      for (final pass in indice.passagens) {
        if (pass.linha.cidade != Cidade.niteroi) continue;
        final s = pass.dadosSentido;
        for (var j = pass.ordem + 1; j < s.paradas.length; j++) {
          final posDes = s.paradas[j].posicao;
          for (final ea in estOrigemBike) {
            final walkEntre = minutosAPe(posDes, ea.posicao, vel);
            if (walkEntre > 5) continue;
            for (final (eb, wFim) in estComVaga) {
              if (ea.numero == eb.numero) continue;
              final bikeMin = minutosDeBicicleta(ea.posicao, eb.posicao);
              final busMin = _tempoTrecho(pass, j);
              final total = wIni + 10 + busMin + walkEntre + bikeMin + wFim;
              if (melhorBN == null || total < melhorBN.total) {
                melhorBN = (
                  pass: pass,
                  ordemDes: j,
                  tBike: TrechoViagem(
                    nitBikeOrigem: ea,
                    nitBikeDestino: eb,
                    viagemMin: bikeMin,
                  ),
                  walkIni: wIni,
                  walkEntre: walkEntre,
                  walkFim: wFim,
                  total: total,
                );
              }
            }
          }
        }
      }
    }
    if (melhorBN != null) {
      final tBus = _criarTrecho(
        melhorBN.pass,
        melhorBN.ordemDes,
        veiculosDaLinha,
        quando,
        usarAoVivo: true,
      );
      candidatos.add(
        OpcaoViagem(
          origem: origem,
          destino: destino,
          caminhadaInicialMin: melhorBN.walkIni,
          caminhadaFinalMin: melhorBN.walkFim,
          trechos: [tBus, melhorBN.tBike],
          caminhadasEntreMin: [melhorBN.walkEntre],
          referenciaAgora: quando,
        ),
      );
    }
  }
}
