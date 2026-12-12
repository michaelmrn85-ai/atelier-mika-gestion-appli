import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'alerte.dart';
import 'ecrans.dart' show MailEcrire;
import 'produits_v2.dart';
import 'factures.dart';

/// Écrans ajoutés avec la charte 2027 (maquette validée le 11/12/2026) : Formulaires et avis, Produits, Promos, Compta.
/// Mêmes données que la Gestion web.

Map _m(dynamic v) => v is Map ? v : {};
String _t(dynamic v) => v == null ? '' : '$v'.trim();
List _l(dynamic v) => v is List ? v : const [];

String _jourCourt(dynamic iso) {
  final d = DateTime.tryParse(_t(iso))?.toLocal();
  if (d == null) return '';
  final n = DateTime.now();
  if (d.year == n.year && d.month == n.month && d.day == n.day) return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  const m = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  return '${d.day} ${m[d.month - 1]}';
}

Widget _vide(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 30), child: Center(child: Text(t, style: texte(14, c: kG))));
Widget _erreur(String? e) => e == null || e.isEmpty ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(e, style: texte(13, c: const Color(0xFFA01010), w: FontWeight.w700)));
const _chargement = Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(color: kN)));

Widget _etoiles(int n, {double t = 15}) => Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 1; i <= 5; i++) Icon(i <= n ? Icons.star_rounded : Icons.star_outline_rounded, size: t, color: i <= n ? kN : const Color(0xFFC9D2C4))]);

// ════════════════════════════════════════════════════ FORMULAIRES ET AVIS
class FormulairesAvis extends StatefulWidget {
  const FormulairesAvis({super.key});
  @override
  State<FormulairesAvis> createState() => _FormulairesAvisState();
}

