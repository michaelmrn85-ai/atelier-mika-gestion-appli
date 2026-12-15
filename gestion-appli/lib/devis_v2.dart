import 'dart:async';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'chorus_gestion.dart';
import 'api.dart';

/// Devis et encaissement (maquette validée) : tout vient du serveur, comme la Gestion web (documents-v2, clients-v2, produits-v2).
/// Aucune copie gardée : si le serveur ne répond pas, rien ne s'affiche.
/// Trois onglets : Devis ; Encaisser (le client paie maintenant : facture payée) ; À encaisser (facture faite, paiement plus tard).

const _bord = Color(0xFFD5DBD0);
const _moyens = [
  ['carte', 'Carte'],
  ['especes', 'Espèces'],
  ['cheque', 'Chèque'],
  ['virement', 'Virement'],
];

String _t(dynamic v) => v == null ? '' : '$v';
Map _m(dynamic v) => v is Map ? v : const {};
List _l(dynamic v) => v is List ? v : const [];

String _date(dynamic d) {
  final t = DateTime.tryParse(_t(d))?.toLocal();
  return t == null ? '' : '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';
}

Widget _carte(Widget c, {EdgeInsets pad = const EdgeInsets.fromLTRB(14, 13, 14, 13), VoidCallback? onTap}) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: pad,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kT, width: 1.5)),
        child: c,
      ),
    );

Widget _lab(String t) => Padding(
    padding: const EdgeInsets.only(top: 2, bottom: 6),
    child: Text(t.toUpperCase(), style: texte(11, c: kG, w: FontWeight.w700)));

Widget _btn(String t, VoidCallback? onTap, {bool plein = true}) => GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.45 : 1,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: plein ? kV : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: plein ? kV : kN, width: 1.5)),
          child: Text(t, style: texte(15, w: FontWeight.w700)),
        ),
      ),
    );

Widget _ligneTotal(String a, String b, {bool fort = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(a, style: texte(14, c: const Color(0xFF3A3F3A), w: fort ? FontWeight.w800 : FontWeight.w400)),
      Text(b, style: texte(14, w: FontWeight.w800)),
    ]));

Widget _pastille(String t, String k) {
  const c = {
    'v': [Color(0xFFE4F7D0), Color(0xFF2E6B00)],
    'j': [Color(0xFFFEF3C7), Color(0xFF92400E)],
    'g': [Color(0xFFE9EDE5), Color(0xFF3A3F3A)],
    'r': [Color(0xFFFEE2E2), Color(0xFF991B1B)],
  };
  final x = c[k]!;
  return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: x[0], borderRadius: BorderRadius.circular(99)),
      child: Text(t, style: texte(11.5, c: x[1], w: FontWeight.w700)));
}

/// Ce que le client doit : total des lignes moins la remise, TTC ; HT = TTC / 1,2
class _Panier {
  List<Map<String, dynamic>> lignes = [];
  Map? client;
  double remise = 0;
  double acomptePct = 0;

  double get brut => lignes.fold(0.0, (s, l) => s + num27(l['prix']) * num27(l['qte']));
  double get ttc {
    final v = brut - remise;
    return ((v < 0 ? 0 : v) * 100).roundToDouble() / 100;
  }

  double get ht => (ttc / 1.2 * 100).roundToDouble() / 100;
  double get tva => ((ttc - ht) * 100).roundToDouble() / 100;

  Map<String, dynamic> corps() => {
        'lignes': [
          for (final l in lignes) {'ref': _t(l['ref']), 'nom': _t(l['nom']), 'qte': num27(l['qte']), 'prix': num27(l['prix'])}
        ],
        'client': client == null
            ? {}
            : {
                'numero': _t(client!['numero']),
                'nom': _t(client!['nom']),
                'prenom': _t(client!['prenom']),
                'type': _t(client!['type']),
                'email': _t(client!['email']),
                'telephone': _t(client!['telephone']),
              },
        'remise': remise > 0 ? {'type': 'eur', 'valeur': remise} : {'type': 'aucune', 'valeur': 0},
      };
}

