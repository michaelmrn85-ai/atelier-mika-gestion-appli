import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Défilement à la molette « petit à petit » (Chromebook, souris) : chaque cran est réduit de moitié
/// et réparti sur plusieurs images, au lieu d'un grand saut d'un coup. Le pavé tactile (petits mouvements) n'est pas touché.
class DefilementDoux extends WidgetsFlutterBinding {
  static const _facteur = 0.5, _pas = 6;
  static void installer() => DefilementDoux();

  void _envoyer(PointerEvent e) => super.handlePointerEvent(e);

  @override
  void handlePointerEvent(PointerEvent event) {
    if (event is PointerScrollEvent && event.scrollDelta.distance >= 30) {
      final d = event.scrollDelta * (_facteur / _pas);
      for (var i = 0; i < _pas; i++) {
        final e = PointerScrollEvent(timeStamp: event.timeStamp, kind: event.kind, device: event.device, position: event.position, scrollDelta: d, viewId: event.viewId, embedderId: event.embedderId);
        if (i == 0) {
          _envoyer(e);
        } else {
          Timer(Duration(milliseconds: 16 * i), () => _envoyer(e));
        }
      }
      return;
    }
    super.handlePointerEvent(event);
  }
}
