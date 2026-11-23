import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Um lugar escolhido como destino (endereço, parada ou ponto no mapa).
class Lugar {
  const Lugar({required this.nome, required this.posicao, this.detalhe});

  final String nome;
  final String? detalhe;
  final LatLng posicao;

  Map<String, Object?> paraJson() => {
    'nome': nome,
    'detalhe': detalhe,
    'lat': posicao.latitude,
    'lon': posicao.longitude,
  };

  static Lugar? deJson(Object? j) {
    if (j is! Map) return null;
    final lat = j['lat'], lon = j['lon'];
    if (lat is! num || lon is! num || j['nome'] is! String) return null;
    return Lugar(
      nome: j['nome'] as String,
      detalhe: j['detalhe'] as String?,
      posicao: LatLng(lat.toDouble(), lon.toDouble()),
    );
  }

  bool mesmoLugar(Lugar o) =>
      (posicao.latitude - o.posicao.latitude).abs() < 0.0002 &&
      (posicao.longitude - o.posicao.longitude).abs() < 0.0002;
}

/// Casa, Trabalho e destinos recentes, guardados só no aparelho.
class LugaresSalvos extends ChangeNotifier {
  LugaresSalvos._() {
    _carregar();
  }

  static final instancia = LugaresSalvos._();
  static const _chave = 'lugares_salvos';
  static const maxRecentes = 5;

  Lugar? casa;
  Lugar? trabalho;
  final recentes = <Lugar>[];

  Future<void> _carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final texto = prefs.getString(_chave);
      if (texto == null) return;
      final j = jsonDecode(texto) as Map<String, dynamic>;
      casa = Lugar.deJson(j['casa']);
      trabalho = Lugar.deJson(j['trabalho']);
      recentes.addAll([
        for (final r in (j['recentes'] as List? ?? const [])) ?Lugar.deJson(r),
      ]);
      notifyListeners();
    } catch (e) {
      debugPrint('BusBit lugares: $e');
    }
  }

  Future<void> definirCasa(Lugar? l) async {
    casa = l;
    await _salvar();
  }

  Future<void> definirTrabalho(Lugar? l) async {
    trabalho = l;
    await _salvar();
  }

  Future<void> adicionarRecente(Lugar l) async {
    recentes.removeWhere((r) => r.mesmoLugar(l));
    recentes.insert(0, l);
    if (recentes.length > maxRecentes) recentes.removeLast();
    await _salvar();
  }

  Future<void> limparRecentes() async {
    recentes.clear();
    await _salvar();
  }

  Future<void> _salvar() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _chave,
      jsonEncode({
        'casa': casa?.paraJson(),
        'trabalho': trabalho?.paraJson(),
        'recentes': [for (final r in recentes) r.paraJson()],
      }),
    );
  }
}
