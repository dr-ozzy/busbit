import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../dados/busca_enderecos.dart';
import '../dados/linha.dart';
import '../dados/lugares.dart';
import '../dados/pontos_conhecidos.dart';
import '../dados/repositorio_linhas.dart';
import 'tela_marcar_mapa.dart';
import 'tela_viagem.dart';
import 'tela_linha.dart';
import 'tela_linhas.dart';
import 'tela_parada.dart';

/// O que a busca deve fazer com o lugar escolhido.
enum ModoBusca { destino, origem, definirCasa, definirTrabalho }

/// Busca de destino: lugares conhecidos, paradas e linhas no próprio celular
/// (enquanto digita) e endereços pela internet: busca rápida quando a pessoa
/// para de digitar e busca completa ao tocar em "Buscar endereço".
class TelaBusca extends StatefulWidget {
  const TelaBusca({super.key, this.modo = ModoBusca.destino});
  final ModoBusca modo;

  @override
  State<TelaBusca> createState() => _TelaBuscaState();
}

class _TelaBuscaState extends State<TelaBusca> {
  final _texto = TextEditingController();
  List<Linha> _linhas = const [];
  List<IndiceParada> _paradas = const [];
  List<Lugar>? _enderecos;
  List<Lugar> _conhecidos = const [];
  bool _buscandoEndereco = false;
  String? _erroEndereco;
  Timer? _pausa;

  @override
  void initState() {
    super.initState();
    final repo = RepositorioLinhas.instancia;
    repo.linhas().then((l) {
      if (mounted) setState(() => _linhas = l);
    });
    repo.paradas().then((p) {
      if (mounted) setState(() => _paradas = p.values.toList());
    });
  }

  @override
  void dispose() {
    _pausa?.cancel();
    _texto.dispose();
    super.dispose();
  }

  List<String> get _termos =>
      semAcentos(_texto.text).toLowerCase().split(RegExp(r'\s+'))
        ..removeWhere((t) => t.isEmpty);

  Future<void> _buscarConhecidos() async {
    final texto = _texto.text;
    final r = await PontosConhecidos.instancia.buscar(texto);
    if (mounted && texto == _texto.text) setState(() => _conhecidos = r);
  }

  /// Busca rápida (só Photon), 1 segundo depois de a pessoa parar de digitar.
  void _agendarBuscaRapida() {
    _pausa?.cancel();
    if (_texto.text.trim().length < 4) return;
    _pausa = Timer(const Duration(seconds: 1), () async {
      final texto = _texto.text;
      try {
        final r = await BuscaEnderecos.instancia.buscar(texto, rapida: true);
        if (mounted && texto == _texto.text && !_buscandoEndereco) {
          setState(() => _enderecos = r);
        }
      } catch (_) {
        // Sem internet: a pessoa ainda pode tocar em "Buscar endereço".
      }
    });
  }

  Future<void> _buscarEndereco() async {
    if (_texto.text.trim().length < 3) return;
    _pausa?.cancel();
    FocusScope.of(context).unfocus();
    final texto = _texto.text;
    setState(() {
      _buscandoEndereco = true;
      _erroEndereco = null;
    });
    try {
      final r = await BuscaEnderecos.instancia.buscar(texto);
      if (mounted && texto == _texto.text) setState(() => _enderecos = r);
    } catch (_) {
      if (mounted) {
        setState(
          () => _erroEndereco =
              'Não foi possível buscar o endereço. Verifique a internet.',
        );
      }
    } finally {
      if (mounted) setState(() => _buscandoEndereco = false);
    }
  }

