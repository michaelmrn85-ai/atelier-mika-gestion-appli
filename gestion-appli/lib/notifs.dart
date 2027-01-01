import 'dart:async';
import 'package:flutter/material.dart' hide showDialog;
import 'alerte_commande.dart';
import 'api.dart';
import 'menu.dart';
import 'theme.dart';

/// Une notification de l'historique (serveur : /caisse/api/notifs-gestion)
class Notif {
  final String id, titre, corps, cat, menu, tag;
  final Map infos;
  final DateTime at;
  bool lu;
  Notif(Map j)
      : id = '${j['id'] ?? ''}',
        titre = _sansEmoji('${j['titre'] ?? ''}'),
        corps = '${j['corps'] ?? ''}',
        cat = '${j['cat'] ?? 'alerte'}',
        menu = '${j['menu'] ?? ''}',
        tag = '${j['tag'] ?? ''}',
        infos = j['infos'] is Map ? j['infos'] as Map : const {},
        at = DateTime.tryParse('${j['at'] ?? ''}')?.toLocal() ?? DateTime.now(),
        lu = j['lu'] == true;

  /// Les titres du serveur commencent par un emoji (pour la barre Android) : dans la cloche, l'icône le remplace
  static String _sansEmoji(String t) => t.replaceFirst(RegExp(r'^[^\p{L}\p{N}«"(]+', unicode: true), '').trim();

  /// Rubrique à ouvrir quand on touche la notification
  String get destination {
    if (tag.startsWith('live-')) return 'prisecommande';
    if (RegExp(r'^ML\d+$').hasMatch(tag)) return 'mail:${tag.substring(2)}';
    if (cat == 'chat') return 'chat';
    if (menu.isNotEmpty) return cleRubrique(menu);
    return const {'mail': 'mail', 'chat': 'chat', 'rdv': 'chatrdv', 'commande': 'productionv2', 'paiement': 'factures', 'avis': 'formavis', 'mailing': 'mailingnotif', 'site': 'trafserv', 'appli': 'trafserv'}[cat] ?? 'accueil';
  }
}

/// Les filtres de la cloche (maquette 2.0-A v3) : clé → [libellé, catégories du serveur]
const filtresNotifs = <String, List<Object>>{
  'tout': ['Tout', <String>[]],
  'site': ['Visites site', ['site']],
  'appli': ['Visites appli', ['appli']],
  'mailing': ['Mailing', ['mailing']],
  'mail': ['Mails', ['mail']],
  'commande': ['Commandes', ['commande']],
  'chat': ['Chat', ['chat', 'rdv']],
  'paiement': ['Paiements', ['paiement']],
  'avis': ['Avis et formulaires', ['avis', 'alerte']],
};

IconData iconeNotif(String cat) => const {
      'site': Icons.public,
      'appli': Icons.phone_android,
      'mailing': Icons.drafts_outlined,
      'mail': Icons.mail_outline,
      'commande': Icons.shopping_cart_outlined,
      'chat': Icons.chat_bubble_outline,
      'rdv': Icons.event_outlined,
      'paiement': Icons.credit_card,
      'avis': Icons.star_outline,
    }[cat] ??
    Icons.notifications_none;

String etiquetteNotif(String cat) => const {'site': 'Visite site', 'appli': 'Visite appli', 'mailing': 'Mailing', 'mail': 'Mail', 'commande': 'Commande', 'chat': 'Chat', 'rdv': 'Rendez-vous', 'paiement': 'Paiement', 'avis': 'Avis'}[cat] ?? 'Alerte';

/// L'historique, partagé par la cloche du haut et l'écran des notifications
class Cloche {
  static final liste = ValueNotifier<List<Notif>>([]);
  static final nonLues = ValueNotifier<int>(0);
  static Timer? _t;

