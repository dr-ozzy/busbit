import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/barcas.dart';
import '../dados/linha.dart';
import 'cena_pixel.dart';
import 'componentes_mapa.dart';

const _corBarca = Color(0xFF0277BD);

/// Atualiza a tela a cada 30 s, para "próxima saída em X min" ficar certo.
mixin _RelogioDeTela<T extends StatefulWidget> on State<T> {
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _relogio = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }
}

String textoProximaSaida(LinhaBarca l, bool deA, DateTime agora) {
  final p = l.proximas(deA, agora, quantas: 1);
  if (p.isEmpty) {
    return l.saidas(deA, TipoDia.de(agora)).isEmpty
        ? 'Não funciona hoje'
        : 'Sem mais saídas hoje';
  }
  final falta = minutosAte(p.first, agora);
  return '${horaMinuto(p.first.minuto)} '
      '(${falta <= 0 ? 'saindo agora' : 'em $falta min'})';
}

/// Aba Barcas: todas as linhas, com a próxima saída de cada estação.
class TelaBarcas extends StatefulWidget {
  const TelaBarcas({super.key});

  @override
  State<TelaBarcas> createState() => _TelaBarcasState();
}

class _TelaBarcasState extends State<TelaBarcas> with _RelogioDeTela {
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final agora = DateTime.now();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          SizedBox(
            height: 120,
            child: Stack(
              children: [
                const Positioned.fill(child: CenaPixel(comRua: false)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    'Barcas',
                    style: tema.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      shadows: const [
                        Shadow(
                          color: Color(0xFF263248),
                          offset: Offset(1.5, 1.5),
                        ),
                        Shadow(
                          color: Color(0xFF263248),
                          offset: Offset(-1.5, -1.5),
                        ),
                        Shadow(
                          color: Color(0xFF263248),
                          offset: Offset(1.5, -1.5),
                        ),
                        Shadow(
                          color: Color(0xFF263248),
                          offset: Offset(-1.5, 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Hoje: ${TipoDia.de(agora).nome}. Feriados seguem a grade de domingo.',
              style: tema.textTheme.bodyMedium,
            ),
          ),
          for (final l in linhasBarca)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TelaLinhaBarca(linha: l),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.directions_boat, color: _corBarca),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l.nome,
                              style: tema.textTheme.titleMedium,
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${reais(l.tarifa.valor)} · até ${l.travessiaMin} min de travessia',
                        style: tema.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      for (final deA in const [true, false])
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Saindo de ${l.origem(deA).nome}: ',
                                ),
                                TextSpan(
                                  text: textoProximaSaida(l, deA, agora),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (l.aviso != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            l.aviso!,
                            style: TextStyle(color: tema.colorScheme.error),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          const _RodapeBarcas(),
        ],
      ),
    );
  }
}

class _RodapeBarcas extends StatelessWidget {
  const _RodapeBarcas();

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme.labelSmall;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            'Horários digitados a partir do site da operadora. Mudanças em dias '
            'de evento ou feriado podem não aparecer aqui: confira na estação.',
            style: estilo,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Fonte: $fonteBarcas',
            style: estilo,
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: () => launchUrl(Uri.parse('https://barcasrio.com.br/')),
            child: const Text('Abrir o site da Barcas Rio'),
          ),
        ],
      ),
    );
  }
}

/// Uma linha de barca: mapa, sentido, dia e todos os horários.
class TelaLinhaBarca extends StatefulWidget {
  const TelaLinhaBarca({super.key, required this.linha, this.saindoDeA = true});
  final LinhaBarca linha;
  final bool saindoDeA;

  @override
  State<TelaLinhaBarca> createState() => _TelaLinhaBarcaState();
}

class _TelaLinhaBarcaState extends State<TelaLinhaBarca> with _RelogioDeTela {
  late bool _deA = widget.saindoDeA;
  TipoDia _dia = TipoDia.de(DateTime.now());
  bool _mostrarPassados = false;