class _FormulairesAvisState extends State<FormulairesAvis> {
  int vue = 0; // 0 à traiter · 1 demandes · 2 avis · 3 traités · 4 Père Noël
  List msgs = [], avis = [], lettres = [];
  dynamic moyenne;
  bool charge = false;
  String? err;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final a = await Api.get('/api/messages'), b = await Api.get('/caisse/api/avis-clients'), pn = await Api.get('/api/pere-noel');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (a.ok && a.json is List) msgs = (a.json as List).reversed.toList();
      if (b.ok && b.json is Map) {
        avis = _l(b.json['avis']).reversed.toList();
        moyenne = b.json['moyenne'];
      }
      if (pn.ok && pn.json is Map) lettres = _l(pn.json['listes']);
      err = a.ok ? (b.ok ? null : b.erreur) : a.erreur;
    });
  }

  Future<void> _post(String u, Map<String, dynamic> c) async {
    final r = await Api.post(u, c);
    if (!mounted) return;
    if (!r.ok) message(context, r.erreur);
    _charger();
  }

  Future<void> _ouvrirLettre(Map l) async {
    final b = await Api.octets('/api/pere-noel/${Uri.encodeComponent(_t(l['id']))}/fichier');
    if (!mounted) return;
    if (b == null) return message(context, 'Impossible d’ouvrir la lettre.');
    final e = await Api.ouvrirOctets(b, 'lettre-${_t(l['prenom'])}.${_t(l['ext'])}');
    if (e != null && mounted) message(context, e);
  }

  Future<void> _supprLettre(Map l) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: Text('Supprimer la lettre de ${_t(l['prenom'])} ?', style: titre(17)), content: const Text('Elle sera effacée définitivement.'), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
            ]));
    if (ok != true) return;
    final r = await Api.supprimer('/api/pere-noel/${Uri.encodeComponent(_t(l['id']))}');
    if (!mounted) return;
    if (!r.ok) message(context, r.erreur);
    _charger();
  }

  Widget _lettre(dynamic x) {
    final l = _m(x);
    final t = num27(l['taille']).toDouble();
    final taille = t > 1048576 ? '${(t / 1048576).toStringAsFixed(1).replaceAll('.', ',')} Mo' : '${(t / 1024).ceil()} Ko';
    return carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(_t(l['prenom']), style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
        pill27('${_t(l['ext']).toUpperCase()} · $taille', 'g'),
      ]),
      const SizedBox(height: 2),
      Text([_jourCourt(l['date']), _t(l['contact'])].where((e) => e.isNotEmpty).join(' · '), style: texte(11.5, c: kG, w: FontWeight.w600)),
      const SizedBox(height: 9),
      Wrap(spacing: 8, runSpacing: 6, children: [
        bt27('Ouvrir la lettre', () => _ouvrirLettre(l), vert: true),
        bt27('Supprimer', () => _supprLettre(l)),
      ]),
    ]));
  }

  bool _nouveau(dynamic m) => _t(_m(m)['statut']).isEmpty || _m(m)['statut'] == 'nouveau';

  Widget _demande(dynamic x) {
    final d = _m(x);
    final devis = d['sujet'] == 'devis';
    return carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        if (_nouveau(d)) Container(width: 8, height: 8, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2))),
        Expanded(child: Text(_t(d['nom']).isEmpty ? 'Client' : _t(d['nom']), style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
        pill27(_t(d['sujetLibelle']).isEmpty ? 'Contact' : _t(d['sujetLibelle']), devis ? 'n' : 'g'),
      ]),
      const SizedBox(height: 2),
      Text([_jourCourt(d['date']), _t(d['typeClient']) == 'particulier' ? '' : _t(d['typeClient']), _t(d['email']), _t(d['telephone'])].where((e) => e.isNotEmpty).join(' · '), style: texte(11.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 6),
      Text(_t(d['message']), style: texte(12.5, c: const Color(0xFF4A4F4A)), maxLines: 4, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 9),
      Wrap(spacing: 8, runSpacing: 6, children: [
        if (devis) bt27('Faire le devis', () => Alertes.onglet.value = 10, vert: true),
        if (_t(d['email']).isNotEmpty) bt27('Répondre', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MailEcrire(a: _t(d['email']), sujet: 'Atelier Mika — ${_t(d['sujetLibelle']).isEmpty ? 'votre message' : _t(d['sujetLibelle'])}')))),
        if (_nouveau(d)) bt27('Traité', () => _post('/api/messages/${Uri.encodeComponent(_t(d['id']))}/statut', {'statut': 'traite'})),
      ]),
    ]));
  }

  Widget _avis(dynamic x) {
    final a = _m(x);
    final st = _t(a['statut']);
    return carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(_t(a['nom']).isEmpty ? 'Client' : _t(a['nom']), style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
        pill27(st == 'publie' ? 'Publié' : st == 'masque' ? 'Masqué' : 'À valider', st == 'publie' ? 'v' : st == 'masque' ? 'g' : 'o'),
      ]),
      const SizedBox(height: 4),
      Row(children: [_etoiles(num27(a['note']).round()), const SizedBox(width: 8), Text(_jourCourt(a['creeLe']), style: texte(11.5, c: kG, w: FontWeight.w600))]),
      if (_t(a['commentaire']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('« ${_t(a['commentaire'])} »', style: texte(12.5, c: const Color(0xFF4A4F4A)))),
      const SizedBox(height: 9),
      Wrap(spacing: 8, runSpacing: 6, children: [
        if (st != 'publie') bt27('Publier', () => _post('/caisse/api/avis-clients/${Uri.encodeComponent(_t(a['id']))}/statut', {'statut': 'publie'}), vert: true),
        bt27('Répondre', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MailEcrire(sujet: 'Merci pour votre avis sur Atelier Mika')))),
        if (st != 'masque') bt27('Masquer', () => _post('/caisse/api/avis-clients/${Uri.encodeComponent(_t(a['id']))}/statut', {'statut': 'masque'})),
      ]),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final nD = msgs.where(_nouveau).length, nA = avis.where((a) => _m(a)['statut'] == 'a_valider').length;
    final moy = moyenne == null ? '' : ' · ${_t(moyenne).replaceAll('.', ',')}/5';
    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Formulaires et avis', sous: '$nD demande${nD > 1 ? 's' : ''} · ${avis.length} avis · ${lettres.length} lettre${lettres.length > 1 ? 's' : ''}$moy'),
      body: RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
          Onglets27(const ['À traiter', 'Demandes', 'Avis', 'Traités', 'Père Noël'], vue, (i) => setState(() => vue = i), nombres: [nD + nA, nD, nA, 0, lettres.length]),
          const SizedBox(height: 10),
          _erreur(err),
          if (!charge) _chargement,
          if (charge && vue == 0) ...[
            if (nD + nA == 0) _vide('Rien à traiter.'),
            for (final m in msgs.where(_nouveau)) _demande(m),
            for (final a in avis.where((a) => _m(a)['statut'] == 'a_valider')) _avis(a),
          ],
          if (charge && vue == 1) ...[if (msgs.isEmpty) _vide('Aucune demande reçue.'), for (final m in msgs) _demande(m)],
          if (charge && vue == 2) ...[if (avis.isEmpty) _vide('Aucun avis pour le moment.'), for (final a in avis) _avis(a)],
          if (charge && vue == 3) ...[
            if (msgs.where((m) => !_nouveau(m)).isEmpty && avis.where((a) => _m(a)['statut'] != 'a_valider').isEmpty) _vide('Rien de traité pour le moment.'),
            for (final m in msgs.where((m) => !_nouveau(m))) _demande(m),
            for (final a in avis.where((a) => _m(a)['statut'] != 'a_valider')) _avis(a),
          ],
          if (charge && vue == 4) ...[if (lettres.isEmpty) _vide('Aucune lettre au Père Noël pour le moment.'), for (final l in lettres) _lettre(l)],
        ]),
      ),
    );
  }
}

