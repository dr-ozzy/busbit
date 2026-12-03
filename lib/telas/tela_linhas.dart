import 'package:material_ui/material_ui.dart';

import '../dados/linha.dart';
import '../dados/repositorio_linhas.dart';
import 'tela_linha.dart';

/// Lista de linhas de Niterói e do Rio, com busca por número ou nome.
class TelaLinhas extends StatefulWidget {
  const TelaLinhas({super.key, this.aoEscolher});

  /// Quando informado, tocar numa linha chama esta função em vez de abrir o
  /// detalhe (usado para escolher a linha que aparece no mapa).
  final ValueChanged<Linha>? aoEscolher;

  @override
  State<TelaLinhas> createState() => _TelaLinhasState();
}

class _TelaLinhasState extends State<TelaLinhas> {
  final _repositorio = RepositorioLinhas.instancia;
  late Future<List<Linha>> _linhas = _repositorio.linhas();
  String _busca = '';
  Cidade? _cidade;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<List<Linha>>(
        future: _linhas,
        builder: (context, estado) {
          if (estado.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final todas = estado.data ?? const <Linha>[];
          final termos = semAcentos(_busca).toLowerCase().split(RegExp(r'\s+'))
            ..removeWhere((t) => t.isEmpty);
          final filtradas = [
            for (final l in todas)
              if ((_cidade == null || l.cidade == _cidade) &&
                  termos.every(l.textoBusca.contains))
                l,
          ];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: SearchBar(
                  hintText: 'Buscar linha por número ou nome',
                  leading: const Icon(Icons.search),
                  onChanged: (t) => setState(() => _busca = t),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<Cidade?>(
                  segments: const [
                    ButtonSegment(value: null, label: Text('Todas')),
                    ButtonSegment(
                      value: Cidade.niteroi,
                      label: Text('Niterói'),
                    ),
                    ButtonSegment(value: Cidade.rio, label: Text('Rio')),
                  ],
                  selected: {_cidade},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _cidade = s.first),
                ),
              ),
              if (_repositorio.avisoNiteroi ?? _repositorio.avisoRio
                  case final aviso?)
                MaterialBanner(
                  content: Text(aviso),
                  actions: [
                    TextButton(
                      onPressed: () =>
                          setState(() => _linhas = _repositorio.recarregar()),
                      child: const Text('Tentar de novo'),
                    ),
                  ],
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${filtradas.length} linhas',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
              Expanded(
                child: filtradas.isEmpty
                    ? const Center(child: Text('Nenhuma linha encontrada.'))
                    : ListView.builder(
                        itemCount: filtradas.length,
                        itemBuilder: (context, i) => _ItemLinha(
                          linha: filtradas[i],
                          aoEscolher: widget.aoEscolher,
                        ),
                      ),
              ),
              const _Fontes(),
            ],
          );
        },
      ),
    );
  }
}

class _ItemLinha extends StatelessWidget {
  const _ItemLinha({required this.linha, this.aoEscolher});
  final Linha linha;
  final ValueChanged<Linha>? aoEscolher;

  @override
  Widget build(BuildContext context) {
    final tipo = switch (linha.tipo) {
      TipoLinha.brt => 'BRT',
      TipoLinha.metro => 'metrô',
      TipoLinha.vlt => 'VLT',
      TipoLinha.onibus => 'ônibus',
    };
    return ListTile(
      leading: SeloLinha(linha: linha),
      title: Text(linha.nome, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text('${linha.cidade.nome} · $tipo'),
      trailing: Icon(
        aoEscolher == null ? Icons.chevron_right : Icons.map_outlined,
      ),
      onTap: () => aoEscolher != null
          ? aoEscolher!(linha)
          : Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => TelaLinha(linha: linha)),
            ),
    );
  }
}

/// Retângulo com o número da linha, na cor da cidade ou da própria linha.
class SeloLinha extends StatelessWidget {
  const SeloLinha({super.key, required this.linha});
  final Linha linha;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 56),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: corDaLinha(linha),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        linha.numero,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: corDoTextoSobre(corDaLinha(linha)),
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

Color corDaLinha(Linha l) => switch (l) {
  Linha(cor: final c?) => Color(c),
  Linha(cidade: Cidade.niteroi) => const Color(0xFF00796B),
  Linha(tipo: TipoLinha.brt) => const Color(0xFF6A1B9A),
  Linha(tipo: TipoLinha.metro) => const Color(0xFFF57C00),
  Linha(tipo: TipoLinha.vlt) => const Color(0xFF1565C0),
  _ => const Color(0xFFC2185B),
};

/// Preto ou branco, o que tiver mais contraste com o fundo.
Color corDoTextoSobre(Color fundo) =>
    fundo.computeLuminance() > 0.45 ? Colors.black : Colors.white;

class _Fontes extends StatelessWidget {
  const _Fontes();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        'Fontes: $fonteNiteroi; $fonteRio; MetrôRio; VLT Carioca',
        style: Theme.of(context).textTheme.labelSmall,
        textAlign: TextAlign.center,
      ),
    );
  }
}
