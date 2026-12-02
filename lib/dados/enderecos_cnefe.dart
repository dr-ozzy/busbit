import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:latlong2/latlong.dart';

import 'busca_enderecos.dart' show outroNomeDeRua;
import 'lugares.dart';
import 'pontos_conhecidos.dart' show emSequencia, palavrasBusca;

const fonteEnderecosCnefe =
    'Endereços: IBGE — CNEFE (Censo Demográfico 2022)';

const _abreviacoesRua = {
  'rod': 'rodovia',
  'al': 'alameda',
  'lgo': 'largo',
  'lad': 'ladeira',
  'srv': 'servidao',
  'cam': 'caminho',
  'pres': 'presidente',
  'gov': 'governador',
  'sen': 'senador',
  'mal': 'marechal',
  'gen': 'general',
  'cel': 'coronel',
  'eng': 'engenheiro',
  'des': 'desembargador',
  'dep': 'deputado',
  'pe': 'padre',
};

const _tiposRua = {
  'rua',
  'avenid',
  'estrad',
  'travess',
  'prac',
  'rodovi',
  'alamed',
  'larg',
  'bec',
  'caminh',
  'ladeir',
  'servida',
  'viadut',
  'pont',
  'tunel',
};

List<String> palavrasRuaCnefe(String texto) {
  final termos = palavrasBusca(texto);
  return [
    for (final t in termos)
      ...palavrasBusca(_abreviacoesRua[t] ?? t),
  ];
}

typedef _PontoNumero = ({int num, int lat, int lon});

/// Logradouro do CNEFE 2022 (IBGE) em Niterói ou no Rio de Janeiro.
/// Os números de porta ficam em texto compacto até que esta rua seja
/// escolhida nos resultados, evitando alocar centenas de milhares de objetos na
/// abertura da busca.
class RuaCnefe {
  RuaCnefe({
    required this.cidade,
    required this.bairro,
    required this.nome,
    required this.cep,
    required this.lat0,
    required this.lon0,
    required this.qtdNumeros,
    required this._pontosBruto,
    required this._palavrasRua,
    required this._palavrasContexto,
  });

  final String cidade;
  final String bairro;
  final String nome;
  final String cep;
  final int lat0;
  final int lon0;
  final int qtdNumeros;
  final String _pontosBruto;
  final List<String> _palavrasRua;
  final List<String> _palavrasContexto;

  List<_PontoNumero>? _pontosCache;

  String get cepFormatado =>
      cep.length == 8 ? '${cep.substring(0, 5)}-${cep.substring(5)}' : '';

  List<_PontoNumero> get _pontos => _pontosCache ??= _decodificarPontos();

  List<_PontoNumero> _decodificarPontos() {
    if (_pontosBruto.isEmpty) return const [];
    final saida = <_PontoNumero>[];
    for (final parte in _pontosBruto.split(';')) {
      final sep = parte.indexOf(':');
      if (sep <= 0) continue;
      final coma = parte.indexOf(',', sep + 1);
      if (coma <= sep + 1) continue;
      final n = int.tryParse(parte.substring(0, sep));
      final dla = int.tryParse(parte.substring(sep + 1, coma));
      final dlo = int.tryParse(parte.substring(coma + 1));
      if (n == null || dla == null || dlo == null) continue;
      saida.add((num: n, lat: lat0 + dla, lon: lon0 + dlo));
    }
    return saida;
  }

