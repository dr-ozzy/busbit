import 'dart:async';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/chegadas.dart';
import '../dados/linha.dart';
import '../dados/localizacao.dart';
import '../dados/lugares.dart';
import '../dados/nitbike.dart';
import '../dados/planejador.dart';
import '../dados/repositorio_linhas.dart';
import '../dados/tempo_real.dart';
import '../dados/barcas.dart';
import 'tela_barcas.dart';
import 'tela_busca.dart';
import 'tela_itinerario.dart';
import 'tela_linhas.dart';

/// Viagem até um destino: opções com um ônibus (a pé + ônibus + a pé).
class TelaViagem extends StatefulWidget {
  const TelaViagem({super.key, required this.destino});
  final Lugar destino;

  @override
  State<TelaViagem> createState() => _TelaViagemState();
}

class _TelaViagemState extends State<TelaViagem> {
  /// Nula = "minha localização".
  Lugar? _origemEscolhida;
  LatLng? _posicao;
  String? _erroOrigem;
  bool _localizando = false;
  Map<String, IndiceParada>? _paradas;
  List<OpcaoViagem>? _opcoes;
  Timer? _recalculo;
  DateTime _ultimoCalculo = DateTime.fromMillisecondsSinceEpoch(0);

  LatLng? get _origem => _origemEscolhida?.posicao ?? _posicao;

  @override
  void initState() {
    super.initState();
    RepositorioLinhas.instancia.paradas().then((p) {
      _paradas = p;
      _calcular();
    });
    TempoReal.instancia.addListener(_aoAtualizarOnibus);
    PreferenciasViagem.instancia.addListener(_calcular);
    FonteNitBike.instancia.addListener(_calcular);
    FonteNitBike.instancia.comecarAUsar();
    _usarMinhaLocalizacao();
  }

  @override
  void dispose() {
    TempoReal.instancia.removeListener(_aoAtualizarOnibus);
    PreferenciasViagem.instancia.removeListener(_calcular);
    FonteNitBike.instancia.removeListener(_calcular);
    FonteNitBike.instancia.pararDeUsar();
    _recalculo?.cancel();
    super.dispose();
  }

  /// As esperas ao vivo mudam a cada atualização dos ônibus; recalcula no máximo
  /// a cada 15 s.
  void _aoAtualizarOnibus() {
    final desde = DateTime.now().difference(_ultimoCalculo);
    if (desde > const Duration(seconds: 15)) {
      _calcular();
    } else {
      _recalculo?.cancel();
      _recalculo = Timer(const Duration(seconds: 15) - desde, _calcular);
    }
  }

  Future<void> _usarMinhaLocalizacao() async {
    setState(() {
      _origemEscolhida = null;
      _localizando = true;
      _erroOrigem = null;
    });
    try {
      final p = await Localizacao.instancia.posicaoAtual();
      if (!mounted) return;
      setState(() => _posicao = p);
      _calcular();
    } on ErroLocalizacao catch (e) {
      if (mounted) setState(() => _erroOrigem = e.mensagem);
    } finally {
      if (mounted) setState(() => _localizando = false);
    }
  }

  void _calcular() {
    final origem = _origem, paradas = _paradas;
    if (origem == null || paradas == null || !mounted) return;
    _ultimoCalculo = DateTime.now();
    setState(() {
      _opcoes = planejarViagem(
        origem: origem,
        destino: widget.destino.posicao,
        paradas: paradas,
        nitBike: FonteNitBike.instancia.estacoes,
        veiculosDaLinha: TempoReal.instancia.daLinha,
        preferencias: PreferenciasViagem.instancia,
      );
    });
  }