// ════════════════════════════════════════════════════ PROMOS
class PromosEcran extends StatefulWidget {
  const PromosEcran({super.key});
  @override
  State<PromosEcran> createState() => _PromosState();
}

class _PromosState extends State<PromosEcran> {
  int vue = 0; // en cours · programmées · terminées
  List promos = [];
  bool charge = false;
  String? err;
  static const _st = ['en_cours', 'programmee', 'terminee'];
  static const _fam = {'impression': 'Impression', 'grammage': 'Papiers', 'support': 'Supports de com’', 'ephemere': 'Éphémère', 'traceur': 'Traceur'};

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/api/promos-v2/admin');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r.ok && r.json is Map) {
        promos = _l(r.json['promos']);
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  Future<void> _arreter(Map p) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: Text('Arrêter « ${_t(p['nom'])} » ?', style: titre(17)), content: const Text('Le prix normal revient tout de suite sur le site et l’appli.'), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Arrêter')),
            ]));
    if (ok != true) return;
    final r = await Api.post('/api/promos-v2/admin/${Uri.encodeComponent(_t(p['id']))}/arreter', {});
    if (!mounted) return;
    if (!r.ok) message(context, r.erreur);
    _charger();
  }

  String _date(dynamic v) {
    final s = _t(v);
    if (s.length < 16) return s;
    return '${s.substring(8, 10)}/${s.substring(5, 7)} ${s.substring(11, 13)}h${s.substring(14, 16)}';
  }

  Widget _promo(Map p) {
    final st = _t(p['statut']);
    final pct = p['mode'] == 'fixe' ? eur27(num27(p['valeur'])) : '-${_t(p['valeur']).replaceAll('.', ',')} %';
    final cible = p['cible'] == 'famille' ? 'Famille ${_fam[_t(p['famille'])] ?? _t(p['famille'])}' : '${_l(p['refs']).length} article${_l(p['refs']).length > 1 ? 's' : ''}';
    final d0 = DateTime.tryParse(_t(p['debut'])), d1 = DateTime.tryParse(_t(p['fin']));
    var av = 0.0;
    if (d0 != null && d1 != null && d1.isAfter(d0)) av = (DateTime.now().difference(d0).inMinutes / d1.difference(d0).inMinutes).clamp(0.0, 1.0).toDouble();
    if (st == 'terminee') av = 1;
    if (st == 'programmee') av = 0;
    return carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(_t(p['nom']), style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
        Switch(
          value: st == 'en_cours',
          activeColor: kN,
          activeTrackColor: kV,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          onChanged: st == 'en_cours' ? (_) => _arreter(p) : null,
        ),
      ]),
      Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(8), border: Border.all(color: kV, width: 1.5)),
          child: Text('${_t(p['id'])} · $pct', style: titre(11.5)),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(cible, style: texte(12, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: Container(height: 6, color: const Color(0xFFEEF1EA), child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: av, child: Container(color: kV))),
      ),
      const SizedBox(height: 4),
      Row(children: [
        Text('Du ${_date(p['debut'])}', style: texte(11, c: kG, w: FontWeight.w600)),
        const Spacer(),
        Text('au ${_date(p['fin'])}', style: texte(11, c: kG, w: FontWeight.w600)),
      ]),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final n = [for (final s in _st) promos.where((p) => _m(p)['statut'] == s).length];
    final l = promos.where((p) => _m(p)['statut'] == _st[vue]).toList();
    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Promos', sous: '${n[0]} en cours · ${n[1]} programmée${n[1] > 1 ? 's' : ''}'),
      body: RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
          Onglets27(const ['En cours', 'Programmées', 'Terminées'], vue, (i) => setState(() => vue = i), nombres: [n[0], n[1], 0]),
          const SizedBox(height: 10),
          _erreur(err),
          if (!charge) _chargement,
          if (charge && l.isEmpty) _vide(vue == 0 ? 'Aucune promo en cours.' : vue == 1 ? 'Aucune promo programmée.' : 'Aucune promo terminée.'),
          for (final p in l) _promo(_m(p)),
          Container(
            padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
            decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(14), border: Border.all(color: kV, width: 1.5)),
            child: Row(children: [
              const Icon(Icons.info_outline, size: 18, color: kN),
              const SizedBox(width: 8),
              Expanded(child: Text('Une seule réduction par commande : le site applique la meilleure. Les promos se créent dans la Gestion web.', style: texte(12, w: FontWeight.w600))),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ════════════════════════════════════════════════════ COMPTA
class ComptaEcran extends StatefulWidget {
  const ComptaEcran({super.key});
  @override
  State<ComptaEcran> createState() => _ComptaState();
}

class _ComptaState extends State<ComptaEcran> {
  Map mois = {}, trim = {};
  int vueC = 0;
  bool charge = false;
  String? err;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  static String _d(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Mêmes chiffres que la Comptabilité de la Gestion web : /api/documents-v2/declarations (factures et encaissements de la Gestion 2027)
  Future<void> _charger() async {
    final n = DateTime.now();
    final tq = ((n.month - 1) ~/ 3) * 3 + 1;
    final r = await Future.wait([
      Api.get('/api/documents-v2/declarations?debut=${_d(DateTime(n.year, n.month, 1))}&fin=${_d(DateTime(n.year, n.month + 1, 0))}'),
      Api.get('/api/documents-v2/declarations?debut=${_d(DateTime(n.year, tq, 1))}&fin=${_d(DateTime(n.year, tq + 3, 0))}'),
    ]);
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r[0].ok && r[1].ok && r[0].json is Map && r[1].json is Map) {
        mois = r[0].json as Map;
        trim = r[1].json as Map;
        err = null;
      } else {
        mois = {};
        trim = {};
        err = r[0].ok ? r[1].erreur : r[0].erreur;
      }
    });
  }

  Widget _lig(String l, String v, {bool gras = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Expanded(child: Text(l, style: texte(13, w: gras ? FontWeight.w800 : FontWeight.w500))), Text(v, style: texte(13, w: gras ? FontWeight.w800 : FontWeight.w700))]),
      );

  static const _moyens = {'cb': 'CB', 'especes': 'Espèces', 'virement': 'Virement', 'cheque': 'Chèque', 'chorus': 'Chorus Pro', 'autre': 'Autre'};
  static const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

  Widget _kpi(String v, String l) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBord, width: 1.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v, style: titre(21), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(l, style: texte(11.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      );

  Widget _cell(String t, {bool tete = false, bool droite = false, bool gras = false}) => Expanded(
        flex: droite ? 2 : 3,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(t, textAlign: droite ? TextAlign.right : TextAlign.left, style: tete ? titre(12.5, c: Colors.white) : texte(13, w: gras ? FontWeight.w800 : FontWeight.w500)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final u = mois['urssaf'] is Map ? mois['urssaf'] as Map : const {};
    final ttc = num27(u['totalTTC']);
    final tvaM = mois['tva'] is Map ? mois['tva'] as Map : const {};
    final tva = num27(tvaM['collectee']);
    final tT = trim['tva'] is Map ? trim['tva'] as Map : const {};
    final tvaT = num27(tT['collectee']), achatsT = num27(tT['deductible']), solde = num27(tT['solde']);
    final lignes = (mois['lignes'] is List ? mois['lignes'] as List : const []).whereType<Map>().where((x) => num27(x['ttc']) != 0).toList();
    final achats = (mois['achats'] is List ? mois['achats'] as List : const []).whereType<Map>().toList();
    final trimN = ['1ᵉʳ', '2ᵉ', '3ᵉ', '4ᵉ'][(n.month - 1) ~/ 3];
    final moisNom = _mois[n.month - 1];

    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Comptabilité', sous: '${moisNom[0].toUpperCase()}${moisNom.substring(1)} ${n.year}'),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 0), child: Onglets27(const ['Synthèse', 'Factures', 'Achats', 'Déclarations'], vueC, (i) => setState(() => vueC = i))),
        Expanded(child: vueC == 1 ? const Factures(integre: true) : RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
          _erreur(err),
          if (!charge) _chargement,
          if (charge && err == null && vueC == 2) ...[
            titre27('Achats de $moisNom'),
            carte27(
              achats.isEmpty
                  ? Text('Aucun achat saisi ce mois-ci. Les achats se saisissent dans la Comptabilité de la Gestion web.', style: texte(13, c: kG))
                  : Column(children: [
                      for (final x in achats)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(children: [
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(_t(x['tiers']).isEmpty ? 'Achat' : _t(x['tiers']), style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                              Text('${_jourCourt(x['date'])}${_t(x['piece']).isEmpty ? '' : ' · ${_t(x['piece'])}'} · TVA ${eur27(num27(x['tva']))}', style: texte(12, c: kG)),
                            ])),
                            Text(eur27(num27(x['ttc'])), style: texte(13, w: FontWeight.w800)),
                          ]),
                        ),
                    ]),
            ),
          ],
          if (charge && err == null && vueC == 3) ...[
            titre27('Déclaration URSSAF · $moisNom'),
            carte27(Column(children: [
              _lig('Biens (HT)', eur27(num27(u['biensHT']))),
              _lig('Services (HT)', eur27(num27(u['servicesHT']))),
              _lig('Total HT', eur27(num27(u['totalHT'])), gras: true),
              _lig('Total TTC encaissé', eur27(num27(u['totalTTC'])), gras: true),
            ])),
            titre27('TVA · $moisNom'),
            carte27(Column(children: [
              _lig('TVA collectée sur les biens', eur27(num27(tvaM['collecteeBiens']))),
              _lig('TVA collectée sur les services', eur27(num27(tvaM['collecteeServices']))),
              _lig('TVA déductible (achats)', eur27(num27(tvaM['deductible']))),
              _lig('Solde à reverser', eur27(num27(tvaM['solde'])), gras: true),
            ])),
            Text('Même calcul que la Comptabilité de la Gestion web. Les taux et l’archive se règlent sur la Gestion web.', style: texte(11.5, c: kG)),
          ],
          if (charge && err == null && vueC == 0) ...[
            Row(children: [
              Expanded(child: _kpi(eur27(ttc), 'Ventes TTC · $moisNom')),
              const SizedBox(width: 8),
              Expanded(child: _kpi(eur27(tva), 'TVA collectée')),
            ]),
            const SizedBox(height: 10),
            titre27('Encaissements de $moisNom'),
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBord, width: 1.5)),
              child: Column(children: [
                Container(color: kN, child: Row(children: [_cell('Pièce', tete: true), _cell('Montant TTC', tete: true, droite: true)])),
                if (lignes.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text('Aucun encaissement ce mois-ci.', style: texte(13, c: kG))),
                for (final l in lignes)
                  Container(
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EA)))),
                    child: Row(children: [_cell('${_t(l['ref'])} · ${_t(l['client'])}'), _cell(eur27(num27(l['ttc'])), droite: true)]),
                  ),
                Container(color: kD, child: Row(children: [_cell('Total', gras: true), _cell(eur27(ttc), droite: true, gras: true)])),
              ]),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
              decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(16), border: Border.all(color: kV, width: 1.5)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('TVA du $trimN trimestre', style: titre(15)),
                const SizedBox(height: 6),
                Row(children: [Expanded(child: Text('TVA collectée', style: texte(13))), Text(eur27(tvaT), style: texte(13, w: FontWeight.w700))]),
                Row(children: [Expanded(child: Text('TVA déductible (achats saisis)', style: texte(13))), Text(eur27(achatsT), style: texte(13, w: FontWeight.w700))]),
                const Divider(color: kV, height: 14),
                Row(children: [Expanded(child: Text('À reverser (estimation)', style: texte(13.5, w: FontWeight.w800))), Text(eur27(solde), style: titre(15))]),
                const SizedBox(height: 4),
                Text('Déclaration trimestrielle : le détail et l’archive sont dans la Comptabilité de la Gestion web.', style: texte(11.5, c: kG)),
              ]),
            ),
          ],
        ]),
      )),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════ PRODUITS
