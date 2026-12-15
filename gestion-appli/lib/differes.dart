import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';

/// Comptes différés (maquette N) : les mêmes six onglets que la Gestion web (maquette M), en cartes pour le téléphone.
/// Tout vient du serveur (clients-v2) : rien n'est gardé ni calculé ici, sauf l'aperçu des pénalités avant création.
class ComptesDifferes extends StatefulWidget {
  final int onglet;
  const ComptesDifferes({super.key, this.onglet = 0});
  @override
  State<ComptesDifferes> createState() => _ComptesDifferesState();
}

/// Nombre de choses à faire dans les comptes différés (pour la carte de l'écran Clients)
Future<Map<String, int>> aFaireDifferes() async {
  int n(Rep r, String k) => r.ok && r.json is Map && (r.json as Map)[k] is List ? ((r.json as Map)[k] as List).length : 0;
  final r = await Future.wait([Api.get('/api/clients-v2/admin/retards'), Api.get('/api/clients-v2/admin/plafond'), Api.get('/api/clients-v2/admin/chartes'), Api.get('/api/clients-v2/admin/demandes')]);
  return {'retard': n(r[0], 'factures'), 'autres': n(r[1], 'commandes') + n(r[2], 'aValider') + n(r[3], 'demandes')};
}

const _rouge = Color(0xFFB3261E);
const _roles = {'tresorier': 'Trésorier', 'comptable': 'Comptable', 'gestionnaire': 'Gestionnaire', 'collaborateur': 'Collaborateur'};
const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

