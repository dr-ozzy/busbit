import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:latlong2/latlong.dart';

import 'linha.dart' show semAcentos;
import 'lugares.dart';

const fontePontos =
    'Lugares conhecidos: © colaboradores do OpenStreetMap (ODbL)';

/// Um lugar conhecido (terminal, órgão público, hospital, praça...) guardado
/// no próprio app, para a busca funcionar enquanto a pessoa digita e sem
/// internet.
class PontoConhecido {
  PontoConhecido({
    required this.nome,
    required this.tipo,
    required this.posicao,
    this.bairro,
    this.cidade,
    this.apelidos = const [],
  }) : _nome = palavrasBusca(nome),
       _resto = palavrasBusca([...apelidos, ?bairro, ?cidade, tipo].join(' ')),
       _apelidos = apelidos.map(palavrasBusca).toList();

  final String nome;
  final String tipo;
  final LatLng posicao;
  final String? bairro;
  final String? cidade;
  final List<String> apelidos;
  final List<String> _nome;
  final List<String> _resto;
  final List<List<String>> _apelidos;

  Lugar paraLugar() => Lugar(
    nome: nome,
    detalhe: [tipo, ?bairro, ?cidade].where((s) => s.isNotEmpty).join(' · '),
    posicao: posicao,
  );

  /// Pontuação da busca (0 = não serve). Cada palavra digitada precisa ser o
  /// começo de alguma palavra do nome, de um apelido, do bairro ou da cidade.
  int pontuar(List<String> termos) {
    if (termos.isEmpty) return 0;
    var pontos = 0;
    for (final t in termos) {
      if (_nome.any((p) => p.startsWith(t))) {
        pontos += _nome.contains(t) ? 4 : 3;
      } else if (_resto.any((p) => p.startsWith(t))) {
        pontos += _resto.contains(t) ? 2 : 1;
      } else {
        return 0;
      }
    }
    // Todas as palavras batem com o nome ou com um único apelido.
    bool cobre(List<String> alvo) =>
        termos.every((t) => alvo.any((p) => p.startsWith(t)));
    if (cobre(_nome) || _apelidos.any(cobre)) pontos += 6;
    if (_nome.length == termos.length && cobre(_nome)) pontos += 4;
    if (_apelidos.any((a) => a.length == termos.length && emSequencia(a, termos))) {
      pontos += 4;
    }
    if (_nome.isNotEmpty && _nome.first.startsWith(termos.first)) pontos += 2;
    // As palavras aparecem seguidas e na mesma ordem ("antonio pedro" em
    // "Hospital Antônio Pedro", e não em "Pedra João Antônio").
    if (termos.length > 1 &&
        (emSequencia(_nome, termos) ||
            _apelidos.any((a) => emSequencia(a, termos)))) {
      pontos += 5;
    }
    return pontos;
  }
}

bool emSequencia(List<String> alvo, List<String> termos) {
  for (var i = 0; i + termos.length <= alvo.length; i++) {
    var ok = true;
    for (var j = 0; j < termos.length && ok; j++) {
      ok = alvo[i + j].startsWith(termos[j]);
    }
    if (ok) return true;
  }
  return false;
}

/// Palavras que não ajudam a achar o lugar.
const _vazias = {
  'de',
  'da',
  'do',
  'das',
  'dos',
  'e',
  'a',
  'o',
  'as',
  'os',
  'em',
  'na',
  'no', //
  'nas', 'nos', '-', 'rj',
};

/// Abreviações comuns escritas por quem busca.
const _abreviacoes = {
  'pca': 'praca',
  'pc': 'praca',
  'av': 'avenida',
  'r': 'rua',
  'tv': 'travessa',
  'estr': 'estrada',
  'sta': 'santa',
  'sto': 'santo',
  'sao': 'sao',
  'dr': 'doutor',
  'prof': 'professor',
  'hosp': 'hospital',
  'univ': 'universidade',
  'est': 'estacao',
  'term': 'terminal',
  'nit': 'niteroi',
};

/// Separa o texto em palavras sem acento, minúsculas, sem palavras vazias, e
/// tira a última letra de gênero/número ("rodoviária" e "rodoviário" viram
/// "rodoviari"), para que um bata com o outro.
List<String> palavrasBusca(String texto) {
  final limpo = semAcentos(texto).toLowerCase().replaceAll('ç', 'c');
  final saida = <String>[];
  for (var p in limpo.split(RegExp(r'[^a-z0-9]+'))) {
    if (p.isEmpty || _vazias.contains(p)) continue;
    p = _abreviacoes[p] ?? p;
    saida.add(_raiz(p));
  }
  return saida;
}