  static void demarrer() {
    charger();
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 15), (_) => charger());   // 2.2-J : 15 s pour la fenêtre « Nouvelle commande »
  }

  static Future<void> charger() async {
    if (!Api.connecte) return;
    final r = await Api.get('/caisse/api/notifs-gestion?n=300');
    if (!r.ok || r.json is! Map) return;
    final j = r.json as Map;
    liste.value = (j['notifs'] is List ? j['notifs'] as List : const []).whereType<Map>().map(Notif.new).toList();
    nonLues.value = (j['nonLues'] as num?)?.toInt() ?? liste.value.where((n) => !n.lu).length;
    AlerteCommande.verifier(liste.value);
  }

  /// Vider la cloche : toutes les notifications, ou une seule (glissée sur le côté)
  static Future<bool> vider({String? id}) async {
    final avant = liste.value;
    liste.value = id == null ? [] : avant.where((n) => n.id != id).toList();
    nonLues.value = liste.value.where((n) => !n.lu).length;
    final r = await Api.post('/caisse/api/notifs-gestion/vider', {if (id != null) 'id': id});
    if (!r.ok) {
      liste.value = avant;
      nonLues.value = avant.where((n) => !n.lu).length;
    }
    return r.ok;
  }

  static Future<void> lire({String? id, bool tout = false}) async {
    for (final n in liste.value) {
      if (tout || n.id == id) n.lu = true;
    }
    nonLues.value = liste.value.where((n) => !n.lu).length;
    liste.value = List.of(liste.value);
    await Api.post('/caisse/api/notifs-gestion/lu', {if (tout) 'tout': true, if (id != null) 'id': id});
  }
}

/// Volet de la cloche : en volet à droite sur grand écran, en plein écran sur téléphone
class VoletNotifs extends StatefulWidget {
  final bool pleinEcran;
  final VoidCallback fermer;
  const VoletNotifs({super.key, required this.fermer, this.pleinEcran = false});
  @override
  State<VoletNotifs> createState() => _VoletNotifsState();
}

class _VoletNotifsState extends State<VoletNotifs> {
  String filtre = 'tout';

  @override
  void initState() {
    super.initState();
    Cloche.charger();
  }

  String _jour(DateTime d) {
    final a = DateTime.now(), j = DateTime(d.year, d.month, d.day), ja = DateTime(a.year, a.month, a.day);
    final e = ja.difference(j).inDays;
    if (e == 0) return 'Aujourd’hui';
    if (e == 1) return 'Hier';
    return jourLong(d);
  }

