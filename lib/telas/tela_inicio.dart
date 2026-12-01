import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/atualizacao.dart';

import '../dados/chegadas.dart';
import '../dados/favoritos.dart';
import '../dados/linha.dart';
import '../dados/lugares.dart';
import '../dados/repositorio_linhas.dart';
import '../dados/tempo_real.dart';
import 'cena_pixel.dart';
import 'tela_busca.dart';
import 'tela_viagem.dart';
import 'tela_linha.dart';
import 'tela_linhas.dart';
import 'tela_parada.dart';

/// Tela principal: "Para onde você quer ir?" e, abaixo, os atalhos da pessoa.
class TelaInicio extends StatefulWidget {
  const TelaInicio({super.key});

  @override
  State<TelaInicio> createState() => _TelaInicioState();
}

class _TelaInicioState extends State<TelaInicio> {
  Map<String, IndiceParada> _paradas = const {};
  Map<String, Linha> _linhas = const {};

  @override
  void initState() {
    super.initState();
    final repo = RepositorioLinhas.instancia;
    repo.paradas().then((p) {
      if (mounted) setState(() => _paradas = p);
    });
    repo.linhas().then((l) {
      if (mounted) setState(() => _linhas = {for (final x in l) x.id: x});
    });
    Atualizacao.instancia.verificar();
  }

