// Maquette 2.0-L : Paramétrage (Fournisseurs, Site et appli, Thèmes et Père Noël, Notifications) et Compta › Commandes fournisseurs,
// sans passer par la Gestion web. Mêmes adresses que la Gestion web : tout part sur Render.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'theme.dart';

Map _m(Object? o) => o is Map ? o : const {};
List _l(Object? o) => o is List ? o : const [];

class LCarte extends StatelessWidget {
  final String t;
  final Widget child;
  const LCarte(this.t, this.child, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: kV, offset: Offset(5, 5))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [const TraitVert(h: 18), const SizedBox(width: 8), Expanded(child: Text(t, style: titre(16.5)))]),
          const SizedBox(height: 12),
          child,
        ]),
      );
}

Widget _champ(TextEditingController c, String lib, {int lignes = 1}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(controller: c, minLines: lignes, maxLines: lignes, style: texte(14), decoration: InputDecoration(isDense: true, labelText: lib, labelStyle: texte(13, c: kG), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
    );

Widget _bouton(String t, VoidCallback? f, {bool vert = true, IconData? ic}) => FilledButton.icon(
      onPressed: f,
      style: FilledButton.styleFrom(backgroundColor: vert ? kV : kN, foregroundColor: vert ? kN : Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      icon: Icon(ic ?? Icons.check_rounded, size: 18),
      label: Text(t, style: titre(14, c: vert ? kN : Colors.white)),
    );

void _dire(BuildContext c, String t) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t, style: texte(14, c: Colors.white)), backgroundColor: kN, behavior: SnackBarBehavior.floating));

/// Petit écran qui charge une adresse puis se redessine
abstract class _LEtat<T extends StatefulWidget> extends State<T> {
  bool charge = true;
  String err = '';
  Future<void> charger();
  @override
  void initState() {
    super.initState();
    charger().whenComplete(() { if (mounted) setState(() => charge = false); });
  }
  Future<bool> envoyer(Future<Rep> r, String ok) async {
    final x = await r;
    if (!mounted) return false;
    _dire(context, x.ok ? ok : x.erreur);
    return x.ok;
  }
}

// ————————————————————————— Paramétrage › Fournisseurs
class LFournisseurs extends StatefulWidget {
  const LFournisseurs({super.key});
  @override
  State<LFournisseurs> createState() => _LFournisseursState();
}

class _LFournisseursState extends _LEtat<LFournisseurs> {
  List F = [];
  @override
  Future<void> charger() async { final r = await Api.get('/api/fournisseurs/admin'); if (mounted) setState(() => F = _l(_m(r.json)['fournisseurs'])); }

  Future<void> fiche(Map f) async {
    const champs = {'nom': 'Nom', 'raisonSociale': 'Raison sociale', 'siret': 'SIRET', 'tva': 'N° de TVA', 'contact': 'Contact', 'telephone': 'Téléphone', 'email': 'Mail', 'emailCommandes': 'Mail des commandes', 'numClient': 'Mon n° de client', 'franco': 'Franco (€ HT)', 'fraisPort': 'Frais de port (€ HT)', 'delaiLivraison': 'Délai de livraison', 'notes': 'Notes'};
    final c = {for (final k in champs.keys) k: TextEditingController(text: '${f[k] ?? ''}'.replaceAll('null', ''))};
    var mode = '${f['modeEnvoi'] ?? 'mail'}';
    final rech = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, set) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(f.isEmpty ? 'Nouveau fournisseur' : '${f['nom']}', style: titre(20)),
          content: SizedBox(width: 520, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: _champ(rech, 'Chercher par SIRET, SIREN, TVA ou nom')),
              const SizedBox(width: 8),
              IconButton(icon: const Icon(Icons.search_rounded), onPressed: () async {
                final r = await Api.get('/api/fournisseurs/admin/recherche?q=${Uri.encodeComponent(rech.text.trim())}');
                final x = _l(_m(r.json)['resultats']).isNotEmpty ? _m(_l(_m(r.json)['resultats']).first) : _l(_m(r.json)['entreprises']).isNotEmpty ? _m(_l(_m(r.json)['entreprises']).first) : const {};
                if (x.isEmpty) { if (d.mounted) _dire(d, r.ok ? 'Aucune entreprise trouvée.' : r.erreur); return; }
                set(() { for (final k in ['raisonSociale', 'siret', 'tva']) { if (x[k] != null) c[k]!.text = '${x[k]}'; } if (c['nom']!.text.isEmpty) c['nom']!.text = '${x['nom'] ?? ''}'; });
              }),
            ]),
            for (final k in champs.keys) _champ(c[k]!, champs[k]!, lignes: k == 'notes' ? 2 : 1),
            Text('Envoi des commandes', style: texte(13, c: kG, w: FontWeight.w700)),
            const SizedBox(height: 6),
            SegmentedButton<String>(segments: const [ButtonSegment(value: 'mail', label: Text('Par mail')), ButtonSegment(value: 'edi', label: Text('EDI (bientôt)')), ButtonSegment(value: 'manuel', label: Text('Manuel'))], selected: {mode}, onSelectionChanged: (s) => set(() => mode = s.first)),
          ]))),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), _bouton('Enregistrer', () => Navigator.pop(d, true))],
        )));
    if (ok != true) return;
    final corps = {for (final k in champs.keys) k: c[k]!.text.trim(), 'modeEnvoi': mode};
    if (await envoyer(f.isEmpty ? Api.post('/api/fournisseurs/admin', corps) : Api.put('/api/fournisseurs/admin/${f['id']}', corps), 'Fournisseur enregistré.')) charger();
  }

  @override
  Widget build(BuildContext context) => charge
      ? const Center(child: CircularProgressIndicator(color: kN))
      : LCarte('Fournisseurs', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final f in F.map(_m))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${f['nom']}', style: titre(15)),
              subtitle: Text([f['siret'], f['email'] ?? f['emailCommandes'], '${f['produits'] ?? 0} produit(s)'].where((x) => '${x ?? ''}'.isNotEmpty).join(' · '), style: texte(12.5, c: kG)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Switch(value: f['actif'] != false, activeTrackColor: kV, onChanged: f['fixe'] == true ? null : (v) async { if (await envoyer(Api.put('/api/fournisseurs/admin/${f['id']}', {'actif': v}), v ? 'Fournisseur actif.' : 'Fournisseur inactif.')) charger(); }),
                const Icon(Icons.edit_outlined, size: 18),
              ]),
              onTap: () => fiche(f),
            ),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: _bouton('Nouveau fournisseur', () => fiche(const {}), ic: Icons.add_rounded)),
        ]));
}