String _nomClient(Map? c) {
  if (c == null) return 'Client de passage';
  final n = [_t(c['prenom']), _t(c['nom'])].where((x) => x.isNotEmpty).join(' ');
  return n.isEmpty ? _t(c['numero']) : n;
}

// ───────────────────────── Écran principal : liste et onglets ─────────────────────────

class DevisV2 extends StatefulWidget {
  const DevisV2({super.key});
  @override
  State<DevisV2> createState() => _DevisV2State();
}

class _DevisV2State extends State<DevisV2> {
  String onglet = 'devis', q = '';
  List<Map> docs = [];
  bool charge = false;
  String? err;
  Timer? t;

  @override
  void initState() {
    super.initState();
    _charger();
    t = Timer.periodic(const Duration(seconds: 30), (_) => _charger());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    final r = await Api.get('/api/documents-v2');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r.ok && r.json is Map && r.json['documents'] is List) {
        docs = [for (final x in r.json['documents'] as List) if (x is Map) x];
        err = null;
      } else {
        docs = [];
        err = r.erreur;
      }
    });
  }

  Map _tot(Map d) => _m(d['totaux']);
  String _client(Map d) => _t(_m(d['client'])['nom']).isEmpty ? 'Client de passage' : _t(_m(d['client'])['nom']);

  Widget _onglet(String titre, String k) {
    final on = onglet == k;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => onglet = k),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(99)),
          child: Text(titre, style: texte(13.5, c: on ? Colors.white : kG, w: FontWeight.w700)),
        ),
      ),
    );
  }

  Widget _recherche() => Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(22)),
        child: Row(children: [
          Expanded(child: TextField(onChanged: (v) => setState(() => q = v), decoration: const InputDecoration(border: InputBorder.none, hintText: 'Chercher un client ou un N°'))),
        ]),
      );

  bool _filtre(Map d) {
    final k = q.trim().toLowerCase();
    return k.isEmpty || '${_t(d['ref'])} ${_client(d)}'.toLowerCase().contains(k);
  }

  Widget _ligneDoc(Map d, Widget pastille, String sous, {VoidCallback? onTap, String? montant}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _carte(
            Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_t(d['ref'])} · ${_client(d)}', style: titre(14.5), overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(sous, style: texte(12.5, c: kG)),
              ])),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(montant ?? euros(num27(_tot(d)['ttc'])), style: texte(14.5, w: FontWeight.w800)),
                const SizedBox(height: 5),
                pastille,
              ]),
            ]),
            onTap: onTap),
      );

  Future<void> _pdf(Map d) async {
    final e = await Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent(_t(d['id']))}/pdf', _t(d['ref']));
    if (e != null && mounted) message(context, e);
  }

  List<Widget> _devis() {
    final l = docs.where((d) => d['type'] == 'devis' && _filtre(d)).toList();
    return [
      _recherche(),
      const SizedBox(height: 12),
      for (final d in l)
        () {
          final exp = d['statut'] != 'valide' && d['statut'] != 'refuse' && _t(d['valableJusqu']).isNotEmpty && (DateTime.tryParse(_t(d['valableJusqu']))?.isBefore(DateTime.now()) ?? false);
          final txt = d['statut'] == 'valide' ? 'Validé' : d['statut'] == 'refuse' ? 'Refusé' : exp ? 'Expiré' : 'En attente';
          final k = d['statut'] == 'valide' ? 'v' : d['statut'] == 'refuse' ? 'r' : exp ? 'g' : 'j';
          final canal = _t(d['canal']);
          final envoi = canal == 'mail_appli' ? 'envoyé par mail et appli' : canal == 'mail' ? 'envoyé par mail' : canal == 'appli' ? 'envoyé dans l’appli' : 'pas encore envoyé';
          return _ligneDoc(d, _pastille(txt, k), '${_date(d['date'])} · ${d['statut'] == 'valide' ? 'validé par le client' : envoi}', onTap: () => _pdf(d));
        }(),
      if (charge && l.isEmpty && err == null) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text('Aucun devis.', style: texte(14, c: kG)))),
    ];
  }

  List<Widget> _encaisser() {
    final l = docs.where((d) => d['type'] == 'facture' && d['statut'] == 'confirmee' && _filtre(d)).take(40).toList();
    return [
      _lab('Ventes encaissées'),
      for (final d in l) _ligneDoc(d, _pastille('Payée', 'v'), '${_date(d['date'])} · facture payée', onTap: () => _pdf(d)),
      if (charge && l.isEmpty && err == null) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text('Aucune vente encaissée.', style: texte(14, c: kG)))),
    ];
  }

  List<Widget> _aEncaisser() {
    final tous = docs.where((d) => d['type'] == 'facture' && d['statut'] != 'confirmee').toList();
    final reste = tous.fold<double>(0, (s, d) => s + num27(_tot(d)['reste']));
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Reste à encaisser', style: texte(13, c: const Color(0xFFAAB3A6))),
          Text(euros(reste), style: titre(30, c: kV)),
          Text('${tous.length} facture${tous.length > 1 ? 's' : ''} en attente de paiement', style: texte(13, c: const Color(0xFFCFD6CB))),
        ]),
      ),
      const SizedBox(height: 12),
      for (final d in tous.where(_filtre))
        if (d['chorus'] is Map)
          _ligneDoc(d, _pastille(etatChorus(d).$1, const {'o': 'j', 'r': 'r', 'v': 'v', 'n': 'g'}[etatChorus(d).$2]!), '${_date(d['date'])} · via Chorus Pro',
              montant: euros(num27(_tot(d)['reste'])), onTap: () async {
            if (await voletChorus(context, d, euros(num27(_tot(d)['reste'])))) _charger();
          })
        else
        _ligneDoc(d, _l(d['paiements']).isEmpty ? _pastille('À encaisser', 'j') : _pastille('Acompte reçu', 'v'),
            _l(d['paiements']).isEmpty ? 'Facture du ${_date(d['date'])} · paiement plus tard' : 'Acompte versé · reste à payer',
            montant: euros(num27(_tot(d)['reste'])), onTap: () => _encaisserFacture(d)),
      if (charge && tous.isEmpty && err == null) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text('Rien à encaisser.', style: texte(14, c: kG)))),
    ];
  }

  Future<void> _encaisserFacture(Map d) async {
    final reste = num27(_tot(d)['reste']);
    final montant = TextEditingController(text: reste.toStringAsFixed(2).replaceAll('.', ','));
    String moyen = 'carte';
    final ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (x) => StatefulBuilder(
            builder: (x, setS) => Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(x).viewInsets.bottom),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${_t(d['ref'])} · ${_client(d)}', style: titre(16)),
                  Text('Reste à encaisser : ${euros(reste)}', style: texte(13, c: kG)),
                  const SizedBox(height: 12),
                  _lab('Moyen de paiement'),
                  GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 3.4,
                      children: [for (final m in _moyens) _moyenCase(m[1], moyen == m[0], () => setS(() => moyen = m[0]))]),
                  const SizedBox(height: 12),
                  _lab('Montant (acompte possible)'),
                  TextField(controller: montant, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(suffixText: '€', border: OutlineInputBorder())),
                  const SizedBox(height: 14),
                  _btn('Encaisser', () => Navigator.pop(x, true)),
                ]))));
    if (ok != true || !mounted) return;
    final r = await Api.post('/api/documents-v2/${Uri.encodeComponent(_t(d['id']))}/encaisser', {'moyen': moyen, 'montant': num27(montant.text)});
    if (!mounted) return;
    message(context, r.ok ? 'Encaissé.' : r.erreur);
    _charger();
  }

  Future<void> _nouveau(String mode) async {
    final fait = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditeurDevis(mode: mode)));
    if (fait == true) _charger();
  }

  @override
  Widget build(BuildContext context) {
    final corps = onglet == 'devis' ? _devis() : onglet == 'enc' ? _encaisser() : _aEncaisser();
    final bouton = onglet == 'devis'
        ? _btn('+ Nouveau devis', () => _nouveau('devis'))
        : onglet == 'enc'
            ? _btn('+ Encaisser une vente', () => _nouveau('enc'))
            : _btn('+ Facture à encaisser plus tard', () => _nouveau('fac'));
    return Scaffold(
      backgroundColor: kFond,
      appBar: BarreHaut('Devis et encaissement'),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(99)),
            child: Row(children: [_onglet('Devis', 'devis'), _onglet('Encaisser', 'enc'), _onglet('À encaisser', 'aenc')]),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: kN,
            onRefresh: _charger,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
              if (!charge) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: kN))),
              if (err != null) Text(err!, style: texte(14, c: const Color(0xFFDC2626), w: FontWeight.w700)),
              if (err == null) ...corps,
            ]),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kT, width: 1.5))),
          child: bouton,
        ),
      ]),
    );
  }
}

