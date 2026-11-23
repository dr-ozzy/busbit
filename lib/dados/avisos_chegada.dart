import 'dart:async';

import 'package:flutter/foundation.dart';

import 'chegadas.dart';
import 'repositorio_linhas.dart';
import 'tempo_real.dart';

/// Pedido de aviso: "me avise quando a linha X estiver chegando na parada Y".
class PedidoAviso {
  const PedidoAviso(this.passagem, this.nomeParada);
  final Passagem passagem;
  final String nomeParada;

  String get chave =>
      '${passagem.linha.id}|${passagem.sentido}|${passagem.ordem}|$nomeParada';
}

/// Aviso disparado, para a tela mostrar.
class AvisoDisparado {
  const AvisoDisparado(this.pedido, this.minutos);
  final PedidoAviso pedido;
  final int minutos;
}

/// Acompanha os pedidos de aviso enquanto o app está aberto. Quando um ônibus da
/// linha fica a [minutosAntes] minutos ou menos da parada, dispara o aviso uma vez
/// e remove o pedido. Não funciona com o app fechado (decisão: sem localização nem
/// dados em segundo plano).
class AvisosChegada extends ChangeNotifier {
  AvisosChegada._() {
    TempoReal.instancia.addListener(_conferir);
  }

  static final instancia = AvisosChegada._();
  static const minutosAntes = 5;

  final _pedidos = <String, PedidoAviso>{};
  final _disparos = StreamController<AvisoDisparado>.broadcast();

  Stream<AvisoDisparado> get disparos => _disparos.stream;

  bool ativo(PedidoAviso p) => _pedidos.containsKey(p.chave);

  void alternar(PedidoAviso p) {
    if (_pedidos.remove(p.chave) == null) {
      _pedidos[p.chave] = p;
      _conferir();
    }
    notifyListeners();
  }

  void _conferir() {
    if (_pedidos.isEmpty) return;
    final t = TempoReal.instancia;
    final agora = DateTime.now();
    for (final pedido in _pedidos.values.toList()) {
      final chegada = calcularChegadas(
        [pedido.passagem],
        t.daLinha,
        agora,
      ).first;
      if (chegada.confianca == Confianca.aoVivo &&
          chegada.minutos.first <= minutosAntes) {
        _pedidos.remove(pedido.chave);
        _disparos.add(AvisoDisparado(pedido, chegada.minutos.first));
        notifyListeners();
      }
    }
  }
}
