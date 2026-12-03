import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/barcas.dart';
import '../dados/linha.dart';
import '../dados/localizacao.dart';
import '../dados/nitbike.dart';
import '../dados/planejador.dart';
import 'componentes_mapa.dart';
import 'tela_barcas.dart';
import 'tela_linhas.dart';
import 'tela_viagem.dart';

/// Situação calculada durante o acompanhamento da viagem.
class SituacaoViagem {
  const SituacaoViagem(
    this.texto, {
    this.pontosRestantes,
    this.descerAgora = false,
  });
  final String texto;
  final int? pontosRestantes;
  final bool descerAgora;
}

/// Compara a posição da pessoa com o trajeto e diz quantos pontos faltam.
/// Considera que a pessoa está no veículo quando ela está a até 80 m do traçado,
/// depois da parada de embarque.
SituacaoViagem situacaoNaViagem(OpcaoViagem o, LatLng posicao) {
  for (final t in o.trechos) {
    if (t.porBarca || t.porNitBike) continue;
    final s = t.sentido!;
    final ini = s.posicaoParadas[t.passagem!.ordem];
    final fim = s.posicaoParadas[t.ordemDesembarque!];
    final proj = s.medidor.projetar(posicao);
    final noTrajeto =
        proj.distancia <= 80 &&
        proj.posicao > ini + 30 &&
        proj.posicao < fim + 60;
    if (!noTrajeto) continue;
    var restantes = 0;
    for (var k = t.passagem!.ordem + 1; k <= t.ordemDesembarque!; k++) {
      if (s.posicaoParadas[k] > proj.posicao + 20) restantes++;
    }
    if (restantes <= 1) {
      return SituacaoViagem(
        'Desça no próximo ponto: ${t.desembarque.nome}.',
        pontosRestantes: restantes,
        descerAgora: true,
      );
    }
    return SituacaoViagem(
      'Faltam $restantes pontos até ${t.desembarque.nome}.',
      pontosRestantes: restantes,
    );
  }
  final primeiro = o.trechos.first;
  if (primeiro.porBarca || primeiro.porNitBike) {
    return SituacaoViagem('Vá até a estação ${primeiro.embarque.nome}.');
  }
  final s = primeiro.sentido!;
  final ini = s.posicaoParadas[primeiro.passagem!.ordem];
  final fim = s.posicaoParadas[primeiro.ordemDesembarque!];
  final proj = s.medidor.projetar(posicao);
  final ateEmbarque = const Distance().as(
    LengthUnit.Meter,
    posicao,
    primeiro.embarque.posicao,
  );
  if (ateEmbarque > 60 && proj.posicao <= ini + 30) {
    return SituacaoViagem(
      'Vá até a parada ${primeiro.embarque.nome} (${ateEmbarque.round()} m).',
    );
  }
  if (!o.temTroca && proj.posicao >= fim) {
    return const SituacaoViagem(
      'Você passou da parada de descida ou já desceu.',
    );
  }
  return SituacaoViagem(
    'Aguarde a linha ${primeiro.linha!.numero} na parada ${primeiro.embarque.nome}.',
  );
}

/// Trajeto passo a passo, com mapa e acompanhamento ("desça no próximo ponto").
class TelaItinerario extends StatefulWidget {
  const TelaItinerario({super.key, required this.opcao});
  final OpcaoViagem opcao;

  @override
  State<TelaItinerario> createState() => _TelaItinerarioState();
}

class _TelaItinerarioState extends State<TelaItinerario> {
  StreamSubscription<LatLng>? _acompanhamento;
  LatLng? _posicao;
  SituacaoViagem? _situacao;
  bool _avisouDescida = false;
  String? _erro;

  OpcaoViagem get _o => widget.opcao;

  @override
  void dispose() {
    _acompanhamento?.cancel();
    super.dispose();
  }

  Future<void> _alternarAcompanhamento() async {
    if (_acompanhamento != null) {
      await _acompanhamento!.cancel();
      setState(() {
        _acompanhamento = null;
        _situacao = null;
      });
      return;
    }
    if (!await Localizacao.instancia.pedirPermissao()) {
      setState(() => _erro = 'Sem permissão de localização.');
      return;
    }
    setState(() {
      _erro = null;
      _avisouDescida = false;
      _situacao = const SituacaoViagem('Procurando a sua posição…');
      _acompanhamento = Localizacao.instancia.acompanhar().listen(
        _aoMover,
        onError: (Object _) =>
            setState(() => _erro = 'A localização parou de responder.'),
      );
    });
  }

