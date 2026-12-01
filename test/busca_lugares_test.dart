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
}
