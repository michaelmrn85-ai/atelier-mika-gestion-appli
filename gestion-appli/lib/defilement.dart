import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Défilement à la molette « petit à petit » (Chromebook, souris) : chaque cran est réduit de moitié
/// et réparti sur plusieurs images, au lieu d'un grand saut d'un coup. Le pavé tactile (petits mouvements) n'est pas touché.
class DefilementDoux extends WidgetsFlutterBinding {
  static const _facteur = 0.5, _pas = 6;
  static void installer() => DefilementDoux();

  void _envoyer(PointerEvent e) => super.handlePointerEvent(e);

  // Clavier du Chromebook (23/12) : la touche « morte » ^ ou ¨ restait dans le texte (« ^î » au lieu de « î »).
  @override
  BinaryMessenger createBinaryMessenger() => _MessagerClavier(super.createBinaryMessenger());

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


/// Corrige le texte reçu du clavier : « ^î » → « î », « ¨ë » → « ë » (accent tapé avec la touche morte), puis remet le clavier d'accord.
/// 24/12/2026 : le clavier de la tablette envoie aussi l'accent « modificateur » (ˆ U+02C6, ˜ U+02DC, ˋ, ˊ…) : il est enlevé de même, avant ou après la lettre.
String corrigerAccent(String t) => t
    .replaceAllMapped(RegExp('[\\^¨`´~\u02C6\u02DC\u02CB\u02CA\u02C7\u02D8\u00AF]([âêîôûÂÊÎÔÛäëïöüÿÄËÏÖÜàèìòùÀÈÌÒÙáéíóúÁÉÍÓÚñõãÑÕÃ])'), (m) => m[1]!)
    .replaceAllMapped(RegExp('([âêîôûÂÊÎÔÛäëïöüÿÄËÏÖÜàèìòùÀÈÌÒÙáéíóúÁÉÍÓÚñõãÑÕÃ])[\u02C6\u02DC\u02CB\u02CA\u02C7\u02D8]'), (m) => m[1]!);

class _MessagerClavier implements BinaryMessenger {
  final BinaryMessenger m;
  _MessagerClavier(this.m);
  static const _codec = JSONMethodCodec();

  @override
  Future<void> handlePlatformMessage(String channel, ByteData? data, ui.PlatformMessageResponseCallback? callback) =>
      // ignore: deprecated_member_use
      m.handlePlatformMessage(channel, data, callback);

  @override
  Future<ByteData?>? send(String channel, ByteData? message) => m.send(channel, message);

  @override
  void setMessageHandler(String channel, MessageHandler? handler) {
    if (channel != 'flutter/textinput' || handler == null) return m.setMessageHandler(channel, handler);
    m.setMessageHandler(channel, (ByteData? data) {
      try {
        final c = _codec.decodeMethodCall(data);
        if (c.method == 'TextInputClient.updateEditingState' && c.arguments is List && (c.arguments as List).length >= 2 && (c.arguments as List)[1] is Map) {
          final a = c.arguments as List, st = Map<String, dynamic>.from(a[1] as Map);
          final t = '${st['text'] ?? ''}', n = corrigerAccent(t);
          if (n != t) {
            final enleve = t.length - n.length;
            int dec(Object? v) => v is int && v >= 0 ? (v - enleve).clamp(0, n.length) : (v is int ? v : -1);
            st['text'] = n;
            st['selectionBase'] = dec(st['selectionBase']);
            st['selectionExtent'] = dec(st['selectionExtent']);
            st['composingBase'] = -1;
            st['composingExtent'] = -1;
            // le clavier reprend le texte corrigé
            m.send('flutter/textinput', _codec.encodeMethodCall(MethodCall('TextInput.setEditingState', st)));
            return handler(_codec.encodeMethodCall(MethodCall(c.method, [a[0], st, ...a.skip(2)])));
          }
        }
      } catch (_) {}
      return handler(data);
    });
  }
}