  /// Pontuação textual da busca (0 = não combina). Cada palavra digitada
  /// precisa ser o começo de alguma palavra do nome da rua, do bairro ou da
  /// cidade.
  int pontuarTexto(List<String> termos) {
    if (termos.isEmpty) return 0;
    var pontos = 0;
    var todosNaRua = true;
    for (final t in termos) {
      if (_palavrasRua.any((p) => p.startsWith(t))) {
        pontos += _palavrasRua.contains(t) ? 4 : 3;
      } else if (_palavrasContexto.any((p) => p.startsWith(t))) {
        todosNaRua = false;
        pontos += _palavrasContexto.contains(t) ? 2 : 1;
      } else {
        return 0;
      }
    }
    if (todosNaRua) pontos += 6;
    if (_palavrasRua.isNotEmpty) {
      if (_palavrasRua.first.startsWith(termos.first)) {
        pontos += 2;
      } else if (_palavrasRua.length > 1 &&
          _tiposRua.contains(_palavrasRua.first) &&
          _palavrasRua[1].startsWith(termos.first)) {
        pontos += 2;
      }
    }
    if (termos.length > 1 && emSequencia(_palavrasRua, termos)) {
      pontos += 5;
    }
    if (bairro.isNotEmpty && bairro != cidade) pontos += 1;
    if (qtdNumeros >= 50) {
      pontos += 3;
    } else if (qtdNumeros >= 10) {
      pontos += 2;
    } else if (qtdNumeros > 0) {
      pontos += 1;
    }
    return pontos;
  }

  /// Pontuação completa, somando bônus quando a rua possui ou abrange
  /// [numeroPedido].
  int pontuar(List<String> termos, {int? numeroPedido}) {
    final base = pontuarTexto(termos);
    if (base == 0 || numeroPedido == null || _pontosBruto.isEmpty) return base;
    return base + bonusNumero(numeroPedido);
  }

  int bonusNumero(int numeroPedido) {
    final pts = _pontos;
    if (pts.isEmpty) return 0;
    var ini = 0;
    var fim = pts.length - 1;
    while (ini <= fim) {
      final meio = (ini + fim) >> 1;
      final cur = pts[meio].num;
      if (cur == numeroPedido) return 10;
      if (cur < numeroPedido) {
        ini = meio + 1;
      } else {
        fim = meio - 1;
      }
    }
    if (numeroPedido >= pts.first.num && numeroPedido <= pts.last.num) {
      return 5;
    }
    return 0;
  }

  Lugar paraLugar({int? numeroPedido}) {
    final baseDetalhes = [
      if (bairro.isNotEmpty && bairro != cidade) bairro,
      cidade,
      if (cepFormatado.isNotEmpty) 'CEP $cepFormatado',
    ];
    if (numeroPedido == null) {
      return Lugar(
        nome: nome,
        detalhe: baseDetalhes.join(' · '),
        posicao: LatLng(lat0 / 1e5, lon0 / 1e5),
      );
    }

    final pts = _pontos;
    if (pts.isEmpty) {
      return Lugar(
        nome: '$nome, $numeroPedido',
        detalhe: [
          'nº aproximado (sem numeração no IBGE)',
          ...baseDetalhes,
        ].join(' · '),
        posicao: LatLng(lat0 / 1e5, lon0 / 1e5),
      );
    }

    // Busca binária no vetor ordenado por número de porta.
    var ini = 0;
    var fim = pts.length - 1;
    while (ini <= fim) {
      final meio = (ini + fim) >> 1;
      final cur = pts[meio];
      if (cur.num == numeroPedido) {
        return Lugar(
          nome: '$nome, $numeroPedido',
          detalhe: baseDetalhes.join(' · '),
          posicao: LatLng(cur.lat / 1e5, cur.lon / 1e5),
        );
      }
      if (cur.num < numeroPedido) {
        ini = meio + 1;
      } else {
        fim = meio - 1;
      }
    }

    final _PontoNumero? antes = fim >= 0 ? pts[fim] : null;
    final _PontoNumero? depois = ini < pts.length ? pts[ini] : null;
    if (antes != null && depois != null && (depois.num - antes.num) <= 500) {
      const dist = Distance();
      final pA = LatLng(antes.lat / 1e5, antes.lon / 1e5);
      final pB = LatLng(depois.lat / 1e5, depois.lon / 1e5);
      if (dist(pA, pB) <= 2500) {
        final t = (numeroPedido - antes.num) / (depois.num - antes.num);
        return Lugar(
          nome: '$nome, $numeroPedido',
          detalhe: [
            'nº aproximado (entre o ${antes.num} e o ${depois.num})',
            ...baseDetalhes,
          ].join(' · '),
          posicao: LatLng(
            pA.latitude + (pB.latitude - pA.latitude) * t,
            pA.longitude + (pB.longitude - pA.longitude) * t,
          ),
        );
      }
    }

    final perto = (antes != null && depois != null)
        ? ((numeroPedido - antes.num).abs() <= (depois.num - numeroPedido).abs()
              ? antes
              : depois)
        : (antes ?? depois)!;
    final dif = (perto.num - numeroPedido).abs();
    final aviso = dif <= 150
        ? 'nº aproximado (perto do ${perto.num})'
        : numeroPedido < perto.num
        ? 'nº aproximado (numeração começa no ${perto.num})'
        : 'nº aproximado (numeração vai até o ${perto.num})';
    return Lugar(
      nome: '$nome, $numeroPedido',
      detalhe: [aviso, ...baseDetalhes].join(' · '),
      posicao: LatLng(perto.lat / 1e5, perto.lon / 1e5),
    );
  }
}