Widget _moyenCase(String t, bool on, VoidCallback f) => GestureDetector(
      onTap: f,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(color: on ? kN : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? kN : _bord, width: 1.5)),
        child: Text(t, style: texte(14.5, c: on ? Colors.white : kN, w: FontWeight.w700)),
      ),
    );

// ───────────────────────── Nouveau devis / nouvelle vente ─────────────────────────

class EditeurDevis extends StatefulWidget {
  /// 'devis' : devis envoyé au client ; 'enc' : le client paie maintenant ; 'fac' : facture à encaisser plus tard
  final String mode;
  const EditeurDevis({super.key, required this.mode});
  @override
  State<EditeurDevis> createState() => _EditeurState();
}

class _EditeurState extends State<EditeurDevis> {
  final p = _Panier();
  final remise = TextEditingController(), acompte = TextEditingController();
  List<Map>? clients;
  List<Map>? produits;
  String? err;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final c = await Api.get('/api/clients-v2/admin');
    final pr = await Api.get('/api/produits-v2/admin');
    if (!mounted) return;
    setState(() {
      if (c.ok && c.json is Map) clients = [for (final x in _l(c.json['clients'])) if (x is Map) x];
      if (pr.ok && pr.json is Map) produits = [for (final x in _l(pr.json['produits'])) if (x is Map && x['retire'] != true) x];
      if (!c.ok || !pr.ok) err = c.ok ? pr.erreur : c.erreur;
    });
  }

  String get _titre => widget.mode == 'devis' ? 'Nouveau devis' : widget.mode == 'enc' ? 'Nouvelle vente' : 'Facture à encaisser';

  Future<void> _choisirClient() async {
    if (clients == null) return;
    String k = '';
    final c = await showModalBottomSheet<Map>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (x) => StatefulBuilder(builder: (x, setS) {
              final l = clients!.where((c) => k.isEmpty || '${_t(c['numero'])} ${_t(c['nom'])} ${_t(c['prenom'])} ${_t(c['email'])}'.toLowerCase().contains(k)).take(40).toList();
              return SizedBox(
                  height: MediaQuery.of(x).size.height * 0.75,
                  child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(x).viewInsets.bottom),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Client', style: titre(17)),
                        const SizedBox(height: 8),
                        TextField(autofocus: true, onChanged: (v) => setS(() => k = v.trim().toLowerCase()), decoration: const InputDecoration(hintText: 'Rechercher dans les clients…', border: OutlineInputBorder())),
                        const SizedBox(height: 8),
                        Expanded(
                            child: ListView(children: [
                          ListTile(title: Text('Client de passage', style: texte(14.5, w: FontWeight.w700)), onTap: () => Navigator.pop(x, <String, dynamic>{})),
                          for (final c in l)
                            ListTile(title: Text(_nomClient(c), style: texte(14.5, w: FontWeight.w700)), subtitle: Text('${_t(c['numero'])} · ${_t(c['email'])}', style: texte(12.5, c: kG)), onTap: () => Navigator.pop(x, c)),
                        ])),
                      ])));
            }));
    if (c != null) setState(() => p.client = c.isEmpty ? null : c);
  }

  Future<void> _ajouterProduit() async {
    if (produits == null) return;
    String k = '';
    final pr = await showModalBottomSheet<Map>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (x) => StatefulBuilder(builder: (x, setS) {
              final l = produits!.where((c) => k.isEmpty || '${_t(c['ref'])} ${_t(c['nom'])}'.toLowerCase().contains(k)).take(60).toList();
              return SizedBox(
                  height: MediaQuery.of(x).size.height * 0.75,
                  child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(x).viewInsets.bottom),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Produit', style: titre(17)),
                        const SizedBox(height: 8),
                        TextField(autofocus: true, onChanged: (v) => setS(() => k = v.trim().toLowerCase()), decoration: const InputDecoration(hintText: 'Rechercher un produit…', border: OutlineInputBorder())),
                        const SizedBox(height: 8),
                        Expanded(
                            child: ListView(children: [
                          for (final c in l)
                            ListTile(title: Text(_t(c['nom']), style: texte(14.5, w: FontWeight.w700)), subtitle: Text(_t(c['ref']), style: texte(12.5, c: kG)), trailing: Text(euros(num27(c['ttc'])), style: texte(14, w: FontWeight.w800)), onTap: () => Navigator.pop(x, c)),
                        ])),
                      ])));
            }));
    if (pr != null) setState(() => p.lignes.add({'ref': _t(pr['ref']), 'nom': _t(pr['nom']), 'qte': 1, 'prix': num27(pr['ttc'])}));
  }

  Future<void> _ligneLibre() async {
    final nom = TextEditingController(), qte = TextEditingController(text: '1'), prix = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (x) => AlertDialog(
              title: Text('Ligne libre', style: titre(17)),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: nom, decoration: const InputDecoration(labelText: 'Désignation')),
                TextField(controller: qte, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantité')),
                TextField(controller: prix, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Prix TTC unitaire', suffixText: '€')),
              ]),
              actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Ajouter'))],
            ));
    if (ok != true || nom.text.trim().isEmpty) return;
    setState(() => p.lignes.add({'ref': '', 'nom': nom.text.trim(), 'qte': num27(qte.text) > 0 ? num27(qte.text) : 1, 'prix': num27(prix.text)}));
  }

  Widget _boiteLigne(int i) {
    final l = p.lignes[i];
    return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _carte(Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_t(l['nom']), style: texte(14, w: FontWeight.w700), overflow: TextOverflow.ellipsis),
            Text('Qté ${_t(l['qte']).replaceAll('.0', '')} · ${euros(num27(l['prix']))} l’unité', style: texte(12.5, c: kG)),
          ])),
          Text(euros(num27(l['prix']) * num27(l['qte'])), style: texte(14, w: FontWeight.w800)),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.remove_circle_outline, size: 20), onPressed: () => setState(() => num27(l['qte']) > 1 ? l['qte'] = num27(l['qte']) - 1 : p.lignes.removeAt(i))),
          IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.add_circle_outline, size: 20), onPressed: () => setState(() => l['qte'] = num27(l['qte']) + 1)),
        ])));
  }

  void _sync() {
    p.remise = num27(remise.text);
    p.acomptePct = num27(acompte.text);
  }

  bool get _pret => p.lignes.isNotEmpty && p.ttc > 0;

  Future<void> _suite() async {
    _sync();
    if (widget.mode == 'fac') {
      final r = await Api.post('/api/documents-v2/facture', p.corps());
      if (!mounted) return;
      message(context, r.ok ? 'Facture créée : à encaisser.' : r.erreur);
      if (r.ok) Navigator.pop(context, true);
      return;
    }
    final fait = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _Apercu(mode: widget.mode, p: p)));
    if (fait == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    _sync();
    return Scaffold(
      backgroundColor: kFond,
      appBar: BarreHaut(_titre, retour: true),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
            if (err != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(err!, style: texte(14, c: const Color(0xFFDC2626), w: FontWeight.w700))),
            _lab('Client'),
            GestureDetector(
                onTap: _choisirClient,
                child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _bord, width: 1.5), borderRadius: BorderRadius.circular(12)),
                    child: Text(p.client == null ? 'Rechercher dans les clients…' : _nomClient(p.client), style: texte(14.5, c: p.client == null ? const Color(0xFF8F998A) : kN)))),
            if (p.client != null) ...[
              const SizedBox(height: 10),
              _carte(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_nomClient(p.client), style: titre(14.5)),
                Text('${_t(p.client!['email'])} · ${_t(p.client!['type']).isEmpty ? 'Particulier' : _t(p.client!['type'])}', style: texte(12.5, c: kG)),
              ])),
            ],
            const SizedBox(height: 12),
            _lab('Lignes (produits de la Gestion, TTC)'),
            for (var i = 0; i < p.lignes.length; i++) _boiteLigne(i),
            Row(children: [
              Expanded(child: _btn('+ Produit', produits == null ? null : _ajouterProduit, plein: false)),
              const SizedBox(width: 8),
              Expanded(child: _btn('+ Ligne libre', _ligneLibre, plein: false)),
            ]),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _lab('Remise'),
                TextField(controller: remise, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(suffixText: '€', border: OutlineInputBorder())),
              ])),
              if (widget.mode == 'devis') ...[
                const SizedBox(width: 8),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _lab('Acompte'),
                  TextField(controller: acompte, onChanged: (_) => setState(() {}), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(suffixText: '%', border: OutlineInputBorder())),
                ])),
              ],
            ]),
            const SizedBox(height: 12),
            _carte(Column(children: [_ligneTotal('Total HT', euros(p.ht)), _ligneTotal('TVA 20 %', euros(p.tva)), _ligneTotal('Total TTC', euros(p.ttc), fort: true)])),
          ]),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kT, width: 1.5))),
          child: _btn(widget.mode == 'fac' ? 'Créer la facture à encaisser' : 'Voir l’aperçu', _pret ? _suite : null),
        ),
      ]),
    );
  }
}

