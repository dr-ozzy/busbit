import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/favoritos.dart';
import '../dados/linha.dart';
import '../dados/tempo_real.dart';
import 'componentes_mapa.dart';
import 'tela_linhas.dart';
import 'tela_parada.dart';

/// Detalhe de uma linha: traçado no mapa, ônibus ao vivo, paradas e horários.
class TelaLinha extends StatefulWidget {
  const TelaLinha({super.key, required this.linha});
  final Linha linha;

  @override
  State<TelaLinha> createState() => _TelaLinhaState();
}

class _TelaLinhaState extends State<TelaLinha> {
  final _mapa = MapController();
  int _sentido = 0;

  Linha get _linha => widget.linha;
  Sentido get _atual => _linha.sentidos[_sentido];

  void _trocarSentido(int i) {
    setState(() => _sentido = i);
    _enquadrar();
  }

  void _enquadrar() {
    final pontos = _atual.tracado;
    if (pontos.length < 2) return;
    _mapa.fitCamera(
      CameraFit.coordinates(
        coordinates: pontos,
        padding: const EdgeInsets.all(32),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cor = corDaLinha(_linha);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          actions: [
            ListenableBuilder(
              listenable: Favoritos.instancia,
              builder: (context, _) {
                final fav = Favoritos.instancia.ehLinhaFavorita(_linha.id);
                return IconButton(
                  tooltip: fav
                      ? 'Tirar dos favoritos'
                      : 'Adicionar aos favoritos',
                  icon: Icon(fav ? Icons.star : Icons.star_outline),
                  onPressed: () => Favoritos.instancia.alternarLinha(_linha.id),
                );
              },
            ),
          ],
          title: Row(
            children: [
              SeloLinha(linha: _linha),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _linha.nome,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              if (_linha.sentidos.length > 1)
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    children: [
                      for (var i = 0; i < _linha.sentidos.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(_rotuloSentido(_linha.sentidos[i])),
                            selected: i == _sentido,
                            onSelected: (_) => _trocarSentido(i),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                flex: 5,
                child: ListenableBuilder(
                  listenable: TempoReal.instancia,
                  builder: (context, _) {
                    final aoVivo = TempoReal.instancia.daLinha(_linha);
                    return Stack(
                      children: [
                        FlutterMap(
                          mapController: _mapa,
                          options: MapOptions(
                            initialCameraFit: _atual.tracado.length > 1
                                ? CameraFit.coordinates(
                                    coordinates: _atual.tracado,
                                    padding: const EdgeInsets.all(32),
                                  )
                                : null,
                            initialCenter: const LatLng(-22.905, -43.14),
                            initialZoom: 12,
                          ),
                          children: [
                            camadaMapaBase(),
                            PolylineLayer(
                              polylines: [
                                Polyline(
                                  points: _atual.tracado,
                                  color: cor,
                                  strokeWidth: 5,
                                ),
                              ],
                            ),
                            CircleLayer(
                              circles: [
                                for (final p in _atual.paradas)
                                  CircleMarker(
                                    point: p.posicao,
                                    radius: 5,
                                    color: Colors.white,
                                    borderColor: cor,
                                    borderStrokeWidth: 2,
                                  ),
                              ],
                            ),
                            MarkerLayer(
                              markers: [
                                for (final v in aoVivo)
                                  marcadorVeiculo(context, v),
                              ],
                            ),
                          ],
                        ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Chip(
                            avatar: const Icon(Icons.sensors, size: 18),
                            label: Text(
                              aoVivo.isEmpty
                                  ? 'Nenhum ônibus ao vivo agora'
                                  : '${aoVivo.length} ao vivo',
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: CreditosMapa(dados: 'Linha: ${_linha.fonte}'),
                        ),
                      ],
                    );
                  },
                ),
              ),
              if (_linha.tarifa case final t?)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.payments_outlined),
                  title: Text('Passagem: ${textoTarifa(t)}'),
                  subtitle: Text(
                    [?t.observacao, 'Fonte: ${t.fonte}'].join(' · '),
                  ),
                )
              else
                const ListTile(
                  dense: true,
                  leading: Icon(Icons.payments_outlined),
                  title: Text('Preço da passagem não informado pela fonte'),
                ),
              const TabBar(
                tabs: [
                  Tab(text: 'Paradas'),
                  Tab(text: 'Horários'),
                ],
              ),
              Expanded(
                flex: 6,
                child: TabBarView(
                  children: [
                    _ListaParadas(
                      paradas: _atual.paradas,
                      cor: cor,
                      aoTocar: (p) => _mapa.move(p.posicao, 16),
                    ),
                    _Horarios(linha: _linha, sentido: _atual),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _rotuloSentido(Sentido s) =>
      _linha.cidade == Cidade.rio ? 'Para ${s.destino}' : s.destino;
}

class _ListaParadas extends StatelessWidget {
  const _ListaParadas({
    required this.paradas,
    required this.cor,
    required this.aoTocar,
  });

  final List<Parada> paradas;
  final Color cor;
  final ValueChanged<Parada> aoTocar;

  @override
  Widget build(BuildContext context) {
    if (paradas.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('A fonte não informa as paradas deste sentido.'),
        ),
      );
    }
    return ListView.builder(
      itemCount: paradas.length,
      itemBuilder: (context, i) => ListTile(
        dense: true,
        leading: CircleAvatar(
          radius: 14,
          backgroundColor: cor,
          child: Text(
            '${i + 1}',
            style: TextStyle(color: corDoTextoSobre(cor), fontSize: 12),
          ),
        ),
        title: Text(paradas[i].nome),
        subtitle: const Text('Toque para ver as próximas chegadas'),
        trailing: IconButton(
          tooltip: 'Mostrar no mapa',
          icon: const Icon(Icons.place_outlined),
          onPressed: () => aoTocar(paradas[i]),
        ),
        onTap: () => abrirParada(context, paradas[i].id),
      ),
    );
  }
}

class _Horarios extends StatefulWidget {
  const _Horarios({required this.linha, required this.sentido});
  final Linha linha;
  final Sentido sentido;

  @override
  State<_Horarios> createState() => _HorariosState();
}

class _HorariosState extends State<_Horarios> {
  TipoDia _dia = TipoDia.de(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (!widget.linha.temHorarios) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            widget.linha.cidade == Cidade.niteroi
                ? 'A Prefeitura de Niterói não publica os horários das linhas. '
                      'Veja no mapa acima onde estão os ônibus agora.'
                : 'Sem horários publicados para esta linha.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final janelas = widget.sentido.horarios[_dia] ?? const <Janela>[];
    final agora = DateTime.now();
    final minutoAgora = agora.hour * 60 + agora.minute;
    final hoje = TipoDia.de(agora) == _dia;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Wrap(
            spacing: 8,
            children: [
              for (final d in TipoDia.values)
                ChoiceChip(
                  label: Text(d.nome),
                  selected: d == _dia,
                  onSelected: (_) => setState(() => _dia = d),
                ),
            ],
          ),
        ),
        Expanded(
          child: janelas.isEmpty
              ? Center(
                  child: Text('Não circula em ${_dia.nome.toLowerCase()}.'),
                )
              : ListView(
                  children: [
                    for (final j in janelas)
                      if (hoje &&
                          (_dentro(j, minutoAgora) ||
                              _dentro(j, minutoAgora + 1440)))
                        ListTile(
                          dense: true,
                          tileColor: tema.colorScheme.primaryContainer,
                          textColor: tema.colorScheme.onPrimaryContainer,
                          iconColor: tema.colorScheme.onPrimaryContainer,
                          leading: const Icon(Icons.schedule),
                          title: Text(
                            '${horaMinuto(j.inicio)} às ${horaMinuto(j.fim)} · agora',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          trailing: Text(
                            'a cada ${j.intervalo} min',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        )
                      else
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.schedule),
                          title: Text(
                            '${horaMinuto(j.inicio)} às ${horaMinuto(j.fim)}',
                          ),
                          trailing: Text(
                            'a cada ${j.intervalo} min',
                            style: tema.textTheme.bodyMedium,
                          ),
                        ),
                  ],
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            'Horários previstos (intervalo entre ônibus). Fonte: ${widget.linha.fonte}',
            style: tema.textTheme.labelSmall,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  bool _dentro(Janela j, int minuto) => minuto >= j.inicio && minuto < j.fim;
}