/// Extrai número de casa do texto digitado (no fim ou após vírgula) e devolve
/// o restante do texto para buscar a rua e o bairro.
({String rua, int? numero}) separarRuaENumero(String texto) {
  final limpo = texto.trim();
  final noFim = RegExp(
    r'(?:^|[\s,])(?:n[ºo°]?\.?\s*)?(\d{1,5})\s*$',
    caseSensitive: false,
  ).firstMatch(limpo);
  if (noFim != null) {
    final n = int.tryParse(noFim.group(1)!);
    final resto = limpo.substring(0, noFim.start).trim();
    if (n != null && n > 0 && resto.isNotEmpty) {
      return (rua: resto, numero: n);
    }
  }
  final naVirgula = RegExp(
    r',\s*(?:n[ºo°]?\.?\s*)?(\d{1,5})(?:\s*,|\s+|$)',
    caseSensitive: false,
  ).firstMatch(limpo);
  if (naVirgula != null) {
    final n = int.tryParse(naVirgula.group(1)!);
    final resto =
        '${limpo.substring(0, naVirgula.start)} ${limpo.substring(naVirgula.end)}'
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
    if (n != null && n > 0 && resto.isNotEmpty) {
      return (rua: resto, numero: n);
    }
  }
  return (rua: limpo, numero: null);
}

/// Base offline de ruas e números de porta de Niterói e Rio de Janeiro
/// (IBGE CNEFE 2022).
class EnderecosCnefe {
  EnderecosCnefe._();
  static final instancia = EnderecosCnefe._();

  Future<List<RuaCnefe>>? _ruas;

  Future<List<RuaCnefe>> ruas() =>
      _ruas ??= _carregar()
        ..catchError((Object _) {
          _ruas = null;
          return const <RuaCnefe>[];
        });

  Future<List<RuaCnefe>> _carregar() async {
    final dados = await rootBundle.load('assets/dados/enderecos.dados');
    return compute(
      _lerCompactado,
      dados.buffer.asUint8List(dados.offsetInBytes, dados.lengthInBytes),
    );
  }

  static List<RuaCnefe> _lerCompactado(Uint8List bytes) =>
      lerRuasCnefe(utf8.decode(gzip.decode(bytes)));

  Future<List<Lugar>> buscar(String texto, {int limite = 10}) async {
    final limpo = texto.trim();
    if (limpo.length < 3) return const [];
    try {
      return buscarRuasCnefe(await ruas(), limpo, limite: limite);
    } catch (_) {
      return const [];
    }
  }