// ───────────────────────── Aperçu et envoi (devis) / Encaissement (vente) ─────────────────────────

class _Apercu extends StatefulWidget {
  final String mode;
  final _Panier p;
  const _Apercu({required this.mode, required this.p});
  @override
  State<_Apercu> createState() => _ApercuState();
}

class _ApercuState extends State<_Apercu> {
  String moyen = 'carte';
  bool envoi = false;
  String? idCree, refCree;

  Future<void> _envoyer() async {
    setState(() => envoi = true);
    final corps = widget.p.corps();
    if (widget.p.acomptePct > 0) corps['acompte'] = {'actif': true, 'mode': 'pct', 'valeur': widget.p.acomptePct};
    final r = await Api.post('/api/documents-v2/devis', corps);
    if (!mounted) return;
    setState(() => envoi = false);
    if (!r.ok) {
      message(context, r.erreur);
      return;
    }
    final d = _m(_m(r.json)['document']);
    final e = _m(_m(r.json)['envoi']);
    setState(() {
      idCree = _t(d['id']);
      refCree = _t(d['ref']);
    });
    message(context, (e['mail'] == true || (e['appli'] ?? 0) != 0) ? 'Devis $refCree envoyé au client.' : 'Devis $refCree créé. ${_t(e['message']).isEmpty ? 'Pas d’e-mail : le client ne l’a pas reçu.' : _t(e['message'])}');
    Navigator.pop(context, true);
  }

