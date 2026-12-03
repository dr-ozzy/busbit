import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';

import 'geometria.dart';
import 'linha.dart';
import 'metro_vlt.dart';

const fonteNiteroi = 'Gêmeo Digital de Niterói / SIGeo Niterói';
const fonteRio =
    'Secretaria Municipal de Transportes do Rio - MOBILIDADE.RIO (CC BY 4.0)';

/// Carrega as linhas das duas cidades uma vez e guarda em memória.
class RepositorioLinhas {
  RepositorioLinhas._();
  static final instancia = RepositorioLinhas._();

  Future<List<Linha>>? _linhas;
  String? avisoNiteroi;

  Future<List<Linha>> linhas() => _linhas ??= _carregar();

  /// Tenta de novo depois de uma falha.
  Future<List<Linha>> recarregar() {
    _paradas = null;
    return _linhas = _carregar();
  }

  Future<Map<String, IndiceParada>>? _paradas;

  /// Todas as paradas, com as linhas que passam em cada uma.
  Future<Map<String, IndiceParada>> paradas() =>
      _paradas ??= linhas().then(indexarParadas);

  Future<List<Linha>> _carregar() async {
    final resultados = await Future.wait([_rio(), _niteroi()]);
    return [...resultados[1], ...linhasMetroEVlt(), ...resultados[0]];
  }

  String? avisoRio;

  /// Uma falha no Rio não impede de mostrar as linhas de Niterói.
  Future<List<Linha>> _rio() async {
    avisoRio = null;
    try {
      final dados = await rootBundle.load('assets/dados/rio.dados');
      final bytes = dados.buffer.asUint8List();
      return await Isolate.run(() => lerRio(bytes));
    } catch (e) {
      debugPrint('BusBit linhas do Rio: $e');
      avisoRio = 'Não foi possível ler as linhas do Rio.';
      return const [];
    }
  }

  Future<List<Linha>> _niteroi() async {
    avisoNiteroi = null;
    try {
      final rotas = await _baixarComCache('niteroi_rotas.json', _enderecoRotas);
      final paradas = await _baixarComCache(
        'niteroi_paradas.json',
        _enderecoParadas,
      );
      return await Isolate.run(() => lerNiteroi(rotas, paradas));
    } catch (_) {
      avisoNiteroi =
          'Não foi possível baixar as linhas de Niterói. '
          'Verifique a internet e tente de novo.';
      return const [];
    }
  }

  static const _base =
      'https://sig.niteroi.rj.gov.br/server/rest/services/Hosted';
  static final _enderecoRotas = Uri.parse(
    '$_base/RotasMobNit/FeatureServer/0/query'
    '?where=1%3D1&outFields=tx_numerolinha,tx_nomelinha,tx_sentido,tx_shapeid'
    '&outSR=4326&f=geojson&maxAllowableOffset=0.00008&geometryPrecision=5',
  );
  static final _enderecoParadas = Uri.parse(
    '$_base/Paradas_de_%C3%94nibus/FeatureServer/0/query'
    '?where=1%3D1&outFields=tx_parada,tx_uuid&outSR=4326&f=geojson'
    '&geometryPrecision=6',
  );

  /// Usa a cópia salva por até 7 dias; sem internet, usa a cópia antiga.
  Future<String> _baixarComCache(String nome, Uri endereco) async {
    final pasta = await getApplicationSupportDirectory();
    final arquivo = File('${pasta.path}/$nome');
    final existe = await arquivo.exists();
    if (existe &&
        DateTime.now().difference(await arquivo.lastModified()) <
            const Duration(days: 7)) {
      return arquivo.readAsString();
    }
    try {
      final r = await http.get(endereco).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) {
        throw http.ClientException('HTTP ${r.statusCode}');
      }
      final texto = utf8.decode(r.bodyBytes);
      final json = jsonDecode(texto);
      if (json is! Map || json['features'] is! List) {
        throw const FormatException('resposta sem linhas');
      }
      await arquivo.writeAsString(texto);
      return texto;
    } catch (_) {
      if (existe) return arquivo.readAsString();
      rethrow;
    }
  }
}

// ---------------------------------------------------------------- Rio

List<Linha> lerRio(List<int> gz) {
  final json = jsonDecode(utf8.decode(gzip.decode(gz))) as Map<String, dynamic>;
  final paradas = <String, Parada>{};
  (json['paradas'] as Map<String, dynamic>).forEach((id, v) {
    final l = v as List;
    paradas[id] = Parada(
      id: 'rio-$id',
      nome: l[0] as String,
      posicao: LatLng((l[1] as num).toDouble(), (l[2] as num).toDouble()),
    );
  });
  final dias = {for (final d in TipoDia.values) d.name: d};
  return [
    for (final l in json['linhas'] as List)
      Linha(
        id: 'rio-${l['id']}',
        numero: l['numero'] as String,
        nome: l['nome'] as String,
        cidade: Cidade.rio,
        tipo: l['tipo'] == 'brt' ? TipoLinha.brt : TipoLinha.onibus,
        cor: switch (l['cor']) {
          String c when c.length == 6 => int.tryParse('FF$c', radix: 16),
          _ => null,
        },
        fonte: fonteRio,
        tarifa: switch (l['tarifa']) {
          Map t => Tarifa(
            valor: (t['valor'] as num).toDouble(),
            integracaoMin: (t['integracao_min'] as num?)?.toInt(),
            pagarAntes: t['pagar_antes'] == true,
            fonte: 'MOBILIDADE.RIO (GTFS)',
          ),
          _ => null,
        },
        sentidos: [
          for (final s in l['sentidos'] as List)
            Sentido(
              destino: s['destino'] as String,
              tracado: [
                for (final p in s['tracado'] as List)
                  LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()),
              ],
              paradas: [for (final id in s['paradas'] as List) ?paradas[id]],
              horarios: {
                for (final e in (s['horarios'] as Map<String, dynamic>).entries)
                  ?dias[e.key]: [
                    for (final j in e.value as List)
                      Janela(j[0] as int, j[1] as int, j[2] as int),
                  ],
              },
            ),
        ],
      ),
  ];
}

