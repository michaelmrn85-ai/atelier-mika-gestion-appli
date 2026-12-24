import 'package:flutter/material.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'menu.dart';
import 'prisecommande.dart' show Prod;
import 'notifs.dart';
import 'theme.dart';

/// 2.2-J : grande fenêtre « Nouvelle commande » quand la Gestion est ouverte (Chromebook, tablette, téléphone),
/// même si Android / ChromeOS n'affiche pas la notification. Source : l'historique de la cloche, relu toutes les 15 s.
class AlerteCommande {
  static BuildContext? Function() contexte = () => null;
  static final _vus = <String>{};
  static bool _pret = false, _ouverte = false;
  static final _file = <_Alerte>[];

  /// Appelé à chaque lecture de l'historique : au premier passage, l'existant n'est pas montré
  static void verifier(List<Notif> l) {
    if (!_pret) {
      _vus.addAll(l.map((n) => n.id));
      _pret = true;
      return;
    }
    for (final n in l.reversed) {
      if (!_vus.add(n.id)) continue;
      if (n.lu || n.cat != 'commande' || !RegExp(r'^(Nouvelle commande|Commande payée|BAT accepté|BAT refusé)').hasMatch(n.titre)) continue;
      if (DateTime.now().difference(n.at).inMinutes > 30) continue;
      final bat = n.titre.startsWith('BAT');
      if (bat) Prod.e.charger();   // l'écran du BAT se met à jour tout seul
      _file.add(_Alerte(n.titre, bat ? (n.titre.startsWith('BAT accepté') ? '✅' : '❌') : n.titre.startsWith('Commande payée') ? '💳' : '🛒', n.infos, n.id));
    }
    _suivante();
  }

  /// Notification d'essai reçue pendant que la Gestion est ouverte : même fenêtre
  static void essai() {
    _file.add(const _Alerte('Notification d’essai reçue', '🔔', {'client': 'Cet appareil', 'produit': 'Essai', 'retrait': '—', 'paiement': '—', 'source': 'depuis le Paramétrage'}, ''));
    _suivante();
  }

  static Future<void> _suivante() async {
    if (_ouverte || _file.isEmpty) return;
    final c = contexte();
    if (c == null || !c.mounted) return;
    final a = _file.removeAt(0);
    _ouverte = true;
    try {
      FlutterRingtonePlayer().playNotification();
    } catch (_) {}
    final ouvrir = await showDialog<bool>(context: c, barrierColor: const Color(0x730D0F0D), builder: (_) => _Fenetre(a));
    _ouverte = false;
    if (a.id.isNotEmpty) Cloche.lire(id: a.id);
    if (ouvrir == true && a.id.isNotEmpty) Nav.aller('productionv2');
    _suivante();
  }
}

class _Alerte {
  final String titre, icone, id;
  final Map infos;
  const _Alerte(this.titre, this.icone, this.infos, this.id);
}

class _Fenetre extends StatelessWidget {
  final _Alerte a;
  const _Fenetre(this.a);
  @override
  Widget build(BuildContext context) {
    final i = a.infos;
    String v(String k) => '${i[k] ?? ''}'.trim();
    Widget ligne(String t, String val) => Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EB)))),
          child: Row(children: [
            Text(t, style: texte(14.5, w: FontWeight.w400)),
            const SizedBox(width: 12),
            Expanded(child: Text(val.isEmpty ? '—' : val, textAlign: TextAlign.right, style: texte(14.5, w: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
          ]),
        );
    Widget bouton(String t, bool vert, VoidCallback f) => Expanded(
          child: Material(
            color: vert ? kV : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kBordBouton, width: 1.5)),
            child: InkWell(borderRadius: BorderRadius.circular(14), onTap: f, child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Center(child: Text(t, style: titre(15))))),
          ),
        );
    final essai = a.id.isEmpty;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kMenuBord, width: 1.5), boxShadow: const [BoxShadow(color: kV, spreadRadius: 5)]),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(width: 54, height: 54, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(16), border: Border.all(color: kMenuBord, width: 1.5)), child: Text(a.icone, style: const TextStyle(fontSize: 28))),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.titre, style: titre(22)),
              Text('à l’instant${v('source').isEmpty ? '' : ' · ${v('source')}'} · 🔔 avec son', style: texte(13.5, c: kG, w: FontWeight.w400)),
            ])),
          ]),
          const SizedBox(height: 12),
          ligne('Client', v('client')),
          if (v('type') == 'bat') ...[
            ligne('BAT', v('bat')),
            ligne('Réponse', v('reponse')),
            if (v('commentaire').isNotEmpty) ligne('Commentaire', v('commentaire')),
          ] else ...[
            ligne('Produit', v('produit')),
            ligne('Retrait', v('retrait')),
            ligne('Paiement', v('paiement')),
          ],
          const SizedBox(height: 16),
          Row(children: essai
              ? [bouton('Fermer', true, () => Navigator.pop(context, false))]
              : [bouton('Ouvrir la commande', true, () => Navigator.pop(context, true)), const SizedBox(width: 10), bouton('Plus tard', false, () => Navigator.pop(context, false))]),
        ]),
      ),
    );
  }
}
