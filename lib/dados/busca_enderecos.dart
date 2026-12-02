import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'enderecos_cnefe.dart';
import 'lugares.dart';

const fonteEnderecos =
    'Endereços pela internet: Nominatim e Photon © colaboradores do OpenStreetMap (ODbL)';

/// Busca de endereços na internet, em dois serviços livres que usam o
/// OpenStreetMap:
/// - Photon (komoot): aceita nome incompleto e erro de digitação; é o único
///   usado na busca rápida, feita quando a pessoa para de digitar;
/// - Nominatim: bom para rua e número; só na busca completa (quando a pessoa
///   toca em "Buscar endereço"), porque as regras dele proíbem busca
///   automática enquanto se digita.
///
/// Regras de uso respeitadas: no máximo 1 pedido por segundo, identificação do
/// app no User-Agent e resultados guardados na memória. Só o texto digitado
/// sai do celular.
class BuscaEnderecos {
  BuscaEnderecos._();
  static final instancia = BuscaEnderecos._();

  static const _agente = 'BusBit/1.2 (app livre; Android)';

  /// Região de Niterói e do Rio (oeste, norte, leste, sul).
  static const _caixa = '-43.80,-22.74,-42.95,-23.09';

  final _cache = <String, List<Lugar>>{};
  DateTime _ultimo = DateTime.fromMillisecondsSinceEpoch(0);

  /// Com [rapida], consulta só o Photon (busca automática ao parar de
  /// digitar). Sem ela, consulta os dois serviços ao mesmo tempo.
  Future<List<Lugar>> buscar(String texto, {bool rapida = false}) async {
    final limpo = texto.trim();
    final chave = '${rapida ? 'r' : 'c'}:${limpo.toLowerCase()}';
    if (limpo.length < 3) return const [];
    if (_cache[chave] case final c?) return c;

    final espera =
        const Duration(seconds: 1) - DateTime.now().difference(_ultimo);
    if (espera > Duration.zero) await Future<void>.delayed(espera);
    _ultimo = DateTime.now();

    final numero = numeroDigitado(limpo);
    // Nome popular de rua que o mapa conhece por outro nome: busca pelo nome
    // do mapa e mostra o nome que a pessoa digitou.
    final outro = outroNomeDeRua(limpo);
    final consulta = outro?.consulta ?? limpo;
    // Os dois pedidos saem juntos; cada um devolve a lista crua do serviço.
    final pedidoNominatim = rapida ? null : _tentar(() => _nominatim(consulta));
    final pedidoPhoton = _tentar(() => _photon(consulta));
    final nominatim = await pedidoNominatim;
    final photon = await pedidoPhoton;
    if (nominatim == null && photon == null) {
      throw http.ClientException('Sem resposta dos serviços de endereço');
    }
    // Números de casa que existem no mapa (dos dois serviços), usados para
    // posicionar um número que o mapa não tem.
    final vizinhos = [
      for (final i in nominatim ?? const []) ?numeroConhecidoNominatim(i),
      for (final i in photon ?? const []) ?numeroConhecidoPhoton(i),
    ];
    final lugares = juntarResultados([
      if (nominatim != null)
        [
          for (final i in nominatim)
            ?lugarNominatim(i, numero: numero, vizinhos: vizinhos),
        ],
      if (photon != null)
        [
          for (final i in photon)
            ?lugarPhoton(i, numero: numero, vizinhos: vizinhos),
        ],
    ]);
    final saida = outro == null ? lugares : outro.renomear(lugares);
    _cache[chave] = saida;
    return saida;
  }

  /// Endereço mais próximo de um ponto marcado no mapa (Photon, busca
  /// reversa). Devolve null sem internet ou se nada for achado.
  Future<Lugar?> enderecoNoPonto(LatLng ponto) async {
    final chave =
        'p:${ponto.latitude.toStringAsFixed(4)},${ponto.longitude.toStringAsFixed(4)}';
    if (_cache[chave] case final c?) return c.firstOrNull;
    final espera =
        const Duration(seconds: 1) - DateTime.now().difference(_ultimo);
    if (espera > Duration.zero) await Future<void>.delayed(espera);
    _ultimo = DateTime.now();
    try {
      final j = await _get(
        Uri.https('photon.komoot.io', '/reverse', {
          'lat': ponto.latitude.toStringAsFixed(6),
          'lon': ponto.longitude.toStringAsFixed(6),
          'limit': '1',
        }),
      );
      final lista = j is Map ? j['features'] : null;
      final l = lista is List && lista.isNotEmpty
          ? lugarMarcado(lista.first, ponto)
          : await EnderecosCnefe.instancia.maisProximo(ponto);
      _cache[chave] = [?l];
      return l;
    } catch (_) {
      final l = await EnderecosCnefe.instancia.maisProximo(ponto);
      if (l != null) _cache[chave] = [l];
      return l;
    }
  }

