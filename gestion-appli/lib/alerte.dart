import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'chat.dart';
import 'notif.dart';
import 'api.dart';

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

  static Future<void> _recu(RemoteMessage m) async {
    if (!await Notif.actives()) return;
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
    if (tag.startsWith('ML')) {
      o = 0;
    } else if (tag.startsWith('AV')) {
      o = 16;
    } else if (tag.startsWith('EV')) {
      o = 10;
    } else if (tag.startsWith('enc-retard')) {
      o = 2;
    } else if (tag.startsWith('pc-') || tag.startsWith('pf-')) {
      o = 8;
    } else if (tag.startsWith('L')) {
      o = 7;
    } else if (tag.startsWith('R')) {
      o = 15;
    } else if (tag.startsWith('M')) {
      o = 18;
    } else if (tag.startsWith('D')) {
      o = 13;
    } else if (tag.startsWith('O')) {
      o = 3;
    }
    if (o == null) return;
    cleNav.currentState?.popUntil((r) => r.isFirst);
    onglet.value = o;
    if (tag.startsWith('L') && tag.length > 1 && Api.connecte) {
      final id = tag.substring(1);
      await Donnees.charger();
      final i = Donnees.chats.indexWhere((c) => c.id == id);
      if (i >= 0) cleNav.currentState?.push(MaterialPageRoute(builder: (_) => Conversation(Donnees.chats[i])));
    }
  }
}

class ClocheGestion extends StatelessWidget {
  final Color couleur;
  final double taille;
  const ClocheGestion({super.key, this.couleur = kN, this.taille = 24});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Nouveautés de la Gestion',
        icon: Icon(Icons.notifications_none, color: couleur, size: taille),
        onPressed: () {
          final requete = Api.get('/caisse/api/nouveautes');
          showModalBottomSheet<void>(
            context: context,
            useSafeArea: true,
            isScrollControlled: true,
            builder: (ctx) => FractionallySizedBox(
              heightFactor: 0.75,
              child: Column(children: [
                const BarreHaut('Nouveautés', retour: true),
                Expanded(child: FutureBuilder<Rep>(
                  future: requete,
                  builder: (contexte, resultat) {
                    if (resultat.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final rep = resultat.data;
                    if (rep == null || !rep.ok || rep.json is! Map) {
                      return const Center(child: Text('Impossible de charger les nouveautés.'));
                    }
                    final donnees = rep.json as Map;
                    final rubriques = [
                      ('commandes', 'O', 'Commande', Icons.print_outlined),
                      ('chats', 'L', 'Atelier Live', Icons.chat_bubble_outline),
                      ('messages', 'M', 'Formulaire', Icons.mail_outline),
                      ('rdvs', 'R', 'Rendez-vous', Icons.event_outlined),
                      ('devis', 'D', 'Devis', Icons.request_quote_outlined),
                      ('avis', 'AV', 'Avis du site', Icons.star_outline),
                      ('envois', 'EV', 'Fichiers reçus', Icons.attach_file),
                    ];
                    final lignes = <Widget>[];
                    for (final (cle, prefixe, titreAlerte, icone) in rubriques) {
                      final elements = donnees[cle];
                      if (elements is! List) continue;
                      for (final e in elements.whereType<Map>()) {
                        final nom = (e['nom'] ?? e['code'] ?? '').toString();
                        final detail = (e['extrait'] ?? e['objet'] ?? e['sujet'] ?? e['texte'] ?? '').toString();
                        lignes.add(ListTile(
                          leading: Icon(icone),
                          title: Text(nom.isEmpty ? titreAlerte : '$titreAlerte · $nom', style: titre(15)),
                          subtitle: detail.isEmpty ? null : Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
                          onTap: () {
                            Navigator.pop(ctx);
                            Alertes.aller(prefixe + (e['id'] ?? '').toString());
                          },
                        ));
                      }
                    }
                    return lignes.isEmpty
                        ? const Center(child: Text('Aucune nouveauté.'))
                        : ListView(children: lignes);
                  },
                )),
              ]),
            ),
          );
        },
      );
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
