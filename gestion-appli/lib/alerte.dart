import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'chat.dart';
import 'journal_envois.dart';

final cleNav = GlobalKey<NavigatorState>();

/// Notifications quand l'appli est ouverte : bannière en haut, et clic sur une notification du téléphone = on arrive directement sur le bon écran.
class Alertes {
  /// Onglet demandé (le Shell l'écoute puis le remet à vide)
  static final onglet = ValueNotifier<int?>(null);

  /// Un message vient d'arriver : l'écran de la conversation ouverte se recharge
  static final tic = ValueNotifier<int>(0);

  /// Conversation actuellement ouverte à l'écran (pas de bannière pour elle)
  static String? convOuverte;

  static OverlayEntry? _entree;
  static Timer? _minuteur;

  static Future<void> demarrer() async {
    try {
      FirebaseMessaging.onMessage.listen(_recu);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => aller('${m.data['tag'] ?? ''}'));
      final i = await FirebaseMessaging.instance.getInitialMessage();
      if (i != null) Future.delayed(const Duration(milliseconds: 1500), () => aller('${i.data['tag'] ?? ''}'));
    } catch (_) {}
  }

  static void _recu(RemoteMessage m) {
    final tag = '${m.data['tag'] ?? ''}';
    tic.value++;
    if (convOuverte != null && tag == 'L$convOuverte') return;
    final titre = m.notification?.title ?? '';
    final corps = m.notification?.body ?? '';
    if (titre.isEmpty && corps.isEmpty) return;
    _montrer(titre, corps, tag);
  }

  static void _fermer() {
    _minuteur?.cancel();
    _entree?.remove();
    _entree = null;
  }

  static void _montrer(String titre, String corps, String tag) {
    final ov = cleNav.currentState?.overlay;
    if (ov == null) return;
    _fermer();
    _entree = OverlayEntry(builder: (_) => _Banniere(titre, corps, () {
          _fermer();
          aller(tag);
        }, _fermer));
    ov.insert(_entree!);
    _minuteur = Timer(const Duration(seconds: 6), _fermer);
  }

  /// Ouvre l'écran qui correspond à la notification (d'après son repère)
  static Future<void> aller(String tag) async {
    if (tag.isEmpty) return;
    int? o;
    // Onglets de la Gestion 2027 (shell.dart) : 1 Production · 2 Mail · 3 Chat et RDV · 5 Formulaires et avis · 10 Devis · 13 Trafic · 14 Facturation
    if (tag.startsWith('mailko-')) {   // maquette AJ : un mail n'est pas parti → journal des envois, filtre Échecs
      cleNav.currentState?.popUntil((r) => r.isFirst);
      onglet.value = 2;
      cleNav.currentState?.push(MaterialPageRoute(builder: (_) => const JournalEnvois(echecs: true)));
      return;
    }
    if (tag.startsWith('ML')) {
      o = 2;
    } else if (tag.startsWith('AV')) {
      o = 5;
    } else if (tag.startsWith('EV')) {
      return;
    } else if (tag.startsWith('enc-retard')) {
      o = 8;
    } else if (tag.startsWith('pc-') || tag.startsWith('pf-')) {
      o = 13;
    } else if (tag.startsWith('L') || tag.startsWith('R')) {
      o = 3;
    } else if (tag.startsWith('M')) {
      o = 5;
    } else if (tag.startsWith('D')) {
      o = 10;
    } else if (tag.startsWith('O')) {
      o = 1;
    }
    if (o == null) return;
    cleNav.currentState?.popUntil((r) => r.isFirst);
    onglet.value = o;
    if (tag.startsWith('L') && tag.length > 1) {
      final id = tag.substring(1);
      await Donnees.charger();
      final i = Donnees.chats.indexWhere((c) => c.id == id);
      if (i >= 0) cleNav.currentState?.push(MaterialPageRoute(builder: (_) => Conversation(Donnees.chats[i])));
    }
  }
}

class _Banniere extends StatefulWidget {
  final String titre, corps;
  final VoidCallback onTap, onFermer;
  const _Banniere(this.titre, this.corps, this.onTap, this.onFermer);
  @override
  State<_Banniere> createState() => _BanniereState();
}

class _BanniereState extends State<_Banniere> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: SafeArea(
          bottom: false,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, -1.4), end: Offset.zero).animate(CurvedAnimation(parent: _a, curve: Curves.easeOut)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
              child: GestureDetector(
                onTap: widget.onTap,
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) < 0) widget.onFermer();
                },
                child: Material(
                  color: kN,
                  elevation: 6,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: kV, width: 1.5)),
                    child: Row(children: [
                      Container(width: 34, height: 34, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.notifications_none, color: kN, size: 20)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(widget.titre, maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(14, c: Colors.white, w: FontWeight.w700)),
                          if (widget.corps.isNotEmpty) Text(widget.corps, maxLines: 2, overflow: TextOverflow.ellipsis, style: texte(13, c: const Color(0xFFC9D1C4))),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Text('maintenant', style: texte(11, c: kV, w: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