  /// Logradouro mais próximo de [ponto] (até 250 m), usado como apoio offline
  /// quando a busca reversa pela internet falha.
  Future<Lugar?> maisProximo(LatLng ponto) async {
    try {
      return ruaMaisProximaCnefe(await ruas(), ponto);
    } catch (_) {
      return null;
    }
  }
}

List<RuaCnefe> lerRuasCnefe(String texto) {
  final saida = <RuaCnefe>[];
  final cacheContexto = <String, List<String>>{};
  for (final linha in const LineSplitter().convert(texto)) {
    if (linha.isEmpty || linha.startsWith('#')) continue;
    final c = linha.split('\t');
    if (c.length < 6) continue;
    final cidade = switch (c[0]) {
      'N' => 'Niterói',
      'R' => 'Rio de Janeiro',
      _ => c[0],
    };
    final bairro = c[1];
    final nome = c[2];
    final cep = c[3];
    final coma = c[4].indexOf(',');
    if (coma <= 0) continue;
    final lat0 = int.tryParse(c[4].substring(0, coma));
    final lon0 = int.tryParse(c[4].substring(coma + 1));
    if (lat0 == null || lon0 == null) continue;
    final ptsBruto = c[5];
    final qtd = ptsBruto.isEmpty ? 0 : ';'.allMatches(ptsBruto).length + 1;
    final ctxChave = '$bairro|$cidade';
    final contexto = cacheContexto.putIfAbsent(
      ctxChave,
      () => palavrasBusca('$bairro $cidade'),
    );
    saida.add(
      RuaCnefe(
        cidade: cidade,
        bairro: bairro,
        nome: nome,
        cep: cep,
        lat0: lat0,
        lon0: lon0,
        qtdNumeros: qtd,
        pontosBruto: ptsBruto,
        palavrasRua: palavrasRuaCnefe(nome),
        palavrasContexto: contexto,
      ),
    );
  }
  return saida;
}

List<Lugar> buscarRuasCnefe(
  List<RuaCnefe> ruas,
  String texto, {
  int limite = 10,
}) {
  final limpo = texto.trim();
  if (limpo.length < 3) return const [];

  // Busca por CEP (8 dígitos, com ou sem hífen).
  final soDigitos = limpo.replaceAll(RegExp(r'\D'), '');
  if (soDigitos.length == 8 && RegExp(r'^[\d\s-]+$').hasMatch(limpo)) {
    final porCep = [
      for (final r in ruas)
        if (r.cep == soDigitos) r.paraLugar(),
    ];
    if (porCep.isNotEmpty) return porCep.take(limite).toList();
  }

  final outro = outroNomeDeRua(limpo);
  final consulta = outro?.consulta ?? limpo;
  var separado = separarRuaENumero(consulta);
  var resultados = _buscarPorTermosENumero(
    ruas,
    separado.rua,
    separado.numero,
    limite: limite,
  );
  // Se digitou "<rua> <numero> <bairro>" sem vírgula (ex.: "João Pessoa 249 Icaraí"),
  // o número no meio não entra no nome da rua: tenta extrair o último número
  // isolado que não faça parte de data ("2 de Maio").
  if (resultados.isEmpty && separado.numero == null) {
    final meio = _extrairNumeroNoMeio(consulta);
    if (meio != null) {
      resultados = _buscarPorTermosENumero(
        ruas,
        meio.rua,
        meio.numero,
        limite: limite,
      );
    }
  }
  return outro == null ? resultados : outro.renomear(resultados);
}

({String rua, int numero})? _extrairNumeroNoMeio(String texto) {
  final matches = RegExp(
    r'(?:^|\s)(?:n[ºo°]?\.?\s*)?(\d{1,5})(?=\s+(?!de\b)\S)',
    caseSensitive: false,
  ).allMatches(texto).toList();
  if (matches.isEmpty) return null;
  final m = matches.last;
  final n = int.tryParse(m.group(1)!);
  if (n == null || n <= 0) return null;
  final resto = '${texto.substring(0, m.start)} ${texto.substring(m.end)}'
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (resto.isEmpty) return null;
  return (rua: resto, numero: n);
}

