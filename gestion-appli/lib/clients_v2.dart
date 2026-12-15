import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'differes.dart';
import 'chorus_gestion.dart';
import 'theme.dart';

/// Clients V2 : vide, prêt à être rempli. Aucun client n'est lu ni enregistré ; le numéro client sera généré à la création.
/// Création d'un client Pro : le SIRET d'abord (facultatif pour une association), puis les coordonnées à confirmer. PAS BRANCHÉ.
class ClientsV2 extends StatefulWidget {
  const ClientsV2({super.key});
  @override
  State<ClientsV2> createState() => _ClientsV2State();
}

class _ClientsV2State extends State<ClientsV2> {
  String filtre = 'tous', msg = '';

  /// Clients V2 : liste vide tant que rien n'est branché (chaque client aura j['num'] CLI-…, j['nom'], j['type'], j['differe'])
  List<Map> clients = [];
  String q = '';
  Map? sel;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  /// La liste vient de la Gestion (le serveur) : mêmes clients que la Gestion web
  Future<void> _charger() async {
    final r = await Api.get('/api/clients-v2/admin');
    if (!mounted) return;
    if (!r.ok || r.json is! Map) {
      setState(() => clients = []);
      return;
    }
    final l = r.json['clients'];
    if (l is! List) return;
    setState(() => clients = [
          for (final x in l)
            if (x is Map)
              {
                ...x,
                'num': '${x['numero'] ?? ''}',
                'nom': [if (x['type'] == 'particulier' && '${x['prenom'] ?? ''}'.isNotEmpty) '${x['prenom']}', '${x['nom'] ?? ''}'].join(' '),
                'differe': x['reglement'] == 'differe',
              }
        ]);
  }