  static Future<T?> _tentar<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  Future<Object?> _get(Uri uri) async {
    final r = await http
        .get(uri, headers: {'User-Agent': _agente})
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) {
      throw http.ClientException('HTTP ${r.statusCode}');
    }
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<List<Object?>> _nominatim(String texto) async {
    final lista = await _get(
      Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': texto,
        'format': 'jsonv2',
        'limit': '8',
        'countrycodes': 'br',
        'viewbox': _caixa,
        'bounded': '1',
        'addressdetails': '1',
        'accept-language': 'pt-BR',
      }),
    );
    return lista is List ? lista : const [];
  }

  Future<List<Object?>> _photon(String texto) async {
    final j = await _get(
      Uri.https('photon.komoot.io', '/api/', {
        'q': texto,
        'limit': '8',
        'lat': '-22.90',
        'lon': '-43.15',
        'bbox': '-43.80,-23.09,-42.95,-22.74',
      }),
    );
    final lista = j is Map ? j['features'] : null;
    return lista is List ? lista : const [];
  }
}

/// Endereço com número que existe no mapa (casa, loja, prédio).
class NumeroConhecido {
  const NumeroConhecido({
    required this.rua,
    required this.numero,
    required this.posicao,
    this.bairro,
    this.cep,
  });

  final String rua;
  final int numero;
  final LatLng posicao;
  final String? bairro;
  final String? cep;
}

int? _inteiro(Object? numero) =>
    int.tryParse(RegExp(r'\d+').stringMatch('${numero ?? ''}') ?? '');

NumeroConhecido? numeroConhecidoPhoton(Object? item) {
  if (item is! Map) return null;
  final geo = item['geometry'], p = item['properties'];
  if (geo is! Map || p is! Map) return null;
  final c = geo['coordinates'];
  final numero = _inteiro(p['housenumber']);
  if (c is! List || c.length < 2 || c[0] is! num || c[1] is! num) return null;
  if (p['street'] is! String || numero == null) return null;
  return NumeroConhecido(
    rua: p['street'] as String,
    numero: numero,
    posicao: LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
    bairro: (p['district'] ?? p['locality']) as String?,
    cep: p['postcode'] as String?,
  );
}

NumeroConhecido? numeroConhecidoNominatim(Object? item) {
  if (item is! Map || item['address'] is! Map) return null;
  final e = item['address'] as Map;
  final lat = double.tryParse('${item['lat']}');
  final lon = double.tryParse('${item['lon']}');
  final numero = _inteiro(e['house_number']);
  if (lat == null || lon == null || numero == null) return null;
  if (e['road'] is! String) return null;
  return NumeroConhecido(
    rua: e['road'] as String,
    numero: numero,
    posicao: LatLng(lat, lon),
    bairro:
        (e['suburb'] ?? e['neighbourhood'] ?? e['city_district']) as String?,
    cep: e['postcode'] as String?,
  );
}

String _normal(String s) =>
    s.toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');

