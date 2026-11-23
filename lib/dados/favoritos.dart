import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Paradas e linhas favoritas, guardadas só no aparelho.
class Favoritos extends ChangeNotifier {
  Favoritos._() {
    _carregar();
  }

  static final instancia = Favoritos._();

  static const _chaveParadas = 'favoritos_paradas';
  static const _chaveLinhas = 'favoritos_linhas';

  final paradas = <String>{};
  final linhas = <String>{};

  Future<void> _carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      paradas.addAll(prefs.getStringList(_chaveParadas) ?? const []);
      linhas.addAll(prefs.getStringList(_chaveLinhas) ?? const []);
      notifyListeners();
    } catch (e) {
      debugPrint('BusBit favoritos: $e');
    }
  }

  bool ehParadaFavorita(String id) => paradas.contains(id);
  bool ehLinhaFavorita(String id) => linhas.contains(id);

  Future<void> alternarParada(String id) =>
      _alternar(paradas, id, _chaveParadas);

  Future<void> alternarLinha(String id) => _alternar(linhas, id, _chaveLinhas);

  Future<void> _alternar(Set<String> conjunto, String id, String chave) async {
    if (!conjunto.remove(id)) conjunto.add(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(chave, conjunto.toList());
  }
}