  Widget _onglet(String t, String k) {
    final on = filtre == k;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => filtre = k),
        child: Container(height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)), child: Text(t, style: texte(13, c: on ? Colors.white : kG, w: on ? FontWeight.w800 : FontWeight.w600))),
      ),
    );
  }

  String _ini(String n) {
    final m = n.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (m.isEmpty) return '?';
    return (m.first.length > 1 && m.length == 1 ? m.first.substring(0, 2) : m.length == 1 ? m.first : m.first[0] + m[1][0]).toUpperCase();
  }

  Widget _ligne(Map c) => GestureDetector(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FicheClient(c))), child: _carteLigne(c));

  Widget _carteLigne(Map c) {
    final nom = '${c['nom'] ?? ''}', type = '${c['type'] ?? ''}';
    final lib = type == 'pro' ? 'Pro' : type == 'association' ? 'Association' : type == 'administration' ? 'Administration' : 'Particulier';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFF1F3EF), borderRadius: BorderRadius.circular(10)), child: Text(_ini(nom), style: titre(13))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nom, style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis), Text([if ('${c['num'] ?? ''}'.isNotEmpty) '${c['num']}', if ('${c['email'] ?? ''}'.isNotEmpty) '${c['email']}'].join(' · '), style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis)])),
        const SizedBox(width: 8),
        if (c['differe'] == true) Padding(padding: const EdgeInsets.only(right: 6), child: pill27('Différé', 'o')),
        pill27(lib, type == 'particulier' || type.isEmpty ? 'g' : 'n'),
      ]),
    );
  }

  /// Version tablette (maquette T04) : liste à gauche, fiche du client choisi à droite
  Widget _tablette(List<Map> l) => Scaffold(
        backgroundColor: kFond,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Clients V2', style: titre(25)),
                  Container(width: 48, height: 4, margin: const EdgeInsets.fromLTRB(0, 7, 0, 5), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2))),
                  Text('Liste unique atelier et Web · fiche, fidélité et crédit', style: texte(13, c: kG)),
                ]),
                Stack(clipBehavior: Clip.none, children: [
                  const Icon(Icons.notifications_none, size: 24, color: kN),
                  Positioned(right: -2, top: -2, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kFond, width: 2)))),
                ]),
              ]),
              const SizedBox(height: 14),
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(
                    width: 300,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5), borderRadius: BorderRadius.circular(12)),
                        child: Row(children: [
                          Expanded(child: TextField(onChanged: (v) => setState(() => q = v), style: texte(14), decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: 'Nom, e-mail, numéro CLI', hintStyle: texte(14, c: kG)))),
                          const Icon(Icons.search, color: kG, size: 18),
                        ]),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
                        child: Row(children: [_onglet('Tous', 'tous'), const SizedBox(width: 2), _onglet('Part.', 'particulier'), const SizedBox(width: 2), _onglet('Pros', 'pro'), const SizedBox(width: 2), _onglet('Assos', 'association'), const SizedBox(width: 2), _onglet('Admin.', 'administration'), const SizedBox(width: 2), _onglet('Différé', 'differe')]),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView(padding: EdgeInsets.zero, children: [
                          const CarteDifferes(),
                          for (final c in l) GestureDetector(onTap: () => setState(() => sel = c), child: _carteLigne(c)),
                          if (l.isEmpty) Padding(padding: const EdgeInsets.only(top: 24), child: Center(child: Text('Aucun client. Un numéro CLI sera généré à chaque création.', textAlign: TextAlign.center, style: texte(14, c: kG)))),
                        ]),
                      ),
                      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(msg, style: texte(13, w: FontWeight.w700))),
                      GestureDetector(
                        onTap: () async {
                          final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const _NouveauPro()));
                          if (ok == true) setState(() => msg = 'Client non créé : cet écran n’est pas branché. Rien n’a été enregistré.');
                        },
                        child: Container(height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)), child: Text('+ Créer un client', style: texte(14, w: FontWeight.w800))),
                      ),
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: sel == null
                        ? Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
                            child: Text('Choisis un client dans la liste.', style: texte(13.5, c: kG, w: FontWeight.w600)))
                        : _FicheClient(sel!, integre: true, key: ValueKey('${sel!['num']}')),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final k = q.trim().toLowerCase();
    final l = clients.where((c) {
      if (filtre == 'particulier' && c['type'] != 'particulier') return false;
      if ((filtre == 'pro' || filtre == 'association' || filtre == 'administration') && c['type'] != filtre) return false;
      if (filtre == 'differe' && c['differe'] != true) return false;
      return k.isEmpty || '${c['nom']} ${c['email']} ${c['num']}'.toLowerCase().contains(k);
    }).toList();
    if (MediaQuery.of(context).size.width >= 700) return _tablette(l);
    const filtres = ['tous', 'particulier', 'pro', 'association', 'administration', 'differe'];
    final nPro = clients.where((c) => c['type'] != 'particulier').length, nDiff = clients.where((c) => c['differe'] == true).length;
    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Clients', sous: '${clients.length} client${clients.length > 1 ? 's' : ''} · atelier et Web', actions: [
        BoutonRond(Icons.add, () async {
          final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const _NouveauPro()));
          if (ok == true) setState(() => msg = 'Client non créé : cet écran n’est pas branché. Rien n’a été enregistré.');
        }),
      ]),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
        Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            const Icon(Icons.search, color: Color(0xFF8A9284), size: 19),
            const SizedBox(width: 8),
            Expanded(child: TextField(onChanged: (v) => setState(() => q = v), style: texte(13.5), decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: 'Nom, e-mail, numéro CLI', hintStyle: texte(13.5, c: const Color(0xFF8A9284), w: FontWeight.w500)))),
          ]),
        ),
        const SizedBox(height: 10),
        Onglets27(const ['Tous', 'Particuliers', 'Pros', 'Associations', 'Administrations', 'Différé'], (filtres.indexOf(filtre) < 0 ? 0 : filtres.indexOf(filtre)), (i) => setState(() => filtre = filtres[i])),
        const SizedBox(height: 10),
        carte27(Row(children: [
          for (final x in [('${clients.length}', 'clients'), ('$nPro', 'pros, assos, admin.'), ('$nDiff', 'en différé')])
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.$1, style: titre(20)), Text(x.$2, style: texte(11.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)])),
        ])),
        const CarteDifferes(),
        for (final c in l) _ligne(c),
        if (l.isEmpty) Padding(padding: const EdgeInsets.only(top: 24), child: Center(child: Text('Aucun client. Un numéro CLI sera généré à chaque création.', textAlign: TextAlign.center, style: texte(14, c: kG)))),
        if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(msg, style: texte(13, w: FontWeight.w700))),
      ]),
    );
  }
}

class _NouveauPro extends StatefulWidget {
  const _NouveauPro();
  @override
  State<_NouveauPro> createState() => _NouveauProState();
}