  @override
  Widget build(BuildContext context) {
    final l = widget.linha;
    final tema = Theme.of(context);
    final agora = DateTime.now();
    final hoje = TipoDia.de(agora) == _dia;
    final todas = l.saidas(_deA, _dia);
    final passadas = hoje
        ? todas.where((s) => minutosAte(s, agora) < 0).length
        : 0;
    final saidas = hoje && !_mostrarPassados
        ? todas.where((s) => minutosAte(s, agora) >= 0).toList()
        : todas;
    final proxima = hoje
        ? l.proximas(_deA, agora, quantas: 1).firstOrNull
        : null;
    final temCargas = todas.any((s) => s.cargas);

    return Scaffold(
      appBar: AppBar(title: Text(l.nome)),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            SizedBox(
              height: 190,
              child: Stack(
                children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCameraFit: CameraFit.coordinates(
                        coordinates: [l.estacaoA.posicao, l.estacaoB.posicao],
                        padding: const EdgeInsets.all(40),
                      ),
                    ),
                    children: [
                      camadaMapaBase(),
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: [l.estacaoA.posicao, l.estacaoB.posicao],
                            color: _corBarca,
                            strokeWidth: 4,
                            pattern: StrokePattern.dashed(
                              segments: const [12, 8],
                            ),
                          ),
                        ],
                      ),
                      MarkerLayer(
                        markers: [
                          for (final e in [l.estacaoA, l.estacaoB])
                            Marker(
                              point: e.posicao,
                              width: 32,
                              height: 32,
                              child: const SeloBarca(),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: CreditosMapa(dados: 'Estações: OpenStreetMap'),
                  ),
                ],
              ),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.payments_outlined),
              title: Text(
                'Passagem: ${reais(l.tarifa.valor)} · travessia de até ${l.travessiaMin} min',
              ),
              subtitle: l.aviso == null ? null : Text(l.aviso!),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(
                        value: true,
                        label: Text('De ${_curto(l.estacaoA)}'),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('De ${_curto(l.estacaoB)}'),
                      ),
                    ],
                    selected: {_deA},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => setState(() => _deA = s.first),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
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
                ],
              ),
            ),
            if (passadas > 0)
              TextButton.icon(
                icon: Icon(
                  _mostrarPassados ? Icons.visibility_off : Icons.history,
                ),
                label: Text(
                  _mostrarPassados
                      ? 'Esconder os $passadas horários que já passaram'
                      : 'Mostrar os $passadas horários que já passaram',
                ),
                onPressed: () =>
                    setState(() => _mostrarPassados = !_mostrarPassados),
              ),
            Expanded(
              child: saidas.isEmpty
                  ? Center(
                      child: Text(
                        todas.isEmpty
                            ? 'Não funciona em ${_dia.nome.toLowerCase()}.'
                            : 'Sem mais saídas hoje.',
                      ),
                    )
                  : GridView.count(
                      crossAxisCount: 4,
                      childAspectRatio: 2.2,
                      padding: const EdgeInsets.all(12),
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      children: [
                        for (final s in saidas)
                          _Horario(
                            saida: s,
                            proxima: identical(s, proxima),
                            passou: hoje && minutosAte(s, agora) < 0,
                          ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                [
                  if (temCargas) '* viagem que também leva carga',
                  'Fonte: $fonteBarcas. Feriados: grade de domingo.',
                ].join('   '),
                style: tema.textTheme.labelSmall,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _curto(EstacaoBarca e) => e.nome.split(' (').first;
}

class _Horario extends StatelessWidget {
  const _Horario({
    required this.saida,
    required this.proxima,
    required this.passou,
  });
  final SaidaBarca saida;
  final bool proxima;
  final bool passou;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: proxima ? cores.primaryContainer : cores.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: proxima ? Border.all(color: cores.primary, width: 2) : null,
      ),
      child: Center(
        child: Text(
          '${horaMinuto(saida.minuto)}${saida.cargas ? '*' : ''}',
          style: TextStyle(
            fontWeight: proxima ? FontWeight.bold : FontWeight.normal,
            color: passou
                ? cores.onSurface.withValues(alpha: 0.4)
                : cores.onSurface,
            decoration: passou ? TextDecoration.lineThrough : null,
          ),
        ),
      ),
    );
  }
}

/// Ícone de estação de barca, usado no mapa.
class SeloBarca extends StatelessWidget {
  const SeloBarca({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _corBarca,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
    ),
    child: const Icon(Icons.directions_boat, size: 18, color: Colors.white),
  );
}

/// Ficha de uma estação de barca (aberta pelo mapa).
void mostrarEstacaoBarca(BuildContext context, EstacaoBarca e) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final agora = DateTime.now();
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estação ${e.nome}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              for (final (l, deA) in linhasDaEstacao(e))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.directions_boat, color: _corBarca),
                  title: Text('Para ${l.destino(deA).nome}'),
                  subtitle: Text(
                    'Próxima: ${textoProximaSaida(l, deA, agora)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            TelaLinhaBarca(linha: l, saindoDeA: deA),
                      ),
                    );
                  },
                ),
              Text(
                'Fonte: $fonteBarcas',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Distância (em metros) até a estação, para o planejador.
double metrosAte(LatLng a, EstacaoBarca e) =>
    const Distance().as(LengthUnit.Meter, a, e.posicao);