// ---------------------------------------------------------------- Niterói

/// Distância máxima entre a parada e o traçado para contar como "a linha
/// passa aqui".
const _distanciaParadaMetros = 30.0;

List<Linha> lerNiteroi(String rotasJson, String paradasJson) {
  final paradas = <Parada>[];
  for (final f in (jsonDecode(paradasJson) as Map)['features'] as List) {
    final c = f['geometry']?['coordinates'];
    if (c is! List || c.length < 2) continue;
    final p = f['properties'] as Map;
    paradas.add(
      Parada(
        id: 'nit-${p['tx_uuid']}',
        nome: nomeCurtoParada('${p['tx_parada'] ?? ''}'),
        posicao: LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ),
    );
  }

  final porNumero = <String, List<Map>>{};
  for (final f in (jsonDecode(rotasJson) as Map)['features'] as List) {
    final numero = '${f['properties']['tx_numerolinha'] ?? ''}'.trim();
    if (numero.isEmpty) continue;
    porNumero.putIfAbsent(numero, () => []).add(f as Map);
  }

  final linhas = <Linha>[];
  porNumero.forEach((numero, features) {
    features.sort(
      (a, b) => '${a['properties']['tx_shapeid']}'.compareTo(
        '${b['properties']['tx_shapeid']}',
      ),
    );
    final usados = <String, int>{};
    final sentidos = <Sentido>[];
    for (final f in features) {
      final tracado = _pontos(f['geometry']);
      if (tracado.length < 2) continue;
      final rotulo = '${f['properties']['tx_sentido'] ?? 'Sentido'}';
      final n = usados[rotulo] = (usados[rotulo] ?? 0) + 1;
      sentidos.add(
        Sentido(
          destino: n == 1 ? rotulo : '$rotulo ($n)',
          tracado: tracado,
          paradas: paradasNoTracado(tracado, paradas),
        ),
      );
    }
    if (sentidos.isEmpty) return;
    linhas.add(
      Linha(
        id: 'nit-$numero',
        numero: numero,
        nome: '${features.first['properties']['tx_nomelinha'] ?? ''}',
        cidade: Cidade.niteroi,
        tipo: TipoLinha.onibus,
        fonte: fonteNiteroi,
        tarifa: tarifaNiteroi,
        sentidos: sentidos,
      ),
    );
  });
  linhas.sort(
    (a, b) => _chaveNumero(a.numero).compareTo(_chaveNumero(b.numero)),
  );
  return linhas;
}

String _chaveNumero(String n) {
  final m = RegExp(r'^(\D*)(\d+)(.*)$').firstMatch(n);
  if (m == null) return n;
  return '${m[1]}${m[2]!.padLeft(5, '0')}${m[3]}';
}

List<LatLng> _pontos(Object? geometria) {
  if (geometria is! Map) return const [];
  final c = geometria['coordinates'];
  final linhas = switch (geometria['type']) {
    'LineString' => [c],
    'MultiLineString' => c as List,
    _ => const [],
  };
  return [
    for (final l in linhas)
      for (final p in l as List)
        LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()),
  ];
}

/// "Avenida Jansen De Melo 174 Centro Niterói - Rio de Janeiro 24030 Brasil"
/// vira "Avenida Jansen De Melo 174 Centro".
String nomeCurtoParada(String endereco) {
  final i = endereco.indexOf(RegExp(r'\s+Niter[oó]i\b'));
  final curto = (i > 0 ? endereco.substring(0, i) : endereco).trim();
  return curto.isEmpty ? 'Parada' : curto;
}

/// Paradas a até 30 m do traçado, na ordem em que o ônibus passa por elas.
List<Parada> paradasNoTracado(List<LatLng> tracado, List<Parada> paradas) {
  final medidor = MedidorTracado(tracado);
  final achadas = <(double, Parada)>[];
  for (final p in paradas) {
    final proj = medidor.projetar(p.posicao);
    if (proj.distancia <= _distanciaParadaMetros) {
      achadas.add((proj.posicao, p));
    }
  }
  achadas.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final a in achadas) a.$2];
}

/// Uma linha passando por uma parada: qual sentido e qual posição na lista.
class Passagem {
  const Passagem(this.linha, this.sentido, this.ordem);
  final Linha linha;
  final int sentido;
  final int ordem;

  Sentido get dadosSentido => linha.sentidos[sentido];
}

class IndiceParada {
  IndiceParada(this.parada);
  final Parada parada;
  final passagens = <Passagem>[];
}

Map<String, IndiceParada> indexarParadas(List<Linha> linhas) {
  final indice = <String, IndiceParada>{};
  for (final l in linhas) {
    for (var s = 0; s < l.sentidos.length; s++) {
      final paradas = l.sentidos[s].paradas;
      for (var i = 0; i < paradas.length; i++) {
        indice
            .putIfAbsent(paradas[i].id, () => IndiceParada(paradas[i]))
            .passagens
            .add(Passagem(l, s, i));
      }
    }
  }
  return indice;
}