class _NouveauProState extends State<_NouveauPro> {
  String type = 'pro', reglement = 'commande';

  Widget _chip(String t, bool on, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 6),
      child: ChoiceChip(label: Text(t, style: texte(13, c: on ? kV : kN, w: FontWeight.w700)), selected: on, selectedColor: kN, backgroundColor: Colors.white, showCheckmark: false, onSelected: (_) => f()));

  Widget _t(String t) => Padding(padding: const EdgeInsets.only(top: 16, bottom: 6), child: Text(t.toUpperCase(), style: texte(11.5, c: kG, w: FontWeight.w700)));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kFond,
        appBar: const BarreHaut('Nouveau client Pro', retour: true),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Wrap(children: [for (final f in const [['pro', 'Professionnel'], ['association', 'Association'], ['administration', 'Administration']]) _chip(f[1], type == f[0], () => setState(() => type = f[0]))]),
          _t('Étape 1 · SIRET${type == 'association' ? ' (facultatif)' : ''}'),
          TextField(keyboardType: TextInputType.number, decoration: InputDecoration(hintText: '14 chiffres', filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kV, width: 2)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kV, width: 2)))),
          _t('Étape 2 · confirmer les coordonnées'),
          Text('Raison sociale, adresse, code postal, ville et n° de TVA s’afficheront ici après la recherche du SIRET (pas encore branché).', style: texte(13, c: kG)),
          _t('Règlement'),
          Wrap(children: [_chip('Paiement à la commande', reglement == 'commande', () => setState(() => reglement = 'commande')), _chip('Compte différé', reglement == 'differe', () => setState(() => reglement = 'differe'))]),
          Text('Compte différé : le formulaire part par mail, à la charte 2027. Pas de carte de fidélité, sauf crédit manuel du compte.', style: texte(12.5, c: kG)),
          const SizedBox(height: 14),
          GestureDetector(onTap: () => Navigator.pop(context, true), child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)), child: Text('Confirmer et créer', style: titre(14)))),
        ]),
      );
}


/// Fiche client V2 (maquette P09). PAS BRANCHÉ : rien n'est enregistré.
class _FicheClient extends StatefulWidget {
  final Map c;
  final bool integre;
  const _FicheClient(this.c, {super.key, this.integre = false});
  @override
  State<_FicheClient> createState() => _FicheState();
}

class _FicheState extends State<_FicheClient> {
  String onglet = 'devis', msg = '';

  /// Fiche telle que la Gestion (le serveur) la renvoie : aucun chiffre n'est gardé ni calculé ici
  Map cc = {};
  bool charge = false, enCours = false;
  String erreurH = '';

  String get _num => '${widget.c['numero'] ?? widget.c['num'] ?? ''}';

  @override
  void initState() {
    super.initState();
    cc = Map.from(widget.c);
    _histo();
  }

  List<Map> _lignes(dynamic l) => [
        for (final x in (l is List ? l : const []))
          if (x is Map)
            {
              'num': '${x['ref'] ?? x['id'] ?? ''}',
              'date': '${x['date'] ?? ''}'.length >= 10 ? '${x['date']}'.substring(0, 10).split('-').reversed.join('/') : '${x['date'] ?? ''}',
              'total': x['ttc'] ?? x['total'] ?? x['net'] ?? x['montant'] ?? 0,
            }
      ];

  Future<void> _histo() async {
    setState(() {
      erreurH = '';
      charge = false;
    });
    final r = await Api.get('/api/clients-v2/admin/${Uri.encodeComponent(_num)}/historique');
    if (!mounted) return;
    if (!r.ok || r.json is! Map) {
      setState(() => erreurH = r.code == 0 || r.code >= 500 ? 'Le serveur ne répond pas.' : r.erreur);
      return;
    }
    final h = r.json as Map;
    setState(() {
      cc = {
        ...widget.c,
        'ca': h['ca'],
        'achats': h['fidelite'] is Map ? (h['fidelite'] as Map)['achats'] : 0,
        'credit': h['credit'],
        'devis': _lignes(h['devis']),
        'commandes': _lignes(h['commandes']),
        'factures': _lignes(h['factures']),
      };
      charge = true;
    });
  }