  Future<void> _escolherOrigem() async {
    final salvos = LugaresSalvos.instancia;
    final escolha = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.my_location),
              title: const Text('Minha localização'),
              onTap: () => Navigator.pop(context, 'local'),
            ),
            if (salvos.casa case final c?)
              ListTile(
                leading: const Icon(Icons.home_outlined),
                title: const Text('Casa'),
                subtitle: Text(c.nome),
                onTap: () => Navigator.pop(context, c),
              ),
            if (salvos.trabalho case final t?)
              ListTile(
                leading: const Icon(Icons.work_outline),
                title: const Text('Trabalho'),
                subtitle: Text(t.nome),
                onTap: () => Navigator.pop(context, t),
              ),
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('Buscar outro lugar'),
              onTap: () => Navigator.pop(context, 'buscar'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || escolha == null) return;
    if (escolha == 'local') {
      await _usarMinhaLocalizacao();
      return;
    }
    Lugar? lugar = escolha is Lugar ? escolha : null;
    if (escolha == 'buscar') {
      lugar = await Navigator.of(context).push<Lugar>(
        MaterialPageRoute(
          builder: (_) => const TelaBusca(modo: ModoBusca.origem),
        ),
      );
    }
    if (lugar == null || !mounted) return;
    setState(() {
      _origemEscolhida = lugar;
      _erroOrigem = null;
    });
    _calcular();
  }

  void _preferencias() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListenableBuilder(
        listenable: PreferenciasViagem.instancia,
        builder: (context, _) {
          final p = PreferenciasViagem.instancia;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Caminhada',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  const Text('Tempo máximo a pé em cada trecho'),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: [
                      for (final m in PreferenciasViagem.opcoesMinutos)
                        ButtonSegment(value: m, label: Text('$m min')),
                    ],
                    selected: {p.maxCaminhadaMin},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => p.definir(maxMinutos: s.first),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ritmo lento'),
                    subtitle: const Text(
                      'Conta o dobro do tempo para cada trecho a pé',
                    ),
                    value: p.ritmoLento,
                    onChanged: (v) => p.definir(lento: v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Usar NitBike nas rotas'),
                    subtitle: const Text(
                      'Desative em dias de chuva ou se não usar bicicleta',
                    ),
                    value: p.usarNitBike,
                    onChanged: (v) => p.definir(nitBike: v),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _salvar(bool casa) async {
    final salvos = LugaresSalvos.instancia;
    if (casa) {
      await salvos.definirCasa(widget.destino);
    } else {
      await salvos.definirTrabalho(widget.destino);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(casa ? 'Casa salva.' : 'Trabalho salvo.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final opcoes = _opcoes;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Viagem'),
        actions: [
          IconButton(
            tooltip: 'Preferências de caminhada',
            icon: const Icon(Icons.directions_walk),
            onPressed: _preferencias,
          ),
          PopupMenuButton<bool>(
            tooltip: 'Salvar destino',
            onSelected: _salvar,
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: true,
                child: Text('Salvar destino como Casa'),
              ),
              PopupMenuItem(
                value: false,
                child: Text('Salvar destino como Trabalho'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Card(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.trip_origin,
                      color: tema.colorScheme.primary,
                    ),
                    title: Text(_origemEscolhida?.nome ?? 'Minha localização'),
                    subtitle: const Text('De onde · toque para mudar'),
                    trailing: _localizando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.expand_more),
                    onTap: _escolherOrigem,
                  ),
                  const Divider(height: 1, indent: 56),
                  ListTile(
                    leading: Icon(Icons.place, color: tema.colorScheme.error),
                    title: Text(widget.destino.nome),
                    subtitle: Text(widget.destino.detalhe ?? 'Para onde'),
                  ),
                ],
              ),
            ),
            ListenableBuilder(
              listenable: PreferenciasViagem.instancia,
              builder: (context, _) {
                final p = PreferenciasViagem.instancia;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          avatar: const Icon(Icons.pedal_bike, size: 18),
                          label: Text(
                            p.usarNitBike ? 'NitBike ativo' : 'NitBike desativado',
                          ),
                          selected: p.usarNitBike,
                          onSelected: (v) => p.definir(nitBike: v),
                        ),
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(Icons.directions_walk, size: 18),
                          label: Text(
                            'Até ${p.maxCaminhadaMin} min a pé${p.ritmoLento ? ' (lento)' : ''}',
                          ),
                          onPressed: _preferencias,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Expanded(child: _conteudo(context, opcoes)),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Tempos estimados pelo BusBit. Inclui ônibus municipais, '
                'barcas, NitBike, metrô e VLT (intermunicipais e SuperVia ainda não entram).',
                style: tema.textTheme.labelSmall,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _conteudo(BuildContext context, List<OpcaoViagem>? opcoes) {
    if (_erroOrigem != null && _origem == null) {
      return _Mensagem(
        icone: Icons.location_off_outlined,
        texto: _erroOrigem!,
        botao: 'Escolher de onde sai',
        aoTocar: _escolherOrigem,
      );
    }
    if (opcoes == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final onibus = opcoes.where((o) => !o.aPe).toList();
    if (onibus.isEmpty) {
      return ListView(
        children: [
          _Mensagem(
            icone: Icons.directions_bus_outlined,
            texto:
                'Não achamos trajeto (direto ou com troca) com até '
                '${PreferenciasViagem.instancia.maxCaminhadaMin} min a pé em cada ponta. '
                'Aumente o tempo de caminhada ou escolha outro ponto de partida.',
            botao: 'Preferências de caminhada',
            aoTocar: _preferencias,
          ),
          for (final o in opcoes) _CartaoOpcao(opcao: o),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 8),
      children: [for (final o in opcoes) _CartaoOpcao(opcao: o)],
    );
  }
}

class _Mensagem extends StatelessWidget {
  const _Mensagem({
    required this.icone,
    required this.texto,
    required this.botao,
    required this.aoTocar,
  });
  final IconData icone;
  final String texto;
  final String botao;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Icon(icone, size: 40),
        const SizedBox(height: 12),
        Text(texto, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton.tonal(onPressed: aoTocar, child: Text(botao)),
      ],
    ),
  );
}

String _nomeModal(Linha l) => switch (l.tipo) {
  TipoLinha.metro => 'Metrô',
  TipoLinha.vlt => 'VLT',
  TipoLinha.brt => 'BRT',
  TipoLinha.onibus => 'Ônibus',
};

/// Texto da espera na parada de embarque, com o nível de confiança.
String textoEspera(Chegada? e, {Linha? linha}) {
  final modal = linha == null ? 'Ônibus' : _nomeModal(linha);
  return switch (e?.confianca) {
    Confianca.aoVivo =>
      e!.minutos.first <= 1
          ? '$modal chegando (ao vivo)'
          : '$modal em ${e.minutos.first} min (ao vivo)',
    Confianca.tabela => 'Passa a cada ${e!.intervalo} min (previsto pela tabela)',
    _ => 'Sem horário agora',
  };
}

String _textoTarifas(OpcaoViagem o) {
  if (o.porNitBike) return 'NitBike (cadastro gratuito no app NitBike)';
  final valores = <String>[];
  var soma = 0.0;
  var algumaSemPreco = false;
  var temBike = false;
  for (final t in o.trechos) {
    if (t.porNitBike) {
      temBike = true;
      continue;
    }
    final tar = t.tarifa;
    if (tar == null) {
      algumaSemPreco = true;
    } else {
      soma += tar.menorValor;
      valores.add(reais(tar.menorValor));
    }
  }
  if (valores.isEmpty) return 'Preço da passagem não informado';
  if (o.trechos.length == 1) {
    final tar = o.trechos.first.tarifa!;
    return o.porBarca
        ? 'Passagem: ${reais(tar.valor)}'
        : 'Passagem: ${textoTarifa(tar)}';
  }
  final prefixo = algumaSemPreco ? 'Passagens (parcial)' : 'Passagens';
  final extraBike = temBike ? ' + NitBike' : '';
  return '$prefixo: ${valores.join(' + ')} (~${reais(soma)}$extraBike)';
}

class _SeloNitBike extends StatelessWidget {
  const _SeloNitBike();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: const Color(0xFF00897B),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.pedal_bike, color: Colors.white, size: 18),
    );
  }
}