  void _aoMover(LatLng p) {
    final situacao = situacaoNaViagem(_o, p);
    if (situacao.descerAgora && !_avisouDescida) {
      _avisouDescida = true;
      HapticFeedback.vibrate();
      SystemSound.play(SystemSoundType.alert);
    }
    setState(() {
      _posicao = p;
      _situacao = situacao;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    Color corTrecho(TrechoViagem t) => t.porNitBike
        ? const Color(0xFF00897B)
        : t.porBarca
        ? const Color(0xFF0277BD)
        : corDaLinha(t.linha!);

    final trechosMapa = [
      for (final t in _o.trechos) (cor: corTrecho(t), pontos: t.pontosTrajeto()),
    ];
    final pontosMapa = [
      _o.origem,
      _o.destino,
      for (final tr in trechosMapa) ...tr.pontos,
    ];
    final caminhada = <List<LatLng>>[
      if (_o.aPe) [_o.origem, _o.destino],
      if (!_o.aPe) [_o.origem, _o.trechos.first.embarque.posicao],
      for (var i = 0; i + 1 < _o.trechos.length; i++)
        [_o.trechos[i].desembarque.posicao, _o.trechos[i + 1].embarque.posicao],
      if (!_o.aPe) [_o.trechos.last.desembarque.posicao, _o.destino],
    ];
    final tituloAppBar = _o.aPe
        ? 'A pé'
        : _o.porNitBike
        ? 'NitBike'
        : _o.temTroca
        ? 'Trajeto (${_o.trechos.length} trechos)'
        : 'Linha ${_o.linha!.numero}';
    final fontes = <String>{
      for (final t in _o.trechos)
        t.porNitBike
            ? fonteNitBike
            : t.porBarca
            ? fonteBarcas
            : t.linha!.fonte,
    };

    return Scaffold(
      appBar: AppBar(title: Text(tituloAppBar)),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCameraFit: CameraFit.coordinates(
                        coordinates: pontosMapa,
                        padding: const EdgeInsets.all(40),
                      ),
                    ),
                    children: [
                      camadaMapaBase(),
                      PolylineLayer(
                        polylines: [
                          for (final c in caminhada)
                            Polyline(
                              points: c,
                              color: tema.colorScheme.outline,
                              strokeWidth: 4,
                              pattern: StrokePattern.dotted(),
                            ),
                          for (final tr in trechosMapa)
                            if (tr.pontos.length > 1)
                              Polyline(
                                points: tr.pontos,
                                color: tr.cor,
                                strokeWidth: 6,
                              ),
                        ],
                      ),
                      CircleLayer(
                        circles: [
                          for (final t in _o.trechos)
                            if (t.porNitBike) ...[
                              CircleMarker(
                                point: t.nitBikeOrigem!.posicao,
                                radius: 6,
                                color: Colors.white,
                                borderColor: corTrecho(t),
                                borderStrokeWidth: 2,
                              ),
                              CircleMarker(
                                point: t.nitBikeDestino!.posicao,
                                radius: 6,
                                color: Colors.white,
                                borderColor: corTrecho(t),
                                borderStrokeWidth: 2,
                              ),
                            ] else if (!t.porBarca)
                              for (
                                var k = t.passagem!.ordem;
                                k <= t.ordemDesembarque!;
                                k++
                              )
                                CircleMarker(
                                  point: t.sentido!.paradas[k].posicao,
                                  radius: 5,
                                  color: Colors.white,
                                  borderColor: corTrecho(t),
                                  borderStrokeWidth: 2,
                                ),
                          CircleMarker(
                            point: _o.origem,
                            radius: 8,
                            color: tema.colorScheme.primary,
                            borderColor: Colors.white,
                            borderStrokeWidth: 3,
                          ),
                          if (_posicao case final p?)
                            CircleMarker(
                              point: p,
                              radius: 9,
                              color: const Color(0xFF1E88E5),
                              borderColor: Colors.white,
                              borderStrokeWidth: 3,
                            ),
                        ],
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _o.destino,
                            width: 40,
                            height: 40,
                            alignment: Alignment.topCenter,
                            child: Icon(
                              Icons.place,
                              size: 40,
                              color: tema.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: CreditosMapa(
                      dados: _o.aPe
                          ? 'Endereços: IBGE CNEFE / OSM'
                          : fontes.join(' · '),
                    ),
                  ),
                ],
              ),
            ),
            if (_situacao case final s?)
              Material(
                color: s.descerAgora
                    ? tema.colorScheme.errorContainer
                    : tema.colorScheme.primaryContainer,
                child: ListTile(
                  leading: Icon(
                    s.descerAgora
                        ? Icons.notifications_active
                        : Icons.navigation,
                  ),
                  title: Text(
                    s.texto,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: s.descerAgora
                          ? tema.colorScheme.onErrorContainer
                          : tema.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            if (_erro != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  _erro!,
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ),
            Expanded(
              flex: 5,
              child: ListView(
                children: [
                  _Passo(
                    icone: Icons.directions_walk,
                    titulo: _o.aPe
                        ? 'Caminhe ${_o.caminhadaInicialMin} min até o destino'
                        : 'Caminhe ${_o.caminhadaInicialMin} min até a parada',
                    detalhe: _o.aPe ? null : _o.embarque!.nome,
                  ),
                  if (!_o.aPe) ...[
                    for (var i = 0; i < _o.trechos.length; i++) ...[
                      if (i > 0)
                        _Passo(
                          icone: Icons.directions_walk,
                          titulo: _o.caminhadasEntreMin[i - 1] == 0
                              ? 'Troque na mesma estação'
                              : 'Caminhe ${_o.caminhadasEntreMin[i - 1]} min até a próxima parada',
                          detalhe: _o.trechos[i].embarque.nome,
                        ),
                      if (_o.trechos[i].porNitBike) ...[
                        _Passo(
                          icone: Icons.pedal_bike,
                          titulo:
                              'NitBike ${ _o.trechos[i].nitBikeOrigem!.nome } (${_o.trechos[i].nitBikeOrigem!.bicicletas} bikes)',
                          detalhe:
                              'Pedale ~${_o.trechos[i].viagemMin} min até ${_o.trechos[i].nitBikeDestino!.nome} (${_o.trechos[i].nitBikeDestino!.vagas} vagas livres)',
                        ),
                      ] else if (_o.trechos[i].porBarca) ...[
                        _Passo(
                          icone: Icons.directions_boat,
                          lider: const SizedBox(
                            width: 30,
                            height: 30,
                            child: SeloBarca(),
                          ),
                          titulo: switch (_o.trechos[i].saidaBarca) {
                            final s? => 'Barca às ${horaMinuto(s.minuto)}',
                            null => 'Sem mais barcas hoje nesse sentido',
                          },
                          detalhe:
                              '${_o.trechos[i].barca!.nome} · travessia de ${_o.trechos[i].viagemMin} min',
                        ),
                        _Passo(
                          icone: Icons.directions_boat,
                          titulo: 'Desça em ${_o.trechos[i].desembarque.nome}',
                        ),
                      ] else ...[
                        _Passo(
                          icone: Icons.schedule,
                          titulo: textoEspera(
                            _o.trechos[i].espera,
                            linha: _o.trechos[i].linha,
                          ),
                          detalhe: _o.trechos[i].linha!.cidade == Cidade.rio
                              ? '${_o.trechos[i].linha!.nome} · para ${_o.trechos[i].sentido!.destino}'
                              : 'Linha ${_o.trechos[i].linha!.numero} · ${_o.trechos[i].linha!.nome} · ${_o.trechos[i].sentido!.destino}',
                          lider: SeloLinha(linha: _o.trechos[i].linha!),
                        ),
                        _Passo(
                          icone: switch (_o.trechos[i].linha!.tipo) {
                            TipoLinha.metro => Icons.subway_outlined,
                            TipoLinha.vlt => Icons.tram_outlined,
                            _ => Icons.directions_bus,
                          },
                          titulo:
                              'Viagem de ${_o.trechos[i].viagemMin} min · ${_o.trechos[i].pontos} pontos',
                          detalhe: 'Desça em ${_o.trechos[i].desembarque.nome}',
                        ),
                      ],
                    ],
                    _Passo(
                      icone: Icons.directions_walk,
                      titulo:
                          'Caminhe ${_o.caminhadaFinalMin} min até o destino',
                    ),
                    _Passo(
                      icone: Icons.payments_outlined,
                      titulo: _o.porNitBike
                          ? 'NitBike (cadastro gratuito no app NitBike)'
                          : _o.temTroca
                          ? 'Passagens por trecho (verifique integrações)'
                          : switch (_o.trechos.first.tarifa) {
                              final t? => 'Passagem: ${textoTarifa(t)}',
                              null => 'Preço da passagem não informado',
                            },
                      detalhe: [
                        for (final t in _o.trechos)
                          if (t.porNitBike)
                            'NitBike: cadastro gratuito ($fonteNitBike)'
                          else if (t.tarifa != null)
                            '${t.porBarca ? t.barca!.nome : t.linha!.numero}: ${reais(t.tarifa!.menorValor)} (${t.tarifa!.fonte})',
                      ].join('\n'),
                    ),
                  ],
                  if (!_o.aPe)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: FilledButton.icon(
                        icon: Icon(
                          _acompanhamento == null
                              ? Icons.navigation
                              : Icons.stop,
                        ),
                        label: Text(
                          _acompanhamento == null
                              ? 'Acompanhar a viagem (avisa quando descer)'
                              : 'Parar o acompanhamento',
                        ),
                        onPressed: _alternarAcompanhamento,
                      ),
                    ),
                  if (!_o.aPe)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'O acompanhamento usa a localização do celular só enquanto esta '
                        'tela estiver aberta. Nada é enviado para fora do celular.',
                        style: tema.textTheme.labelSmall,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Passo extends StatelessWidget {
  const _Passo({
    required this.icone,
    required this.titulo,
    this.detalhe,
    this.lider,
  });
  final IconData icone;
  final String titulo;
  final String? detalhe;
  final Widget? lider;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: lider ?? Icon(icone),
    title: Text(titulo),
    subtitle: detalhe == null ? null : Text(detalhe!),
  );
}
