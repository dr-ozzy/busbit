import 'dart:convert';
import 'dart:io';

import 'package:busbit/dados/busca_enderecos.dart';
import 'package:busbit/dados/lugares.dart';
import 'package:busbit/dados/pontos_conhecidos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  late List<PontoConhecido> pontos;

  setUpAll(() {
    final osm = utf8.decode(
      gzip.decode(File('assets/dados/pontos.dados').readAsBytesSync()),
    );
    final extra = File('assets/dados/pontos_extra.tsv').readAsStringSync();
    pontos = lerPontos('$extra\n$osm');
  });

  List<Lugar> buscar(String t) => buscarEm(pontos, palavrasBusca(t));

  // Rodoviária Roberto Silveira, na Praça Fonseca Ramos (Centro de Niterói).
  const rodoviaria = LatLng(-22.88527, -43.121774);
  bool pertoDaRodoviaria(Lugar l) =>
      (l.posicao.latitude - rodoviaria.latitude).abs() < 0.001 &&
      (l.posicao.longitude - rodoviaria.longitude).abs() < 0.001;

  test('a lista do mapa tem milhares de lugares', () {
    expect(pontos.length, greaterThan(5000));
  });

  test('palavras: sem acento, sem "de", gênero não importa', () {
    expect(palavrasBusca('Rodoviária de Niterói'), ['rodoviari', 'niteroi']);
    expect(palavrasBusca('Terminal Rodoviário'), ['terminal', 'rodoviari']);
    expect(palavrasBusca('Pça. XV'), ['prac', 'xv']);
  });

  for (final busca in [
    'FIPERJ',
    'fiperj',
    'Praça Fonseca Ramos',
    'praca fonseca ramos',
    'Rodoviária de Niterói',
    'rodoviaria niteroi',
    'Rodoviário Roberto Silveira',
  ]) {
    test(
      '"$busca" acha a Rodoviária Roberto Silveira no primeiro resultado',
      () {
        final r = buscar(busca);
        expect(r, isNotEmpty);
        expect(pertoDaRodoviaria(r.first), isTrue, reason: r.first.nome);
      },
    );
  }

  test('"rodov" mostra a rodoviária de Niterói entre os 3 primeiros', () {
    expect(buscar('rodov').take(3).any(pertoDaRodoviaria), isTrue);
  });

  test('"fiperj" mostra a sede de Niterói primeiro', () {
    expect(buscar('fiperj').first.nome, 'Fiperj (sede)');
  });

  test('outros lugares conhecidos de Niterói', () {
    expect(buscar('antonio pedro').first.nome, contains('Antônio Pedro'));
    expect(buscar('barcas niteroi').first.nome, contains('Araribóia'));
    expect(buscar('plaza shopping').first.nome, 'Plaza Shopping');
    expect(buscar('campo sao bento').first.nome, 'Campo de São Bento');
    expect(buscar('uerj').first.nome, 'UERJ (Campus Maracanã)');
  });

  test('juntar resultados dos dois serviços sem repetir', () {
    const a = Lugar(nome: 'Rua X, 10', posicao: LatLng(-22.9, -43.1));
    const b = Lugar(nome: 'Rua X, 10', posicao: LatLng(-22.9001, -43.1001));
    const c = Lugar(nome: 'Praça Y', posicao: LatLng(-22.8, -43.2));
    final r = juntarResultados([
      [a],
      [b, c],
    ]);
    expect(r.map((l) => l.nome), ['Rua X, 10', 'Praça Y']);
  });

  test('lê resposta do Photon', () {
    final l = lugarPhoton({
      'geometry': {
        'coordinates': [-43.12, -22.88],
      },
      'properties': {
        'street': 'Rua Doutor Fróes da Cruz',
        'housenumber': '50',
        'district': 'Centro',
        'city': 'Niterói',
      },
    })!;
    expect(l.nome, 'Rua Doutor Fróes da Cruz, 50');
    expect(l.detalhe, 'Centro · Niterói');
  });

  test('número digitado', () {
    expect(numeroDigitado('João pessoa 249'), '249');
    expect(numeroDigitado('Rua X, nº 12'), '12');
    expect(numeroDigitado('Rua 2 de Maio'), isNull);
    expect(numeroDigitado('Icaraí'), isNull);
  });

  test('rua sem o número pedido vira ponto aproximado com CEP', () {
    final l = lugarNominatim({
      'lat': '-22.90',
      'lon': '-43.11',
      'category': 'highway',
      'name': 'Rua Presidente João Pessoa',
      'address': {
        'road': 'Rua Presidente João Pessoa',
        'suburb': 'Icaraí',
        'city': 'Niterói',
        'postcode': '24220-370',
      },
    }, numero: '249')!;
    expect(l.nome, 'Rua Presidente João Pessoa, 249');
    expect(l.detalhe, startsWith('nº aproximado'));
    expect(l.detalhe, endsWith('CEP 24220-370'));

    // Um lugar com nome (academia) não ganha o número.
    final a = lugarPhoton({
      'geometry': {
        'coordinates': [-43.11, -22.90],
      },
      'properties': {
        'osm_key': 'leisure',
        'name': 'Academia',
        'street': 'Rua Presidente João Pessoa',
        'housenumber': '211',
      },
    }, numero: '249')!;
    expect(a.nome, 'Academia');
  });

  test('número que falta no mapa fica perto dos números vizinhos', () {
    Map<String, Object?> trecho(double lat, double lon, String bairro) => {
      'geometry': {
        'coordinates': [lon, lat],
      },
      'properties': {
        'osm_key': 'highway',
        'name': 'Rua Presidente João Pessoa',
        'district': bairro,
        'city': 'Niterói',
      },
    };
    final academia = {
      'geometry': {
        'coordinates': [-43.10192, -22.90345],
      },
      'properties': {
        'osm_key': 'leisure',
        'name': 'Academia',
        'street': 'Rua Presidente João Pessoa',
        'housenumber': '211',
        'district': 'Icaraí',
        'postcode': '24220-330',
      },
    };
    final brutos = [
      trecho(-22.8990543, -43.1058292, 'Santa Rosa'),
      trecho(-22.9000549, -43.1049768, 'Icaraí'),
      academia,
    ];
    final vizinhos = [for (final b in brutos) ?numeroConhecidoPhoton(b)];
    expect(vizinhos.single.numero, 211);

    final lugares = juntarResultados([
      [
        for (final b in brutos)
          ?lugarPhoton(b, numero: '249', vizinhos: vizinhos),
      ],
    ]);
    // Os trechos viram um só, no ponto do nº 211, e não em Santa Rosa.
    final rua = lugares.where((l) => l.nome.startsWith('Rua')).single;
    expect(rua.nome, 'Rua Presidente João Pessoa, 249');
    expect(rua.posicao, const LatLng(-22.90345, -43.10192));
    expect(rua.detalhe, startsWith('nº aproximado (perto do 211)'));
    expect(rua.detalhe, contains('Icaraí'));

    // Entre dois números conhecidos, o ponto fica proporcionalmente no meio.
    final meio = posicaoPeloVizinho(
      'Rua A',
      '150',
      const LatLng(-22.9, -43.1),
      const [
        NumeroConhecido(
          rua: 'Rua A',
          numero: 100,
          posicao: LatLng(-22.9, -43.1),
        ),
        NumeroConhecido(
          rua: 'Rua A',
          numero: 200,
          posicao: LatLng(-22.902, -43.1),
        ),
      ],
    )!;
    expect(meio.posicao.latitude, closeTo(-22.901, 1e-9));
    expect(meio.aviso, 'nº aproximado (entre o 100 e o 200)');

    // Vizinho muito longe no número não serve.
    expect(
      posicaoPeloVizinho('Rua A', '900', const LatLng(-22.9, -43.1), const [
        NumeroConhecido(
          rua: 'Rua A',
          numero: 100,
          posicao: LatLng(-22.9, -43.1),
        ),
      ]),
      isNull,
    );
  });

  test('ponto marcado no mapa usa a posição do pino e o nome da rua', () {
    const pino = LatLng(-22.88, -43.02);
    final l = lugarMarcado({
      'geometry': {
        'coordinates': [-43.0201, -22.8802],
      },
      'properties': {
        'osm_key': 'highway',
        'name': 'Avenida Abdias José dos Santos',
        'district': 'Maria Paula',
        'city': 'São Gonçalo',
      },
    }, pino);
    expect(l.posicao, pino);
    expect(l.nome, 'Perto de Avenida Abdias José dos Santos');
    expect(l.detalhe, 'Marcado no mapa · Maria Paula · São Gonçalo');
    expect(lugarMarcado(null, pino).nome, 'Ponto marcado no mapa');
  });

  test('nome popular de rua busca pelo nome do mapa', () {
    final o = outroNomeDeRua('Av Abdias José dos Santos 120')!;
    expect(o.consulta, 'Estrada Velha de Maricá 120');
    expect(outroNomeDeRua('abdias 50')!.consulta, 'Estrada Velha de Maricá 50');
    expect(outroNomeDeRua('Rua Presidente João Pessoa 249'), isNull);
    final r = o.renomear(const [
      Lugar(
        nome: 'Estrada Velha de Maricá, 120',
        detalhe: 'Maria Paula · Niterói',
        posicao: LatLng(-22.876, -43.03),
      ),
    ]);
    expect(r.single.nome, 'Avenida Abdias José dos Santos, 120');
    expect(
      r.single.detalhe,
      'no mapa: Estrada Velha de Maricá · Maria Paula · Niterói',
    );
  });
}
