import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dados/avisos_chegada.dart';

import 'dados/tempo_real.dart';
import 'telas/tela_inicio.dart';
import 'telas/tela_linhas.dart';
import 'telas/tela_mais.dart';
import 'telas/tela_mapa.dart';

/// Permite mostrar avisos em qualquer tela.
final mensageiro = GlobalKey<ScaffoldMessengerState>();

void main() {
  runApp(const BusBitApp());
}

class BusBitApp extends StatelessWidget {
  const BusBitApp({super.key});

  static const _corBase = Color(0xFF1B5E8C);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BusBit',
      scaffoldMessengerKey: mensageiro,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: _corBase)),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _corBase,
          brightness: Brightness.dark,
        ),
      ),
      home: const Inicio(),
    );
  }
}

class _Destino {
  const _Destino(this.rotulo, this.icone, this.iconeSelecionado);
  final String rotulo;
  final IconData icone;
  final IconData iconeSelecionado;
}

const _destinos = [
  _Destino('Início', Icons.home_outlined, Icons.home),
  _Destino('Mapa', Icons.map_outlined, Icons.map),
  _Destino('Linhas', Icons.directions_bus_outlined, Icons.directions_bus),
  _Destino('Barcas', Icons.directions_boat_outlined, Icons.directions_boat),
  _Destino('Mais', Icons.menu, Icons.menu_open),
];

/// Estrutura com as 5 abas. Em telas largas (tablet) a barra fica na lateral.
class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> with WidgetsBindingObserver {
  int _aba = 0;
  StreamSubscription<AvisoDisparado>? _avisos;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TempoReal.instancia.iniciar();
    _avisos = AvisosChegada.instancia.disparos.listen(_mostrarAviso);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _avisos?.cancel();
    super.dispose();
  }

  /// Aviso "sua linha está chegando": vibra, toca o som do sistema e mostra uma
  /// faixa no alto da tela até a pessoa fechar.
  void _mostrarAviso(AvisoDisparado aviso) {
    HapticFeedback.vibrate();
    SystemSound.play(SystemSoundType.alert);
    final linha = aviso.pedido.passagem.linha;
    final quando = aviso.minutos <= 1
        ? 'está chegando'
        : 'chega em cerca de ${aviso.minutos} min';
    final m = mensageiro.currentState;
    if (m == null) return;
    m.hideCurrentMaterialBanner();
    m.showMaterialBanner(
      MaterialBanner(
        leading: const Icon(Icons.notifications_active),
        content: Text(
          'Linha ${linha.numero} $quando em ${aviso.pedido.nomeParada}.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                mensageiro.currentState?.hideCurrentMaterialBanner(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  /// Para de baixar dados quando o app sai da tela, para poupar bateria e
  /// internet.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      TempoReal.instancia.iniciar();
    } else if (state == AppLifecycleState.paused) {
      TempoReal.instancia.parar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final largo = MediaQuery.sizeOf(context).width >= 600;
    final conteudo = IndexedStack(
      index: _aba,
      children: [
        const TelaInicio(),
        const TelaMapa(),
        const TelaLinhas(),
        _EmConstrucao(_destinos[3].rotulo),
        const TelaMais(),
      ],
    );

    if (largo) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _aba,
              onDestinationSelected: (i) => setState(() => _aba = i),
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in _destinos)
                  NavigationRailDestination(
                    icon: Icon(d.icone),
                    selectedIcon: Icon(d.iconeSelecionado),
                    label: Text(d.rotulo),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: conteudo),
          ],
        ),
      );
    }

    return Scaffold(
      body: conteudo,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: [
          for (final d in _destinos)
            NavigationDestination(
              icon: Icon(d.icone),
              selectedIcon: Icon(d.iconeSelecionado),
              label: d.rotulo,
            ),
        ],
      ),
    );
  }
}

class _EmConstrucao extends StatelessWidget {
  const _EmConstrucao(this.nome);
  final String nome;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          '$nome: em construção',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}