// ————————————————————————— Paramétrage › Site et appli
class LSiteAppli extends StatefulWidget {
  const LSiteAppli({super.key});
  @override
  State<LSiteAppli> createState() => _LSiteAppliState();
}

class _LSiteAppliState extends _LEtat<LSiteAppli> {
  List ban = [], ann = [], evt = [];
  Map hiv = {};
  @override
  Future<void> charger() async {
    final r = await Future.wait([Api.get('/api/site/admin/bannieres'), Api.get('/api/appli/admin/annonces'), Api.get('/api/appli/admin/evenements'), Api.get('/api/hivernage')]);
    if (!mounted) return;
    setState(() { ban = [..._l(_m(r[0].json)['bannieres'])]; ann = [..._l(_m(r[1].json)['annonces'])]; evt = [..._l(_m(r[2].json)['evenements'])]; hiv = _m(r[3].json); });
  }

  Future<void> annonce([Map a = const {}]) async {
    final t = TextEditingController(text: '${a['texte'] ?? ''}'), du = TextEditingController(text: '${a['du'] ?? ''}'), au = TextEditingController(text: '${a['au'] ?? ''}'), lien = TextEditingController(text: '${a['lien'] ?? ''}');
    var coul = '${a['coul'] ?? 'vert'}';
    final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, set) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text('Annonce de l’appli', style: titre(20)),
          content: SizedBox(width: 460, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: t, maxLength: 60, decoration: const InputDecoration(labelText: 'Texte (60 caractères)')),
            _champ(du, 'Du (AAAA-MM-JJTHH:MM)'),
            _champ(au, 'Au (AAAA-MM-JJTHH:MM)'),
            _champ(lien, 'Lien (page du site, ex. famille.html?f=saison)'),
            SegmentedButton<String>(segments: const [ButtonSegment(value: 'vert', label: Text('Vert')), ButtonSegment(value: 'noir', label: Text('Noir')), ButtonSegment(value: 'blanc', label: Text('Blanc'))], selected: {coul}, onSelectionChanged: (s) => set(() => coul = s.first)),
          ])),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), _bouton('Enregistrer', () => Navigator.pop(d, true))],
        )));
    if (ok != true) return;
    final n = {...a, 'texte': t.text.trim(), 'du': du.text.trim(), 'au': au.text.trim(), 'lien': lien.text.trim(), 'coul': coul};
    final L = [for (final x in ann) if (!identical(x, a)) x, if (n['texte'] != '') n];
    if (await envoyer(Api.put('/api/appli/admin/annonces', {'annonces': L}), 'Annonce enregistrée : elle est en ligne.')) charger();
  }

  @override
  Widget build(BuildContext context) {
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LCarte('Bannières de l’accueil', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (ban.isEmpty) Text('Aucune bannière. Crée-la dans le Studio (« Créer dans le Studio »), elle arrive ici.', style: texte(13.5, c: kG)),
        for (final b in ban.map(_m))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: kV,
            secondary: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network('$base/accueil-photo/${b['cle']}', width: 90, height: 40, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 90, height: 40))),
            title: Text('${b['titre'] ?? ''}'.isEmpty ? 'Bannière' : '${b['titre']}', style: titre(14)),
            subtitle: Text([if ('${b['du'] ?? ''}'.isNotEmpty) 'du ${b['du']}', if ('${b['au'] ?? ''}'.isNotEmpty) 'au ${b['au']}'].join(' '), style: texte(12, c: kG)),
            value: b['actif'] != false,
            onChanged: (v) async { if (await envoyer(Api.put('/api/site/admin/bannieres', {'bannieres': [for (final x in ban) identical(x, b) ? {...b, 'actif': v} : x]}), 'Bannières enregistrées.')) charger(); },
          ),
      ])),
      LCarte('Mode hivernage', Row(children: [
        Icon(hiv['actif'] == true ? Icons.ac_unit_rounded : Icons.wb_sunny_outlined, color: kN),
        const SizedBox(width: 10),
        Expanded(child: Text(hiv['actif'] == true ? 'Actif : le site et l’appli sont en mode hivernage (${hiv['du'] ?? ''} → ${hiv['au'] ?? ''}).' : 'Inactif.', style: texte(14, w: FontWeight.w600))),
      ])),
      LCarte('Annonce de l’appli', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final a in ann.map(_m)) ListTile(contentPadding: EdgeInsets.zero, title: Text('${a['texte']}', style: titre(14)), subtitle: Text('${a['du'] ?? ''} → ${a['au'] ?? ''} · ${a['coul'] ?? ''}', style: texte(12, c: kG)), trailing: const Icon(Icons.edit_outlined, size: 18), onTap: () => annonce(a)),
        Align(alignment: Alignment.centerLeft, child: _bouton('Nouvelle annonce', () => annonce(), ic: Icons.add_rounded)),
      ])),
      LCarte('Pop-up événement', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (evt.isEmpty) Text('Aucun événement.', style: texte(13.5, c: kG)),
        for (final e in evt.map(_m))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: kV,
            title: Text('${e['titre'] ?? 'Événement'}', style: titre(14)),
            subtitle: Text('${e['ligne'] ?? ''}', style: texte(12, c: kG)),
            value: e['actif'] == true,
            onChanged: (v) async { if (await envoyer(Api.put('/api/appli/admin/evenements', {'evenements': [for (final x in evt) identical(x, e) ? {...e, 'actif': v} : x]}), 'Événement enregistré.')) charger(); },
          ),
      ])),
    ]);
  }
}

