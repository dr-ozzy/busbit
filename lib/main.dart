import 'package:material_ui/material_ui.dart';

import 'dados/tempo_real.dart';
import 'telas/tela_linhas.dart';
import 'telas/tela_mapa.dart';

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
  _Destino('Mapa', Icons.map_outlined, Icons.map),
  _Destino('Viagem', Icons.directions_outlined, Icons.directions),
  _Destino('Linhas', Icons.directions_bus_outlined, Icons.directions_bus),
  _Destino('Barcas', Icons.directions_boat_outlined, Icons.directions_boat),
  _Destino('Favoritos', Icons.star_outline, Icons.star),
];

/// Estrutura com as 5 abas. Em telas largas (tablet) a barra fica na lateral.
class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> with WidgetsBindingObserver {
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TempoReal.instancia.iniciar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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
        const TelaMapa(),
        _EmConstrucao(_destinos[1].rotulo),
        const TelaLinhas(),
        for (final d in _destinos.skip(3)) _EmConstrucao(d.rotulo),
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
