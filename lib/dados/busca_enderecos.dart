import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'lugares.dart';

const fonteEnderecos =
    'Endereços: Nominatim © colaboradores do OpenStreetMap (ODbL)';

/// Busca de endereços pelo Nominatim (OpenStreetMap).
///
/// Regras da política de uso do Nominatim respeitadas: no máximo 1 pedido por
/// segundo, identificação do app no User-Agent, sem busca a cada letra digitada
/// (só quando a pessoa toca em "Buscar endereço") e resultados guardados na memória.
/// Só o texto digitado sai do celular.
class BuscaEnderecos {
  BuscaEnderecos._();
  static final instancia = BuscaEnderecos._();

  static const _agente = 'BusBit/0.1 (app livre; Android)';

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

    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': texto.trim(),
      'format': 'jsonv2',
      'limit': '8',
      'countrycodes': 'br',
      'viewbox': _caixa,
      'bounded': '1',
      'addressdetails': '1',
      'accept-language': 'pt-BR',
    });
    final r = await http
        .get(uri, headers: {'User-Agent': _agente})
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) {
      throw http.ClientException('HTTP ${r.statusCode}');
    }
    final lista = jsonDecode(utf8.decode(r.bodyBytes)) as List;
    // A mesma rua aparece em vários trechos no OpenStreetMap: fica só o primeiro
    // resultado com o mesmo nome e o mesmo bairro/cidade.
    final vistos = <String>{};
    final lugares = [
      for (final item in lista)
        if (_lugar(item) case final l?
            when vistos.add('${l.nome}|${l.detalhe}'))
          l,
    ];
    _cache[chave] = lugares;
    return lugares;
  }

  static Lugar? _lugar(Object? item) {
    if (item is! Map) return null;
    final lat = double.tryParse('${item['lat']}');
    final lon = double.tryParse('${item['lon']}');
    if (lat == null || lon == null) return null;
    final completo = '${item['display_name'] ?? ''}';
    final partes = completo.split(', ');
    final nome = (item['name'] is String && (item['name'] as String).isNotEmpty)
        ? item['name'] as String
        : partes.take(2).join(', ');
    final endereco = item['address'];
    final bairro = endereco is Map
        ? (endereco['suburb'] ??
              endereco['neighbourhood'] ??
              endereco['city_district'])
        : null;
    final cidade = endereco is Map
        ? (endereco['city'] ?? endereco['town'] ?? endereco['municipality'])
        : null;
    final detalhe = [
      if (endereco is Map &&
          endereco['road'] != null &&
          endereco['road'] != nome)
        endereco['road'],
      ?bairro,
      ?cidade,
    ].join(' · ');
    return Lugar(
      nome: nome,
      detalhe: detalhe.isEmpty ? null : detalhe,
      posicao: LatLng(lat, lon),
    );
  }
}
