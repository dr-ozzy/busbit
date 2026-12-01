import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'lugares.dart';

const fonteEnderecos =
    'Endereços: Nominatim e Photon © colaboradores do OpenStreetMap (ODbL)';

/// Busca de endereços na internet, em dois serviços livres que usam o
/// OpenStreetMap, ao mesmo tempo:
/// - Nominatim: bom para rua e número;
/// - Photon (komoot): aceita nome incompleto e erro de digitação.
///
/// Regras de uso dos dois respeitadas: no máximo 1 pedido por segundo,
/// identificação do app no User-Agent, sem busca a cada letra digitada (só
/// quando a pessoa pede) e resultados guardados na memória. Só o texto digitado
/// sai do celular.
class BuscaEnderecos {
  BuscaEnderecos._();
  static final instancia = BuscaEnderecos._();

  static const _agente = 'BusBit/1.2 (app livre; Android)';

  /// Região de Niterói e do Rio (oeste, norte, leste, sul).
  static const _caixa = '-43.80,-22.74,-42.95,-23.09';

  final _cache = <String, List<Lugar>>{};
  DateTime _ultimo = DateTime.fromMillisecondsSinceEpoch(0);

  Future<List<Lugar>> buscar(String texto) async {
    final chave = texto.trim().toLowerCase();
    if (chave.length < 3) return const [];
    if (_cache[chave] case final c?) return c;

    final espera =
        const Duration(seconds: 1) - DateTime.now().difference(_ultimo);
    if (espera > Duration.zero) await Future<void>.delayed(espera);
    _ultimo = DateTime.now();

    final respostas = await Future.wait([
      _tentar(() => _nominatim(texto.trim())),
      _tentar(() => _photon(texto.trim())),
    ]);
    if (respostas.every((r) => r == null)) {
      throw http.ClientException('Sem resposta dos serviços de endereço');
    }
    final lugares = juntarResultados([for (final r in respostas) ?r]);
    _cache[chave] = lugares;
    return lugares;
  }

  static Future<List<Lugar>?> _tentar(Future<List<Lugar>> Function() f) async {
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

  Future<List<Lugar>> _nominatim(String texto) async {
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
    return [
      if (lista is List)
        for (final item in lista) ?lugarNominatim(item),
    ];
  }

  Future<List<Lugar>> _photon(String texto) async {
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
    return [
      if (lista is List)
        for (final item in lista) ?lugarPhoton(item),
    ];
  }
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

Lugar? lugarNominatim(Object? item) {
  if (item is! Map) return null;
  final lat = double.tryParse('${item['lat']}');
  final lon = double.tryParse('${item['lon']}');
  if (lat == null || lon == null) return null;
  final completo = '${item['display_name'] ?? ''}';
  final partes = completo.split(', ');
  final endereco = item['address'];
  final rua = endereco is Map ? endereco['road'] as String? : null;
  final numero = endereco is Map ? endereco['house_number'] as String? : null;
  final temNome = item['name'] is String && (item['name'] as String).isNotEmpty;
  final nome = temNome
      ? item['name'] as String
      : (rua != null && numero != null)
      ? '$rua, $numero'
      : partes.take(2).join(', ');
  final bairro = endereco is Map
      ? (endereco['suburb'] ??
            endereco['neighbourhood'] ??
            endereco['city_district'])
      : null;
  final cidade = endereco is Map
      ? (endereco['city'] ?? endereco['town'] ?? endereco['municipality'])
      : null;
  return _montar(nome, rua, bairro as String?, cidade as String?, lat, lon);
}

Lugar? lugarPhoton(Object? item) {
  if (item is! Map) return null;
  final geo = item['geometry'], p = item['properties'];
  if (geo is! Map || p is! Map) return null;
  final c = geo['coordinates'];
  if (c is! List || c.length < 2 || c[0] is! num || c[1] is! num) return null;
  final rua = p['street'] as String?;
  final numero = p['housenumber'] as String?;
  final nome =
      (p['name'] as String?) ??
      (rua == null ? null : (numero == null ? rua : '$rua, $numero'));
  if (nome == null) return null;
  return _montar(
    nome,
    rua,
    (p['district'] ?? p['locality']) as String?,
    (p['city'] ?? p['county']) as String?,
    (c[1] as num).toDouble(),
    (c[0] as num).toDouble(),
  );
}

Lugar _montar(
  String nome,
  String? rua,
  String? bairro,
  String? cidade,
  double lat,
  double lon,
) {
  final detalhe = [
    if (rua != null && !nome.startsWith(rua)) rua,
    ?bairro,
    ?cidade,
  ].join(' · ');
  return Lugar(
    nome: nome,
    detalhe: detalhe.isEmpty ? null : detalhe,
    posicao: LatLng(lat, lon),
  );
}