/// Posição de um número que o mapa não tem, a partir dos números vizinhos da
/// mesma rua (a menos de 2,5 km do trecho achado): entre dois números
/// conhecidos, o ponto fica proporcionalmente entre eles; com um só, fica
/// nele, se a diferença for de até 150. Sem vizinhos, devolve null.
({LatLng posicao, String? aviso, NumeroConhecido base})? posicaoPeloVizinho(
  String rua,
  String numeroTexto,
  LatLng trecho,
  List<NumeroConhecido> vizinhos,
) {
  final pedido = _inteiro(numeroTexto);
  if (pedido == null) return null;
  const distancia = Distance();
  final alvo = _normal(rua);
  final mesmos =
      vizinhos
          .where(
            (v) =>
                _normal(v.rua) == alvo && distancia(v.posicao, trecho) < 2500,
          )
          .toList()
        ..sort((a, b) => a.numero.compareTo(b.numero));
  NumeroConhecido? antes, depois;
  for (final v in mesmos) {
    if (v.numero <= pedido) {
      antes = v;
    } else {
      depois ??= v;
    }
  }
  if (antes != null && antes.numero == pedido) {
    return (posicao: antes.posicao, aviso: null, base: antes);
  }
  if (antes != null && depois != null) {
    final t = (pedido - antes.numero) / (depois.numero - antes.numero);
    final a = antes.posicao, b = depois.posicao;
    return (
      posicao: LatLng(
        a.latitude + (b.latitude - a.latitude) * t,
        a.longitude + (b.longitude - a.longitude) * t,
      ),
      aviso: 'nº aproximado (entre o ${antes.numero} e o ${depois.numero})',
      base: t < 0.5 ? antes : depois,
    );
  }
  final perto = antes ?? depois;
  if (perto == null || (perto.numero - pedido).abs() > 150) return null;
  return (
    posicao: perto.posicao,
    aviso: 'nº aproximado (perto do ${perto.numero})',
    base: perto,
  );
}

/// Ruas com nome popular diferente do nome no OpenStreetMap
/// (nome popular, como aceitar o que a pessoa digita, nome no mapa).
final _outrosNomes = [
  (
    popular: 'Avenida Abdias José dos Santos',
    padrao: RegExp(
      r'(?:av(?:enida)?\.?\s+)?abdias(?:\s+jos[eé])?(?:\s+(?:dos\s+)?santos)?',
      caseSensitive: false,
    ),
    mapa: 'Estrada Velha de Maricá',
  ),
];

/// Se o texto usa um nome popular de rua, devolve o texto para buscar (com o
/// nome do mapa) e uma função que troca de volta o nome nos resultados.
({String consulta, List<Lugar> Function(List<Lugar>) renomear})? outroNomeDeRua(
  String texto,
) {
  for (final n in _outrosNomes) {
    if (!n.padrao.hasMatch(texto)) continue;
    return (
      consulta: texto.replaceFirst(n.padrao, n.mapa),
      renomear: (lista) => [
        for (final l in lista)
          l.nome.startsWith(n.mapa)
              ? Lugar(
                  nome: l.nome.replaceFirst(n.mapa, n.popular),
                  detalhe: ['no mapa: ${n.mapa}', ?l.detalhe].join(' · '),
                  posicao: l.posicao,
                )
              : l,
      ],
    );
  }
  return null;
}

/// Número de casa digitado ("João Pessoa 249" → "249"; "Rua 2 de Maio" →
/// null, porque o número vem antes de outra palavra).
String? numeroDigitado(String texto) {
  final m = RegExp(r'(?:^|[\s,])(?:n[ºo°]?\.?\s*)?(\d{1,5}[a-zA-Z]?)\s*$')
      .firstMatch(texto.trim());
  return m?.group(1);
}

/// Junta as listas dos dois serviços, alternando entre elas, sem repetir o
/// mesmo lugar (mesmo nome e detalhe, ou o mesmo nome a menos de ~300 m).
List<Lugar> juntarResultados(List<List<Lugar>> listas, {int limite = 10}) {
  final saida = <Lugar>[];
  final maior = listas.fold(0, (m, l) => l.length > m ? l.length : m);
  bool repetido(Lugar l) => saida.any(
    (s) =>
        s.nome == l.nome &&
        (s.detalhe == l.detalhe ||
            (s.posicao.latitude - l.posicao.latitude).abs() < 0.003 &&
                (s.posicao.longitude - l.posicao.longitude).abs() < 0.003),
  );
  for (var i = 0; i < maior && saida.length < limite; i++) {
    for (final lista in listas) {
      if (i < lista.length && !repetido(lista[i])) saida.add(lista[i]);
      if (saida.length == limite) break;
    }
  }
  return saida;
}