  String _heure(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        child: ValueListenableBuilder<List<Notif>>(
          valueListenable: Cloche.liste,
          builder: (_, tout, __) {
            final cats = filtresNotifs[filtre]![1] as List<String>;
            final l = cats.isEmpty ? tout : tout.where((n) => cats.contains(n.cat)).toList();
            int nl(String f) {
              final c = filtresNotifs[f]![1] as List<String>;
              return tout.where((n) => !n.lu && (c.isEmpty || c.contains(n.cat))).length;
            }

            final lignes = <Widget>[];
            String? jour;
            for (final n in l) {
              final j = _jour(n.at);
              if (j != jour) {
                jour = j;
                lignes.add(Padding(padding: const EdgeInsets.fromLTRB(8, 14, 8, 4), child: Text(j.toUpperCase(), style: etiquette(10.5))));
              }
              lignes.add(_ligne(n));
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: EdgeInsets.fromLTRB(16, widget.pleinEcran ? MediaQuery.of(context).padding.top + 10 : 16, 14, 10),
                decoration: widget.pleinEcran ? const BoxDecoration(border: Border(bottom: BorderSide(color: kV, width: 3))) : null,
                child: Row(children: [
                  if (widget.pleinEcran) ...[BoutonRond(Icons.close, widget.fermer, taille: 36, aide: 'Fermer'), const SizedBox(width: 10)],
                  const TraitVert(h: 20),
                  const SizedBox(width: 9),
                  Expanded(child: Text('Notifications', style: titre(21))),
                  if (Cloche.nonLues.value > 0) ...[BoutonRond(Icons.done_all, () => Cloche.lire(tout: true), taille: 34, aide: 'Tout marquer comme lu'), const SizedBox(width: 6)],
                  if (tout.isNotEmpty) ...[
                    BoutonRond(Icons.delete_sweep_outlined, () => _vider(tout.length), taille: 34, aide: 'Vider la liste'),
                    const SizedBox(width: 6),
                  ],
                  if (!widget.pleinEcran) BoutonRond(Icons.close, widget.fermer, taille: 34, aide: 'Fermer'),
                ]),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
                child: Row(children: [
                  Text('Afficher', style: texte(13, c: kG)),
                  const SizedBox(width: 10),
                  Expanded(child: _filtres(nl)),
                ]),
              ),
              Expanded(
                child: l.isEmpty
                    ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(tout.isEmpty ? 'Aucune notification pour le moment.' : 'Rien dans ce filtre.', style: texte(14, c: kG))))
                    : RefreshIndicator(color: kN, onRefresh: Cloche.charger, child: ListView(padding: const EdgeInsets.fromLTRB(10, 0, 10, 16), children: lignes)),
              ),
            ]);
          },
        ),
      );

  Future<void> _vider(int n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Vider la liste ?', style: titre(20)),
        content: Text('Les $n notification${n > 1 ? 's' : ''} de la cloche seront effacées. Les commandes, mails et messages ne sont pas touchés.', style: texte(14.5)),
        actions: [
          BoutonM('Annuler', () => Navigator.pop(c, false)),
          FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), child: Text('Vider', style: titre(14))),
        ],
      ),
    );
    if (ok == true && !await Cloche.vider() && mounted) message(context, 'La liste n’a pas pu être vidée. Réessaie.');
  }

  // Filtres en liste déroulante (02/01/2027 : « trop de boutons »)
  Widget _filtres(int Function(String) nl) => Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFFD3D8CF))),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: filtre,
            isExpanded: true,
            isDense: true,
            icon: const Icon(Icons.expand_more, size: 18, color: kG),
            borderRadius: BorderRadius.circular(8),
            dropdownColor: Colors.white,
            style: texte(13.5),
            items: [
              for (final f in filtresNotifs.keys)
                DropdownMenuItem(value: f, child: Text('${filtresNotifs[f]![0]}${nl(f) > 0 ? '  ·  ${nl(f)} non lue${nl(f) > 1 ? 's' : ''}' : ''}', style: texte(13.5), overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => filtre = v ?? 'tout'),
          ),
        ),
      );

  Widget _ligne(Notif n) => Dismissible(
        key: ValueKey('nt-${n.id}'),
        background: Container(alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 18), margin: const EdgeInsets.only(bottom: 2), decoration: BoxDecoration(color: const Color(0xFFFDEDEB), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFB3261E))),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => Cloche.vider(id: n.id),
        child: Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Material(
          color: n.lu ? Colors.white : kNonLu,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              if (!n.lu) Cloche.lire(id: n.id);
              widget.fermer();
              Nav.aller(n.destination);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 38, height: 38, decoration: BoxDecoration(color: n.lu ? kGrisBtn : kN, borderRadius: BorderRadius.circular(12)), child: Icon(n.titre.startsWith('Clic') ? Icons.ads_click : iconeNotif(n.cat), size: 20, color: n.lu ? kN : kV)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(n.titre, style: texte(13.5, w: FontWeight.w700)),
                    if (n.corps.isNotEmpty) Text(n.corps, style: texte(12.5, c: const Color(0xFF4A4F4A)), maxLines: 2, overflow: TextOverflow.ellipsis),
                    if (!widget.pleinEcran)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(5)),
                        child: Text(etiquetteNotif(n.cat).toUpperCase(), style: etiquette(9.5, c: kV)),
                      ),
                  ]),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(_heure(n.at), style: texte(11.5, c: kG2, w: FontWeight.w600)),
                  if (!n.lu) Container(margin: const EdgeInsets.only(top: 6), width: 9, height: 9, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kMenuBord, width: 1.5))),
                ]),
              ]),
            ),
          ),
        ),
      ),
      );
}

/// Téléphone : la cloche ouvre l'historique en plein écran
void ouvrirClocheTel(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (c) => Scaffold(backgroundColor: Colors.white, body: VoletNotifs(pleinEcran: true, fermer: () => Navigator.of(c).maybePop()))));