  Future<void> _encaisser() async {
    setState(() => envoi = true);
    final corps = widget.p.corps();
    if (moyen == 'chorus') {
      corps['chorus'] = true;   // administration : facture à encaisser via Chorus Pro (à déposer dans « À encaisser »)
    } else {
      corps['encaisser'] = {'moyen': moyen};
    }
    final r = await Api.post('/api/documents-v2/facture', corps);
    if (!mounted) return;
    setState(() => envoi = false);
    message(context, r.ok ? (moyen == 'chorus' ? 'Facture Chorus Pro créée : à déposer dans « À encaisser ».' : 'Vente encaissée : facture créée.') : r.erreur);
    if (r.ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final devis = widget.mode == 'devis';
    final mailOk = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(_t(p.client?['email']));
    return Scaffold(
      backgroundColor: kFond,
      appBar: BarreHaut(devis ? 'Aperçu du devis' : 'Encaisser', retour: true),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [
            _carte(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(devis ? 'Devis' : 'Le client paie maintenant', style: titre(16)),
                _pastille(devis ? 'Brouillon' : 'Facture payée', devis ? 'g' : 'v'),
              ]),
              const SizedBox(height: 4),
              Text(devis ? '${_nomClient(p.client)} · valable 30 jours' : '${_nomClient(p.client)} · facture créée à l’encaissement', style: texte(13, c: kG)),
              const SizedBox(height: 8),
              for (final l in p.lignes) _ligneTotal('${_t(l['nom'])} × ${_t(l['qte']).replaceAll('.0', '')}', euros(num27(l['prix']) * num27(l['qte']))),
              if (p.remise > 0) _ligneTotal('Remise', '- ${euros(p.remise)}'),
              const Divider(height: 18),
              _ligneTotal(devis ? 'Total TTC' : 'Total TTC à encaisser', euros(p.ttc), fort: true),
            ])),
            const SizedBox(height: 12),
            if (devis) ...[
              _lab('Envoyer au client'),
              _carte(Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Par e-mail', style: texte(14, w: FontWeight.w700)), _interrupteur(mailOk)]),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Dans son espace de l’appli', style: texte(14, w: FontWeight.w700)), _interrupteur(p.client != null)]),
              ])),
              const SizedBox(height: 8),
              Text(mailOk ? 'Le client valide son devis dans l’appli ou sur le site, puis la commande arrive dans Production.' : 'Choisissez un client avec une adresse e-mail pour lui envoyer le devis.', style: texte(12.5, c: kG)),
            ] else ...[
              _lab('Moyen de paiement'),
              GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 3,
                  children: [for (final m in [..._moyens, if (chorusActif(p.client)) ['chorus', 'Chorus Pro']]) _moyenCase(m[1], moyen == m[0], () => setState(() => moyen = m[0]))]),
              const SizedBox(height: 10),
              Text(moyen == 'chorus' ? 'Client administration : la facture passe par la plateforme Chorus Pro, avec le code service et le numéro d’engagement de sa fiche. Elle attend le virement dans « À encaisser ».' : 'La facture est envoyée au client par e-mail et dans son espace. L’encaissement entre dans la comptabilité du jour.', style: texte(12.5, c: kG)),
            ],
          ]),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kT, width: 1.5))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _btn(envoi ? 'Un instant…' : (devis ? 'Envoyer le devis' : moyen == 'chorus' ? 'Créer la facture Chorus Pro' : 'Encaisser et facturer'), envoi ? null : (devis ? (mailOk ? _envoyer : null) : _encaisser)),
            if (devis) ...[
              const SizedBox(height: 8),
              _btn('Voir le PDF', idCree == null ? () => message(context, 'Le PDF est disponible dès que le devis est envoyé.') : () => Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent(idCree!)}/pdf', refCree ?? 'devis'), plein: false),
            ],
          ]),
        ),
      ]),
    );
  }
}

Widget _interrupteur(bool on) => Container(
      width: 40,
      height: 24,
      padding: const EdgeInsets.all(3),
      alignment: on ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(color: on ? kV : const Color(0xFFD5DBD0), borderRadius: BorderRadius.circular(99)),
      child: Container(width: 18, height: 18, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle)),
    );