List<Lugar> _buscarPorTermosENumero(
  List<RuaCnefe> ruas,
  String textoRua,
  int? numeroPedido, {
  required int limite,
}) {
  final termos = palavrasRuaCnefe(textoRua);
  if (termos.isEmpty || termos.join().length < 2) return const [];

  final achados = <(int, RuaCnefe)>[];
  for (final r in ruas) {
    final pts = r.pontuarTexto(termos);
    if (pts > 0) achados.add((pts, r));
  }
  achados.sort((a, b) {
    final c = b.$1.compareTo(a.$1);
    if (c != 0) return c;
    final q = b.$2.qtdNumeros.compareTo(a.$2.qtdNumeros);
    return q != 0 ? q : a.$2.nome.length.compareTo(b.$2.nome.length);
  });

  // Se houver número pedido, reordena apenas as melhores candidatas de texto
  // para evitar decodificar milhares de ruas quando a busca for genérica.
  final candidatos = numeroPedido == null
      ? achados.take(limite * 3).toList()
      : [
          for (final (pts, r) in achados.take(60))
            (pts + r.bonusNumero(numeroPedido), r),
        ]
    ..sort((a, b) {
      final c = b.$1.compareTo(a.$1);
      if (c != 0) return c;
      final q = b.$2.qtdNumeros.compareTo(a.$2.qtdNumeros);
      return q != 0 ? q : a.$2.nome.length.compareTo(b.$2.nome.length);
    });

  final lugares = <Lugar>[];
  for (final (_, r) in candidatos) {
    final l = r.paraLugar(numeroPedido: numeroPedido);
    if (lugares.any((s) => s.nome == l.nome && s.detalhe == l.detalhe)) {
      continue;
    }
    lugares.add(l);
    if (lugares.length == limite) break;
  }
  return lugares;
}

Lugar? ruaMaisProximaCnefe(List<RuaCnefe> ruas, LatLng ponto) {
  final latInt = (ponto.latitude * 1e5).round();
  final lonInt = (ponto.longitude * 1e5).round();
  final candidatas = <(int, RuaCnefe)>[];
  for (final r in ruas) {
    final dla = r.lat0 - latInt;
    final dlo = r.lon0 - lonInt;
    if (dla.abs() > 3000 || dlo.abs() > 3000) continue;
    candidatas.add((dla * dla + dlo * dlo, r));
  }
  if (candidatas.isEmpty) return null;
  candidatas.sort((a, b) => a.$1.compareTo(b.$1));

  RuaCnefe? melhor;
  int? numPerto;
  // ~250 m em unidades de 1e-5 grau.
  var melhorD2 = 250 * 250;
  for (final (d2Centro, r) in candidatas.take(15)) {
    final pts = r._pontos;
    if (pts.isEmpty) {
      if (d2Centro < melhorD2) {
        melhorD2 = d2Centro;
        melhor = r;
        numPerto = null;
      }
      continue;
    }
    for (final p in pts) {
      final dla = p.lat - latInt;
      final dlo = p.lon - lonInt;
      final d2 = dla * dla + dlo * dlo;
      if (d2 < melhorD2) {
        melhorD2 = d2;
        melhor = r;
        numPerto = p.num;
      }
    }
  }
  if (melhor == null) return null;
  return Lugar(
    nome: numPerto == null
        ? 'Perto de ${melhor.nome}'
        : '${melhor.nome}, $numPerto',
    detalhe: [
      'Marcado no mapa (IBGE)',
      if (melhor.bairro.isNotEmpty && melhor.bairro != melhor.cidade)
        melhor.bairro,
      melhor.cidade,
    ].join(' · '),
    posicao: ponto,
  );
}
