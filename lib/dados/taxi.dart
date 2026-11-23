import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:latlong2/latlong.dart';

const fonteTaxi = 'Táxi: © colaboradores do OpenStreetMap (ODbL)';

class PontoTaxi {
  const PontoTaxi(this.posicao, this.nome);
  final LatLng posicao;
  final String nome;
}

/// Pontos de táxi cadastrados no OpenStreetMap por voluntários (cópia dentro do
/// app, gerada por `ferramentas/gerar_taxi.py`). A lista pode estar incompleta.
class PontosTaxi {
  PontosTaxi._();
  static final instancia = PontosTaxi._();

  Future<List<PontoTaxi>>? _pontos;

  Future<List<PontoTaxi>> pontos() => _pontos ??= _carregar();

  Future<List<PontoTaxi>> _carregar() async {
    final texto = await rootBundle.loadString('assets/dados/taxi.json');
    return lerTaxi(texto);
  }
}

List<PontoTaxi> lerTaxi(String texto) => [
  for (final p in (jsonDecode(texto) as Map)['pontos'] as List)
    PontoTaxi(
      LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()),
      '${p[2]}',
    ),
];