  void _abrir(Widget tela) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => tela));

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        LugaresSalvos.instancia,
        Favoritos.instancia,
        TempoReal.instancia,
        Atualizacao.instancia,
      ]),
      builder: (context, _) {
        final salvos = LugaresSalvos.instancia;
        final fav = Favoritos.instancia;
        final paradasFav = [for (final id in fav.paradas) ?_paradas[id]];
        final linhasFav = [for (final id in fav.linhas) ?_linhas[id]];
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Cabecalho(aoTocar: () => _abrir(const TelaBusca())),
            ),
            SliverList.list(
              children: [
                if (Atualizacao.instancia.aviso case final v?)
                  AvisoAtualizacao(versao: v),
                _Titulo('Atalhos'),
                _AtalhoLugar(
                  icone: Icons.home_outlined,
                  rotulo: 'Casa',
                  lugar: salvos.casa,
                  aoTocar: () => _abrir(
                    salvos.casa == null
                        ? const TelaBusca(modo: ModoBusca.definirCasa)
                        : TelaViagem(destino: salvos.casa!),
                  ),
                  aoEditar: () =>
                      _abrir(const TelaBusca(modo: ModoBusca.definirCasa)),
                ),
                _AtalhoLugar(
                  icone: Icons.work_outline,
                  rotulo: 'Trabalho',
                  lugar: salvos.trabalho,
                  aoTocar: () => _abrir(
                    salvos.trabalho == null
                        ? const TelaBusca(modo: ModoBusca.definirTrabalho)
                        : TelaViagem(destino: salvos.trabalho!),
                  ),
                  aoEditar: () =>
                      _abrir(const TelaBusca(modo: ModoBusca.definirTrabalho)),
                ),
                _Titulo('Paradas favoritas'),
                if (paradasFav.isEmpty)
                  const _Dica(
                    'Toque na estrela de uma parada para ela aparecer aqui, '
                    'com as próximas chegadas.',
                  ),
                for (final p in paradasFav)
                  _ParadaFavorita(
                    indice: p,
                    aoTocar: () => _abrir(TelaParada(indice: p)),
                  ),
                _Titulo('Linhas favoritas'),
                if (linhasFav.isEmpty)
                  const _Dica(
                    'Toque na estrela de uma linha para ela aparecer aqui.',
                  ),
                for (final l in linhasFav)
                  ListTile(
                    leading: SeloLinha(linha: l),
                    title: Text(
                      l.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(() {
                      final n = TempoReal.instancia.daLinha(l).length;
                      return n == 0
                          ? l.cidade.nome
                          : '${l.cidade.nome} · $n ao vivo agora';
                    }()),
                    onTap: () => _abrir(TelaLinha(linha: l)),
                  ),
                if (salvos.recentes.isNotEmpty) ...[
                  _Titulo('Destinos recentes'),
                  for (final r in salvos.recentes)
                    ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(r.nome),
                      subtitle: r.detalhe == null ? null : Text(r.detalhe!),
                      onTap: () => _abrir(TelaViagem(destino: r)),
                    ),
                ],
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'O BusBit é livre, sem propaganda e sem rastreadores. '
                    'Favoritos e endereços ficam só neste celular.',
                    style: tema.textTheme.labelSmall,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho({required this.aoTocar});
  final VoidCallback aoTocar;

  /// Contorno escuro em 8 direções, para o texto ler bem sobre o céu e as nuvens.
  static const _contorno = [
    Shadow(color: Color(0xFF263248), offset: Offset(1.5, 0)),
    Shadow(color: Color(0xFF263248), offset: Offset(-1.5, 0)),
    Shadow(color: Color(0xFF263248), offset: Offset(0, 1.5)),
    Shadow(color: Color(0xFF263248), offset: Offset(0, -1.5)),
    Shadow(color: Color(0xFF263248), offset: Offset(1.5, 1.5)),
    Shadow(color: Color(0xFF263248), offset: Offset(-1.5, 1.5)),
    Shadow(color: Color(0xFF263248), offset: Offset(1.5, -1.5)),
    Shadow(color: Color(0xFF263248), offset: Offset(-1.5, -1.5)),
  ];

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final topo = MediaQuery.paddingOf(context).top;
    // Relógio e ícones do Android em branco sobre o céu da cena.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: topo + 170,
            child: Stack(
              children: [
                Positioned.fill(child: CenaPixel(margemTopo: topo)),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, topo + 12, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BusBit',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              shadows: _contorno,
                            ),
                      ),
                      const Text(
                        'Niterói e Rio',
                        style: TextStyle(
                          color: Colors.white,
                          shadows: _contorno,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Material(
                color: cores.surface,
                borderRadius: BorderRadius.circular(28),
                elevation: 3,
                child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: aoTocar,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search, color: cores.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Para onde você quer ir?',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(texto, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Dica extends StatelessWidget {
  const _Dica(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Text(
      texto,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

class _AtalhoLugar extends StatelessWidget {
  const _AtalhoLugar({
    required this.icone,
    required this.rotulo,
    required this.lugar,
    required this.aoTocar,
    required this.aoEditar,
  });

  final IconData icone;
  final String rotulo;
  final Lugar? lugar;
  final VoidCallback aoTocar;
  final VoidCallback aoEditar;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icone),
      title: Text(rotulo),
      subtitle: Text(lugar?.nome ?? 'Toque para definir'),
      trailing: lugar == null
          ? const Icon(Icons.chevron_right)
          : IconButton(
              tooltip: 'Mudar $rotulo',
              icon: const Icon(Icons.edit_outlined),
              onPressed: aoEditar,
            ),
      onTap: aoTocar,
    );
  }
}

class _ParadaFavorita extends StatelessWidget {
  const _ParadaFavorita({required this.indice, required this.aoTocar});
  final IndiceParada indice;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final chegadas = calcularChegadas(
      indice.passagens,
      TempoReal.instancia.daLinha,
      DateTime.now(),
    );
    // Uma linha aparece uma vez só (o sentido com a chegada mais próxima).
    final vistas = <String>{};
    final resumo = [
      for (final c in chegadas)
        if (vistas.add(c.linha.id)) c,
    ].take(3);
    return ListTile(
      leading: const Icon(Icons.signpost_outlined),
      title: Text(
        indice.parada.nome,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        resumo
            .map((c) {
              final quando = switch (c.confianca) {
                Confianca.aoVivo =>
                  c.minutos.first <= 1 ? 'chegando' : '${c.minutos.first} min',
                Confianca.tabela => 'a cada ${c.intervalo} min',
                Confianca.semHorario => 'sem horário',
              };
              return '${c.linha.numero}: $quando';
            })
            .join('   '),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: aoTocar,
    );
  }
}

/// Cartão "Nova versão" no alto da tela inicial.
class AvisoAtualizacao extends StatelessWidget {
  const AvisoAtualizacao({super.key, required this.versao});
  final VersaoPublicada versao;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      color: cores.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.system_update, color: cores.onPrimaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Nova versão do BusBit: ${versao.versao}',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(color: cores.onPrimaryContainer),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 36, top: 4, right: 8),
              child: Text(
                'Baixe o arquivo e toque em Atualizar. Seus favoritos '
                'continuam no celular.',
                style: TextStyle(color: cores.onPrimaryContainer),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: Atualizacao.instancia.dispensar,
                  child: const Text('Agora não'),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.download),
                  label: const Text('Baixar atualização'),
                  onPressed: () => launchUrl(
                    Uri.parse(versao.endereco),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