  Future<void> _escolher(Lugar lugar) async {
    final salvos = LugaresSalvos.instancia;
    switch (widget.modo) {
      case ModoBusca.definirCasa:
        await salvos.definirCasa(lugar);
        if (mounted) Navigator.of(context).pop();
      case ModoBusca.definirTrabalho:
        await salvos.definirTrabalho(lugar);
        if (mounted) Navigator.of(context).pop();
      case ModoBusca.origem:
        Navigator.of(context).pop(lugar);
      case ModoBusca.destino:
        await salvos.adicionarRecente(lugar);
        if (!mounted) return;
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => TelaViagem(destino: lugar)),
        );
    }
  }

  /// Abre o mapa com um pino; começa no primeiro endereço achado, se houver,
  /// para a pessoa só corrigir a posição.
  Future<void> _marcarNoMapa() async {
    FocusScope.of(context).unfocus();
    final lugar = await Navigator.of(context).push<Lugar>(
      MaterialPageRoute(
        builder: (_) =>
            TelaMarcarNoMapa(inicio: _enderecos?.firstOrNull?.posicao),
      ),
    );
    if (lugar != null && mounted) await _escolher(lugar);
  }

  Widget _itemMarcarNoMapa({String? titulo}) => ListTile(
    leading: const Icon(Icons.edit_location_alt_outlined),
    title: Text(titulo ?? 'Marcar no mapa'),
    subtitle: const Text('Arraste o mapa e escolha o ponto exato'),
    onTap: _marcarNoMapa,
  );

  @override
  Widget build(BuildContext context) {
    final termos = _termos;
    final tema = Theme.of(context);
    final paradas = termos.isEmpty
        ? const <IndiceParada>[]
        : [
            for (final p in _paradas)
              if (termos.every(
                semAcentos(p.parada.nome).toLowerCase().contains,
              ))
                p,
          ].take(8).toList();
    final linhas = termos.isEmpty || widget.modo != ModoBusca.destino
        ? const <Linha>[]
        : [
            for (final l in _linhas)
              if (termos.every(l.textoBusca.contains)) l,
          ].take(6).toList();
    final titulo = switch (widget.modo) {
      ModoBusca.destino => 'Para onde você quer ir?',
      ModoBusca.origem => 'De onde você sai?',
      ModoBusca.definirCasa => 'Endereço de casa',
      ModoBusca.definirTrabalho => 'Endereço do trabalho',
    };

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _texto,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: titulo,
            border: InputBorder.none,
          ),
          onChanged: (_) {
            setState(() => _enderecos = null);
            _buscarConhecidos();
            _agendarBuscaRapida();
          },
          onSubmitted: (_) => _buscarEndereco(),
        ),
        actions: [
          if (_texto.text.isNotEmpty)
            IconButton(
              tooltip: 'Limpar',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() {
                _pausa?.cancel();
                _texto.clear();
                _enderecos = null;
                _conhecidos = const [];
              }),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            if (termos.isEmpty &&
                (widget.modo == ModoBusca.destino ||
                    widget.modo == ModoBusca.origem))
              ..._sugestoes(context),
            if (termos.isNotEmpty && _conhecidos.isNotEmpty) ...[
              _Cabecalho('Lugares'),
              for (final l in _conhecidos)
                ListTile(
                  leading: const Icon(Icons.location_city_outlined),
                  title: Text(l.nome),
                  subtitle: l.detalhe == null ? null : Text(l.detalhe!),
                  onTap: () => _escolher(l),
                ),
            ],
            if (_texto.text.trim().length >= 3)
              ListTile(
                leading: _buscandoEndereco
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.travel_explore),
                title: Text(
                  _enderecos == null
                      ? 'Buscar endereço: "${_texto.text.trim()}"'
                      : 'Não achou? Buscar em mais um serviço',
                ),
                subtitle: const Text(
                  'Ruas e números; usa a internet (OpenStreetMap)',
                ),
                onTap: _buscandoEndereco ? null : _buscarEndereco,
              ),
            if (_erroEndereco != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  _erroEndereco!,
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ),
            if (_enderecos != null) ...[
              _Cabecalho('Endereços'),
              if (_enderecos!.isEmpty)
                const ListTile(
                  title: Text(
                    'Nenhum endereço encontrado em Niterói ou no Rio.',
                  ),
                ),
              for (final l in _enderecos!)
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(l.nome),
                  subtitle: l.detalhe == null ? null : Text(l.detalhe!),
                  onTap: () => _escolher(l),
                ),
              _itemMarcarNoMapa(titulo: 'Lugar errado? Marcar no mapa'),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  fonteEnderecos,
                  style: tema.textTheme.labelSmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            if (paradas.isNotEmpty) ...[
              _Cabecalho('Paradas'),
              for (final p in paradas)
                ListTile(
                  leading: const Icon(Icons.signpost_outlined),
                  title: Text(p.parada.nome),
                  subtitle: Text(
                    '${p.passagens.map((x) => x.linha.numero).toSet().take(6).join(', ')}'
                    ' · ${p.passagens.first.linha.cidade.nome}',
                  ),
                  trailing: widget.modo == ModoBusca.destino
                      ? IconButton(
                          tooltip: 'Ver próximas chegadas',
                          icon: const Icon(Icons.schedule),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => TelaParada(indice: p),
                            ),
                          ),
                        )
                      : null,
                  onTap: () => _escolher(
                    Lugar(
                      nome: p.parada.nome,
                      detalhe: 'Parada de ônibus',
                      posicao: p.parada.posicao,
                    ),
                  ),
                ),
            ],
            if (linhas.isNotEmpty) ...[
              _Cabecalho('Linhas'),
              for (final l in linhas)
                ListTile(
                  leading: SeloLinha(linha: l),
                  title: Text(l.nome),
                  subtitle: Text(l.cidade.nome),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TelaLinha(linha: l),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _sugestoes(BuildContext context) {
    final salvos = LugaresSalvos.instancia;
    return [
      if (salvos.casa case final c?)
        ListTile(
          leading: const Icon(Icons.home_outlined),
          title: const Text('Casa'),
          subtitle: Text(c.nome),
          onTap: () => _escolher(c),
        ),
      if (salvos.trabalho case final t?)
        ListTile(
          leading: const Icon(Icons.work_outline),
          title: const Text('Trabalho'),
          subtitle: Text(t.nome),
          onTap: () => _escolher(t),
        ),
      _itemMarcarNoMapa(),
      if (salvos.recentes.isNotEmpty) ...[
        _Cabecalho('Recentes'),
        for (final r in salvos.recentes)
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(r.nome),
            subtitle: r.detalhe == null ? null : Text(r.detalhe!),
            onTap: () => _escolher(r),
          ),
      ],
      const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'Digite o nome de um lugar, uma parada, um número de linha ou um '
          'endereço. Lugares conhecidos, paradas e linhas aparecem enquanto você '
          'digita. Endereços aparecem quando você para de digitar; se não '
          'achar, toque em "Buscar endereço" ou na tecla de busca do teclado.',
        ),
      ),
    ];
  }
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(texto, style: Theme.of(context).textTheme.titleSmall),
  );
}