class _CartaoOpcao extends StatelessWidget {
  const _CartaoOpcao({required this.opcao});
  final OpcaoViagem opcao;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final agora = DateTime.now();
    final chegada = agora.add(Duration(minutes: opcao.totalMin));
    final semInfo = opcao.esperaMin == null;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => opcao.porBarca
                ? TelaLinhaBarca(
                    linha: opcao.barca!,
                    saindoDeA: opcao.barcaSaiDeA,
                  )
                : TelaItinerario(opcao: opcao),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(Icons.directions_walk, size: 20),
                        for (final t in opcao.trechos) ...[
                          const Icon(Icons.chevron_right, size: 18),
                          if (t.porNitBike)
                            const _SeloNitBike()
                          else if (t.porBarca)
                            const SizedBox(
                              width: 30,
                              height: 30,
                              child: SeloBarca(),
                            )
                          else
                            SeloLinha(linha: t.linha!),
                        ],
                        if (!opcao.aPe) ...[
                          const Icon(Icons.chevron_right, size: 18),
                          const Icon(Icons.directions_walk, size: 20),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${semInfo ? '' : '~'}${opcao.totalMin} min',
                        style: tema.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        semInfo
                            ? 'sem contar a espera'
                            : 'chega ~${horaMinuto(chegada.hour * 60 + chegada.minute)}',
                        style: tema.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (opcao.aPe)
                Text('Ir a pé: ${opcao.caminhadaInicialMin} min')
              else if (opcao.temTroca) ...[
                Text(
                  'Caminhe ${opcao.caminhadaInicialMin} min até ${opcao.embarque!.nome}',
                ),
                for (var i = 0; i < opcao.trechos.length; i++) ...[
                  if (i > 0)
                    Text(
                      opcao.caminhadasEntreMin[i - 1] == 0
                          ? 'Troque na mesma estação para ${opcao.trechos[i].embarque.nome}'
                          : 'Caminhe ${opcao.caminhadasEntreMin[i - 1]} min até ${opcao.trechos[i].embarque.nome}',
                      style: TextStyle(color: tema.colorScheme.onSurfaceVariant),
                    ),
                  _ResumoTrecho(trecho: opcao.trechos[i], agora: agora),
                ],
                Text('Caminhe ${opcao.caminhadaFinalMin} min até o destino'),
                const SizedBox(height: 4),
                _LinhaTarifa(texto: _textoTarifas(opcao)),
              ] else if (opcao.porNitBike) ...[
                Text(
                  'Caminhe ${opcao.caminhadaInicialMin} min até NitBike '
                  '${opcao.trechos.first.nitBikeOrigem!.nome} '
                  '(${opcao.trechos.first.nitBikeOrigem!.bicicletas} bicicletas)',
                ),
                Text(
                  'Pedale ~${opcao.viagemMin} min até NitBike '
                  '${opcao.trechos.first.nitBikeDestino!.nome} '
                  '(${opcao.trechos.first.nitBikeDestino!.vagas} vagas livres)',
                  style: TextStyle(
                    color: tema.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text('Caminhe ${opcao.caminhadaFinalMin} min até o destino'),
                const SizedBox(height: 4),
                _LinhaTarifa(texto: _textoTarifas(opcao)),
              ] else if (opcao.porBarca) ...[
                Text(
                  'Caminhe ${opcao.caminhadaInicialMin} min até a estação '
                  '${opcao.barca!.origem(opcao.barcaSaiDeA).nome}',
                ),
                Text(
                  switch (opcao.saidaBarca) {
                    final s? =>
                      'Barca às ${horaMinuto(s.minuto)} (em ${minutosAte(s, agora)} min, pela tabela)',
                    null => 'Sem mais barcas hoje nesse sentido',
                  },
                  style: TextStyle(
                    color: tema.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${opcao.barca!.nome} · travessia de até ${opcao.viagemMin} min',
                ),
                Text(
                  'Desça em ${opcao.barca!.destino(opcao.barcaSaiDeA).nome} e caminhe ${opcao.caminhadaFinalMin} min',
                ),
                const SizedBox(height: 4),
                _LinhaTarifa(texto: _textoTarifas(opcao)),
              ] else ...[
                Text(
                  'Caminhe ${opcao.caminhadaInicialMin} min até ${opcao.embarque!.nome}',
                ),
                Text(
                  textoEspera(opcao.espera, linha: opcao.linha),
                  style: TextStyle(
                    color: opcao.espera?.confianca == Confianca.aoVivo
                        ? const Color(0xFF2E7D32)
                        : tema.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${opcao.linha!.cidade == Cidade.rio ? 'Para ${opcao.sentido!.destino}' : opcao.linha!.nome}'
                  ' · ${opcao.viagemMin} min · ${opcao.pontos} pontos',
                ),
                Text(
                  'Desça em ${opcao.desembarque!.nome} e caminhe ${opcao.caminhadaFinalMin} min',
                ),
                const SizedBox(height: 4),
                _LinhaTarifa(texto: _textoTarifas(opcao)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ResumoTrecho extends StatelessWidget {
  const _ResumoTrecho({required this.trecho, required this.agora});
  final TrechoViagem trecho;
  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (trecho.porNitBike) {
      final a = trecho.nitBikeOrigem!;
      final b = trecho.nitBikeDestino!;
      return Text(
        'NitBike ${a.nome} (${a.bicicletas} bikes) · ${trecho.viagemMin} min → ${b.nome} (${b.vagas} vagas)',
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
    }
    if (trecho.porBarca) {
      final s = trecho.saidaBarca;
      final horario = s == null
          ? 'sem saída prevista'
          : 'barca às ${horaMinuto(s.minuto)}';
      return Text(
        '${trecho.barca!.nome} ($horario) · ${trecho.viagemMin} min → ${trecho.desembarque.nome}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
    }
    final l = trecho.linha!;
    final prefixo = switch (l.tipo) {
      TipoLinha.metro || TipoLinha.vlt => l.nome,
      _ => 'Linha ${l.numero} (${trecho.sentido!.destino})',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$prefixo · ${trecho.viagemMin} min · ${trecho.pontos} pontos → ${trecho.desembarque.nome}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        Text(
          textoEspera(trecho.espera, linha: l),
          style: TextStyle(
            color: trecho.espera?.confianca == Confianca.aoVivo
                ? const Color(0xFF2E7D32)
                : tema.colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _LinhaTarifa extends StatelessWidget {
  const _LinhaTarifa({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.payments_outlined, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            texto,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