String _raiz(String p) {
  if (p.length > 4 && p.endsWith('s')) p = p.substring(0, p.length - 1);
  if (p.length > 4 && (p.endsWith('a') || p.endsWith('o'))) {
    p = p.substring(0, p.length - 1);
  }
  return p;
}

/// Lista de lugares conhecidos: extraída do OpenStreetMap
/// (`pontos.dados`) e completada à mão (`pontos_extra.tsv`) com lugares que
/// faltam no mapa ou nomes populares ("Rodoviária de Niterói").
class PontosConhecidos {
  PontosConhecidos._();
  static final instancia = PontosConhecidos._();

  Future<List<PontoConhecido>>? _pontos;

  /// Se a leitura falhar, a próxima busca tenta de novo.
  Future<List<PontoConhecido>> pontos() =>
      _pontos ??= _carregar()
        ..catchError((Object _) {
          _pontos = null;
          return const <PontoConhecido>[];
        });

  // Gzip com extensão ".dados": o Android tira o ".gz" do nome ao montar o
  // APK, e o arquivo deixaria de ser achado.
  Future<List<PontoConhecido>> _carregar() async {
    final osm = await rootBundle.load('assets/dados/pontos.dados');
    final extra = await rootBundle.loadString('assets/dados/pontos_extra.tsv');
    return compute(_ler, (
      osm.buffer.asUint8List(osm.offsetInBytes, osm.lengthInBytes),
      extra,
    ));
  }

  static List<PontoConhecido> _ler((Uint8List, String) dados) {
    final texto = '${dados.$2}\n${utf8.decode(gzip.decode(dados.$1))}';
    return lerPontos(texto);
  }

  Future<List<Lugar>> buscar(String texto, {int limite = 8}) async {
    final termos = palavrasBusca(texto);
    if (termos.isEmpty || termos.join().length < 2) return const [];
    try {
      return buscarEm(await pontos(), termos, limite: limite);
    } catch (_) {
      return const [];
    }
  }
}

/// Lê linhas no formato: nome, tipo, bairro, cidade, latitude, longitude,
/// apelidos separados por "|" (colunas separadas por tabulação).
List<PontoConhecido> lerPontos(String texto) {
  final lista = <PontoConhecido>[];
  for (final linha in const LineSplitter().convert(texto)) {
    if (linha.isEmpty || linha.startsWith('#')) continue;
    final c = linha.split('\t');
    if (c.length < 6) continue;
    final lat = double.tryParse(c[4]), lon = double.tryParse(c[5]);
    if (lat == null || lon == null) continue;
    String? vazio(String s) => s.trim().isEmpty ? null : s.trim();
    lista.add(
      PontoConhecido(
        nome: c[0].trim(),
        tipo: c[1].trim(),
        bairro: vazio(c[2]),
        cidade: vazio(c[3]),
        posicao: LatLng(lat, lon),
        apelidos: c.length > 6
            ? [
                for (final a in c[6].split('|'))
                  if (a.trim().isNotEmpty) a.trim(),
              ]
            : const [],
      ),
    );
  }
  return lista;
}

List<Lugar> buscarEm(
  List<PontoConhecido> pontos,
  List<String> termos, {
  int limite = 8,
}) {
  final achados = <(int, PontoConhecido)>[];
  for (final p in pontos) {
    final n = p.pontuar(termos);
    if (n > 0) achados.add((n, p));
  }
  achados.sort((a, b) {
    final c = b.$1.compareTo(a.$1);
    return c != 0 ? c : a.$2.nome.length.compareTo(b.$2.nome.length);
  });
  // O mapa às vezes tem o mesmo lugar duas vezes (ponto e contorno): fica o
  // primeiro com o mesmo nome e a mesma cidade.
  final saida = <Lugar>[];
  for (final (_, p) in achados) {
    final l = p.paraLugar();
    if (saida.any((s) => s.nome == l.nome && s.detalhe == l.detalhe)) continue;
    saida.add(l);
    if (saida.length == limite) break;
  }
  return saida;
}