String _s(dynamic v) => v == null ? '' : '$v';
List<Map> _l(dynamic v) => v is List ? v.whereType<Map>().toList() : <Map>[];
DateTime? _d(dynamic v) => DateTime.tryParse(_s(v))?.toLocal();
String _jour(dynamic v) {
  final d = _d(v);
  return d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

String _heure(dynamic v) {
  final d = _d(v);
  return d == null ? '' : '${_jour(v)} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class _ComptesDifferesState extends State<ComptesDifferes> {
  late int onglet = widget.onglet;
  bool charge = false;
  String? err;
  List<Map> cds = [], chartes = [], demandes = [], plafond = [], retards = [];
  double? taux;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Future.wait([
      Api.get('/api/clients-v2/admin/comptes-differes'),
      Api.get('/api/clients-v2/admin/chartes'),
      Api.get('/api/clients-v2/admin/demandes'),
      Api.get('/api/clients-v2/admin/plafond'),
      Api.get('/api/clients-v2/admin/retards'),
    ]);
    if (!mounted) return;
    Map j(int i) => r[i].ok && r[i].json is Map ? r[i].json as Map : const {};
    setState(() {
      err = r[0].ok ? null : (r[0].code == 0 || r[0].code >= 500 ? 'Le serveur ne répond pas.' : r[0].erreur);
      cds = _l(j(0)['comptes']);
      chartes = _l(j(1)['aValider']);
      demandes = _l(j(2)['demandes']);
      plafond = _l(j(3)['commandes']);
      retards = _l(j(4)['factures']);
      final t = j(4)['taux'];
      if (t is num && taux == null) taux = t.toDouble();
      charge = true;
    });
  }

  Future<void> _action(String chemin, Map<String, dynamic> body, String ok) async {
    final r = await Api.post(chemin, body);
    if (!mounted) return;
    message(context, r.ok ? ok : r.erreur);
    await _charger();
  }

  String _rep(Map c) {
    final r = c['reponse'];
    if (r is Map && r['oui'] == true) return 'oui';
    if (c['reglement'] == 'comptant') return 'non';
    if (c['reproposeLe'] != null && r == null) return 'repro';
    return 'attente';
  }

  // ---------- éléments communs ----------
  Widget _ligne(String a, String b) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text.rich(TextSpan(style: texte(12.5, c: kG), children: [TextSpan(text: a), if (b.isNotEmpty) TextSpan(text: b, style: texte(12.5, w: FontWeight.w700))])),
      );
  Widget _boutons(List<Widget> l) => Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 6, runSpacing: 6, children: l));
  Widget _vide(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 26), child: Center(child: Text(t, textAlign: TextAlign.center, style: texte(14, c: kG))));
  Widget _note(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 4, 2, 0), child: Text(t, style: texte(12, c: kG)));
  Widget _tete(String nom, Widget pill) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(nom, style: titre(15))), const SizedBox(width: 8), pill]);

  // ---------- Comptes ----------
  List<Widget> _comptes() {
    final aEnv = cds.where((c) => c['reglement'] == 'differe' && c['envoyeeLe'] == null).toList();
    return [
      if (aEnv.isNotEmpty)
        carte27(Row(children: [
          Expanded(child: Text('${aEnv.length} compte${aEnv.length > 1 ? 's' : ''} sans charte 2027 envoyée', style: texte(13, w: FontWeight.w700))),
          bt27('Tout envoyer', () async {
            for (final c in aEnv) {
              await Api.post('/api/clients-v2/admin/${Uri.encodeComponent(_s(c['numero']))}/charte-envoi', {});
            }
            if (mounted) message(context, 'Charte 2027 envoyée.');
            _charger();
          }, vert: true),
        ])),
      for (final c in cds) _compte(c),
      if (cds.isEmpty) _vide('Aucun compte différé pour l’instant.'),
      _note('« Envoyer la charte 2027 » envoie à chaque personne du compte le mail à lire et à signer, avec son rôle.'),
    ];
  }

  Widget _compte(Map c) {
    final n = _s(c['numero']), comptant = c['reglement'] == 'comptant';
    final pers = c['personnes'] is num ? (c['personnes'] as num).toInt() : 0, sig = c['signees'] is num ? (c['signees'] as num).toInt() : 0, val = c['valides'] is num ? (c['valides'] as num).toInt() : 0;
    final tout = pers > 0 && val == pers;
    final etat = comptant
        ? (c['reproposeLe'] != null && _s(c['reproposeLe']).compareTo(_s(c['refusLe'])) > 0 ? 'Proposé à nouveau le ${_jour(c['reproposeLe'])}' : 'A répondu « non »${c['refusLe'] != null ? ' le ${_jour(c['refusLe'])}' : ''}')
        : tout
            ? 'Charte 2027 signée et validée'
            : c['envoyeeLe'] != null
                ? 'Charte envoyée le ${_jour(c['envoyeeLe'])} · $sig signature${sig > 1 ? 's' : ''} sur $pers'
                : 'Charte 2027 pas encore envoyée';
    return carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _tete(_s(c['nom']), comptant ? pill27('Paiement comptant', 'g') : pill27('Compte différé', 'v')),
      _ligne(etat, ''),
      if (!tout)
        _boutons([
          comptant
              ? bt27('Proposer à nouveau', () => _action('/api/clients-v2/admin/${Uri.encodeComponent(n)}/reproposer', {}, 'La fenêtre reviendra à sa prochaine ouverture.'))
              : bt27(c['envoyeeLe'] != null ? 'Renvoyer la charte 2027' : 'Envoyer la charte 2027', () => _action('/api/clients-v2/admin/${Uri.encodeComponent(n)}/charte-envoi', {}, 'Charte 2027 envoyée.'), vert: c['envoyeeLe'] == null),
        ]),
    ]));
  }

  // ---------- Réponses ----------
  List<Widget> _reponses() {
    final oui = cds.where((c) => _rep(c) == 'oui').length, non = cds.where((c) => _rep(c) == 'non').length;
    Widget tuile(int n, String t) => Expanded(
        child: Container(
            padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBord, width: 1.5)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$n', style: titre(20)), Text(t, maxLines: 2, style: texte(11, c: kG, w: FontWeight.w600))])));
    return [
      Row(children: [tuile(oui, 'ont répondu « oui »'), const SizedBox(width: 8), tuile(non, 'ont répondu « non »'), const SizedBox(width: 8), tuile(cds.length - oui - non, 'pas encore répondu')]),
      const SizedBox(height: 10),
      for (final c in cds) _reponse(c),
      _note('La fenêtre « Voulez-vous ouvrir un compte différé ? » s’affiche sur le site et l’appli au trésorier, au comptable ou au gestionnaire.'),
    ];
  }

  Widget _reponse(Map c) {
    final k = _rep(c), r = c['reponse'] is Map ? c['reponse'] as Map : null, par = r != null && r['par'] is Map ? r['par'] as Map : null;
    final pill = k == 'oui' ? pill27('Oui', 'v') : k == 'non' ? pill27('Non', 'r') : k == 'repro' ? pill27('Proposé à nouveau', 'o') : pill27('Pas encore répondu', 'g');
    return carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _tete(_s(c['nom']), pill),
      if (par != null) _ligne('${_s(par['nom'])} · ${_s(par['role'])} · ', _heure(r!['le'])),
      if (k == 'repro') _ligne('La fenêtre revient à sa prochaine ouverture', ''),
      if (k == 'attente') _ligne('La fenêtre s’affiche à sa prochaine ouverture', ''),
      if (k == 'non') _boutons([bt27('Proposer à nouveau', () => _action('/api/clients-v2/admin/${Uri.encodeComponent(_s(c['numero']))}/reproposer', {}, 'La fenêtre reviendra à sa prochaine ouverture.'))]),
    ]));
  }

  // ---------- Chartes à valider ----------
  List<Widget> _chartes() => [
        for (final x in chartes)
          carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _tete(_s(x['nom']), pill27(_s(x['roleLib']), 'g')),
            _ligne('${_s(x['compte'])} · signée le ', _heure(x['signeLe'])),
            _boutons([
              bt27('Valider l’accès', () => _action('/api/clients-v2/admin/${Uri.encodeComponent(_s(x['numero']))}/chartes/${Uri.encodeComponent(_s(x['id']))}', {'action': 'valider'}, 'Accès ouvert.'), vert: true),
              bt27('Refuser', () => _action('/api/clients-v2/admin/${Uri.encodeComponent(_s(x['numero']))}/chartes/${Uri.encodeComponent(_s(x['id']))}', {'action': 'refuser'}, 'Charte refusée.')),
            ]),
          ])),
        if (chartes.isEmpty) _vide('Aucune charte signée en attente.'),
        if (chartes.isNotEmpty) _note('À la validation, la personne a accès au compte différé sur le site et l’appli, avec les droits de son rôle.'),
      ];

  // ---------- Modifications ----------
  List<Widget> _modifs() => [
        for (final d in demandes) _demande(d),
        if (demandes.isEmpty) _vide('Aucune demande en attente.'),
        if (demandes.isNotEmpty) _note('À la validation, la personne reçoit ses accès (ou les perd) et le gestionnaire est prévenu.'),
      ];

  Widget _demande(Map d) {
    final p = d['personne'] is Map ? d['personne'] as Map : const {}, par = d['par'] is Map ? d['par'] as Map : const {};
    final nom = '${_s(p['prenom'])} ${_s(p['nom'])}'.trim(), t = _s(d['type']);
    return carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _tete(_s(d['compte']), t == 'ajout' ? pill27('Ajout', 'v') : t == 'retrait' ? pill27('Retrait', 'g') : pill27('Changement de rôle', 'o')),
      _ligne('', nom),
      _ligne(t == 'role' ? '${_roles[p['role']] ?? ''} → ${_roles[d['vers']] ?? ''}' : '${_roles[p['role']] ?? ''} · ${_s(p['email'])}', ''),
      _ligne('Demandé par ${_s(par['nom'])} · ', _heure(d['le'])),
      _boutons([
        bt27('Valider', () => _action('/api/clients-v2/admin/${Uri.encodeComponent(_s(d['numero']))}/demandes/${Uri.encodeComponent(_s(d['id']))}', {'action': 'valider'}, 'Demande validée.'), vert: true),
        bt27('Refuser', () => _action('/api/clients-v2/admin/${Uri.encodeComponent(_s(d['numero']))}/demandes/${Uri.encodeComponent(_s(d['id']))}', {'action': 'refuser'}, 'Demande refusée.')),
      ]),
    ]));
  }

  // ---------- Plafond ----------
  List<Widget> _plafond() => [
        for (final x in plafond) _commande(x),
        if (plafond.isEmpty) _vide('Aucune commande au-delà du plafond.'),
        _note('Le total du mois dépasse 1 000 € TTC : tu valides ou non la commande d’après l’historique du compte. Tant que tu n’as pas répondu, elle n’entre pas en Production.'),
      ];

  Widget _commande(Map x) {
    final pl = num27(x['plafond']) > 0 ? num27(x['plafond']) : 1000, av = num27(x['avant']), mt = num27(x['montant']);
    final h = x['historique'] is Map ? x['historique'] as Map : const {};
    final imp = num27(h['impayees']).toInt(), ret = num27(h['retard']).toInt(), at = num27(h['aTemps']).toInt();
    final hist = imp > 0
        ? pill27('$imp facture${imp > 1 ? 's' : ''} impayée${imp > 1 ? 's' : ''}', 'r')
        : ret > 0
            ? pill27('$ret payée${ret > 1 ? 's' : ''} en retard', 'o')
            : at > 0
                ? pill27('$at facture${at > 1 ? 's' : ''} payée${at > 1 ? 's' : ''} à temps', 'v')
                : pill27('Pas encore de facture', 'g');
    return carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _tete(_s(x['compte']), Text(eur27(mt), style: titre(15))),
      _ligne('${_s(x['ref'])} · ${_s(x['qui'])} · ', _heure(x['le'])),
      if (_s(x['libelle']).isNotEmpty) _ligne(_s(x['libelle']), ''),
      const SizedBox(height: 8),
      ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
              height: 8,
              child: Row(children: [
                Expanded(flex: (av / pl * 1000).clamp(1, 1000).round(), child: Container(color: kV)),
                Expanded(flex: (mt / pl * 1000).clamp(1, 1000).round(), child: Container(color: const Color(0xFFE0A100))),
                if (av + mt < pl) Expanded(flex: ((pl - av - mt) / pl * 1000).round().clamp(1, 1000), child: Container(color: const Color(0xFFEEF1EB))),
              ]))),
      _ligne('${eur27(av)} déjà commandés + ${eur27(mt)} = ', '${eur27(av + mt)} sur ${eur27(pl).replaceAll(',00', '')}'),
      const SizedBox(height: 6),
      hist,
      _boutons([
        bt27('Valider la commande', () => _action('/api/clients-v2/admin/plafond/${Uri.encodeComponent(_s(x['id']))}', {'action': 'valider'}, 'Commande validée.'), vert: true),
        bt27('Refuser', () => _action('/api/clients-v2/admin/plafond/${Uri.encodeComponent(_s(x['id']))}', {'action': 'refuser'}, 'Commande refusée.')),
      ]),
    ]));
  }

  // ---------- Factures en retard (maquettes K et L) ----------
  List<Widget> _retards() => [
        for (final f in retards) _retard(f),
        if (retards.isEmpty) _vide('Aucune facture en retard.'),
        _note(retards.any((f) => f['penalites'] != null)
            ? 'La facture d’origine reste à encaisser normalement. Les pénalités sont comptées jusqu’au jour où tu les crées.'
            : 'Le 4 à 7 h, chaque facture différée non payée passe ici et le compte est suspendu. Rien n’est appliqué tout seul pour les pénalités : tu décides facture par facture.'),
      ];

  Widget _retard(Map f) {
    final j = num27(f['jours']).toInt(), pen = f['penalites'] is Map ? f['penalites'] as Map : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _rouge, width: 1.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _tete(_s(f['compte']), Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: _rouge, width: 1.5)), child: Text('Suspendu', style: titre(11, c: _rouge)))),
        _ligne('${_s(f['ref'])} · ${_s(f['moisLib'])}${f['relanceLe'] != null ? ' · relancé le ${_jour(f['relanceLe'])}' : f['rappelLe'] != null ? ' · rappel envoyé le ${_jour(f['rappelLe'])}' : ''}', ''),
        const SizedBox(height: 4),
        Text(eur27(num27(f['reste'])), style: titre(24)),
        _ligne('À payer le ${_jour('${_s(f['echeance'])}T12:00:00')} · ', '$j jour${j > 1 ? 's' : ''} de retard'),
        if (pen != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text('Pénalités facturées : ${_s(pen['ref'])} · ${eur27(num27(pen['montant']))}', style: texte(12.5, w: FontWeight.w800))),
        _boutons([
          bt27('Relancer par mail', () => _action('/api/clients-v2/admin/retards/${Uri.encodeComponent(_s(f['id']))}/relancer', {}, 'Relance envoyée au trésorier et à l’adresse du compte.')),
          if (pen == null && f['estPenalite'] != true) bt27('Pénalités', () => _penalites(f)),
          bt27('Encaisser', () => _encaisser(f), vert: true),
        ]),
      ]),
    );
  }

  Future<void> _encaisser(Map f) async {
    final m = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (x) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_s(f['ref'])} · ${_s(f['compte'])}', style: titre(16)),
              Text('Payée par :', style: texte(13, c: kG)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final k in const [['virement', 'Virement'], ['carte', 'Carte'], ['cheque', 'Chèque'], ['especes', 'Espèces']]) bt27(k[1], () => Navigator.pop(x, k[0]), vert: k[0] == 'virement'),
              ]),
            ])));
    if (m == null || !mounted) return;
    await _action('/api/documents-v2/${Uri.encodeComponent(_s(f['id']))}/encaisser', {'moyen': m}, 'Facture encaissée. Le compte différé reprend.');
  }

  Future<void> _penalites(Map f) async {
    final ctl = TextEditingController(text: taux == null ? '' : taux!.toStringAsFixed(2).replaceAll('.', ','));
    final reste = num27(f['reste']), j = num27(f['jours']).toInt();
    final ech = DateTime.tryParse('${_s(f['echeance'])}T12:00:00') ?? DateTime.now();
    final du = ech.add(const Duration(days: 1)), au = ech.add(Duration(days: j));
    final now = DateTime.now(), lim = DateTime(now.year, now.month + 1, 3);
    final ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (x) => StatefulBuilder(builder: (x, setS) {
              final t = num27(ctl.text), pen = (reste * 3 * (t / 100) * j / 365 * 100).round() / 100, tot = pen + 40;
              Widget l(String a, String b, {String? sous, bool gros = false}) => Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(border: gros ? null : const Border(bottom: BorderSide(color: kBord))),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: texte(gros ? 15 : 13.5)), if (sous != null) Text(sous, style: texte(11.5, c: kG))])),
                    Text(b, style: gros ? titre(22) : texte(13.5, w: FontWeight.w800)),
                  ]));
              return Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 18 + MediaQuery.of(x).viewInsets.bottom),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Pénalités · ${_s(f['ref'])}', style: titre(17)),
                    Text(_s(f['compte']), style: texte(13, c: kG)),
                    const SizedBox(height: 10),
                    Text('CALCUL SELON LA CHARTE 2027 (ARTICLE 7)', style: texte(11, c: kG, w: FontWeight.w800).copyWith(letterSpacing: 1)),
                    l('Montant dû', eur27(reste)),
                    l('Jours de retard', '$j jour${j > 1 ? 's' : ''}', sous: 'du ${du.day} ${_mois[du.month - 1]} au ${au.day} ${_mois[au.month - 1]}'),
                    Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kBord))),
                        child: Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Taux d’intérêt légal', style: texte(13.5)), Text('${now.month <= 6 ? '1er' : '2e'} semestre ${now.year}', style: texte(11.5, c: kG))])),
                          Container(
                              width: 104,
                              height: 40,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 2)),
                              child: Row(children: [
                                Expanded(child: TextField(controller: ctl, onChanged: (_) => setS(() {}), textAlign: TextAlign.right, keyboardType: const TextInputType.numberWithOptions(decimal: true), style: texte(15, w: FontWeight.w800), decoration: const InputDecoration(border: InputBorder.none, isDense: true, hintText: '0,00'))),
                                Text(' %', style: texte(15, w: FontWeight.w800)),
                              ])),
                        ])),
                    l('Pénalités', eur27(pen), sous: '${eur27(reste)} × 3 × ${t.toStringAsFixed(2).replaceAll('.', ',')} % × $j / 365'),
                    l('Indemnité forfaitaire de recouvrement', eur27(40)),
                    l('Total des pénalités', eur27(tot), gros: true),
                    const SizedBox(height: 6),
                    Text.rich(TextSpan(style: texte(12.5, c: kG), children: [
                      const TextSpan(text: 'Une facture de pénalités séparée est créée, '),
                      TextSpan(text: 'sans TVA', style: texte(12.5, w: FontWeight.w700)),
                      TextSpan(text: '. Elle part au trésorier : à payer au plus tard le ${lim.day} ${_mois[lim.month - 1]}, rappel le 2, suspension le 4.'),
                    ])),
                    const SizedBox(height: 14),
                    SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                            onPressed: t > 0 ? () => Navigator.pop(x, true) : null,
                            child: Text('Créer la facture de pénalités · ${eur27(tot)}', style: titre(14.5)))),
                    const SizedBox(height: 8),
                    SizedBox(width: double.infinity, height: 46, child: OutlinedButton(onPressed: () => Navigator.pop(x, false), style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: const Text('Annuler'))),
                  ]));
            }));
    if (ok != true || !mounted) return;
    taux = num27(ctl.text);
    await _action('/api/clients-v2/admin/retards/${Uri.encodeComponent(_s(f['id']))}/penalites', {'taux': taux!.toString()}, 'Facture de pénalités créée et envoyée au trésorier.');
  }

  @override
  Widget build(BuildContext context) {
    final nRep = cds.where((c) => const ['attente', 'repro'].contains(_rep(c))).length;
    final corps = [_comptes, _reponses, _chartes, _modifs, _plafond, _retards][onglet]();
    return Scaffold(
      backgroundColor: kFond27,
      appBar: const BarreHaut('Comptes différés', sous: 'Charte 2027, plafond et factures', retour: true),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
          Onglets27(const ['Comptes', 'Réponses', 'Chartes à valider', 'Modifications', 'Plafond', 'Factures en retard'], onglet, (i) => setState(() => onglet = i),
              nombres: [0, nRep, chartes.length, demandes.length, plafond.length, retards.length], rouges: const {5}, lignes: true),
          const SizedBox(height: 12),
          if (!charge) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: kN))),
          if (charge && err != null) _vide(err!),
          if (charge && err == null) ...corps,
        ]),
      ),
    );
  }
}

