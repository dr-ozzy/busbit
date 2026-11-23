import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

const fonteNitBike = 'NitBike: Gêmeo Digital de Niterói (SEMOBI)';

class EstacaoNitBike {
  const EstacaoNitBike({
    required this.numero,
    required this.nome,
    required this.endereco,
    required this.posicao,
    required this.bicicletas,
    required this.vagas,
    this.atualizado,
  });

  final int numero;
  final String nome;
  final String endereco;
  final LatLng posicao;
  final int bicicletas;
  final int vagas;
  final DateTime? atualizado;
}

/// Estações NitBike com bicicletas e vagas livres (camada pública do Gêmeo Digital
/// de Niterói). Consultada a cada 2 minutos enquanto alguém estiver ouvindo.
class FonteNitBike extends ChangeNotifier {
  FonteNitBike._();
  static final instancia = FonteNitBike._();

  static final _endereco = Uri.parse(
    'https://services8.arcgis.com/TpaOLI1HCh5AcRQB/ArcGIS/rest/services/'
    'NGP_SEMOBI_NITBIKE_P_ESTACOES_DE_BICICLETA/FeatureServer/5/query'
    '?where=1%3D1&outFields=si_stationNumber,tx_stationName,tx_address,'
    'si_bikeAvailable,si_positionAvailable,dt_atualizado&outSR=4326&f=geojson',
  );

  List<EstacaoNitBike> estacoes = const [];
  bool falhou = false;
  Timer? _relogio;
  int _usuarios = 0;

  void comecarAUsar() {
    _usuarios++;
    if (_usuarios == 1) {
      _consultar();
      _relogio = Timer.periodic(
        const Duration(minutes: 2),
        (_) => _consultar(),
      );
    }
  }

  void pararDeUsar() {
    _usuarios = (_usuarios - 1).clamp(0, 1 << 30);
    if (_usuarios == 0) _relogio?.cancel();
  }

  Future<void> _consultar() async {
    try {
      final r = await http
          .get(
            _endereco,
            headers: {'User-Agent': 'BusBit/0.1 (app livre; Android)'},
          )
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) {
        throw http.ClientException('HTTP ${r.statusCode}');
      }
      estacoes = lerNitBike(utf8.decode(r.bodyBytes));
      falhou = false;
    } catch (e) {
      debugPrint('BusBit NitBike: $e');
      falhou = true;
    }
    notifyListeners();
  }
}

List<EstacaoNitBike> lerNitBike(String geojson) {
  final saida = <EstacaoNitBike>[];
  for (final f
      in (jsonDecode(geojson) as Map)['features'] as List? ?? const []) {
    final c = f['geometry']?['coordinates'];
    final p = f['properties'];
    if (c is! List || c.length < 2 || p is! Map) continue;
    final quando = p['dt_atualizado'];
    saida.add(
      EstacaoNitBike(
        numero: (p['si_stationNumber'] as num?)?.toInt() ?? 0,
        nome: '${p['tx_stationName'] ?? 'Estação NitBike'}',
        endereco: '${p['tx_address'] ?? ''}',
        posicao: LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
        bicicletas: (p['si_bikeAvailable'] as num?)?.toInt() ?? 0,
        vagas: (p['si_positionAvailable'] as num?)?.toInt() ?? 0,
        atualizado: quando is num
            ? DateTime.fromMillisecondsSinceEpoch(quando.toInt())
            : null,
      ),
    );
  }
  return saida;
}
