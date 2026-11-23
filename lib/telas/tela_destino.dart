import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/lugares.dart';
import 'componentes_mapa.dart';

/// Destino escolhido. Mostra o lugar no mapa e as opções de salvar.
/// O planejamento da viagem (rotas de ônibus) entra na próxima etapa, nesta tela.
class TelaDestino extends StatelessWidget {
  const TelaDestino({super.key, required this.destino});
  final Lugar destino;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final salvos = LugaresSalvos.instancia;
    return Scaffold(
      appBar: AppBar(title: Text(destino.nome)),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: destino.posicao,
                      initialZoom: 16,
                    ),
                    children: [
                      camadaMapaBase(),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: destino.posicao,
                            width: 48,
                            height: 48,
                            alignment: Alignment.topCenter,
                            child: Icon(
                              Icons.place,
                              size: 48,
                              color: tema.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: CreditosMapa(
                      dados: 'Endereços: Nominatim / OpenStreetMap',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (destino.detalhe != null)
                    Text(destino.detalhe!, style: tema.textTheme.bodyMedium),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.construction),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'As rotas de ônibus até aqui entram na próxima etapa '
                              '(tela Viagem).',
                              style: tema.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.home_outlined),
                          label: const Text('Salvar como Casa'),
                          onPressed: () async {
                            await salvos.definirCasa(destino);
                            if (context.mounted) {
                              _avisar(context, 'Casa salva.');
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.work_outline),
                          label: const Text('Salvar como Trabalho'),
                          onPressed: () async {
                            await salvos.definirTrabalho(destino);
                            if (context.mounted) {
                              _avisar(context, 'Trabalho salvo.');
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _avisar(BuildContext context, String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }
}
