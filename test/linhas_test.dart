import 'dart:io';

import 'package:busbit/dados/chegadas.dart';
import 'package:busbit/dados/linha.dart';
import 'package:busbit/dados/veiculo.dart';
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

  group('próximas chegadas', () {
    // Traçado reto de ~2 km para leste, com uma parada no meio.
    final parada = Parada(
      id: 'p',
      nome: 'meio',
      posicao: const LatLng(-22.9, -43.09),
    );
    Linha linha({Map<TipoDia, List<Janela>> horarios = const {}}) => Linha(
      id: 'nit-1',
      numero: '1',
      nome: 'Teste',
      cidade: Cidade.niteroi,
      tipo: TipoLinha.onibus,
      fonte: 'teste',
      sentidos: [
        Sentido(
          destino: 'Ida',
          tracado: const [LatLng(-22.9, -43.1), LatLng(-22.9, -43.08)],
          paradas: [parada],
          horarios: horarios,
        ),
      ],
    );
    Veiculo onibus(double lon, {String? sentido}) => Veiculo(
      id: 'v$lon',
      linha: '1',
      nomeLinha: 'Teste',
      posicao: LatLng(-22.9, lon),
      fonte: FonteVeiculo.niteroi,
      sentido: sentido,
      linhaId: 'nit-1',
    );

    test(
      'ônibus antes da parada dá minutos ao vivo; o que já passou é ignorado',
      () {
        final l = linha();
        final passagem = indexarParadas([l])['p']!.passagens.single;
        // ~1 km antes da parada a 250 m/min = 5 min; outro já passou.
        final c = calcularChegadas(
          [passagem],
          (_) => [onibus(-43.0997, sentido: 'Ida'), onibus(-43.085)],
          DateTime(2026, 11, 23, 12),
        ).single;
        expect(c.confianca, Confianca.aoVivo);
        expect(c.minutos.single, inInclusiveRange(4, 5));
      },
    );

    test('sentido diferente não conta', () {
      final passagem = indexarParadas([linha()])['p']!.passagens.single;
      final c = calcularChegadas(
        [passagem],
        (_) => [onibus(-43.0997, sentido: 'Volta')],
        DateTime(2026, 11, 23, 12),
      ).single;
      expect(c.confianca, Confianca.semHorario);
    });

    test('sem ônibus ao vivo, usa a tabela', () {
      final l = linha(
        horarios: {
          TipoDia.util: const [Janela(600, 780, 8)],
        },
      );
      final passagem = indexarParadas([l])['p']!.passagens.single;
      final c = calcularChegadas(
        [passagem],
        (_) => const [],
        DateTime(2026, 11, 23, 12),
      ).single;
      expect(c.confianca, Confianca.tabela);
      expect(c.intervalo, 8);
    });
  });
}
