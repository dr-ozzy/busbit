import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/barcas.dart';
import '../dados/linha.dart';
import '../dados/localizacao.dart';
import '../dados/nitbike.dart';
import '../dados/repositorio_linhas.dart';
import '../dados/taxi.dart';
import '../dados/tempo_real.dart';
import '../dados/veiculo.dart';
import 'componentes_mapa.dart';
import 'tela_barcas.dart';
import 'tela_linha.dart';
import 'tela_linhas.dart';
import 'tela_parada.dart';

/// Aba Mapa. Sem linha escolhida: só as estações (pontos de ônibus e NitBike).
/// Com uma linha escolhida: só o traçado, as paradas e os ônibus dessa linha.
class TelaMapa extends StatefulWidget {
  const TelaMapa({super.key});

  @override
  State<TelaMapa> createState() => _TelaMapaState();
}

class _TelaMapaState extends State<TelaMapa> {
  static const _centroInicial = LatLng(-22.90, -43.11);

  /// Com o mapa afastado, a estação NitBike vira um pontinho (sem o número).
  static const _zoomNumeroNitBike = 14.5;

  /// Pontos de ônibus só aparecem com o mapa aproximado, para não poluir a tela.
  static const _zoomParadas = 15.5;
  static const _maxParadasVisiveis = 300;

  final _mapa = MapController();
  List<IndiceParada> _todasParadas = const [];
  MapCamera? _camera;
  LatLng? _minhaPosicao;
  bool _localizando = false;

  Linha? _linha;
  int _sentido = 0;
  bool _mostrarParadas = true;
  bool _mostrarNitBike = true;
  bool _mostrarTaxi = true;
  bool _mostrarBarcas = true;
  List<PontoTaxi> _taxis = const [];

  @override
  void initState() {
    super.initState();
    FonteNitBike.instancia.comecarAUsar();
    PontosTaxi.instancia.pontos().then((t) {
      if (mounted) setState(() => _taxis = t);
    });
    RepositorioLinhas.instancia.paradas().then((p) {
      if (mounted) setState(() => _todasParadas = p.values.toList());
    });
  }

  @override
  void dispose() {
    FonteNitBike.instancia.pararDeUsar();
    super.dispose();
  }

