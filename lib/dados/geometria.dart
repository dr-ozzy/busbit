import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Resultado de projetar um ponto sobre um traçado.
class Projecao {
  const Projecao(this.distancia, this.posicao);

  /// Distância do ponto até o traçado, em metros.
  final double distancia;

  /// Metros percorridos desde o início do traçado até o ponto projetado.
  final double posicao;
}

/// Mede posições ao longo de um traçado (linha de ônibus). Usa uma projeção plana
/// simples, com erro desprezível na escala de uma cidade.
class MedidorTracado {
  MedidorTracado(this.pontos)
    : _kx =
          111320 *
          math.cos(
            (pontos.isEmpty ? 0 : pontos.first.latitude) * math.pi / 180,
          ) {
    _acumulado.add(0);
    for (var i = 1; i < pontos.length; i++) {
      final dx = (pontos[i].longitude - pontos[i - 1].longitude) * _kx;
      final dy = (pontos[i].latitude - pontos[i - 1].latitude) * _ky;
      _acumulado.add(_acumulado.last + math.sqrt(dx * dx + dy * dy));
    }
  }

  static const _ky = 110540.0;
  final List<LatLng> pontos;
  final double _kx;
  final _acumulado = <double>[];

  double get comprimento => _acumulado.isEmpty ? 0 : _acumulado.last;

  Projecao projetar(LatLng p) {
    if (pontos.length < 2) return const Projecao(double.infinity, 0);
    var melhor = double.infinity;
    var posicao = 0.0;
    final px = p.longitude * _kx, py = p.latitude * _ky;
    for (var i = 1; i < pontos.length; i++) {
      final ax = pontos[i - 1].longitude * _kx,
          ay = pontos[i - 1].latitude * _ky;
      final vx = pontos[i].longitude * _kx - ax;
      final vy = pontos[i].latitude * _ky - ay;
      final comp2 = vx * vx + vy * vy;
      final t = comp2 == 0
          ? 0.0
          : (((px - ax) * vx + (py - ay) * vy) / comp2).clamp(0.0, 1.0);
      final dx = ax + t * vx - px, dy = ay + t * vy - py;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d < melhor) {
        melhor = d;
        posicao = _acumulado[i - 1] + t * math.sqrt(comp2);
      }
    }
    return Projecao(melhor, posicao);
  }
}
