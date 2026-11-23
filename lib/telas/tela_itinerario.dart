import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/linha.dart';
import '../dados/localizacao.dart';
import '../dados/planejador.dart';
import 'componentes_mapa.dart';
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
/// Considera que a pessoa está no ônibus quando ela está a até 80 m do traçado,
/// depois da parada de embarque.
SituacaoViagem situacaoNaViagem(OpcaoViagem o, LatLng posicao) {
  final s = o.sentido!;
  final ini = s.posicaoParadas[o.passagem!.ordem];
  final fim = s.posicaoParadas[o.ordemDesembarque!];
  final proj = s.medidor.projetar(posicao);
  final noTrajeto =
      proj.distancia <= 80 &&
      proj.posicao > ini + 30 &&
      proj.posicao < fim + 60;
  if (!noTrajeto) {
    final ateEmbarque = const Distance().as(
      LengthUnit.Meter,
      posicao,
      o.embarque!.posicao,
    );
    if (ateEmbarque > 60 && proj.posicao <= ini + 30) {
      return SituacaoViagem(
        'Vá até a parada ${o.embarque!.nome} (${ateEmbarque.round()} m).',
      );
    }
    if (proj.posicao >= fim) {
      return const SituacaoViagem(
        'Você passou da parada de descida ou já desceu.',
      );
    }
    return SituacaoViagem(
      'Aguarde a linha ${o.linha!.numero} na parada ${o.embarque!.nome}.',
    );
  }
  var restantes = 0;
  for (var k = o.passagem!.ordem + 1; k <= o.ordemDesembarque!; k++) {
    if (s.posicaoParadas[k] > proj.posicao + 20) restantes++;
  }
  if (restantes <= 1) {
    return SituacaoViagem(
      'Desça no próximo ponto: ${o.desembarque!.nome}.',
      pontosRestantes: restantes,
      descerAgora: true,
    );
  }
  return SituacaoViagem(
    'Faltam $restantes pontos até ${o.desembarque!.nome}.',
    pontosRestantes: restantes,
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
    final cor = _o.aPe ? tema.colorScheme.primary : corDaLinha(_o.linha!);
    final trecho = _o.trechoOnibus();
    final pontosMapa = [_o.origem, _o.destino, ...trecho];
    final caminhada = [
      if (_o.aPe) [_o.origem, _o.destino],
      if (!_o.aPe) [_o.origem, _o.embarque!.posicao],
      if (!_o.aPe) [_o.desembarque!.posicao, _o.destino],
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(_o.aPe ? 'A pé' : 'Linha ${_o.linha!.numero}'),
      ),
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
                          if (trecho.length > 1)
                            Polyline(
                              points: trecho,
                              color: cor,
                              strokeWidth: 6,
                            ),
                        ],
                      ),
                      CircleLayer(
                        circles: [
                          if (!_o.aPe)
                            for (
                              var k = _o.passagem!.ordem;
                              k <= _o.ordemDesembarque!;
                              k++
                            )
                              CircleMarker(
                                point: _o.sentido!.paradas[k].posicao,
                                radius: 5,
                                color: Colors.white,
                                borderColor: cor,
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
                          ? 'Endereços: Nominatim'
                          : 'Linha: ${_o.linha!.fonte}',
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
                    _Passo(
                      icone: Icons.schedule,
                      titulo: textoEspera(_o.espera),
                      detalhe: _o.linha!.cidade == Cidade.rio
                          ? 'Linha ${_o.linha!.numero} para ${_o.sentido!.destino}'
                          : 'Linha ${_o.linha!.numero} · ${_o.linha!.nome} · ${_o.sentido!.destino}',
                      lider: SeloLinha(linha: _o.linha!),
                    ),
                    _Passo(
                      icone: Icons.directions_bus,
                      titulo:
                          'Viagem de ${_o.viagemMin} min · ${_o.pontos} pontos',
                      detalhe: 'Desça em ${_o.desembarque!.nome}',
                    ),
                    _Passo(
                      icone: Icons.directions_walk,
                      titulo:
                          'Caminhe ${_o.caminhadaFinalMin} min até o destino',
                    ),
                    _Passo(
                      icone: Icons.payments_outlined,
                      titulo: switch (_o.linha!.tarifa) {
                        final t? => 'Passagem: ${textoTarifa(t)}',
                        null => 'Preço da passagem não informado',
                      },
                      detalhe: switch (_o.linha!.tarifa) {
                        final t? => [
                          ?t.observacao,
                          'Fonte: ${t.fonte}',
                        ].join(' · '),
                        null => null,
                      },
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
