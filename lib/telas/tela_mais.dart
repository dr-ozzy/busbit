import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/atualizacao.dart';
import '../dados/barcas.dart';
import '../dados/busca_enderecos.dart';
import '../dados/enderecos_cnefe.dart';
import '../dados/lugares.dart';
import '../dados/metro_vlt.dart';
import '../dados/nitbike.dart';
import '../dados/pontos_conhecidos.dart';
import '../dados/repositorio_linhas.dart';
import '../dados/taxi.dart';

/// Aba "Mais": NitBike (em construção), Sobre e limpeza dos dados guardados.
class TelaMais extends StatelessWidget {
  const TelaMais({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Mais',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          const ListTile(
            leading: Icon(Icons.pedal_bike),
            title: Text('NitBike'),
            subtitle: Text('Estações, bicicletas e vagas · em construção'),
            enabled: false,
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Sobre o BusBit'),
            subtitle: const Text('Fontes dos dados, licença e privacidade'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const TelaSobre())),
          ),
          const _ProcurarAtualizacao(),
          ListTile(
            leading: const Icon(Icons.history_toggle_off),
            title: const Text('Apagar destinos recentes'),
            onTap: () async {
              await LugaresSalvos.instancia.limparRecentes();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Destinos recentes apagados.')),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

/// "Procurar atualização": consulta o GitHub na hora e diz o resultado.
class _ProcurarAtualizacao extends StatelessWidget {
  const _ProcurarAtualizacao();

  Future<void> _procurar(BuildContext context) async {
    final mensagens = ScaffoldMessenger.of(context);
    mensagens.showSnackBar(
      const SnackBar(content: Text('Procurando versão nova...')),
    );
    String texto;
    SnackBarAction? acao;
    try {
      final nova = await Atualizacao.instancia.verificar(forcar: true);
      if (nova == null) {
        texto = 'Você já tem a versão mais recente.';
      } else {
        texto = 'Nova versão ${nova.versao} disponível.';
        acao = SnackBarAction(
          label: 'Baixar',
          onPressed: () => launchUrl(
            Uri.parse(nova.endereco),
            mode: LaunchMode.externalApplication,
          ),
        );
      }
    } catch (_) {
      texto = 'Sem resposta do GitHub. Confira a internet e tente de novo.';
    }
    mensagens
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(texto), action: acao));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: Atualizacao.instancia.versaoInstalada(),
      builder: (context, versao) => ListTile(
        leading: const Icon(Icons.system_update_outlined),
        title: const Text('Procurar atualização'),
        subtitle: Text(
          versao.hasData
              ? 'Versão ${versao.data} instalada'
              : 'Versão instalada',
        ),
        onTap: () => _procurar(context),
      ),
    );
  }
}

/// Sobre: fontes de todos os dados, licença e privacidade.
class TelaSobre extends StatelessWidget {
  const TelaSobre({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(t, style: tema.textTheme.titleMedium),
    );
    Widget fonte(String nome, String uso, String endereco) => ListTile(
      title: Text(nome),
      subtitle: Text(uso),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () => launchUrl(Uri.parse(endereco)),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Sobre o BusBit')),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'App livre de transporte público para Niterói e Rio de Janeiro. '
                'Sem propaganda, sem conta e sem rastreadores.',
              ),
            ),
            titulo('Fontes dos dados'),
            fonte(
              fonteNiteroi,
              'Ônibus de Niterói ao vivo, linhas e paradas',
              'https://gemeo.niteroi.rj.gov.br/',
            ),
            fonte(
              fonteRio,
              'Ônibus e BRT do Rio: linhas, paradas, horários e posição ao vivo',
              'https://dados.mobilidade.rio/',
            ),
            fonte(
              '© colaboradores do OpenStreetMap (ODbL)',
              'Mapa de fundo',
              'https://www.openstreetmap.org/copyright',
            ),
            fonte(
              fonteNitBike,
              'Estações NitBike, bicicletas e vagas livres',
              'https://gemeo.niteroi.rj.gov.br/',
            ),
            fonte(
              fonteTaxi,
              'Pontos de táxi (cadastro de voluntários; pode estar incompleto)',
              'https://www.openstreetmap.org/copyright',
            ),
            fonte(
              fonteBarcas,
              'Barcas: horários, preços e tempo de travessia (digitados do site '
                  'oficial; feriados seguem a grade de domingo)',
              'https://barcasrio.com.br/',
            ),
            fonte(
              fonteMetro,
              'MetrôRio: linhas 1, 2 e 4, estações, tarifas e intervalos públicos',
              'https://www.metrorio.com.br/',
            ),
            fonte(
              fonteVlt,
              'VLT Carioca: linhas 1, 2, 3 e 4, paradas, tarifas e intervalos públicos',
              'https://www.vltrio.com.br/',
            ),
            fonte(
              fonteEnderecosCnefe,
              'Ruas, bairros, CEPs e números de porta de Niterói e do Rio (guardados no app)',
              'https://www.ibge.gov.br/estatisticas/sociais/habitacao/38734-cadastro-nacional-de-enderecos-para-fins-estatisticos.html',
            ),
            fonte(
              fonteEnderecos,
              'Busca complementar de endereços e comércios pela internet',
              'https://nominatim.org/',
            ),
            fonte(
              fontePontos,
              'Lugares conhecidos guardados no app (terminais, órgãos públicos, '
                  'hospitais, praças...)',
              'https://www.openstreetmap.org/copyright',
            ),
            titulo('Privacidade'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '• O BusBit não coleta nem envia dados seus.\n'
                '• Favoritos, Casa, Trabalho e destinos recentes ficam só neste celular.\n'
                '• Lugares conhecidos e endereços do IBGE (ruas, CEPs e números de '
                'Niterói e Rio) são buscados dentro do próprio app, sem internet.\n'
                '• Quando a base local não acha ou você toca em "Buscar na internet", '
                'só o texto digitado é enviado ao Nominatim (OpenStreetMap) e ao Photon (komoot).\n'
                '• Ao marcar um ponto no mapa, só a posição do pino é enviada ao '
                'Photon, para mostrar o nome da rua (ou consultada no IBGE offline).\n'
                '• Uma vez por dia, ao abrir, o app pergunta ao GitHub se há versão '
                'nova. Nada seu é enviado; o GitHub vê só o endereço de internet.\n'
                '• O mapa é baixado dos servidores do OpenStreetMap, que recebem as '
                'áreas do mapa que você vê.\n'
                '• A posição dos ônibus vem das prefeituras de Niterói e do Rio.',
              ),
            ),
            titulo('Licença'),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Text(
                'Código livre sob a licença GPL-3.0 ou posterior. As estimativas de '
                'chegada são calculadas pelo app e podem diferir do horário real.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
