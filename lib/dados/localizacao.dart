import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

/// Localização do celular pelo Android (sem Google Play Services). Implementação
/// nativa em `MainActivity.kt`. Só funciona com o app aberto.
class Localizacao {
  Localizacao._();
  static final instancia = Localizacao._();

  static const _canal = MethodChannel('busbit/localizacao');
  static const _fluxo = EventChannel('busbit/localizacao/fluxo');

  Future<bool> temPermissao() async =>
      await _canal.invokeMethod<bool>('temPermissao') ?? false;

  Future<bool> pedirPermissao() async =>
      await _canal.invokeMethod<bool>('pedirPermissao') ?? false;

  /// Posição atual. Pede permissão se preciso. Lança [ErroLocalizacao] com uma
  /// frase pronta para mostrar na tela.
  Future<LatLng> posicaoAtual() async {
    if (!await pedirPermissao()) {
      throw const ErroLocalizacao(
        'Sem permissão de localização. Escolha a origem pela busca.',
      );
    }
    try {
      final m = await _canal.invokeMapMethod<String, Object?>('posicaoAtual');
      return LatLng(
        (m!['lat']! as num).toDouble(),
        (m['lon']! as num).toDouble(),
      );
    } on PlatformException catch (e) {
      throw ErroLocalizacao(switch (e.code) {
        'desligada' => 'A localização está desligada no celular.',
        'tempo' => 'O celular não encontrou a sua posição. Tente de novo.',
        _ => 'Não foi possível obter a localização.',
      });
    }
  }

  /// Posições contínuas (a cada 3 s ou 5 m), enquanto alguém estiver ouvindo.
  Stream<LatLng> acompanhar() => _fluxo.receiveBroadcastStream().map((e) {
    final m = e as Map;
    return LatLng((m['lat'] as num).toDouble(), (m['lon'] as num).toDouble());
  });
}

class ErroLocalizacao implements Exception {
  const ErroLocalizacao(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}
