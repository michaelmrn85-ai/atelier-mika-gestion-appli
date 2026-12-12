import 'dart:async';
import 'package:flutter/foundation.dart';
import 'api.dart';

/// Nombre de visiteurs en ligne (site et appli client) : alimente la ligne « Trafic web et appli · LIVE » du menu.
class TraficDirect extends ChangeNotifier {
  static final TraficDirect i = TraficDirect._();
  TraficDirect._();
  int enLigne = 0;
  Timer? _t;

  void demarrer() {
    _t ??= Timer.periodic(const Duration(seconds: 15), (_) => rafraichir());
    rafraichir();
  }

  void arreter() {
    _t?.cancel();
    _t = null;
  }

  void maj(int n) {
    if (n == enLigne) return;
    enLigne = n;
    notifyListeners();
  }

  Future<void> rafraichir() async {
    if (!Api.connecte) return;
    final r = await Api.get('/api/trafic/live');
    if (r.ok && r.json is Map && r.json['enLigne'] is List) maj((r.json['enLigne'] as List).length);
  }
}
