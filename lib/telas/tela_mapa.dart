import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/fontes_tempo_real.dart';
import '../dados/repositorio_linhas.dart';
import '../dados/tempo_real.dart';
import '../dados/veiculo.dart';
import 'componentes_mapa.dart';
import 'tela_parada.dart';

/// Tela inicial: mapa com os ônibus de Niterói e do Rio em tempo real.
class TelaMapa extends StatefulWidget {
  const TelaMapa({super.key});

  @override
  State<TelaMapa> createState() => _TelaMapaState();
}

class _TelaMapaState extends State<TelaMapa> {
  static const _centroInicial = LatLng(-22.905, -43.14);

  final _tempoReal = TempoReal.instancia;
  bool _mostrarNiteroi = true;
  bool _mostrarBrt = true;
  bool _mostrarOnibusRio = true;

  /// Paradas só aparecem com o mapa aproximado, para não poluir a tela.
  static const _zoomParadas = 15.5;
  static const _maxParadasVisiveis = 300;
  List<IndiceParada> _todasParadas = const [];
  MapCamera? _camera;

  @override
  void initState() {
    super.initState();
    RepositorioLinhas.instancia.paradas().then((p) {
      if (mounted) setState(() => _todasParadas = p.values.toList());
    });
  }

  void _aoMoverMapa(MapCamera camera, bool _) {
    final antes = _camera;
    _camera = camera;
    final mostravaAntes = (antes?.zoom ?? 0) >= _zoomParadas;
    if (camera.zoom >= _zoomParadas || mostravaAntes) setState(() {});
  }

  List<IndiceParada> _paradasVisiveis() {
    final c = _camera;
    if (c == null || c.zoom < _zoomParadas) return const [];
    final limites = c.visibleBounds;
    final saida = <IndiceParada>[];
    for (final p in _todasParadas) {
      if (limites.contains(p.parada.posicao)) {
        saida.add(p);
        if (saida.length >= _maxParadasVisiveis) break;
      }
    }
    return saida;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _tempoReal,
      builder: (context, _) {
        final t = _tempoReal;
        final visiveis = [
          if (_mostrarNiteroi) ...t.niteroi,
          if (_mostrarOnibusRio) ...t.onibusRio,
          if (_mostrarBrt) ...t.brtRio,
        ];
        return Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: _centroInicial,
                initialZoom: 12,
                minZoom: 9,
                maxZoom: 18,
                onPositionChanged: _aoMoverMapa,
              ),
              children: [
                camadaMapaBase(),
                MarkerLayer(
                  markers: [
                    for (final p in _paradasVisiveis())
                      Marker(
                        point: p.parada.posicao,
                        width: 28,
                        height: 28,
                        child: Semantics(
                          button: true,
                          label: 'Parada ${p.parada.nome}',
                          child: GestureDetector(
                            onTap: () => abrirParada(context, p.parada.id),
                            child: Center(
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    width: 3,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    for (final v in visiveis) marcadorVeiculo(context, v),
                  ],
                ),
              ],
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FiltroFonte(
                      rotulo: 'Niterói',
                      quantidade: t.niteroi.length,
                      estado: t.estadoNiteroi,
                      cor: corDaFonte(FonteVeiculo.niteroi),
                      selecionado: _mostrarNiteroi,
                      aoMudar: (s) => setState(() => _mostrarNiteroi = s),
                    ),
                    _FiltroFonte(
                      rotulo: 'Ônibus Rio',
                      quantidade: t.onibusRio.length,
                      estado: t.estadoOnibusRio,
                      cor: corDaFonte(FonteVeiculo.rioOnibus),
                      selecionado: _mostrarOnibusRio,
                      aoMudar: (s) => setState(() => _mostrarOnibusRio = s),
                    ),
                    _FiltroFonte(
                      rotulo: 'BRT Rio',
                      quantidade: t.brtRio.length,
                      estado: t.estadoBrt,
                      cor: corDaFonte(FonteVeiculo.rioBrt),
                      selecionado: _mostrarBrt,
                      aoMudar: (s) => setState(() => _mostrarBrt = s),
                    ),
                  ],
                ),
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: CreditosMapa(),
            ),
          ],
        );
      },
    );
  }
}

class _FiltroFonte extends StatelessWidget {
  const _FiltroFonte({
    required this.rotulo,
    required this.quantidade,
    required this.estado,
    required this.cor,
    required this.selecionado,
    required this.aoMudar,
  });

  final String rotulo;
  final int quantidade;
  final EstadoFonte estado;
  final Color cor;
  final bool selecionado;
  final ValueChanged<bool> aoMudar;

  @override
  Widget build(BuildContext context) {
    final texto = switch (estado) {
      EstadoFonte.conectando when quantidade == 0 => '$rotulo: carregando',
      EstadoFonte.falha when quantidade == 0 => '$rotulo: sem dados',
      _ => '$rotulo: $quantidade',
    };
    return FilterChip(
      avatar: CircleAvatar(backgroundColor: cor, radius: 6),
      label: Text(texto),
      selected: selecionado,
      showCheckmark: false,
      onSelected: aoMudar,
      backgroundColor: Theme.of(context).colorScheme.surface,
      elevation: 2,
    );
  }
}
