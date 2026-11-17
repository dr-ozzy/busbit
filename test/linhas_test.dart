import 'dart:io';

import 'package:busbit/dados/linha.dart';
import 'package:busbit/dados/repositorio_linhas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('encurta o endereço da parada de Niterói', () {
    expect(
      nomeCurtoParada(
        'Avenida Jansen De Melo 174 Centro Niterói - Rio de Janeiro 24030 Brasil',
      ),
      'Avenida Jansen De Melo 174 Centro',
    );
    expect(nomeCurtoParada(''), 'Parada');
  });

  test('acha paradas perto do traçado, na ordem do percurso', () {
    const tracado = [LatLng(-22.900, -43.100), LatLng(-22.900, -43.090)];
    const longe = Parada(
      id: 'c',
      nome: 'longe',
      posicao: LatLng(-22.905, -43.095),
    );
    const fim = Parada(
      id: 'b',
      nome: 'fim',
      posicao: LatLng(-22.9001, -43.091),
    );
    const inicio = Parada(
      id: 'a',
      nome: 'início',
      posicao: LatLng(-22.9001, -43.099),
    );
    final achadas = paradasNoTracado(tracado, [longe, fim, inicio]);
    expect(achadas.map((p) => p.nome), ['início', 'fim']);
  });

  test('lê o arquivo de linhas do Rio incluído no app', () {
    final linhas = lerRio(File('assets/dados/rio.dados').readAsBytesSync());
    expect(linhas.length, greaterThan(400));
    final l22 = linhas.firstWhere(
      (l) => l.numero == '22' && l.tipo == TipoLinha.brt,
    );
    expect(l22.sentidos, isNotEmpty);
    expect(l22.sentidos.first.paradas, isNotEmpty);
    expect(l22.sentidos.first.horarios[TipoDia.util], isNotEmpty);
  });

  test('formata horas e busca sem acentos', () {
    expect(horaMinuto(305), '05:05');
    expect(horaMinuto(1500), '01:00');
    expect(semAcentos('Niterói Conceição'), 'Niteroi Conceicao');
    expect(TipoDia.de(DateTime(2026, 11, 15)), TipoDia.domingo);
  });
}
