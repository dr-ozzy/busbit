import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/busca_enderecos.dart';
import '../dados/enderecos_cnefe.dart';
import '../dados/localizacao.dart';
import '../dados/lugares.dart';
import 'componentes_mapa.dart';

/// "Marcar no mapa": a pessoa arrasta o mapa até o pino (fixo no centro)
/// ficar no lugar certo e toca em "Usar este ponto". Devolve um [Lugar].
class TelaMarcarNoMapa extends StatefulWidget {
  const TelaMarcarNoMapa({super.key, this.inicio});

  /// Onde o mapa começa (por exemplo, o endereço achado pela busca).
  final LatLng? inicio;

  @override
  State<TelaMarcarNoMapa> createState() => _TelaMarcarNoMapaState();
}

class _TelaMarcarNoMapaState extends State<TelaMarcarNoMapa> {
  static const _niteroi = LatLng(-22.90, -43.11);

  final _mapa = MapController();
  late LatLng _centro = widget.inicio ?? _niteroi;
  Lugar? _endereco;
  bool _procurando = true;
  Timer? _pausa;

  @override
  void initState() {
    super.initState();
    _procurarEndereco();
    if (widget.inicio == null) _irParaMinhaPosicao(pedir: false);
  }

  @override
  void dispose() {
    _pausa?.cancel();
    super.dispose();
  }

  /// Sem [pedir], só usa a localização se a permissão já foi dada antes.
  Future<void> _irParaMinhaPosicao({bool pedir = true}) async {
    final loc = Localizacao.instancia;
    try {
      if (!pedir && !await loc.temPermissao()) return;
      final p = await loc.posicaoAtual();
      if (mounted) _mapa.move(p, 17);
    } on ErroLocalizacao catch (e) {
      if (pedir && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.mensagem)));
      }
    } catch (_) {
      // Sem localização: o mapa fica onde está.
    }
  }

  void _aoMover(MapCamera camera, bool _) {
    _centro = camera.center;
    _pausa?.cancel();
    if (_endereco != null || !_procurando) {
      setState(() {
        _endereco = null;
        _procurando = true;
      });
    }
    _pausa = Timer(const Duration(seconds: 1), _procurarEndereco);
  }

  Future<void> _procurarEndereco() async {
    final ponto = _centro;
    final l = await BuscaEnderecos.instancia.enderecoNoPonto(ponto);
    if (!mounted || ponto != _centro) return;
    setState(() {
      _endereco = l;
      _procurando = false;
    });
  }

  Lugar get _escolhido =>
      _endereco ??
      Lugar(
        nome: 'Ponto marcado no mapa',
        detalhe: 'Marcado no mapa',
        posicao: _centro,
      );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final lugar = _escolhido;
    return Scaffold(
      appBar: AppBar(title: const Text('Marcar no mapa')),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapa,
                  options: MapOptions(
                    initialCenter: _centro,
                    initialZoom: widget.inicio == null ? 14 : 17,
                    minZoom: 9,
                    maxZoom: 19,
                    onPositionChanged: _aoMover,
                  ),
                  children: [camadaMapaBase()],
                ),
                // Pino fixo: a ponta fica exatamente no centro do mapa.
                IgnorePointer(
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -22),
                      child: Icon(
                        Icons.location_on,
                        size: 48,
                        color: tema.colorScheme.error,
                        shadows: const [
                          Shadow(blurRadius: 4, color: Colors.black38),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        'Arraste o mapa até o pino ficar no lugar certo. '
                        'Use dois dedos para aproximar.',
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 36,
                  child: FloatingActionButton.small(
                    heroTag: null,
                    tooltip: 'Minha localização',
                    onPressed: _irParaMinhaPosicao,
                    child: const Icon(Icons.my_location),
                  ),
                ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: CreditosMapa(
                    dados: '$fonteEnderecos · $fonteEnderecosCnefe',
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _procurando ? 'Procurando o nome da rua...' : lugar.nome,
                    style: tema.textTheme.titleMedium,
                  ),
                  Text(
                    _procurando ? ' ' : (lugar.detalhe ?? ' '),
                    style: tema.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    icon: const Icon(Icons.check),
                    label: const Text('Usar este ponto'),
                    onPressed: () => Navigator.of(context).pop(_escolhido),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