  void _aoMoverMapa(MapCamera camera, bool _) {
    final antes = _camera;
    _camera = camera;
    final zAntes = antes?.zoom ?? 0;
    final cruzouLimite =
        zAntes >= _zoomParadas ||
        camera.zoom >= _zoomParadas ||
        (zAntes >= _zoomNumeroNitBike) != (camera.zoom >= _zoomNumeroNitBike);
    if (cruzouLimite && _linha == null) setState(() {});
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

  Future<void> _escolherLinha() async {
    final escolhida = await Navigator.of(context).push<Linha>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Ver uma linha no mapa')),
          body: TelaLinhas(aoEscolher: (l) => Navigator.of(context).pop(l)),
        ),
      ),
    );
    if (escolhida == null || !mounted) return;
    setState(() {
      _linha = escolhida;
      _sentido = 0;
    });
    _enquadrarLinha();
  }

  void _enquadrarLinha() {
    final pontos = _linha?.sentidos[_sentido].tracado ?? const <LatLng>[];
    if (pontos.length < 2) return;
    _mapa.fitCamera(
      CameraFit.coordinates(
        coordinates: pontos,
        padding: const EdgeInsets.fromLTRB(32, 180, 32, 48),
      ),
    );
  }

  Future<void> _irParaMinhaPosicao() async {
    setState(() => _localizando = true);
    try {
      final p = await Localizacao.instancia.posicaoAtual();
      if (!mounted) return;
      setState(() => _minhaPosicao = p);
      _mapa.move(p, 16);
    } on ErroLocalizacao catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.mensagem)));
      }
    } finally {
      if (mounted) setState(() => _localizando = false);
    }
  }

  void _abrirTaxi(PontoTaxi t) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.nome.isEmpty ? 'Ponto de táxi' : t.nome,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              const Text(
                'Ponto cadastrado por voluntários no OpenStreetMap. A lista de '
                'pontos pode estar incompleta e não mostra se há carros no local.',
              ),
              const SizedBox(height: 12),
              Text(fonteTaxi, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }

  void _abrirNitBike(EstacaoNitBike e) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final tema = Theme.of(context);
        final quando = e.atualizado;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.nome, style: tema.textTheme.headlineSmall),
                if (e.endereco.isNotEmpty) Text(e.endereco),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _Contagem(
                      icone: Icons.pedal_bike,
                      numero: e.bicicletas,
                      rotulo: 'bicicletas',
                    ),
                    const SizedBox(width: 24),
                    _Contagem(
                      icone: Icons.local_parking,
                      numero: e.vagas,
                      rotulo: 'vagas livres',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  [
                    if (quando != null)
                      'Atualizado às ${horaMinuto(quando.hour * 60 + quando.minute)}',
                    fonteNitBike,
                  ].join(' · '),
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        TempoReal.instancia,
        FonteNitBike.instancia,
      ]),
      builder: (context, _) {
        final linha = _linha;
        final sentido = linha?.sentidos[_sentido];
        // Niterói informa o sentido de cada ônibus ("Ida"/"Volta"): mostra só os do
        // sentido escolhido. No Rio o sentido não é informado: mostra todos.
        final aoVivo = linha == null
            ? const <Veiculo>[]
            : [
                for (final v in TempoReal.instancia.daLinha(linha))
                  if (linha.cidade != Cidade.niteroi ||
                      v.sentido == null ||
                      sentido!.destino.toLowerCase().startsWith(
                        v.sentido!.toLowerCase(),
                      ))
                    v,
              ];
        final cor = linha == null
            ? tema.colorScheme.primary
            : corDaLinha(linha);
        final paradasVisiveis = linha == null && _mostrarParadas
            ? _paradasVisiveis()
            : const <IndiceParada>[];
        final perto = (_camera?.zoom ?? 14) >= _zoomNumeroNitBike;
        final zoomBaixo = (_camera?.zoom ?? 14) < _zoomParadas;

        return Stack(
          children: [
            FlutterMap(
              mapController: _mapa,
              options: MapOptions(
                initialCenter: _centroInicial,
                initialZoom: 14,
                minZoom: 9,
                maxZoom: 18,
                onPositionChanged: _aoMoverMapa,
              ),
              children: [
                camadaMapaBase(),
                if (sentido != null) ...[
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: sentido.tracado,
                        color: cor,
                        strokeWidth: 5,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      for (final p in sentido.paradas)
                        _marcadorParada(context, p.id, p.posicao, p.nome, cor),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      for (final v in aoVivo) marcadorVeiculo(context, v),
                    ],
                  ),
                ] else ...[
                  if (_mostrarTaxi)
                    MarkerLayer(
                      markers: [
                        for (final t in _taxis)
                          Marker(
                            point: t.posicao,
                            width: perto ? 30 : 12,
                            height: perto ? 30 : 12,
                            child: Semantics(
                              button: true,
                              label: 'Ponto de táxi ${t.nome}',
                              child: GestureDetector(
                                onTap: () => _abrirTaxi(t),
                                child: _SeloTaxi(perto: perto),
                              ),
                            ),
                          ),
                      ],
                    ),
                  if (_mostrarNitBike)
                    MarkerLayer(
                      markers: [
                        for (final e in FonteNitBike.instancia.estacoes)
                          Marker(
                            point: e.posicao,
                            width: perto ? 52 : 14,
                            height: perto ? 30 : 14,
                            child: Semantics(
                              button: true,
                              label:
                                  'NitBike ${e.nome}, ${e.bicicletas} bicicletas',
                              child: GestureDetector(
                                onTap: () => _abrirNitBike(e),
                                child: perto
                                    ? _SeloNitBike(bicicletas: e.bicicletas)
                                    : const _PontoNitBike(),
                              ),
                            ),
                          ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      for (final p in paradasVisiveis)
                        _marcadorParada(
                          context,
                          p.parada.id,
                          p.parada.posicao,
                          p.parada.nome,
                          tema.colorScheme.primary,
                        ),
                    ],
                  ),
                  if (_mostrarBarcas)
                    MarkerLayer(
                      markers: [
                        for (final e in estacoesBarca)
                          Marker(
                            point: e.posicao,
                            width: 34,
                            height: 34,
                            child: Semantics(
                              button: true,
                              label: 'Estação de barcas ${e.nome}',
                              child: GestureDetector(
                                onTap: () => mostrarEstacaoBarca(context, e),
                                child: const SeloBarca(),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
                if (_minhaPosicao case final p?)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: p,
                        radius: 9,
                        color: const Color(0xFF1E88E5),
                        borderColor: Colors.white,
                        borderStrokeWidth: 3,
                      ),
                    ],
                  ),
              ],
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: linha == null
                          ? ListTile(
                              leading: const Icon(
                                Icons.directions_bus_outlined,
                              ),
                              title: const Text('Ver uma linha no mapa'),
                              subtitle: const Text(
                                'Mostra só o trajeto e os ônibus dela',
                              ),
                              trailing: const Icon(Icons.search),
                              onTap: _escolherLinha,
                            )
                          : ListTile(
                              leading: SeloLinha(linha: linha),
                              title: Text(
                                linha.nome,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                aoVivo.isEmpty
                                    ? 'Nenhum ônibus ao vivo agora'
                                    : '${aoVivo.length} ônibus ao vivo neste sentido',
                              ),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TelaLinha(linha: linha),
                                ),
                              ),
                              trailing: IconButton(
                                tooltip: 'Tirar a linha do mapa',
                                icon: const Icon(Icons.close),
                                onPressed: () => setState(() => _linha = null),
                              ),
                            ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: linha != null
                          ? [
                              for (var i = 0; i < linha.sentidos.length; i++)
                                ChoiceChip(
                                  label: Text(
                                    linha.cidade == Cidade.rio
                                        ? 'Para ${linha.sentidos[i].destino}'
                                        : linha.sentidos[i].destino,
                                  ),
                                  selected: i == _sentido,
                                  onSelected: (_) {
                                    setState(() => _sentido = i);
                                    _enquadrarLinha();
                                  },
                                ),
                            ]
                          : [
                              FilterChip(
                                avatar: const Icon(
                                  Icons.signpost_outlined,
                                  size: 18,
                                ),
                                label: const Text('Pontos de ônibus'),
                                selected: _mostrarParadas,
                                onSelected: (v) =>
                                    setState(() => _mostrarParadas = v),
                              ),
                              FilterChip(
                                avatar: const Icon(Icons.pedal_bike, size: 18),
                                label: Text(
                                  FonteNitBike.instancia.falhou &&
                                          FonteNitBike
                                              .instancia
                                              .estacoes
                                              .isEmpty
                                      ? 'NitBike: sem dados'
                                      : 'NitBike',
                                ),
                                selected: _mostrarNitBike,
                                onSelected: (v) =>
                                    setState(() => _mostrarNitBike = v),
                              ),
                              FilterChip(
                                avatar: const Icon(Icons.local_taxi, size: 18),
                                label: const Text('Táxi'),
                                selected: _mostrarTaxi,
                                onSelected: (v) =>
                                    setState(() => _mostrarTaxi = v),
                              ),
                              FilterChip(
                                avatar: const Icon(
                                  Icons.directions_boat,
                                  size: 18,
                                ),
                                label: const Text('Barcas'),
                                selected: _mostrarBarcas,
                                onSelected: (v) =>
                                    setState(() => _mostrarBarcas = v),
                              ),
                            ],
                    ),
                    if (linha == null && _mostrarParadas && zoomBaixo)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Chip(
                          avatar: Icon(Icons.zoom_in, size: 18),
                          label: Text(
                            'Aproxime o mapa para ver os pontos de ônibus',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 16,
              bottom: 56,
              child: FloatingActionButton(
                tooltip: 'Minha localização',
                onPressed: _localizando ? null : _irParaMinhaPosicao,
                child: _localizando
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: CreditosMapa(
                dados: linha != null
                    ? 'Linha: ${linha.fonte}'
                    : 'Pontos: Gêmeo Niterói, MOBILIDADE.RIO · $fonteNitBike · $fonteTaxi · Barcas: OpenStreetMap',
              ),
            ),
          ],
        );
      },
    );
  }

  Marker _marcadorParada(
    BuildContext context,
    String id,
    LatLng posicao,
    String nome,
    Color cor,
  ) => Marker(
    point: posicao,
    width: 28,
    height: 28,
    child: Semantics(
      button: true,
      label: 'Parada $nome',
      child: GestureDetector(
        onTap: () => abrirParada(context, id),
        child: Center(
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: cor, width: 3),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SeloTaxi extends StatelessWidget {
  const _SeloTaxi({required this.perto});
  final bool perto;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFFBC02D),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.black87, width: perto ? 2 : 1.5),
    ),
    child: perto
        ? const Icon(Icons.local_taxi, size: 16, color: Colors.black87)
        : null,
  );
}

class _PontoNitBike extends StatelessWidget {
  const _PontoNitBike();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFEF6C00),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2),
    ),
  );
}

class _SeloNitBike extends StatelessWidget {
  const _SeloNitBike({required this.bicicletas});
  final int bicicletas;

  @override
  Widget build(BuildContext context) {
    final vazia = bicicletas == 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: vazia ? const Color(0xFF9E9E9E) : const Color(0xFFEF6C00),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.pedal_bike, size: 16, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            '$bicicletas',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _Contagem extends StatelessWidget {
  const _Contagem({
    required this.icone,
    required this.numero,
    required this.rotulo,
  });
  final IconData icone;
  final int numero;
  final String rotulo;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icone, size: 28),
      const SizedBox(width: 8),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$numero', style: Theme.of(context).textTheme.headlineSmall),
          Text(rotulo),
        ],
      ),
    ],
  );
}