// ————————————————————————— Paramétrage › Thèmes et Père Noël
class LThemes extends StatefulWidget {
  const LThemes({super.key});
  @override
  State<LThemes> createState() => _LThemesState();
}

class _LThemesState extends _LEtat<LThemes> {
  List th = [], pn = [];
  String enCours = '';
  @override
  Future<void> charger() async {
    final r = await Future.wait([Api.get('/api/site/admin/themes'), Api.get('/api/pere-noel')]);
    if (!mounted) return;
    setState(() { th = [..._l(_m(r[0].json)['themes'])]; enCours = '${_m(r[0].json)['enCours'] ?? ''}'; pn = _l(_m(r[1].json)['listes']); });
  }

  @override
  Widget build(BuildContext context) {
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LCarte('Thèmes de saison', Column(children: [
        for (final t in th.map(_m))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: kV,
            title: Text('${t['nom']}${t['cle'] == enCours ? ' · en cours' : ''}', style: titre(14)),
            subtitle: Text('du ${t['du'] ?? '—'} au ${t['au'] ?? '—'}${t['auto'] == true ? ' (dates automatiques)' : ''} · ${t['court'] ?? ''}', style: texte(12, c: kG)),
            value: t['actif'] != false,
            onChanged: (v) async { if (await envoyer(Api.put('/api/site/admin/themes', {'themes': [for (final x in th) identical(x, t) ? {...t, 'actif': v} : x]}), 'Thèmes enregistrés.')) charger(); },
          ),
      ])),
      LCarte('Lettres au Père Noël', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (pn.isEmpty) Text('Aucune lettre.', style: texte(13.5, c: kG)),
        for (final x in pn.map(_m))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${x['prenom'] ?? x['nom'] ?? 'Lettre'}', style: titre(14)),
            subtitle: Text('${x['le'] ?? x['date'] ?? ''}', style: texte(12, c: kG)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Ouvrir / imprimer', icon: const Icon(Icons.print_outlined), onPressed: () => Api.ouvrirPdf('/api/pere-noel/${x['id']}/fichier', 'lettre-pere-noel')),
              IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline), onPressed: () async { if (await envoyer(Api.supprimer('/api/pere-noel/${x['id']}'), 'Lettre supprimée.')) charger(); }),
            ]),
          ),
      ])),
    ]);
  }
}

