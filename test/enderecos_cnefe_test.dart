import 'dart:convert';
import 'dart:io';

import 'package:busbit/dados/enderecos_cnefe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  late List<RuaCnefe> ruas;

  setUpAll(() {
    final gz = File('assets/dados/enderecos.dados').readAsBytesSync();
    ruas = lerRuasCnefe(utf8.decode(gzip.decode(gz)));
  });

  test('base do CNEFE carrega ruas de Niterói e Rio de Janeiro', () {
    expect(ruas.length, greaterThan(35000));
    expect(ruas.any((r) => r.cidade == 'Niterói'), isTrue);
    expect(ruas.any((r) => r.cidade == 'Rio de Janeiro'), isTrue);
  });

  test('busca endereço exato e interpolado em Niterói', () {
    final exato = buscarRuasCnefe(ruas, 'Rua Presidente João Pessoa 248');
    expect(exato, isNotEmpty);
    expect(exato.first.nome, 'Rua Presidente João Pessoa, 248');
    expect(exato.first.detalhe, contains('Icaraí'));
    expect(exato.first.detalhe, contains('Niterói'));
    expect(exato.first.detalhe, isNot(contains('aproximado')));

    final interp = buscarRuasCnefe(ruas, 'Presidente João Pessoa 249');
    expect(interp, isNotEmpty);
    expect(interp.first.nome, 'Rua Presidente João Pessoa, 249');
    expect(interp.first.detalhe, contains('Icaraí'));
    expect(interp.first.detalhe, startsWith('nº aproximado'));

    final comBairro = buscarRuasCnefe(ruas, 'João Pessoa 249 Icaraí');
    expect(comBairro, isNotEmpty);
    expect(comBairro.first.detalhe, contains('Icaraí'));
    expect(comBairro.first.detalhe, contains('Niterói'));

    final comData = buscarRuasCnefe(ruas, 'Rua 2 de Maio');
    expect(comData, isNotEmpty);
  });

  test('busca aceita abreviações e CEP', () {
    final abrev = buscarRuasCnefe(ruas, 'Av Nossa Senhora de Copacabana 100');
    expect(abrev, isNotEmpty);
    expect(abrev.first.nome, 'Avenida Nossa Senhora de Copacabana, 100');
    expect(abrev.first.detalhe, contains('Rio de Janeiro'));

    final cep = buscarRuasCnefe(ruas, '24220-330');
    expect(cep, isNotEmpty);
    expect(cep.any((l) => l.nome.contains('João Pessoa')), isTrue);
  });

  test('nome popular de rua funciona junto ao CNEFE', () {
    final res = buscarRuasCnefe(ruas, 'Abdias 120');
    expect(res, isNotEmpty);
    expect(res.first.nome, 'Avenida Abdias José dos Santos, 120');
    expect(res.first.detalhe, contains('no mapa: Estrada Velha de Maricá'));
  });

  test('separa número no fim ou após vírgula preservando nome com número', () {
    final a = separarRuaENumero('Rua 2 de Maio');
    expect(a.rua, 'Rua 2 de Maio');
    expect(a.numero, isNull);

    final b = separarRuaENumero('Rua 2 de Maio 150');
    expect(b.rua, 'Rua 2 de Maio');
    expect(b.numero, 150);

    final c = separarRuaENumero('João Pessoa, nº 249, Icaraí');
    expect(c.rua, 'João Pessoa Icaraí');
    expect(c.numero, 249);
  });

  test('busca reversa encontra rua próxima do ponto', () {
    final l = ruaMaisProximaCnefe(ruas, const LatLng(-22.90411, -43.10148));
    expect(l, isNotNull);
    expect(l!.nome, contains('Rua Presidente João Pessoa'));
    expect(l.detalhe, contains('IBGE'));
  });
}
