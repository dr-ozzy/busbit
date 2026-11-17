import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/veiculo.dart';

const urlMosaicos = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

TileLayer camadaMapaBase() =>
    TileLayer(urlTemplate: urlMosaicos, userAgentPackageName: 'app.busbit');

Marker marcadorVeiculo(BuildContext context, Veiculo v) => Marker(
  key: ValueKey(v.id),
  point: v.posicao,
  width: 44,
  height: 26,
  child: MarcadorOnibus(
    veiculo: v,
    aoTocar: () => mostrarDetalhesVeiculo(context, v),
  ),
);

void mostrarDetalhesVeiculo(BuildContext context, Veiculo v) {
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
              Text('Fonte: ${v.fonte.nome}', style: tema.textTheme.bodySmall),
            ],
          ),
        ),
      );
    },
  );
}

Color corDaFonte(FonteVeiculo f) => switch (f) {
  FonteVeiculo.niteroi => const Color(0xFF00796B),
  FonteVeiculo.rioBrt => const Color(0xFF6A1B9A),
  FonteVeiculo.rioOnibus => const Color(0xFFC2185B),
};

class MarcadorOnibus extends StatelessWidget {
  const MarcadorOnibus({
    super.key,
    required this.veiculo,
    required this.aoTocar,
  });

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
            color: corDaFonte(veiculo.fonte),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: veiculo.engarrafado
                  ? const Color(0xFFD32F2F)
                  : Colors.white,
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

/// Créditos sempre visíveis no mapa (regra do app: citar todas as fontes).
class CreditosMapa extends StatelessWidget {
  const CreditosMapa({
    super.key,
    this.dados = 'Ônibus: Gêmeo Digital de Niterói, MOBILIDADE.RIO (CC BY 4.0)',
  });

  /// Fontes dos dados mostrados sobre o mapa.
  final String dados;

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
            Text('· $dados', style: estilo),
          ],
        ),
      ),
    );
  }
}