/// Carte de l'écran Clients qui ouvre les comptes différés, avec ce qu'il y a à faire
class CarteDifferes extends StatefulWidget {
  const CarteDifferes({super.key});
  @override
  State<CarteDifferes> createState() => _CarteDifferesState();
}

class _CarteDifferesState extends State<CarteDifferes> {
  Map<String, int> n = const {'retard': 0, 'autres': 0};
  @override
  void initState() {
    super.initState();
    _lire();
  }

  Future<void> _lire() async {
    final r = await aFaireDifferes();
    if (mounted) setState(() => n = r);
  }

  @override
  Widget build(BuildContext context) {
    final rt = n['retard'] ?? 0, au = n['autres'] ?? 0;
    return carte27(
      Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.event_repeat, color: kV, size: 20)),
        const SizedBox(width: 11),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Comptes différés', style: titre(15)),
          Text(rt + au == 0 ? 'Rien à faire pour le moment' : [if (au > 0) '$au à valider', if (rt > 0) '$rt facture${rt > 1 ? 's' : ''} en retard'].join(' · '), style: texte(12, c: rt > 0 ? _rouge : kG, w: FontWeight.w600)),
        ])),
        if (au > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('$au', style: titre(12))),
        if (rt > 0) ...[const SizedBox(width: 4), Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: _rouge, borderRadius: BorderRadius.circular(99)), child: Text('$rt', style: titre(12, c: Colors.white)))],
        const Icon(Icons.chevron_right, color: kG),
      ]),
      onTap: () async {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ComptesDifferes(onglet: rt > 0 ? 5 : 0)));
        _lire();
      },
    );
  }
}