class ProduitsEcran extends StatefulWidget {
  const ProduitsEcran({super.key});
  @override
  State<ProduitsEcran> createState() => _ProduitsState();
}

class _ProduitsState extends State<ProduitsEcran> {
  List produits = [];
  bool charge = false, chercher = false;
  String? err;
  String q = '';
  int vue = 0;
  static const _vues = [
    ('Tous', <String>[]),
    ('Impression', ['impression', 'grammage', 'photo', 'livre', 'livret', 'depliant', 'catalogue']),
    ('Supports', ['support', 'bache']),
    ('Traceur', ['traceur']),
    ('Éphémère', ['ephemere']),
  ];
  static const _ic = {
    'impression': Icons.print_outlined,
    'grammage': Icons.layers_outlined,
    'photo': Icons.photo_outlined,
    'livre': Icons.menu_book_outlined,
    'livret': Icons.auto_stories_outlined,
    'depliant': Icons.view_week_outlined,
    'catalogue': Icons.import_contacts_outlined,
    'support': Icons.style_outlined,
    'bache': Icons.flag_outlined,
    'traceur': Icons.straighten,
    'ephemere': Icons.card_giftcard_outlined,
  };

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/api/produits-v2/admin');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r.ok && r.json is Map) {
        produits = _l(r.json['produits']).where((p) => _m(p)['retire'] != true).toList();
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  Future<void> _activer(Map p, bool v) async {
    setState(() => p['actif'] = v);
    final r = await Api.put('/api/produits-v2/admin/${Uri.encodeComponent(_t(p['ref']))}', {'actif': v});
    if (!mounted) return;
    if (!r.ok) {
      message(context, r.erreur);
      _charger();
    }
  }