  Widget _attente() => Padding(
        padding: const EdgeInsets.all(20),
        child: erreurH.isNotEmpty
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(erreurH, style: texte(14, w: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Les chiffres de ce client viennent de la Gestion : rien n’est affiché sans elle.', style: texte(13, c: kG)),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _histo, child: const Text('Réessayer')),
              ])
            : Text('Chargement depuis la Gestion…', style: texte(14, c: kG)),
      );

  /// Ajouter / retirer du crédit : écrit directement sur le serveur
  Future<void> _credit(String mode) async {
    final ctl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(mode == 'ajouter' ? 'Ajouter du crédit' : 'Retirer du crédit'),
        content: TextField(controller: ctl, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(suffixText: '€', hintText: 'Montant')),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Valider'))],
      ),
    );
    if (ok != true || ctl.text.trim().isEmpty) return;
    final r = await Api.post('/api/clients-v2/admin/${Uri.encodeComponent(_num)}/credit', {'mode': mode, 'montant': ctl.text.trim(), 'motif': 'Appli Gestion'});
    if (!mounted) return;
    if (r.ok) {
      await _histo();
      if (mounted) setState(() => msg = 'Crédit mis à jour.');
    } else {
      setState(() => msg = r.erreur);
    }
  }

  /// Envoie l'e-mail de création de compte, comme la Gestion web
  Future<void> _envoyerCompte() async {
    if (enCours) return;
    final c = cc, type = '${c['type'] ?? 'particulier'}';
    final t = type == 'particulier' ? 'compte' : c['differe'] == true ? 'differe' : 'pro';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Envoyer la création de compte ?'),
        content: Text('Un e-mail va partir chez ${c['nom'] ?? 'ce client'}.'),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Non')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Envoyer'))],
      ),
    );
    if (ok != true) return;
    setState(() {
      enCours = true;
      msg = 'Envoi en cours…';
    });
    final r = await Api.post('/caisse/api/clients-envois/${Uri.encodeComponent(_num)}', {'type': t});
    if (!mounted) return;
    setState(() {
      enCours = false;
      msg = r.ok ? '${r.json is Map && r.json['message'] != null ? r.json['message'] : 'E-mail envoyé.'}' : r.erreur;
    });
  }

  static String _eur(num n) => '${((n * 100).round() / 100).toStringAsFixed(2).replaceAll('.', ',')} €';

  Widget _bord(Widget child, {EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 14, vertical: 12)}) => Container(
        width: double.infinity,
        padding: pad,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  Widget _petit(String t, VoidCallback f, {int flex = 10, double h = 44, double taille = 13, bool plein = false}) => Expanded(
        flex: flex,
        child: GestureDetector(
          onTap: f,
          child: Container(height: h, alignment: Alignment.center, decoration: BoxDecoration(color: plein ? kV : Colors.white, borderRadius: BorderRadius.circular(12), border: plein ? null : Border.all(color: kN, width: 1.5)), child: Text(t, style: texte(taille, w: FontWeight.w800))),
        ),
      );

  Widget _onglet(String t, String k) {
    final on = onglet == k;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => onglet = k),
        child: Container(height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)), child: Text(t, style: texte(13, c: on ? Colors.white : kG, w: on ? FontWeight.w800 : FontWeight.w600))),
      ),
    );
  }

  /// Volet de droite de la tablette (maquette T04)
  /// Pros, associations, administrations : pas de carte de fidélité, leur chiffre d'affaires (TTC, HT = TTC / 1,2)
  Widget _carteCa(Map c, double marge) {
    const pale = Color(0xFFC9D2C4);
    final ca = c['ca'] is Map ? c['ca'] as Map : <dynamic, dynamic>{};
    final an = ca['annee'] is Map ? ca['annee'] as Map : <dynamic, dynamic>{};
    final tot = ca['total'] is Map ? ca['total'] as Map : <dynamic, dynamic>{};
    num n(dynamic v) => v is num ? v : 0;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: marge, vertical: 14),
      decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Expanded(child: Text('Chiffre d’affaires · ${c['nom'] ?? ''}', style: titre(16, c: kV), maxLines: 1, overflow: TextOverflow.ellipsis)),
          Text('${c['num'] ?? ''}', style: texte(12, c: pale, w: FontWeight.w600)),
        ]),
        Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text.rich(TextSpan(children: [TextSpan(text: _eur(n(an['ttc'])), style: titre(24, c: Colors.white)), TextSpan(text: '  TTC cette année', style: texte(12, c: pale, w: FontWeight.w600))]))),
        Text('${_eur(n(an['ht']))} HT · depuis le début : ${_eur(n(tot['ttc']))} TTC (${_eur(n(tot['ht']))} HT)', style: texte(12, c: pale, w: FontWeight.w600)),
        const SizedBox(height: 4),
        Text('Pas de carte de fidélité (sauf crédit manuel du compte).', style: texte(11.5, c: pale)),
      ]),
    );
  }

  Widget _tabletteFiche() {
    final c = cc;
    final achats = c['achats'] is num ? c['achats'] as num : 0;
    final credit = c['credit'] is num ? c['credit'] as num : 0;
    final liste = c[onglet == 'devis' ? 'devis' : onglet == 'commandes' ? 'commandes' : 'factures'];
    final lignes = liste is List ? liste.whereType<Map>().toList() : <Map>[];
    const pale = Color(0xFFC9D2C4);
    Widget etiquette(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(t.toUpperCase(), style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)));
    Widget bouton(String t, VoidCallback f) => GestureDetector(
          onTap: f,
          child: Container(height: 34, padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text(t, style: texte(12.5, w: FontWeight.w800))),
        );
    final pro = '${c['type'] ?? 'particulier'}' != 'particulier';
    if (!charge) return ListView(padding: EdgeInsets.zero, children: [_attente()]);
    return ListView(padding: EdgeInsets.zero, children: [
      if (pro) _carteCa(c, 18) else Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Text('Carte de fidélité · ${c['nom'] ?? ''}', style: titre(16, c: kV), maxLines: 1, overflow: TextOverflow.ellipsis)),
            Text('${c['num'] ?? ''}', style: texte(12, c: pale, w: FontWeight.w600)),
          ]),
          Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text.rich(TextSpan(children: [TextSpan(text: _eur(achats), style: titre(24, c: Colors.white)), TextSpan(text: '  d’achats', style: texte(12, c: pale, w: FontWeight.w600))]))),
          Container(height: 9, decoration: BoxDecoration(color: const Color(0xFF2A3027), borderRadius: BorderRadius.circular(99)), alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: (achats / 200).clamp(0, 1).toDouble(), child: Container(decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99))))),
        ]),
      ),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: _bord(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            etiquette('Crédit'),
            Text(_eur(credit), style: titre(22)),
            const SizedBox(height: 8),
            Row(children: [
              bouton('Ajouter', () => _credit('ajouter')),
              const SizedBox(width: 6),
              bouton('Retirer', () => _credit('retirer')),
            ]),
          ])),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _bord(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            etiquette('Envoyer au client'),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: _envoyerCompte,
              child: Container(height: 40, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.mail_outline, size: 16, color: kN), const SizedBox(width: 8), Text('Envoyer la création de compte', style: texte(12.5, w: FontWeight.w800))])),
            ),
          ])),
        ),
      ]),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [_onglet('Devis', 'devis'), const SizedBox(width: 2), _onglet('Commandes', 'commandes'), const SizedBox(width: 2), _onglet('Factures', 'factures')]),
      ),
      const SizedBox(height: 10),
      _bord(
        lignes.isEmpty
            ? Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('Rien pour le moment.', style: texte(13.5, c: kG)))
            : Column(children: [
                for (var i = 0; i < lignes.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(border: i == lignes.length - 1 ? null : const Border(bottom: BorderSide(color: Color(0xFFDFE4DB)))),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text.rich(TextSpan(style: texte(13.5), children: [TextSpan(text: '${lignes[i]['num'] ?? ''}', style: texte(13.5, w: FontWeight.w800)), TextSpan(text: ' · ${lignes[i]['date'] ?? ''}')])),
                      bouton('PDF', () => setState(() => msg = 'Le PDF s’ouvrira quand la liste sera branchée.')),
                    ]),
                  ),
              ]),
        pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      ),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(msg, style: texte(13, w: FontWeight.w700))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.integre) return Scaffold(backgroundColor: Colors.transparent, body: _tabletteFiche());
    final c = cc;
    final type = '${c['type'] ?? ''}';
    final lib = type == 'pro' ? 'Pro' : type == 'association' ? 'Association' : type == 'administration' ? 'Administration' : 'Particulier';
    final achats = c['achats'] is num ? c['achats'] as num : 0;
    final credit = c['credit'] is num ? c['credit'] as num : 0;
    final liste = c[onglet == 'devis' ? 'devis' : onglet == 'commandes' ? 'commandes' : 'factures'];
    final lignes = liste is List ? liste.whereType<Map>().toList() : <Map>[];
    const pale = Color(0xFFC9D2C4);
    return Scaffold(
      backgroundColor: kFond,
      appBar: BarreHaut('${c['nom'] ?? 'Client'}', sous: lib, retour: true),
      body: !charge ? ListView(children: [_attente()]) : ListView(padding: const EdgeInsets.all(14), children: [
        if ('${c['type'] ?? 'particulier'}' != 'particulier') _carteCa(c, 16) else Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [Text('Carte de fidélité', style: titre(16, c: kV)), Text('${c['num'] ?? ''}', style: texte(12, c: pale, w: FontWeight.w600))]),
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text.rich(TextSpan(children: [TextSpan(text: _eur(achats), style: titre(24, c: Colors.white)), TextSpan(text: '  d’achats', style: texte(12, c: pale, w: FontWeight.w600))]))),
            Container(height: 9, decoration: BoxDecoration(color: const Color(0xFF2A3027), borderRadius: BorderRadius.circular(99)), alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: (achats / 200).clamp(0, 1).toDouble(), child: Container(decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99))))),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final t in const ['50 € → 2 €', '100 € → 5 €', '200 € → 10 €']) Text(t, style: texte(11, c: pale, w: FontWeight.w600))]),
          ]),
        ),
        const SizedBox(height: 12),
        _bord(Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('CRÉDIT', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.2)), Text(_eur(credit), style: titre(22))]),
          Row(children: [
            for (final t in const ['Ajouter', 'Retirer']) ...[
              if (t == 'Retirer') const SizedBox(width: 6),
              GestureDetector(
                onTap: () => _credit(t == 'Ajouter' ? 'ajouter' : 'retirer'),
                child: Container(height: 34, padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text(t, style: texte(12.5, w: FontWeight.w800))),
              ),
            ],
          ]),
        ])),
        const SizedBox(height: 12),
        Row(children: [
          _petit('Appeler', () async {
            final t = '${c['tel'] ?? ''}'.replaceAll(' ', '');
            if (t.isEmpty) {
              setState(() => msg = 'Aucun téléphone pour ce client.');
            } else {
              await launchUrl(Uri.parse('tel:$t'));
            }
          }),
          const SizedBox(width: 8),
          _petit('Écrire', () async {
            final m = '${c['email'] ?? ''}'.trim();
            if (m.isEmpty) {
              setState(() => msg = 'Aucun e-mail pour ce client.');
            } else {
              await launchUrl(Uri.parse('mailto:$m'));
            }
          }),
          const SizedBox(width: 8),
          _petit('Faire un devis', () => setState(() => msg = 'Devis : à faire depuis « Devis et encaissement » (pas encore branché).'), flex: 13),
        ]),
        if (type == 'administration') ...[const SizedBox(height: 12), ChorusFiche(c, onEnregistre: (m) => setState(() => cc = {...cc, ...m}))],
        const SizedBox(height: 12),
        Row(children: [
          _petit('Envoyer la création de compte', _envoyerCompte, h: 48, taille: 14, plein: true),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [_onglet('Devis', 'devis'), const SizedBox(width: 2), _onglet('Commandes', 'commandes'), const SizedBox(width: 2), _onglet('Factures', 'factures')]),
        ),
        const SizedBox(height: 12),
        _bord(
          lignes.isEmpty
              ? Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('Rien pour le moment.', style: texte(13.5, c: kG)))
              : Column(children: [
                  for (var i = 0; i < lignes.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(border: i == lignes.length - 1 ? null : const Border(bottom: BorderSide(color: Color(0xFFDFE4DB)))),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text.rich(TextSpan(style: texte(13.5), children: [TextSpan(text: '${lignes[i]['num'] ?? ''}', style: texte(13.5, w: FontWeight.w800)), TextSpan(text: ' · ${lignes[i]['date'] ?? ''}')])),
                        Text(_eur(lignes[i]['total'] is num ? lignes[i]['total'] as num : 0), style: texte(13.5)),
                      ]),
                    ),
                ]),
          pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        ),
        if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(msg, style: texte(13, w: FontWeight.w700))),
      ]),
    );
  }
}
