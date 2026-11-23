import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/avisos_chegada.dart';
import '../dados/chegadas.dart';
import '../dados/favoritos.dart';
import '../dados/linha.dart';
import '../dados/repositorio_linhas.dart';
import '../dados/tempo_real.dart';
import 'componentes_mapa.dart';
import 'tela_linha.dart';
import 'tela_linhas.dart';

/// Parada: linhas que passam e próximas chegadas, com o nível de confiança.
class TelaParada extends StatelessWidget {
  const TelaParada({super.key, required this.indice});
  final IndiceParada indice;

  @override
  Widget build(BuildContext context) {
    final parada = indice.parada;
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(parada.nome, maxLines: 2, overflow: TextOverflow.ellipsis),
        actions: [
          ListenableBuilder(
            listenable: Favoritos.instancia,
            builder: (context, _) {
              final fav = Favoritos.instancia.ehParadaFavorita(parada.id);
              return IconButton(
                tooltip: fav
                    ? 'Tirar dos favoritos'
                    : 'Adicionar aos favoritos',
                icon: Icon(fav ? Icons.star : Icons.star_outline),
                onPressed: () => Favoritos.instancia.alternarParada(parada.id),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            TempoReal.instancia,
            AvisosChegada.instancia,
          ]),
          builder: (context, _) {
            final t = TempoReal.instancia;
            final chegadas = calcularChegadas(
              indice.passagens,
              t.daLinha,
              DateTime.now(),
            );
            final onibusPerto = [
              for (final l in {for (final p in indice.passagens) p.linha})
                ...t.daLinha(l),
            ];
            return Column(
              children: [
                SizedBox(
                  height: 200,
                  child: Stack(
                    children: [
                      FlutterMap(
                        options: MapOptions(
                          initialCenter: parada.posicao,
                          initialZoom: 16,
                        ),
                        children: [
                          camadaMapaBase(),
                          CircleLayer(
                            circles: [
                              CircleMarker(
                                point: parada.posicao,
                                radius: 9,
                                color: tema.colorScheme.primary,
                                borderColor: Colors.white,
                                borderStrokeWidth: 3,
                              ),
                            ],
                          ),
                          MarkerLayer(
                            markers: [
                              for (final v in onibusPerto)
                                marcadorVeiculo(context, v),
                            ],
                          ),
                        ],
                      ),
                      const Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: CreditosMapa(),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      Text(
                        'Próximas chegadas',
                        style: tema.textTheme.titleMedium,
                      ),
                      const Spacer(),
                      Text(
                        '${chegadas.length} linhas',
                        style: tema.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: chegadas.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) => _ItemChegada(
                      chegada: chegadas[i],
                      nomeParada: parada.nome,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Ao vivo: estimativa pela posição do ônibus e velocidade média. '
                    'Fontes: $fonteNiteroi; $fonteRio.',
                    style: tema.textTheme.labelSmall,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ItemChegada extends StatelessWidget {
  const _ItemChegada({required this.chegada, required this.nomeParada});
  final Chegada chegada;
  final String nomeParada;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final linha = chegada.linha;
    final destino = linha.cidade == Cidade.rio
        ? 'Para ${chegada.sentido.destino}'
        : '${linha.nome} · ${chegada.sentido.destino}';
    final pedido = PedidoAviso(chegada.passagem, nomeParada);
    final avisoAtivo = AvisosChegada.instancia.ativo(pedido);
    final podeAvisar =
        chegada.confianca == Confianca.aoVivo ||
        linha.cidade == Cidade.niteroi ||
        linha.tipo == TipoLinha.brt;

    final (titulo, cor, icone) = switch (chegada.confianca) {
      Confianca.aoVivo => (
        chegada.minutos.map((m) => m <= 1 ? 'chegando' : '$m min').join(' · '),
        const Color(0xFF2E7D32),
        Icons.sensors,
      ),
      Confianca.tabela => (
        'a cada ${chegada.intervalo} min',
        tema.colorScheme.onSurfaceVariant,
        Icons.schedule,
      ),
      Confianca.semHorario => (
        'sem horário',
        tema.colorScheme.onSurfaceVariant,
        Icons.remove_circle_outline,
      ),
    };

    return ListTile(
      leading: SeloLinha(linha: linha),
      title: Text(destino, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Row(
        children: [
          Icon(icone, size: 16, color: cor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '$titulo  (${chegada.confianca.rotulo})',
              style: TextStyle(color: cor, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      trailing: podeAvisar
          ? IconButton(
              tooltip: avisoAtivo
                  ? 'Cancelar aviso'
                  : 'Avisar quando faltar ${AvisosChegada.minutosAntes} min',
              icon: Icon(
                avisoAtivo
                    ? Icons.notifications_active
                    : Icons.notifications_none,
              ),
              color: avisoAtivo ? tema.colorScheme.primary : null,
              onPressed: () {
                AvisosChegada.instancia.alternar(pedido);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(
                        avisoAtivo
                            ? 'Aviso cancelado.'
                            : 'Aviso ligado: a linha ${linha.numero} será anunciada '
                                  'quando faltar ${AvisosChegada.minutosAntes} min. '
                                  'Funciona com o app aberto.',
                      ),
                    ),
                  );
              },
            )
          : null,
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => TelaLinha(linha: linha))),
    );
  }
}

/// Abre a tela da parada a partir do identificador.
Future<void> abrirParada(BuildContext context, String paradaId) async {
  final indice = (await RepositorioLinhas.instancia.paradas())[paradaId];
  if (indice == null || !context.mounted) return;
  await Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => TelaParada(indice: indice)));
}
