import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/fontes_tempo_real.dart';
import '../dados/veiculo.dart';

/// Tela inicial: mapa com os ônibus de Niterói e o BRT do Rio em tempo real.
class TelaMapa extends StatefulWidget {
  const TelaMapa({super.key});

  @override
  State<TelaMapa> createState() => _TelaMapaState();
}

class _TelaMapaState extends State<TelaMapa> with WidgetsBindingObserver {
  static const _centroInicial = LatLng(-22.905, -43.14);

  final _niteroi = FonteNiteroi();
  final _brt = FonteBrtRio();
  final _assinaturas = <StreamSubscription<Object>>[];

  List<Veiculo> _onibusNiteroi = const [];
  List<Veiculo> _onibusBrt = const [];
  EstadoFonte _estadoNiteroi = EstadoFonte.conectando;
  EstadoFonte _estadoBrt = EstadoFonte.conectando;
  bool _mostrarNiteroi = true;
  bool _mostrarBrt = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _assinaturas
      ..add(_niteroi.veiculos.listen((v) => setState(() => _onibusNiteroi = v)))
      ..add(_niteroi.estado.listen((e) => setState(() => _estadoNiteroi = e)))
      ..add(_brt.veiculos.listen((v) => setState(() => _onibusBrt = v)))
      ..add(_brt.estado.listen((e) => setState(() => _estadoBrt = e)));
    _niteroi.iniciar();
    _brt.iniciar();
  }

  /// Para de baixar dados quando o app sai da tela, para poupar bateria e internet.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _niteroi.iniciar();
      _brt.iniciar();
    } else if (state == AppLifecycleState.paused) {
      _niteroi.parar();
      _brt.parar();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final a in _assinaturas) {
      a.cancel();
    }
    _niteroi.fechar();
    _brt.fechar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visiveis = [
      if (_mostrarNiteroi) ..._onibusNiteroi,
      if (_mostrarBrt) ..._onibusBrt,
    ];
    return Stack(
      children: [
        FlutterMap(
          options: const MapOptions(
            initialCenter: _centroInicial,
            initialZoom: 12,
            minZoom: 9,
            maxZoom: 18,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'app.busbit',
            ),
            MarkerLayer(
              markers: [
                for (final v in visiveis)
                  Marker(
                    key: ValueKey(v.id),
                    point: v.posicao,
                    width: 44,
                    height: 26,
                    child: _MarcadorOnibus(
                      veiculo: v,
                      aoTocar: () => _mostrarDetalhes(v),
                    ),
                  ),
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
                  quantidade: _onibusNiteroi.length,
                  estado: _estadoNiteroi,
                  cor: _corDaFonte(FonteVeiculo.niteroi),
                  selecionado: _mostrarNiteroi,
                  aoMudar: (s) => setState(() => _mostrarNiteroi = s),
                ),
                _FiltroFonte(
                  rotulo: 'BRT Rio',
                  quantidade: _onibusBrt.length,
                  estado: _estadoBrt,
                  cor: _corDaFonte(FonteVeiculo.rioBrt),
                  selecionado: _mostrarBrt,
                  aoMudar: (s) => setState(() => _mostrarBrt = s),
                ),
              ],
            ),
          ),
        ),
        const Positioned(left: 0, right: 0, bottom: 0, child: _CreditosMapa()),
      ],
    );
  }

  void _mostrarDetalhes(Veiculo v) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final tema = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Linha ${v.linha}', style: tema.textTheme.headlineSmall),
                if (v.nomeLinha.isNotEmpty)
                  Text(v.nomeLinha, style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                if (v.sentido != null) Text('Sentido: ${v.sentido}'),
                if (v.engarrafado)
                  Text(
                    'Este ônibus está em um trecho engarrafado.',
                    style: TextStyle(color: tema.colorScheme.error),
                  ),
                const SizedBox(height: 12),
                Text(
                  'Fonte: ${v.fonte.nome}',
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

Color _corDaFonte(FonteVeiculo f) => switch (f) {
      FonteVeiculo.niteroi => const Color(0xFF00796B),
      FonteVeiculo.rioBrt => const Color(0xFF6A1B9A),
    };

class _MarcadorOnibus extends StatelessWidget {
  const _MarcadorOnibus({required this.veiculo, required this.aoTocar});

  final Veiculo veiculo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Ônibus da linha ${veiculo.linha}',
      child: GestureDetector(
        onTap: aoTocar,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _corDaFonte(veiculo.fonte),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: veiculo.engarrafado ? const Color(0xFFD32F2F) : Colors.white,
              width: 2,
            ),
            boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
          ),
          child: Center(
            child: Text(
              veiculo.linha,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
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

/// Créditos sempre visíveis no mapa (regra do app: citar todas as fontes).
class _CreditosMapa extends StatelessWidget {
  const _CreditosMapa();

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme.labelSmall;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.85),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Wrap(
          spacing: 6,
          children: [
            InkWell(
              onTap: () => launchUrl(
                Uri.parse('https://www.openstreetmap.org/copyright'),
              ),
              child: Text(
                'Mapa © colaboradores do OpenStreetMap',
                style: estilo?.copyWith(decoration: TextDecoration.underline),
              ),
            ),
            Text('· Ônibus: Gêmeo Digital de Niterói, MOBILIDADE.RIO (CC BY 4.0)',
                style: estilo),
          ],
        ),
      ),
    );
  }
}