  Future<void> _prix(Map p) async {
    final c = TextEditingController(text: num27(p['ttc']) > 0 ? num27(p['ttc']).toStringAsFixed(2).replaceAll('.', ',') : '');
    final v = await showDialog<String>(
        context: context,
        builder: (x) => AlertDialog(
              title: Text(_t(p['nom']), style: titre(17)),
              content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_t(p['ref'])} · prix de vente TTC', style: texte(12.5, c: kG)),
                TextField(controller: c, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(suffixText: '€ TTC')),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(x), child: const Text('Annuler')),
                TextButton(onPressed: () => Navigator.pop(x, c.text), child: const Text('Enregistrer')),
              ],
            ));
    if (v == null || v.trim().isEmpty) return;
    final r = await Api.put('/api/produits-v2/admin/${Uri.encodeComponent(_t(p['ref']))}', {'ttc': v.trim().replaceAll(',', '.')});
    if (!mounted) return;
    message(context, r.ok ? 'Prix enregistré : le site et l’appli l’affichent tout de suite.' : r.erreur);
    _charger();
  }

  Widget _ligne(Map p, bool derniere) {
    final ttc = num27(p['ttc']), pa = p['pa'] == null ? null : num27(p['pa']), marge = p['marge'];
    final fixe = ['livret', 'depliant', 'catalogue'].contains(p['famille']);
    final info = [
      _t(p['ref']),
      if (marge != null) 'marge ${_t(marge).replaceAll('.', ',')} %' else if (pa != null && pa > 0 && ttc > 0) 'marge ${(((ttc / 1.2) - pa) / (ttc / 1.2) * 100).round()} %',
      if (p['stock'] != null) 'stock ${_t(p['stock'])}',
    ].join(' · ');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: fixe ? null : () => _prix(p),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(border: derniere ? null : const Border(bottom: BorderSide(color: Color(0xFFEEF1EA)))),
        child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(12)), child: Icon(_ic[_t(p['famille'])] ?? Icons.sell_outlined, size: 21, color: kV)),
          const SizedBox(width: 10),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_t(p['nom']), style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(info, style: texte(11.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          const SizedBox(width: 6),
          Text(ttc > 0 ? '${fixe ? 'dès ' : ''}${eur27(ttc)}' : '—', style: titre(14)),
          Transform.scale(
            scale: 0.8,
            child: Switch(value: p['actif'] != false, activeColor: kN, activeTrackColor: kV, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, onChanged: (v) => _activer(p, v)),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = q.trim().toLowerCase();
    final fams = _vues[vue].$2;
    final l = produits.map(_m).where((p) => (fams.isEmpty || fams.contains(p['famille'])) && (k.isEmpty || '${p['nom']} ${p['ref']}'.toLowerCase().contains(k))).toList();
    final actifs = produits.where((p) => _m(p)['actif'] != false).length;
    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Produits', sous: '${produits.length} produits · $actifs actifs', actions: [
        BoutonRond(Icons.tune, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProduitsV2()))),
      ]),
      body: RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.search, color: Color(0xFF8A9284), size: 19),
              const SizedBox(width: 8),
              Expanded(child: TextField(onChanged: (v) => setState(() => q = v), style: texte(13.5), decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: 'Nom ou référence', hintStyle: texte(13.5, c: const Color(0xFF8A9284), w: FontWeight.w500)))),
            ]),
          ),
          const SizedBox(height: 10),
          Onglets27([for (final v in _vues) v.$1], vue, (i) => setState(() => vue = i)),
          const SizedBox(height: 10),
          _erreur(err),
          if (!charge) _chargement,
          if (charge && l.isEmpty) _vide('Aucun produit.'),
          if (l.isNotEmpty)
            carte27(Column(children: [for (var i = 0; i < l.length; i++) _ligne(l[i], i == l.length - 1)]), pad: const EdgeInsets.fromLTRB(12, 2, 4, 2)),
          Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 0), child: Text('Toucher un produit pour changer son prix TTC. L’interrupteur l’active ou le retire du site et de l’appli.', style: texte(11.5, c: kG))),
        ]),
      ),
    );
  }
}