/// [numero]: número de casa digitado pela pessoa. Se o resultado for uma rua
/// sem esse número no mapa, o nome ganha o número e o detalhe avisa que o
/// ponto é aproximado.
Lugar? lugarNominatim(
  Object? item, {
  String? numero,
  List<NumeroConhecido> vizinhos = const [],
}) {
  if (item is! Map) return null;
  final lat = double.tryParse('${item['lat']}');
  final lon = double.tryParse('${item['lon']}');
  if (lat == null || lon == null) return null;
  final completo = '${item['display_name'] ?? ''}';
  final partes = completo.split(', ');
  final endereco = item['address'];
  final rua = endereco is Map ? endereco['road'] as String? : null;
  final achado = endereco is Map ? endereco['house_number'] as String? : null;
  final temNome = item['name'] is String && (item['name'] as String).isNotEmpty;
  final nome = temNome
      ? item['name'] as String
      : (rua != null && achado != null)
      ? '$rua, $achado'
      : partes.take(2).join(', ');
  final bairro = endereco is Map
      ? (endereco['suburb'] ??
            endereco['neighbourhood'] ??
            endereco['city_district'])
      : null;
  final cidade = endereco is Map
      ? (endereco['city'] ?? endereco['town'] ?? endereco['municipality'])
      : null;
  final cep = endereco is Map ? endereco['postcode'] as String? : null;
  return _montar(
    nome,
    rua,
    bairro as String?,
    cidade as String?,
    lat,
    lon,
    cep: cep,
    numeroFaltando: item['category'] == 'highway' ? numero : null,
    vizinhos: vizinhos,
  );
}

Lugar? lugarPhoton(
  Object? item, {
  String? numero,
  List<NumeroConhecido> vizinhos = const [],
}) {
  if (item is! Map) return null;
  final geo = item['geometry'], p = item['properties'];
  if (geo is! Map || p is! Map) return null;
  final c = geo['coordinates'];
  if (c is! List || c.length < 2 || c[0] is! num || c[1] is! num) return null;
  final rua = p['street'] as String?;
  final achado = p['housenumber'] as String?;
  final nome =
      (p['name'] as String?) ??
      (rua == null ? null : (achado == null ? rua : '$rua, $achado'));
  if (nome == null) return null;
  return _montar(
    nome,
    rua,
    (p['district'] ?? p['locality']) as String?,
    (p['city'] ?? p['county']) as String?,
    (c[1] as num).toDouble(),
    (c[0] as num).toDouble(),
    cep: p['postcode'] as String?,
    numeroFaltando: p['osm_key'] == 'highway' ? numero : null,
    vizinhos: vizinhos,
  );
}

/// Ponto marcado no mapa: a posição é a do pino; do Photon vêm só a rua e o
/// bairro, para dar um nome ao ponto.
Lugar lugarMarcado(Object? item, LatLng ponto) {
  final p = item is Map ? item['properties'] : null;
  String? texto(String k) =>
      p is Map && p[k] is String && (p[k] as String).isNotEmpty
      ? p[k] as String
      : null;
  final rua =
      texto('street') ??
      (p is Map && p['osm_key'] == 'highway' ? texto('name') : null);
  final numero = texto('housenumber');
  final nome = rua == null
      ? 'Ponto marcado no mapa'
      : (numero == null ? 'Perto de $rua' : '$rua, $numero');
  return Lugar(
    nome: nome,
    detalhe: [
      'Marcado no mapa',
      ?(texto('district') ?? texto('locality')),
      ?(texto('city') ?? texto('county')),
    ].join(' · '),
    posicao: ponto,
  );
}

Lugar _montar(
  String nome,
  String? rua,
  String? bairro,
  String? cidade,
  double lat,
  double lon, {
  String? cep,
  String? numeroFaltando,
  List<NumeroConhecido> vizinhos = const [],
}) {
  // Rua achada sem o número pedido: o ponto do mapa fica num trecho da rua,
  // ou perto dos números vizinhos que o mapa tem.
  final semNumero = numeroFaltando != null && !nome.contains(RegExp(r'\d'));
  final ajuste = semNumero
      ? posicaoPeloVizinho(
          rua ?? nome,
          numeroFaltando,
          LatLng(lat, lon),
          vizinhos,
        )
      : null;
  final aviso = !semNumero
      ? null
      : ajuste == null
      ? 'nº aproximado (o mapa não tem esse número)'
      : ajuste.aviso;
  final base = ajuste?.base;
  final cepFinal = base?.cep ?? cep;
  final detalhe = [
    ?aviso,
    if (rua != null && !nome.startsWith(rua)) rua,
    ?(base?.bairro ?? bairro),
    ?cidade,
    if (cepFinal != null && cepFinal.isNotEmpty) 'CEP $cepFinal',
  ].join(' · ');
  return Lugar(
    nome: semNumero ? '$nome, $numeroFaltando' : nome,
    detalhe: detalhe.isEmpty ? null : detalhe,
    posicao: ajuste?.posicao ?? LatLng(lat, lon),
  );
}
