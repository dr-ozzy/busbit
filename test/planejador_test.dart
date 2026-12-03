import 'package:busbit/dados/linha.dart';
import 'package:busbit/dados/metro_vlt.dart';
import 'package:busbit/dados/nitbike.dart';
import 'package:busbit/dados/planejador.dart';
import 'package:busbit/dados/repositorio_linhas.dart';
import 'package:busbit/telas/tela_itinerario.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  // Linha reta de ~4 km para leste, com 3 paradas.
  final a = Parada(id: 'a', nome: 'A', posicao: const LatLng(-22.9, -43.12));
  final b = Parada(id: 'b', nome: 'B', posicao: const LatLng(-22.9, -43.10));
  final c = Parada(id: 'c', nome: 'C', posicao: const LatLng(-22.9, -43.08));
  final linha = Linha(
    id: 'rio-1',
    numero: '1',
    nome: 'Teste',
    cidade: Cidade.rio,
    tipo: TipoLinha.onibus,
    fonte: 'teste',
    sentidos: [
      Sentido(
        destino: 'C',
        tracado: const [LatLng(-22.9, -43.13), LatLng(-22.9, -43.07)],
        paradas: [a, b, c],
        horarios: {
          TipoDia.util: const [Janela(0, 1440, 10)],
        },
      ),
    ],
  );

  test('acha a linha direta e soma caminhada, espera e viagem', () {
    final opcoes = planejarViagem(
      origem: const LatLng(-22.901, -43.12), // ~110 m da parada A
      destino: const LatLng(-22.901, -43.08), // ~110 m da parada C
      paradas: indexarParadas([linha]),
      veiculosDaLinha: (_) => const [],
      preferencias: PreferenciasViagem.instancia,
      agora: DateTime(2026, 11, 23, 12),
    );
    final onibus = opcoes.firstWhere((o) => !o.aPe);
    expect(onibus.embarque!.id, 'a');
    expect(onibus.desembarque!.id, 'c');
    expect(onibus.pontos, 2);
    expect(onibus.esperaMin, 5); // metade do intervalo de 10 min
    expect(onibus.viagemMin, inInclusiveRange(16, 18)); // ~4,1 km a 250 m/min
    expect(onibus.trechoOnibus().length, greaterThanOrEqualTo(2));
  });

  test('não sugere andar para trás na linha', () {
    final opcoes = planejarViagem(
      origem: const LatLng(-22.901, -43.08),
      destino: const LatLng(-22.901, -43.12),
      paradas: indexarParadas([linha]),
      veiculosDaLinha: (_) => const [],
      preferencias: PreferenciasViagem.instancia,
      agora: DateTime(2026, 11, 23, 12),
    );
    expect(opcoes.where((o) => !o.aPe), isEmpty);
  });

  test('acompanhamento conta os pontos e avisa a descida', () {
    final opcao = planejarViagem(
      origem: const LatLng(-22.901, -43.12),
      destino: const LatLng(-22.901, -43.08),
      paradas: indexarParadas([linha]),
      veiculosDaLinha: (_) => const [],
      preferencias: PreferenciasViagem.instancia,
      agora: DateTime(2026, 11, 23, 12),
    ).firstWhere((o) => !o.aPe);
    // No ônibus, logo depois da parada A: faltam B e C.
    final logoDepois = situacaoNaViagem(opcao, const LatLng(-22.9, -43.118));
    expect(logoDepois.pontosRestantes, 2);
    expect(logoDepois.descerAgora, isFalse);
    // Depois da parada B: o próximo ponto é o de descida.
    final quaseLa = situacaoNaViagem(opcao, const LatLng(-22.9, -43.095));
    expect(quaseLa.descerAgora, isTrue);
    // Ainda longe da parada de embarque.
    final antes = situacaoNaViagem(opcao, const LatLng(-22.91, -43.13));
    expect(antes.texto, contains('Vá até a parada'));
  });

  test('sugere a barca entre o Centro de Niterói e a Praça XV', () {
    final opcoes = planejarViagem(
      origem: const LatLng(-22.8945, -43.1235), // perto da Praça Arariboia
      destino: const LatLng(-22.9035, -43.1745), // perto da Praça XV
      paradas: indexarParadas([linha]),
      veiculosDaLinha: (_) => const [],
      preferencias: PreferenciasViagem.instancia,
      agora: DateTime(2026, 11, 23, 10, 5), // segunda-feira
    );
    final barca = opcoes.firstWhere((o) => o.porBarca);
    expect(barca.barca!.id, 'arariboia');
    expect(barca.barcaSaiDeA, isTrue);
    expect(barca.saidaBarca, isNotNull);
    expect(barca.viagemMin, 22);
  });

  test('carrega MetrôRio e VLT Carioca com estações e horários', () {
    final mv = linhasMetroEVlt();
    expect(mv.where((l) => l.tipo == TipoLinha.metro), hasLength(3));
    expect(mv.where((l) => l.tipo == TipoLinha.vlt), hasLength(4));
    expect(mv.every((l) => l.temHorarios && l.tarifa != null), isTrue);
  });

  test('planeja baldeação com ônibus + barca + metrô até a UERJ', () {
    // Linha de Niterói de Santa Rosa até a Praça Arariboia.
    const sr = Parada(
      id: 'nit-sr',
      nome: 'Santa Rosa',
      posicao: LatLng(-22.901, -43.095),
    );
    const arar = Parada(
      id: 'nit-arar',
      nome: 'Arariboia',
      posicao: LatLng(-22.8932, -43.1245),
    );
    final nit30 = Linha(
      id: 'nit-30',
      numero: '30',
      nome: 'Martins Torres',
      cidade: Cidade.niteroi,
      tipo: TipoLinha.onibus,
      fonte: 'teste',
      sentidos: [
        Sentido(
          destino: 'Ida',
          tracado: const [LatLng(-22.901, -43.095), LatLng(-22.8932, -43.1245)],
          paradas: const [sr, arar],
        ),
      ],
    );
    final paradas = indexarParadas([nit30, ...linhasMetroEVlt()]);
    final opcoes = planejarViagem(
      origem: const LatLng(-22.9012, -43.0952), // Santa Rosa
      destino: const LatLng(-22.911277, -43.236095), // UERJ Maracanã
      paradas: paradas,
      veiculosDaLinha: (_) => const [],
      preferencias: PreferenciasViagem.instancia,
      agora: DateTime(2026, 11, 23, 10, 0),
    );
    final composta = opcoes.where((o) => o.trechos.length == 3).toList();
    expect(composta, isNotEmpty);
    final melhor = composta.first;
    expect(melhor.trechos[0].linha!.numero, '30');
    expect(melhor.trechos[1].porBarca, isTrue);
    expect(melhor.trechos[2].linha!.numero, 'M2');
    expect(melhor.trechos[2].desembarque.nome, contains('Maracanã'));
  });

  test('planeja baldeação em terra (VLT + Metrô)', () {
    final paradas = indexarParadas(linhasMetroEVlt());
    final opcoes = planejarViagem(
      origem: const LatLng(-22.9122, -43.1677), // VLT Santos Dumont
      destino: const LatLng(-22.911277, -43.236095), // UERJ Maracanã
      paradas: paradas,
      veiculosDaLinha: (_) => const [],
      preferencias: PreferenciasViagem.instancia,
      agora: DateTime(2026, 11, 23, 10, 0),
    );
    expect(
      opcoes.any(
        (o) =>
            o.trechos.length == 2 &&
            o.trechos.any((t) => t.linha?.tipo == TipoLinha.vlt) &&
            o.trechos.any((t) => t.linha?.tipo == TipoLinha.metro),
      ),
      isTrue,
    );
  });

  test('inclui NitBike quando ativado e remove quando desativado', () async {
    const estA = EstacaoNitBike(
      numero: 1,
      nome: 'Santa Rosa',
      endereco: 'Rua Santa Rosa',
      posicao: LatLng(-22.901, -43.095),
      bicicletas: 4,
      vagas: 8,
    );
    const estB = EstacaoNitBike(
      numero: 2,
      nome: 'Praça Arariboia',
      endereco: 'Centro',
      posicao: LatLng(-22.8935, -43.1242),
      bicicletas: 3,
      vagas: 5,
    );
    final prefs = PreferenciasViagem.instancia;
    await prefs.definir(nitBike: true);
    final paradas = indexarParadas(linhasMetroEVlt());

    // NitBike + Barca + Metrô até a UERJ.
    final comBike = planejarViagem(
      origem: const LatLng(-22.9011, -43.0951),
      destino: const LatLng(-22.911277, -43.236095),
      paradas: paradas,
      nitBike: const [estA, estB],
      veiculosDaLinha: (_) => const [],
      preferencias: prefs,
      agora: DateTime(2026, 11, 23, 10, 0),
    );
    expect(
      comBike.any(
        (o) =>
            o.trechos.length == 3 &&
            o.trechos.first.porNitBike &&
            o.trechos[1].porBarca &&
            o.trechos[2].linha?.numero == 'M2',
      ),
      isTrue,
    );

    // Desativado (ex.: dia de chuva): nenhuma opção com NitBike.
    await prefs.definir(nitBike: false);
    final semBike = planejarViagem(
      origem: const LatLng(-22.9011, -43.0951),
      destino: const LatLng(-22.911277, -43.236095),
      paradas: paradas,
      nitBike: const [estA, estB],
      veiculosDaLinha: (_) => const [],
      preferencias: prefs,
      agora: DateTime(2026, 11, 23, 10, 0),
    );
    expect(semBike.any((o) => o.trechos.any((t) => t.porNitBike)), isFalse);
    await prefs.definir(nitBike: true);
  });
}