// ————————————————————————— Paramétrage › Notifications
class LNotifs extends StatelessWidget {
  const LNotifs({super.key});
  @override
  Widget build(BuildContext context) => LCarte('Où arrivent les notifications', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Les notifications de la Gestion (commandes, chat, mails, mailing, visites) arrivent sur chaque appareil où l’appli Gestion est connectée : Chromebook et téléphone. La cloche garde l’historique.', style: texte(14, w: FontWeight.w500)),
      ]));
}

// ————————————————————————— Compta › Commandes fournisseurs : une commande (envoyer, réceptionner, PDF)
Future<void> ouvrirCommandeF(BuildContext context, Map c, VoidCallback apres) async {
  final id = '${c['id']}';
  final L = _l(c['lignes']);
  final recu = [for (final l in L) TextEditingController(text: '${_m(l)['qte'] ?? ''}')];
  await showDialog(context: context, builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('${c['numero']} · ${c['fournisseurNom'] ?? ''}', style: titre(19)),
        content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${c['statutLib'] ?? c['statut']} · ${euros(_m(c['totaux'])['ttc'] as num?)} TTC', style: texte(14, w: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final (i, l) in L.indexed)
            Row(children: [
              Expanded(child: Text('${_m(l)['designation']} × ${_m(l)['qte']}', style: texte(13.5))),
              if (c['statut'] == 'envoyee' || c['statut'] == 'recue_partie') SizedBox(width: 80, child: TextField(controller: recu[i], decoration: const InputDecoration(isDense: true, labelText: 'reçu'))),
            ]),
        ]))),
        actions: [
          TextButton(onPressed: () => Api.ouvrirPdf('/api/commandes-fournisseurs/admin/$id/pdf', '${c['numero']}'), child: const Text('Bon de commande (PDF)')),
          if (c['statut'] == 'a_envoyer')
            _bouton('Envoyer au fournisseur', () async {
              final r = await Api.post('/api/commandes-fournisseurs/admin/$id/envoyer', {});
              if (d.mounted) { Navigator.pop(d); _dire(context, r.ok ? 'Commande envoyée.' : r.erreur); }
              apres();
            }, ic: Icons.send_rounded),
          if (c['statut'] == 'envoyee' || c['statut'] == 'recue_partie')
            _bouton('Enregistrer la réception', () async {
              final r = await Api.post('/api/commandes-fournisseurs/admin/$id/reception', {'lignes': [for (final t in recu) {'recue': t.text.trim(), 'abime': 0}]});
              if (d.mounted) { Navigator.pop(d); _dire(context, r.ok ? 'Réception enregistrée (bon de réception créé).' : r.erreur); }
              apres();
            }),
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Fermer')),
        ],
      ));
}

/// Lien utile : ouvrir une adresse externe
Future<void> lOuvrir(String u) => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);

/// Paramétrage › Banque et paiement : changer le RIB (mot de passe de la Gestion demandé, mail de confirmation envoyé par le serveur)
Future<Map?> changerRib(BuildContext context, Map b) async {
  final tit = TextEditingController(text: '${b['titulaire'] ?? ''}'), bq = TextEditingController(text: '${b['banque'] ?? ''}'), iban = TextEditingController(), bic = TextEditingController(text: '${b['bic'] ?? ''}'), mdp = TextEditingController();
  final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Changer le RIB', style: titre(20)),
        content: SizedBox(width: 440, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _champ(tit, 'Titulaire'),
          _champ(bq, 'Banque'),
          _champ(iban, 'Nouvel IBAN'),
          _champ(bic, 'BIC'),
          TextField(controller: mdp, obscureText: true, decoration: const InputDecoration(labelText: 'Mot de passe de la Gestion')),
          const SizedBox(height: 10),
          Text('Protection contre la fraude au RIB : un mail de confirmation part sur ta boîte de l’atelier.', style: texte(12.5, c: kG)),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), _bouton('Changer le RIB', () => Navigator.pop(d, true))],
      ));
  if (ok != true) return null;
  final r = await Api.post('/caisse/api/banque', {'titulaire': tit.text.trim(), 'banque': bq.text.trim(), 'iban': iban.text.trim(), 'bic': bic.text.trim(), 'moyens': b['moyens'], 'motdepasse': mdp.text});
  if (context.mounted) _dire(context, r.ok ? 'RIB enregistré ✓' : r.erreur);
  return r.ok ? _m(r.json) : null;
}
