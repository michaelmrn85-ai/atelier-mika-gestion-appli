part of 'prisecommande.dart';

/// Devis et Facture (maquette 2.0-G validée le 22/12/2026) : les menus Devis et Facture de la Gestion web, en mode appli.
/// Mêmes données et mêmes chemins que la Gestion web (comptabilite.js, devis-encaissement-v2.js) : tout part sur Render,
/// le client voit ses devis et ses factures dans son espace (site et appli).

// ======================================================================= données
double _dfN(Object? v) => (v is num ? v : num.tryParse('${v ?? ''}') ?? 0).toDouble();
String _p2(int n) => n.toString().padLeft(2, '0');
DateTime? _dfD(Object? iso) => DateTime.tryParse('${iso ?? ''}')?.toLocal();
String _dfJ(Object? iso) {
  final d = _dfD(iso);
  return d == null ? '' : '${_p2(d.day)}/${_p2(d.month)}';
}

String _dfHm(Object? iso) {
  final d = _dfD(iso);
  return d == null ? '' : '${_dfJ(iso)} à ${_p2(d.hour)}:${_p2(d.minute)}';
}

const _moisNoms = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
String _nomMois(String m) => m.length < 7 ? m : '${_moisNoms[(int.tryParse(m.substring(5, 7)) ?? 1) - 1]} ${m.substring(0, 4)}';
String _moisApres(String m) {
  final a = int.tryParse(m.substring(0, 4)) ?? 2027, n = int.tryParse(m.substring(5, 7)) ?? 1;
  return n == 12 ? '${a + 1}-01' : '$a-${_p2(n + 1)}';
}

String _seulMois(String m) => _moisNoms[(int.tryParse(m.length >= 7 ? m.substring(5, 7) : '1') ?? 1) - 1];
String _eurS(double v) => v < 0 ? '−${euros(-v)}' : euros(v);
const _plafondDiff = 1000.0;
const _libMoy = {'especes': 'espèces', 'cb': 'carte bancaire', 'carte': 'carte bancaire', 'cheque': 'chèque', 'virement': 'virement', 'virement_instantane': 'virement', 'cb_ligne': 'carte en ligne', 'credit': 'cagnotte d’impression', 'compte': 'en compte', 'mixte': 'plusieurs moyens', 'autre': 'autre'};
const _courtMoy = {'cb': 'CB', 'cb_ligne': 'CB', 'carte': 'CB', 'especes': 'espèces', 'cheque': 'chèque', 'virement': 'virement', 'virement_instantane': 'virement', 'credit': 'cagnotte'};

/// Un devis : ceux de « Devis et encaissement » (v2) et les anciens devis manuels, comme la Gestion web
class _Dv {
  final Map d;
  final bool v2;
  _Dv(this.d, this.v2);
  String get id => '${d['id']}';
  String get ref => '${d['ref'] ?? ''}'.isEmpty ? 'Brouillon' : '${d['ref']}';
  String get st {
    final s = '${d['statut']}';
    if (v2) {
      if (s == 'brouillon' || s == 'valide' || s == 'refuse') return s;
      final v = _dfD(d['valableJusqu']);
      return v != null && v.isBefore(DateTime.now()) ? 'expire' : 'attente';
    }
    if (s == 'attente' && d['envoyeLe'] == null) return 'brouillon';
    return const ['brouillon', 'attente', 'valide', 'refuse', 'expire'].contains(s) ? s : 'attente';
  }

  String get client {
    final c = d['client'];
    final n = c is Map ? '${c['nom'] ?? c['name'] ?? ''}'.trim() : '';
    return n.isNotEmpty ? n : st == 'brouillon' ? 'Client à choisir' : 'Client de passage';
  }

  String get date => '${(v2 ? d['date'] : d['creeLe']) ?? ''}';
  double get ttc => _dfN((d['totaux'] as Map?)?['ttc']);
  double get acompte => _dfN((d['totaux'] as Map?)?['acompte']);
  bool get vu => d['vuLe'] != null;
  String get statutLib => switch (st) { 'brouillon' => 'Brouillon', 'valide' => 'Validé', 'refuse' => 'Refusé', 'expire' => 'Expiré', _ => vu ? 'Vu' : 'Envoyé' };
  String get pdf => v2 ? '/api/documents-v2/${Uri.encodeComponent(id)}/pdf' : '${d['pdfUrl'] ?? '/caisse/api/devis-manuel/${Uri.encodeComponent(id)}/pdf'}';
  String get route => v2 ? '/api/documents-v2/${Uri.encodeComponent(id)}' : '/caisse/api/devis-manuel/${Uri.encodeComponent(id)}';
  List<Map> get lignes => [for (final l in (d['lignes'] as List? ?? [])) if (l is Map && l['ref'] != 'LIVR-MR') l];
  String get resume {
    final L = lignes;
    if (L.isEmpty) return '';
    final a = '${L.first['nom'] ?? L.first['designation'] ?? ''}'.split(' · ').first;
    final q = '${L.first['qte'] ?? ''}';
    if (st == 'brouillon' && v2 && d['ref'] == null) return '${L.length} ligne${L.length > 1 ? 's' : ''} · pas encore de numéro';
    return L.length > 1 ? '$a + ${L.length - 1} autre${L.length > 2 ? 's' : ''}' : '$a${q.isNotEmpty && q != '1' ? ' · $q ex.' : ''}';
  }

  bool get modifiable => v2 && (st == 'attente' || st == 'brouillon' || st == 'expire') && d['commandeId'] == null;
}

/// Une facture ou un avoir : factures automatiques (site et atelier) et documents v2, comme la Gestion web (chargerF)
class _Fa {
  final String cle, id, ref, client, date, moyen, pdf, factureRef, mode, sortie, devisRef;
  final bool v2, payee, annulee, echue, avoir;
  final double ttc, paye, reste, avoirTtc;
  final Map? doc;
  final List acomptes;
  _Fa({required this.cle, this.id = '', required this.ref, required this.client, required this.date, this.moyen = '', required this.pdf, this.factureRef = '', this.mode = '', this.sortie = '', this.devisRef = '', this.v2 = false, this.payee = false, this.annulee = false, this.echue = false, this.avoir = false, required this.ttc, this.paye = 0, this.reste = 0, this.avoirTtc = 0, this.doc, this.acomptes = const []});
  bool get enCours => !avoir && !payee && !annulee;
  String get statut {
    if (avoir) return 'Avoir';
    if (annulee) return 'Annulée';
    if (payee) return 'Payée${_courtMoy[moyen] != null ? ' · ${_courtMoy[moyen]}' : ''}';
    if (paye > 0) return 'Acompte reçu';
    return echue ? 'En retard' : 'À encaisser';
  }
}

class Df extends ChangeNotifier {
  static final e = Df();
  List<Map> docs = [], vieuxDevis = [], vieillesF = [], dons = [];
  bool pret = false, charge = false, donsKo = false, occupe = false;
  String msg = '', rech = '';
  bool msgOk = true;
  // Devis
  String fD = 'tous';
  String? selD;
  // Facture
  String onglet = 'enc', fF = 'toutes';
  String? selF, selDif;
  final ouverts = <String>{};
  final choixR = <String, String>{};

  void maj() => notifyListeners();
  // Confirmation : petite barre verte 3 s (plus de bandeau dans la page)
  void dire(String t, {bool ok = true}) {
    msg = '';
    msgOk = ok;
    annoncer(ok || t.isEmpty ? t : 'Impossible : $t');
    maj();
  }

  Future<void> charger() async {
    if (charge) return;
    charge = true;
    maj();
    final r = await Future.wait([Api.get('/api/documents-v2'), Api.get('/caisse/api/devis-manuel'), Api.get('/caisse/api/facture-auto-liste'), Api.get('/api/documents-v2/dons')]);
    List<Map> l(Rep x, String k) => [for (final v in (x.ok && x.json is Map ? x.json[k] as List? ?? [] : [])) if (v is Map) v];
    docs = l(r[0], 'documents');
    vieuxDevis = l(r[1], 'devis');
    vieillesF = l(r[2], 'factures');
    dons = l(r[3], 'dons');
    donsKo = !r[3].ok;
    if (!r[0].ok) dire('Documents indisponibles : ${r[0].erreur}', ok: false);
    pret = true;
    charge = false;
    maj();
  }

  bool _cherche(List<Object?> champs) {
    final t = _sans(rech.trim()).replaceAll(',', '.');
    if (t.isEmpty) return true;
    return champs.any((x) => _sans('$x').contains(t));
  }

  // ——— devis
  List<_Dv> get devis {
    final L = [for (final d in vieuxDevis) _Dv(d, false), for (final d in docs) if (d['type'] == 'devis' && d['interne'] != true) _Dv(d, true)];
    L.sort((a, b) => b.date.compareTo(a.date));
    return L;
  }

  List<_Dv> devisFiltres() => devis.where((d) => (fD == 'tous' || d.st == fD) && _cherche([d.ref, d.client, d.ttc.toStringAsFixed(2), d.resume])).toList();
  int nbDevis(String f) => f == 'tous' ? devis.length : devis.where((d) => d.st == f).length;
  _Dv? get devisSel {
    final L = devisFiltres();
    return L.where((d) => d.id == selD).firstOrNull ?? L.firstOrNull;
  }

  Map? factureDuDevis(_Dv d) => docs.where((x) => x['type'] == 'facture' && x['acompteSur'] == null && ((d.d['commandeId'] != null && x['commandeId'] == '${d.d['commandeId']}') || (x['devis'] != null && x['devis'] == d.d['ref']))).firstOrNull;

  // ——— factures et avoirs
  List<_Fa> get factures {
    final L = <_Fa>[];
    for (final f in vieillesF) {
      final cle = '${f['cle']}';
      L.add(_Fa(
        cle: cle,
        ref: '${f['ref'] ?? ''}',
        client: '${f['client'] ?? ''}',
        date: '${f['date'] ?? ''}',
        moyen: '${f['moyen'] ?? ''}',
        pdf: '${f['pdfUrl'] ?? '/caisse/api/facture-auto/${Uri.encodeComponent(cle)}/pdf'}',
        factureRef: '${f['factureRef'] ?? ''}',
        mode: '${f['mode'] ?? ''}',
        sortie: '${f['sortie'] ?? ''}',
        payee: f['payee'] == true,
        annulee: f['annulee'] == true,
        echue: f['echue'] == true,
        avoir: f['avoir'] == true,
        ttc: f['avoir'] == true ? -_dfN(f['ttc']).abs() : _dfN(f['ttc']),
        paye: _dfN(f['paye']),
        reste: _dfN(f['reste']),
        avoirTtc: _dfN(f['avoirTtc']),
        acomptes: f['acomptes'] is List ? f['acomptes'] as List : const [],
      ));
    }
    final avs = docs.where((d) => d['type'] == 'avoir').toList();
    String nom(Map d) => '${(d['client'] as Map?)?['nom'] ?? ''}'.isEmpty ? 'Client de passage' : '${(d['client'] as Map)['nom']}';
    String pdf(Map d) => '/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/pdf';
    // le brouillon du mois d'un compte différé n'est pas encore une facture (il est dans « Factures différées »)
    for (final d in docs.where((d) => d['type'] == 'facture' && !(d['differe'] is Map && (d['differe'] as Map)['cloture'] == null))) {
      final P = (d['paiements'] as List? ?? []).whereType<Map>().toList(), dern = P.isEmpty ? <String, dynamic>{} : P.last;
      final a = avs.where((x) => x['origineId'] == d['id']).toList(), ok = d['statut'] == 'confirmee', t = (d['totaux'] as Map?) ?? {};
      final dt = _dfD(d['date']);
      L.add(_Fa(
        cle: 'v2:${d['id']}',
        id: '${d['id']}',
        v2: true,
        ref: '${d['ref'] ?? ''}',
        client: nom(d),
        date: '${d['date'] ?? ''}',
        moyen: dern['moyen'] == 'carte' ? 'cb' : '${dern['moyen'] ?? ''}',
        pdf: pdf(d),
        devisRef: '${d['devis'] ?? ''}',
        payee: ok,
        annulee: a.isNotEmpty,
        echue: !ok && dt != null && DateTime.now().difference(dt).inHours > 5 * 24,
        ttc: _dfN(t['ttc']),
        paye: _dfN(t['paye']),
        reste: _dfN(t['reste']),
        avoirTtc: a.fold(0.0, (s, x) => s + _dfN((x['totaux'] as Map?)?['ttc']).abs()),
        doc: d,
      ));
    }
    for (final d in avs) {
      L.add(_Fa(
        cle: 'v2:${d['id']}',
        id: '${d['id']}',
        v2: true,
        ref: '${d['ref'] ?? ''}',
        client: nom(d),
        date: '${d['date'] ?? ''}',
        pdf: pdf(d),
        factureRef: '${d['origine'] ?? ''}',
        mode: d['sortie'] == 'cagnotte' ? 'credit' : '${d['sortie'] ?? ''}',
        sortie: '${d['sortie'] ?? ''}',
        payee: true,
        avoir: true,
        ttc: -_dfN((d['totaux'] as Map?)?['ttc']).abs(),
        doc: d,
      ));
    }
    L.sort((a, b) => b.date.compareTo(a.date));
    return L;
  }

  bool _ceMois(String iso) {
    final d = _dfD(iso), n = DateTime.now();
    return d != null && d.year == n.year && d.month == n.month;
  }

  List<_Fa> facturesFiltrees() => factures
      .where((f) => fF == 'toutes' || (fF == 'enc' && f.enCours) || (fF == 'payees' && !f.avoir && f.payee) || (fF == 'avoirs' && f.avoir) || (fF == 'mois' && _ceMois(f.date)))
      .where((f) => _cherche([f.ref, f.client, f.ttc.toStringAsFixed(2), f.ttc.abs().toStringAsFixed(2)]))
      .toList();
  _Fa? get factureSel {
    final L = facturesFiltrees();
    return L.where((f) => f.cle == selF).firstOrNull ?? L.firstOrNull;
  }

  // ——— à encaisser (documents v2, comme « Acomptes et reste à payer » et « Factures à encaisser » de la Gestion web)
  bool _valable(Map d) {
    final v = _dfD(d['valableJusqu']);
    return v == null || !v.isBefore(DateTime.now()) || d['commandeId'] != null;
  }

  List<Map> get _aSuivre => docs.where((d) {
        if (d['type'] != 'devis' || d['statut'] == 'refuse' || d['statut'] == 'brouillon') return false;
        final t = (d['totaux'] as Map?) ?? {}, ac = _dfN(t['acompte']);
        return (ac > 0 && d['acomptePaye'] == null && _valable(d)) || (d['commandeId'] != null && _dfN(t['resteApresAcompte']) > 0 && d['restePaye'] == null && (d['acomptePaye'] != null || !(ac > 0)));
      }).toList();
  List<Map> get acomptesAttendus => _aSuivre.where((d) => _dfN((d['totaux'] as Map?)?['acompte']) > 0 && d['acomptePaye'] == null).where((d) => _cherche([d['ref'], (d['client'] as Map?)?['nom']])).toList();
  List<Map> get restes => _aSuivre.where((d) => !(_dfN((d['totaux'] as Map?)?['acompte']) > 0 && d['acomptePaye'] == null)).where((d) => _cherche([d['ref'], (d['client'] as Map?)?['nom']])).toList();
  List<Map> get aEncaisser => docs.where((d) => d['type'] == 'facture' && d['statut'] != 'confirmee' && !(d['differe'] is Map && (d['differe'] as Map)['cloture'] == null)).where((d) => _cherche([d['ref'], (d['client'] as Map?)?['nom'], (d['totaux'] as Map?)?['reste']])).toList();
  List<Map> get encaissees => docs.where((d) => d['type'] == 'facture' && d['statut'] == 'confirmee').take(8).toList();
  int get nbAEnc => acomptesAttendus.length + aEncaisser.length;
  static bool rouge(Map d) {
    final dt = _dfD(d['date']);
    return dt != null && DateTime.now().difference(dt).inHours > 5 * 24;
  }

  // ——— factures différées
  List<Map> get _diff => docs.where((d) => d['type'] == 'facture' && d['differe'] is Map).toList();
  List<Map> get diffOuverts => _diff.where((d) => d['differe']['cloture'] == null).toList();
  String get diffDernier => _diff.where((d) => d['differe']['cloture'] != null).fold('', (m, d) => '${d['differe']['mois']}'.compareTo(m) > 0 ? '${d['differe']['mois']}' : m);
  List<Map> get diffFaites => _diff.where((d) => d['differe']['cloture'] != null && (d['statut'] != 'confirmee' || '${d['differe']['mois']}' == diffDernier)).toList();
  String get moisOuvert {
    final o = diffOuverts;
    if (o.isEmpty) {
      final n = DateTime.now();
      return '${n.year}-${_p2(n.month)}';
    }
    return o.fold('', (m, d) => '${d['differe']['mois']}'.compareTo(m) > 0 ? '${d['differe']['mois']}' : m);
  }

  Map? get diffSel => _diff.where((d) => d['id'] == selDif).firstOrNull ?? diffOuverts.firstOrNull ?? diffFaites.firstOrNull;
  static (String, String) etatDiff(Map d) {
    final f = d['differe'] as Map;
    if (f['cloture'] == null) return ('Brouillon du mois', 'v');
    if (d['statut'] == 'confirmee') return ('Payée', 'ok');
    final n = DateTime.now(), j = '${n.year}-${_p2(n.month)}-${_p2(n.day)}';
    return j.compareTo('${f['echeance'] ?? ''}') > 0 ? ('En retard', 'ko') : ('À payer le 3', 'w');
  }

  double brutMois(Map d) => _diff.where((q) => q['differe']['mois'] == d['differe']['mois'] && (q['client'] as Map?)?['numero'] == (d['client'] as Map?)?['numero']).fold(0.0, (s, q) => s + _dfN((q['totaux'] as Map?)?['brut']));

  // ——— actions (mêmes chemins que la Gestion web)
  Future<Rep?> act(String chemin, Map<String, dynamic> corps, {String? ok, bool recharger = true}) async {
    if (occupe) return null;
    occupe = true;
    msg = '';
    maj();
    final r = await Api.post(chemin, corps);
    occupe = false;
    if (!r.ok) {
      dire(r.erreur, ok: false);
      return null;
    }
    if (ok != null) annoncer(ok);
    msgOk = true;
    if (recharger) {
      await charger();
    } else {
      maj();
    }
    return r;
  }

  String bilanEnvoi(Map? r) {
    if (r == null) return 'Devis envoyé.';
    if (r['message'] != null) return '${r['message']}';
    final m = r['mail'] == true, a = r['appli'] == true || (r['appli'] is num && r['appli'] > 0);
    return m ? 'Mail envoyé${a ? ' et notification envoyée dans l’appli.' : '.'}' : a ? 'Notification envoyée dans l’appli. Le mail n’a pas pu être envoyé.' : 'Devis disponible dans l’espace client. Aucun avertissement envoyé pour le moment.';
  }

  Future<void> envoyer(_Dv d) async {
    final brouillonV2 = d.v2 && d.d['statut'] == 'brouillon';
    final r = await act('${d.route}/${brouillonV2 ? 'envoyer-brouillon' : 'envoyer'}', {});
    if (r != null) dire(bilanEnvoi(r.json is Map ? ((r.json as Map)['envoi'] as Map?) ?? r.json as Map : null));
  }

  Future<void> bonCommande(String idDoc) async {
    final r = await act('/api/documents-v2/${Uri.encodeComponent(idDoc)}/bon-commande', {}, recharger: false);
    final d = r?.json is Map ? (r!.json as Map)['document'] as Map? : null;
    if (d != null) await Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/pdf', '${d['ref'] ?? 'bon-de-commande'}');
  }

  /// Avoir (fenêtre « Faire un avoir ») : v2 sur la totalité, anciennes factures au montant choisi ; cagnotte d'impression créditée
  Future<String?> faireAvoir(_Fa f, String sortie, double montant) async {
    final max = r2(f.ttc - f.avoirTtc);
    if (!(montant > 0)) return 'Indiquez le montant de l’avoir.';
    if (montant > max + 0.001) return 'Le montant dépasse ${euros(max)}.';
    if (f.v2 && (montant - max).abs() > 0.005) return 'Pour cette facture, l’avoir porte sur la totalité : ${euros(max)}.';
    final r = f.v2
        ? await Api.post('/api/documents-v2/${Uri.encodeComponent(f.id)}/avoir', {'sortie': sortie == 'credit' ? 'cagnotte' : sortie, 'motif': ''})
        : await Api.post('/caisse/api/facture-auto/${Uri.encodeComponent(f.cle)}/avoir', {'total': (montant - max).abs() < 0.005, 'montant': montant, 'mode': sortie, 'motif': ''});
    if (!r.ok) return r.erreur;
    final j = r.json is Map ? r.json as Map : {};
    final ref = f.v2 ? '${(j['document'] as Map?)?['ref'] ?? ''}' : '${j['ref'] ?? ''}';
    final cli = f.v2 ? '${((j['document'] as Map?)?['client'] as Map?)?['numero'] ?? ''}' : '${j['clientId'] ?? ''}';
    var fin = 'Avoir $ref de ${euros(montant)} créé.';
    if (sortie == 'credit') {
      final c = f.v2
          ? await Api.post('/api/clients-v2/admin/${Uri.encodeComponent(cli)}/credit', {'mode': 'ajouter', 'montant': montant, 'motif': 'Avoir $ref'})
          : await Api.post('/caisse/api/clients/${Uri.encodeComponent(cli)}/credit', {'montant': montant, 'ref': ref});
      fin += c.ok ? ' La cagnotte d’impression du client est créditée.' : ' Attention : la cagnotte n’a pas pu être créditée (${c.erreur}).';
    } else {
      fin += sortie == 'especes' ? ' Pense à rendre les espèces au client.' : sortie == 'origine' ? ' Pense à rembourser le client par le même moyen.' : ' Pense à faire le remboursement ${sortie == 'carte' ? 'par carte' : 'par virement'}.';
    }
    annoncer(fin);
    msgOk = true;
    fF = 'avoirs';
    selF = null;
    await charger();
    return null;
  }

  /// Encaisser (fenêtre « Encaisser ») : la totalité ou un acompte
  Future<String?> encaisser(_Fa f, {required String moyen, required bool acompte, String montant = ''}) async {
    final m = acompte ? _num(montant) : f.reste;
    if (moyen == 'cb' && m > 0 && m < 1) return 'Carte : 1 € minimum (SumUp). Sous 1 €, le client règle en espèces.';
    if (acompte && !(m > 0)) return 'Indiquez le montant de l’acompte.';
    Rep r;
    if (f.v2) {
      r = await Api.post('/api/documents-v2/${Uri.encodeComponent(f.id)}/encaisser', {'moyen': moyen == 'cb' ? 'carte' : moyen, 'montant': acompte ? montant : ''});
      if (!r.ok) return r.erreur;
      final d = (r.json as Map)['document'] as Map? ?? {};
      annoncer(d['statut'] == 'confirmee' ? 'Facture ${f.ref} encaissée : elle est maintenant confirmée, reste à payer 0 €.' : 'Acompte enregistré sur ${f.ref} : reste ${euros(_dfN((d['totaux'] as Map?)?['reste']))} à payer.');
    } else if (acompte) {
      r = await Api.post('/caisse/api/facture-auto/${Uri.encodeComponent(f.cle)}/acompte', {'moyen': moyen, 'montant': montant});
      if (!r.ok) return r.erreur;
      annoncer('Acompte enregistré sur ${f.ref} : reste ${euros(_dfN((r.json as Map)['reste']))} à payer. La facture reste un brouillon jusqu’au solde.');
    } else {
      r = await Api.post('/caisse/api/facture-auto/${Uri.encodeComponent(f.cle)}/encaisser', {'moyen': moyen});
      if (!r.ok) return r.erreur;
      annoncer('Facture ${f.ref} encaissée : elle est maintenant confirmée, reste à payer 0 €.');
    }
    msgOk = true;
    await charger();
    return null;
  }

  _Fa? faDe(Map d) => factures.where((f) => f.cle == 'v2:${d['id']}').firstOrNull;
}

// ======================================================================= morceaux communs (maquette 2.0-G)
const _dfRouge = Color(0xFFB3261E);

/// Pastille de statut (st2)
class _St2 extends StatelessWidget {
  final String t;
  final String? ton;
  const _St2(this.t, {this.ton});
  static String tonDe(String t) => switch (t.split(' ·').first) {
        'Envoyé' || 'Vu' || 'Acompte reçu' || 'À payer le 3' || 'Envoyé · attend le client' => 'w',
        'Validé' || 'Payée' => 'ok',
        'Refusé' || 'Expiré' || 'En retard' => 'ko',
        'Avoir' => 'n',
        'Brouillon du mois' => 'v',
        _ => '',
      };
  @override
  Widget build(BuildContext context) {
    final k = ton ?? tonDe(t);
    final (fond, c) = switch (k) { 'w' => (const Color(0xFFFFE9A8), kN), 'ok' => (kV, kN), 'ko' => (const Color(0xFFFFE3E0), _dfRouge), 'n' => (kN, Colors.white), 'v' => (kN, kV), _ => (const Color(0xFFE9ECE6), kN) };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(99)),
      child: Text(t, style: titre(11.5, c: c), maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// Petit bouton (gk) : blanc, vert (v), noir (n), rouge (r), gris (g) ; ic seul si t est vide
class _Gk extends StatelessWidget {
  final String t, ton;
  final IconData? ic;
  final VoidCallback? onTap;
  final double haut;
  final bool large;
  const _Gk(this.t, this.onTap, {this.ic, this.ton = '', this.haut = 38, this.large = false});
  @override
  Widget build(BuildContext context) {
    // 2.2-L : plus de bord ni de fond noir ; « n » devient vert pâle
    final (fond, c, bord) = switch (ton) { 'v' => (kV, kN, kV), 'n' => (const Color(0xFFF1FFE5), kN, const Color(0xFFBDF59A)), 'r' => (Colors.white, _dfRouge, const Color(0xFFF0A8A8)), 'g' => (Colors.white, kN, kBord), _ => (Colors.white, kN, kBordBouton) };
    return Opacity(
      opacity: onTap == null ? .45 : 1,
      child: SizedBox(
        height: haut,
        child: Material(
          color: fond,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: bord, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.isEmpty ? 9 : 10),
              child: Row(mainAxisSize: large ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (ic != null) Icon(ic, size: t.isEmpty ? 17 : 15, color: c),
                if (ic != null && t.isNotEmpty) const SizedBox(width: 6),
                if (t.isNotEmpty) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: titre(13, c: c), maxLines: 1))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Étapes du suivi (sv) : (état ok / on / ko / vide, titre, détail)
class _Sv extends StatelessWidget {
  final List<(String, String, String)> e;
  const _Sv(this.e);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, x) in e.indexed)
          Padding(
            padding: EdgeInsets.only(bottom: i == e.length - 1 ? 0 : 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: switch (x.$1) { 'ok' => kV, 'on' => kN, 'ko' => const Color(0xFFFFE3E0), _ => kT }),
                child: x.$1 == 'ok' ? const Icon(Icons.check_rounded, size: 14, color: kN) : x.$1 == 'ko' ? const Icon(Icons.close_rounded, size: 13, color: _dfRouge) : Text('${i + 1}', style: titre(11, c: x.$1 == 'on' ? kV : kN)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.$2, style: texte(13, w: FontWeight.w700)),
                  if (x.$3.isNotEmpty) Text(x.$3, style: texte(12, c: kG)),
                ]),
              ),
            ]),
          ),
      ]);
}

/// Titre de section (sec) : barre verte penchée, nombre en pastille noire, aide à droite
class _Sec extends StatelessWidget {
  final String t;
  final int? n;
  final String aide;
  final double taille;
  const _Sec(this.t, {this.n, this.aide = '', this.taille = 17});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Row(children: [
          Transform(transform: Matrix4.skewX(-0.28), child: Container(width: 5, height: taille, color: kV)),
          const SizedBox(width: 9),
          Flexible(flex: 3, child: Text(t, style: titre(taille), maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (n != null) ...[const SizedBox(width: 9), Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(99)), child: Text('$n', style: texte(11.5, c: kV, w: FontWeight.w800)))],
          if (aide.isNotEmpty) ...[const SizedBox(width: 10), Expanded(flex: 2, child: Text(aide, style: texte(12, c: kG, w: FontWeight.w600), textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis))],
        ]),
      );
}

/// Étape d'une fenêtre (eta) : rond noir numéroté, ou vert coché
class _Eta extends StatelessWidget {
  final String t;
  final int n;
  final bool ok;
  const _Eta(this.n, this.t, {this.ok = false});
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 22, height: 22, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? kV : kN), child: ok ? const Icon(Icons.check_rounded, size: 13, color: kN) : Text('$n', style: titre(11, c: kV))),
        const SizedBox(width: 8),
        Flexible(child: Text(t.toUpperCase(), style: etiquette(12))),
      ]);
}

/// Carte de choix (gc)
class _Gc extends StatelessWidget {
  final bool on, centre;
  final IconData? ic;
  final String t, s;
  final VoidCallback onTap;
  const _Gc({required this.on, this.ic, required this.t, this.s = '', required this.onTap, this.centre = false});
  @override
  Widget build(BuildContext context) {
    final icone = ic == null
        ? null
        : Container(width: 34, height: 34, decoration: BoxDecoration(color: on ? kN : kGrisBtn, borderRadius: BorderRadius.circular(10)), child: Icon(ic, size: 18, color: on ? kV : kN));
    final txt = Column(crossAxisAlignment: centre ? CrossAxisAlignment.center : CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(t, style: titre(14), textAlign: centre ? TextAlign.center : TextAlign.start),
      if (s.isNotEmpty) Text(s, style: texte(11.5, c: kG), textAlign: centre ? TextAlign.center : TextAlign.start),
    ]);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: centre ? 6 : 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? kNonLu : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? kV : kBord, width: on ? 2 : 1.5),
          boxShadow: on ? const [BoxShadow(color: Color(0x6679FF22), spreadRadius: 3)] : null,
        ),
        child: centre
            ? Column(mainAxisSize: MainAxisSize.min, children: [if (icone != null) ...[icone, const SizedBox(height: 5)], txt])
            : Row(children: [if (icone != null) ...[icone, const SizedBox(width: 10)], Expanded(child: txt)]),
      ),
    );
  }
}

/// Grille de cartes de choix
Widget _grille(int col, List<Widget> w, {double ecart = 8}) => Column(children: [
      for (var i = 0; i < w.length; i += col)
        Padding(
          padding: EdgeInsets.only(bottom: i + col < w.length ? ecart : 0),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = i; j < i + col; j++) ...[if (j > i) SizedBox(width: ecart), Expanded(child: j < w.length ? w[j] : const SizedBox())],
            ]),
          ),
        ),
    ]);

/// Résumé gris en haut des fenêtres (rs)
Widget _rs(String a, String b) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [Expanded(child: Text(a, style: texte(13, c: const Color(0xFF33402E), w: FontWeight.w600))), const SizedBox(width: 10), Text(b, style: titre(15))]),
    );

Widget _dfMsg(Df e) => e.msg.isEmpty
    ? const SizedBox()
    : Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: e.msgOk ? kNonLu : const Color(0xFFFFE3E0), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Icon(e.msgOk ? Icons.check_rounded : Icons.error_outline_rounded, size: 17, color: e.msgOk ? kVt : _dfRouge),
            const SizedBox(width: 8),
            Expanded(child: Text(e.msg, style: texte(13, c: e.msgOk ? kVt : _dfRouge, w: FontWeight.w700))),
            InkWell(onTap: () => e.dire(''), child: Icon(Icons.close_rounded, size: 16, color: e.msgOk ? kVt : _dfRouge)),
          ]),
        ),
      );

/// Fenêtre de la maquette : sur Chromebook une fenêtre au centre (hd / bd / ft), sur téléphone un volet qui monte du bas
Future<T?> _fenetreDf<T>(BuildContext context, {required String titre_, required Widget Function(BuildContext, StateSetter) corps, required List<Widget> Function(BuildContext, StateSetter) pied}) {
  final large = MediaQuery.of(context).size.width >= kLarge;
  Widget tete(BuildContext c) => Row(children: [
        Transform(transform: Matrix4.skewX(-0.28), child: Container(width: 5, height: 19, color: kV)),
        const SizedBox(width: 10),
        Expanded(child: Text(titre_, style: titre(large ? 20 : 19))),
        if (large) BoutonRond(Icons.close_rounded, () => Navigator.pop(c), taille: 34, aide: 'Fermer'),
      ]);
  if (large) {
    return showDialog<T>(
      context: context,
      barrierColor: const Color(0x8C0D0F0D),
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: Container(
            width: 620,
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height - 48),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(padding: const EdgeInsets.fromLTRB(20, 12, 14, 12), decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kV, width: 3))), child: tete(c)),
                Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 14), child: corps(c, set))),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [for (final (i, w) in pied(c, set).indexed) ...[if (i > 0) const SizedBox(width: 10), w]]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    barrierColor: const Color(0x800D0F0D),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .9),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(14, 10, 14, 16 + MediaQuery.of(c).padding.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: const Color(0xFFD3D9CE), borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 10),
              tete(c),
              const SizedBox(height: 10),
              corps(c, set),
              const SizedBox(height: 12),
              Row(children: [for (final (i, w) in pied(c, set).indexed) ...[if (i > 0) const SizedBox(width: 10), i == pied(c, set).length - 1 ? Expanded(child: w) : w]]),
            ]),
          ),
        ),
      ),
    ),
  );
}

Future<bool> _dfConfirmer(BuildContext context, String titre_, String question, {String oui = 'Confirmer'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Expanded(child: Text(titre_, style: titre(19)))]),
        content: Text(question, style: texte(14.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Annuler', style: texte(14, w: FontWeight.w700))),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), onPressed: () => Navigator.pop(c, true), child: Text(oui, style: titre(14.5))),
        ],
      ),
    ) ==
    true;

/// Barre du bas Chromebook (act) : texte à gauche, bouton à droite
Widget _actDf(BuildContext context, String tx, [Widget? bouton]) => Container(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
      child: Row(children: [
        Expanded(child: Text(tx, style: texte(12.5, c: kG, w: FontWeight.w600))),
        if (bouton != null) ...[const SizedBox(width: 12), bouton],
      ]),
    );

/// Barre d'onglets Chromebook (ong)
class _OngDf extends StatelessWidget {
  final List<(String, String, int?, bool)> o; // clé, texte, nombre, nombre en vert
  final String on;
  final ValueChanged<String> choisir;
  final Widget? droite;
  const _OngDf(this.o, this.on, this.choisir, {this.droite});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        child: Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final x in o) ...[
                  Material(
                    color: x.$1 == on ? kV : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: BorderSide(color: x.$1 == on ? kV : kBord, width: 1.5)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(99),
                      onTap: () => choisir(x.$1),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(x.$2, style: texte(13, c: kN, w: FontWeight.w800)),
                          if (x.$3 != null) ...[
                            const SizedBox(width: 7),
                            x.$4
                                ? Container(padding: const EdgeInsets.symmetric(horizontal: 7), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('${x.$3}', style: titre(11)))
                                : Opacity(opacity: .75, child: Text('${x.$3}', style: titre(11, c: kN))),
                          ],
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ]),
            ),
          ),
          if (droite != null) ...[const SizedBox(width: 10), droite!],
        ]),
      );
}

/// Onglets téléphone (ongt), en segments ou en pastilles
class _OngTel extends StatelessWidget {
  final List<(String, String, int?)> o;
  final String on;
  final ValueChanged<String> choisir;
  final bool seg;
  const _OngTel(this.o, this.on, this.choisir, {this.seg = false});
  @override
  Widget build(BuildContext context) {
    Widget un((String, String, int?) x) => Material(
          color: x.$1 == on ? kN : (seg ? Colors.transparent : Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(seg ? 11 : 99), side: seg ? BorderSide.none : BorderSide(color: x.$1 == on ? kV : kBord, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(seg ? 11 : 99),
            onTap: () => choisir(x.$1),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: seg ? 6 : 11, vertical: 7),
              child: Row(mainAxisSize: seg ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: Text(x.$2, style: texte(12.5, c: x.$1 == on ? kV : (seg ? kG : kN), w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (x.$3 != null) ...[const SizedBox(width: 6), Container(padding: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('${x.$3}', style: titre(10.5)))],
              ]),
            ),
          ),
        );
    if (seg) {
      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [for (final (i, x) in o.indexed) ...[if (i > 0) const SizedBox(width: 2), Expanded(child: un(x))]]),
      );
    }
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final x in o) ...[un(x), const SizedBox(width: 6)]]));
  }
}

/// Carte téléphone (dcard) : bandeau du haut (réf, nom, montant), ligne du bas (détail + statut)
class _Dcard extends StatelessWidget {
  final String rf, nom, mt, bas;
  final String? statut;
  final bool on, rg;
  final VoidCallback? onTap;
  final List<Widget> plus;
  const _Dcard({required this.rf, this.nom = '', required this.mt, this.bas = '', this.statut, this.on = false, this.rg = false, this.onTap, this.plus = const []});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: rg ? const Color(0xFFFFF1EF) : on ? kNonLu : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: rg ? _dfRouge : on ? kV : kBord, width: on ? 2 : 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Text(rf, style: titre(15)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(nom, style: texte(13, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 8),
                  Text(mt, style: titre(17)),
                ]),
                if (bas.isNotEmpty || statut != null) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(child: Text(bas, style: texte(12.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis)),
                    if (statut != null) ...[const SizedBox(width: 8), _St2(statut!)],
                  ]),
                ],
                for (final w in plus) ...[const SizedBox(height: 8), w],
              ]),
            ),
          ),
        ),
      );
}

/// Recherche du haut (Chromebook) pour Devis et Facture
class _RechDf extends StatefulWidget {
  final String aide;
  const _RechDf(this.aide);
  @override
  State<_RechDf> createState() => _RechDfState();
}

class _RechDfState extends State<_RechDf> {
  late final c = TextEditingController(text: Df.e.rech);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        onChanged: (v) {
          Df.e.rech = v;
          Df.e.maj();
        },
        style: texte(13.5, w: FontWeight.w600),
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.aide,
          hintStyle: texte(13.5, c: kG2, w: FontWeight.w600),
          prefixIcon: const Icon(Icons.search_rounded, color: kG2, size: 18),
          prefixIconConstraints: const BoxConstraints(minWidth: 40),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBord, width: 1.5)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
        ),
      );
}

/// En-tête Chromebook de Devis et de Facture (dans la barre blanche du haut)
class EnTeteDf extends StatelessWidget {
  final String cle;
  const EnTeteDf(this.cle, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Df.e,
        builder: (context, _) {
          final e = Df.e, fac = cle == 'factures';
          return Row(children: [
            const TraitVert(h: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(fac ? 'Facture' : 'Devis', style: titre(23), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (fac && e.onglet == 'fa') ...[
              SizedBox(
                height: 42,
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kBordBouton, width: 1.5)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _copieSurete(context),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [const Icon(Icons.lock_outline_rounded, size: 17), const SizedBox(width: 6), Text('Copie de sûreté', style: titre(13.5))])),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            SizedBox(width: 300, height: 42, child: _RechDf(fac && e.onglet == 'dif' ? 'Client…' : 'N°, client, montant…')),
            const SizedBox(width: 12),
          ]);
        },
      );
}

Future<void> _copieSurete(BuildContext context) async {
  if (!await _dfConfirmer(context, 'Copie de sûreté', 'Faire une copie de sûreté des fichiers de comptabilité ? Rien n’est modifié ni supprimé.', oui: 'Faire la copie')) return;
  final r = await Df.e.act('/caisse/api/compta-archive', {}, recharger: false);
  if (r != null && r.json is Map) Df.e.dire('Copie de sûreté faite (${(r.json as Map)['dossier']}) : ${(r.json as Map)['fichiers']} fichier(s), rien n’a été modifié ni supprimé.');
}

// ======================================================================= Devis
class DevisEcran extends StatefulWidget {
  final bool large;
  const DevisEcran({super.key, required this.large});
  @override
  State<DevisEcran> createState() => _DevisEcranState();
}

class _DevisEcranState extends State<DevisEcran> {
  final e = Df.e;
  @override
  void initState() {
    super.initState();
    e.addListener(_maj);
    e.charger();
  }

  @override
  void dispose() {
    e.removeListener(_maj);
    super.dispose();
  }

  void _maj() {
    if (mounted) setState(() {});
  }

  static const _filtres = [('tous', 'Tous'), ('brouillon', 'Brouillons'), ('attente', 'Envoyés'), ('valide', 'Validés'), ('refuse', 'Refusés'), ('expire', 'Expirés')];

  @override
  Widget build(BuildContext context) => widget.large ? _grand() : _tel();

  // ——————————————————————— Chromebook
  Widget _grand() {
    final L = e.devisFiltres(), d = e.devisSel;
    return Column(children: [
      _OngDf([for (final f in _filtres) (f.$1, f.$2, e.nbDevis(f.$1), false)], e.fD, (k) {
        e.fD = k;
        e.selD = null;
        e.maj();
      }, droite: _BoutonB('Comment le client est prévenu', () => _commentPrevenu(context), ic: Icons.visibility_outlined, haut: 38)),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _dfMsg(e),
                _rangD(null, false),
                const SizedBox(height: 9),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: e.charger,
                    child: ListView(children: [
                      if (L.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(!e.pret ? 'Chargement des devis…' : 'Aucun devis ici.', style: texte(14, c: kG))),
                      for (final x in L) Padding(padding: const EdgeInsets.only(bottom: 9), child: _rangD(x, x.id == d?.id)),
                      const SizedBox(height: 12),
                    ]),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 18),
            SizedBox(width: 390, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 16, right: 6), child: d == null ? const SizedBox() : _panneau(d))),
          ]),
        ),
      ),
      _actDf(context, 'Le client valide son devis dans son espace client, sur le site ou dans l’appli : plus de validation par mail.', _BoutonV('Nouveau devis', () => Nav.aller('prisecommande'), ic: Icons.add_rounded, haut: 46)),
    ]);
  }

  Widget _rangD(_Dv? x, bool on) {
    final th = x == null;
    final st = TextStyle(fontFamily: texte(12).fontFamily, fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white);
    final cells = <Widget>[
      SizedBox(width: 88, child: th ? Text('N°', style: st) : Text(x.ref, style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
      const SizedBox(width: 12),
      Expanded(
        child: th
            ? Text('Client', style: st)
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.client, style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (x.resume.isNotEmpty) Text(x.resume, style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
      ),
      const SizedBox(width: 12),
      SizedBox(width: 48, child: th ? Text('Date', style: st) : Text(_dfJ(x.date), style: texte(13, c: kG, w: FontWeight.w600))),
      const SizedBox(width: 12),
      SizedBox(width: 92, child: th ? Text('Total TTC', style: st, textAlign: TextAlign.right) : Text(euros(x.ttc), style: titre(15), textAlign: TextAlign.right, maxLines: 1)),
      const SizedBox(width: 12),
      SizedBox(width: 92, child: Align(alignment: Alignment.centerRight, child: th ? Text('Statut', style: st) : _St2(x.statutLib))),
    ];
    return Container(
      decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: kV, spreadRadius: 3)]) : null,
      child: Material(
      color: th ? kV : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: th || on ? kV : kBord, width: on ? 2 : 1.5)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: th
            ? null
            : () {
                e.selD = x.id;
                e.maj();
              },
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: th ? 9 : 10),
          child: Row(children: cells),
        ),
      ),
    ));
  }

  List<(String, String, String)> _suivi(_Dv d) {
    final st = d.st, c = '${d.d['canal'] ?? ''}', E = <(String, String, String)>[];
    if (st == 'brouillon') return [('on', 'Pas encore envoyé', 'Sans numéro, invisible du client. Le numéro est attribué à l’envoi.'), ('', 'Validation', 'par le client, dans son espace'), ('', 'Facture', 'quand il est validé')];
    final quand = _dfHm(d.d['dernierEnvoiLe'] ?? d.d['envoyeLe']);
    E.add(('ok', 'Devis envoyé', '${c == 'mail_appli' ? 'Mail et notification envoyés' : c == 'appli' || c == 'notification' ? 'Notification envoyée dans l’appli' : c == 'mail' ? 'Mail envoyé' : 'Disponible dans son espace'}${quand.isEmpty ? '' : ' · $quand'}'));
    E.add(d.vu ? ('ok', 'Vu par le client', _dfHm(d.d['vuLe'])) : ('', 'Vu par le client', 'Pas encore ouvert'));
    final par = '${d.d['reponseSur'] ?? ''}';
    if (st == 'valide') {
      E.add(('ok', par.isNotEmpty ? 'Validé à la main' : 'Validé par le client', '${_dfHm(d.d['valideLe'])}${par.isNotEmpty ? ' · réponse $par' : d.d['valideSur'] != null ? ' · depuis ${d.d['valideSur']}' : ''}'));
      if (d.acompte > 0) {
        final p = d.d['acomptePaye'];
        E.add(p is Map ? ('ok', 'Acompte ${euros(_dfN(p['montant']))}', 'reçu · ${_libMoy['${p['moyen']}'] ?? '${p['moyen']}'} · ${_dfJ(p['date'])}') : ('on', 'Acompte ${euros(d.acompte)}', 'attendu · à pointer dans Facture'));
      }
      final f = e.factureDuDevis(d);
      E.add(f != null ? ('ok', 'Facture ${f['ref']}', f['statut'] == 'confirmee' ? 'encaissée' : 'à encaisser') : ('', 'Facture', 'à faire quand tu veux'));
    } else if (st == 'refuse') {
      E.add(('ko', par.isNotEmpty ? 'Refusé à la main' : 'Refusé par le client', '${_dfHm(d.d['refuseLe'])}${par.isNotEmpty ? ' · réponse $par' : ''}'));
    } else if (st == 'expire') {
      E.add(('ko', 'Expiré', 'La date de validité est dépassée'));
    } else {
      final v = _dfJ(d.d['valableJusqu']);
      E.add(('on', 'Validation', 'En attente du client${v.isEmpty ? '' : ' · valable jusqu’au $v'}'));
      E.add(('', 'Facture', 'À créer quand il est validé'));
    }
    return E;
  }

  Widget _panneau(_Dv d) {
    final st = d.st;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('DEVIS SÉLECTIONNÉ', style: etiquette(10.5)),
        const SizedBox(height: 6),
        Text('${d.ref} · ${d.client}', style: titre(21)),
        const SizedBox(height: 3),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [Text('Du ${_dfJ(d.date)}${d.resume.isEmpty ? '' : ' · ${d.resume}'} ·', style: texte(12.5, c: kG, w: FontWeight.w600)), _St2(d.statutLib)]),
        const SizedBox(height: 10),
        _total(d),
        const SizedBox(height: 10),
        _Sv(_suivi(d)),
        if (st == 'attente') ...[const SizedBox(height: 10), _repondu(d)],
        const SizedBox(height: 10),
        ..._actions(d),
      ]),
    );
  }

  Widget _total(_Dv d) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text('Total TTC${d.acompte > 0 && d.ttc > 0 ? ' · acompte ${(d.acompte / d.ttc * 100).round()} %' : ''}', style: texte(12.5, c: kG, w: FontWeight.w600))),
          Text(euros(d.ttc), style: titre(22, c: kN)),
        ]),
      );

  Widget _repondu(_Dv d) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: kD, border: Border.all(color: const Color(0xFF5ED10F), width: 1.5), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Le client a répondu autrement ?', style: titre(13.5)),
          Text('Par téléphone, par mail ou à l’atelier : tu enregistres sa réponse toi-même.', style: texte(12.5, c: const Color(0xFF33402E))),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _Gk('Valider à la main', () => _aLaMain(d, true), ic: Icons.check_rounded, ton: 'v'),
            _Gk('Refuser à la main', () => _aLaMain(d, false), ic: Icons.close_rounded),
          ]),
        ]),
      );

  List<Widget> _actions(_Dv d) {
    final st = d.st;
    final pdf = _Gk('Voir le PDF', () => Api.ouvrirPdf(d.pdf, d.ref), ic: Icons.description_outlined);
    final sup = SizedBox(width: 38, child: Tooltip(message: 'Supprimer', child: _Gk('', () => _supprimer(d), ic: Icons.delete_outline_rounded, ton: 'r')));
    if (st == 'valide') {
      return [
        Row(children: [Expanded(child: pdf), const SizedBox(width: 7), if (d.v2) Expanded(child: _Gk('Bon de commande', () => e.bonCommande(d.id), ic: Icons.assignment_outlined))]),
        const SizedBox(height: 8),
        _Gk('Transformer en facture', () => _transformer(d), ic: Icons.receipt_long_outlined, ton: 'v', haut: 42, large: true),
      ];
    }
    return [
      Row(children: [
        Expanded(flex: 12, child: pdf),
        if (st == 'attente' || st == 'brouillon') ...[const SizedBox(width: 6), Expanded(flex: 11, child: _Gk(st == 'brouillon' ? 'Envoyer' : 'Renvoyer', () => _envoyer(d), ic: Icons.send_outlined))],
        if (d.modifiable) ...[const SizedBox(width: 6), Expanded(flex: 10, child: _Gk('Modifier', () => _modifier(d), ic: Icons.edit_outlined))],
        const SizedBox(width: 6),
        sup,
      ]),
    ];
  }

  // ——————————————————————— actions
  Future<void> _envoyer(_Dv d) async {
    if (!await _dfConfirmer(context, d.st == 'brouillon' ? 'Envoyer le devis' : 'Renvoyer le devis', d.st == 'brouillon' ? 'Envoyer ce devis à ${d.client} ? Le numéro est attribué maintenant (${euros(d.ttc)}).' : 'Prévenir ${d.client} que son devis ${d.ref} est disponible ?', oui: 'Envoyer')) return;
    await e.envoyer(d);
  }

  Future<void> _supprimer(_Dv d) async {
    if (!await _dfConfirmer(context, 'Supprimer le devis', 'Supprimer le devis ${d.ref} (${d.client}) ? Cette action est définitive.', oui: 'Supprimer')) return;
    await e.act('${d.route}/supprimer', {}, ok: 'Devis ${d.ref} supprimé.');
    e.selD = null;
  }

  Future<void> _modifier(_Dv d) async {
    await Pc.e.ouvrirDevis(d.d);
    Nav.aller('prisecommande');
  }

  /// La facture d'un devis validé : celle que le serveur a déjà faite (commande prête), sinon une facture à encaisser reprenant le devis
  Future<void> _transformer(_Dv d) async {
    final f = e.factureDuDevis(d);
    if (f != null) {
      e.onglet = f['statut'] == 'confirmee' ? 'fa' : 'enc';
      e.selF = 'v2:${f['id']}';
      e.fF = 'toutes';
      e.dire('La facture ${f['ref']} de ce devis existe déjà.');
      return Nav.aller('factures');
    }
    if (!d.v2) return Nav.aller('prisecommande');
    if (d.acompte > 0) {
      e.dire('Ce devis a un acompte : la facture se fait toute seule quand la commande est prête, l’acompte y est déduit.');
      return;
    }
    if (!await _dfConfirmer(context, 'Transformer en facture', 'Faire la facture du devis ${d.ref} (${euros(d.ttc)}) ? Elle arrive dans Facture, à encaisser.', oui: 'Faire la facture')) return;
    final r = await e.act('/api/documents-v2/facture', {'client': d.d['client'], 'lignes': d.d['lignes'], 'remise': d.d['remise'] ?? {'type': 'aucune'}, 'devis': d.d['ref']});
    final doc = r?.json is Map ? (r!.json as Map)['document'] as Map? : null;
    if (doc == null) return;
    e.onglet = 'enc';
    e.dire('Facture ${doc['ref']} faite : elle est à encaisser.');
    Nav.aller('factures');
  }

  Future<void> _aLaMain(_Dv d, bool valider) async {
    var par = 'telephone';
    final ok = await _fenetreDf<bool>(
      context,
      titre_: valider ? 'Valider ce devis à la place du client ?' : 'Refuser ce devis à la place du client ?',
      corps: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _rs('${d.ref} · ${d.client}${d.resume.isEmpty ? '' : ' · ${d.resume}'}', '${euros(d.ttc)} TTC'),
        const SizedBox(height: 12),
        const _Eta(1, 'Comment le client a répondu'),
        const SizedBox(height: 8),
        _grille(MediaQuery.of(c).size.width >= kLarge ? 4 : 2, [
          for (final x in const [('telephone', Icons.phone_outlined, 'Téléphone'), ('mail', Icons.mail_outline_rounded, 'Mail'), ('atelier', Icons.storefront_outlined, 'À l’atelier'), ('chat', Icons.chat_bubble_outline_rounded, 'Chat')])
            _Gc(on: par == x.$1, ic: x.$2, t: x.$3, centre: true, onTap: () => set(() => par = x.$1)),
        ]),
        const SizedBox(height: 12),
        const _Eta(2, 'Ce qui se passe'),
        const SizedBox(height: 8),
        _Sv(valider
            ? [
                ('ok', 'Le devis passe en « Validé »', 'Le client le voit validé dans son espace (site et appli).'),
                ('ok', 'La commande part en Production', d.acompte > 0 ? 'Dès que l’acompte de ${euros(d.acompte)} est pointé dans Facture.' : 'Sans acompte demandé sur ce devis.'),
              ]
            : [('ok', 'Le devis passe en « Refusé »', 'Le client le voit refusé dans son espace (site et appli).'), ('ok', 'Rien ne part en Production', 'Tu peux toujours lui refaire un devis.')]),
      ]),
      pied: (c, set) => [
        _BoutonB('Annuler', () => Navigator.pop(c, false)),
        _BoutonV(valider ? 'Valider le devis' : 'Refuser le devis', () => Navigator.pop(c, true), ic: valider ? Icons.check_rounded : Icons.close_rounded),
      ],
    );
    if (ok != true) return;
    await e.act('${d.route}/${valider ? 'valider' : 'refuser'}', {'par': par}, ok: valider ? 'Devis ${d.ref} validé : la commande est dans Production.' : 'Devis ${d.ref} refusé.');
  }

  // ——————————————————————— téléphone
  Widget _tel() {
    final L = e.devisFiltres();
    final haut = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(14, haut + 6, 14, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              BoutonRond(Icons.close_rounded, () => Nav.aller('accueil'), taille: 36, aide: 'Quitter'),
              const SizedBox(width: 10),
              Expanded(child: Text('Devis', style: titre(19))),
              ValueListenableBuilder<int>(valueListenable: Cloche.nonLues, builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, () => ouvrirClocheTel(context), taille: 36, badge: n, aide: 'Notifications')),
            ]),
            const SizedBox(height: 8),
            SizedBox(height: 44, child: _RechDf('N°, client, montant…')),
            const SizedBox(height: 8),
            _OngTel([for (final f in _filtres) (f.$1, f.$2, e.nbDevis(f.$1))], e.fD, (k) {
              e.fD = k;
              e.maj();
            }),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: e.charger,
            child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
              _dfMsg(e),
              if (L.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(!e.pret ? 'Chargement des devis…' : 'Aucun devis ici.', style: texte(14, c: kG))),
              for (final (i, d) in L.indexed) _Dcard(rf: d.ref, nom: d.client, mt: euros(d.ttc), bas: '${_dfJ(d.date)}${d.resume.isEmpty ? '' : ' · ${d.resume}'}', statut: d.statutLib, on: i == 0 && d.st == 'attente', onTap: () => _ouvrirTel(d)),
            ]),
          ),
        ),
        _basTelDf(context, [_BoutonV('Nouveau devis', () => Nav.aller('prisecommande'), ic: Icons.add_rounded, plein: true, haut: 50)]),
      ]),
    );
  }

  void _ouvrirTel(_Dv d) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _DevisTel(d.id, this)));
}

Widget _basTelDf(BuildContext context, List<Widget> w) => Container(
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
      padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
      child: Row(children: [for (final (k, x) in w.indexed) ...[if (k > 0) const SizedBox(width: 10), k == w.length - 1 ? Expanded(child: x) : x]]),
    );

/// Téléphone : le devis choisi, avec tout son suivi
class _DevisTel extends StatelessWidget {
  final String id;
  final _DevisEcranState s;
  const _DevisTel(this.id, this.s);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Df.e,
        builder: (context, _) {
          final d = Df.e.devis.where((x) => x.id == id).firstOrNull;
          final haut = MediaQuery.of(context).padding.top;
          if (d == null) return const Scaffold(backgroundColor: kFond);
          final st = d.st;
          return Scaffold(
            backgroundColor: kFond,
            body: Column(children: [
              Container(
                padding: EdgeInsets.fromLTRB(14, haut + 6, 14, 10),
                decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    BoutonRond(Icons.chevron_left_rounded, () => Navigator.pop(context), taille: 36, aide: 'Retour'),
                    const SizedBox(width: 10),
                    Expanded(child: Text(d.ref, style: titre(19))),
                    PopupMenuButton<String>(
                      tooltip: 'Plus',
                      color: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBordBouton, width: 1.5)),
                      onSelected: (k) => switch (k) { 'env' => s._envoyer(d), 'mod' => s._modifier(d).then((_) { if (context.mounted) Navigator.pop(context); }), 'sup' => s._supprimer(d).then((_) { if (context.mounted) Navigator.pop(context); }), _ => null },
                      itemBuilder: (_) => [
                        if (st == 'attente' || st == 'brouillon') PopupMenuItem(value: 'env', child: Text(st == 'brouillon' ? 'Envoyer le devis' : 'Renvoyer le devis', style: texte(14, w: FontWeight.w700))),
                        if (d.modifiable) PopupMenuItem(value: 'mod', child: Text('Modifier', style: texte(14, w: FontWeight.w700))),
                        if (st != 'valide') PopupMenuItem(value: 'sup', child: Text('Supprimer', style: texte(14, c: _dfRouge, w: FontWeight.w700))),
                      ],
                      child: Container(width: 36, height: 36, decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)), child: const Icon(Icons.more_horiz_rounded, size: 20)),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Row(children: [Flexible(child: Text('${d.client} · ${_dfJ(d.date)} · ', style: texte(12.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)), _St2(d.statutLib)]),
                ]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
                  _dfMsg(Df.e),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Expanded(child: Text('Total TTC${d.acompte > 0 && d.ttc > 0 ? ' · acompte ${(d.acompte / d.ttc * 100).round()} %' : ''}', style: texte(13, c: kG, w: FontWeight.w600))),
                      Text(euros(d.ttc), style: titre(24, c: kN)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Text('Suivi', style: titre(17)),
                  const SizedBox(height: 8),
                  Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)), child: _Sv(s._suivi(d))),
                  if (st == 'attente') ...[const SizedBox(height: 10), s._repondu(d)],
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: _Gk('Voir le PDF', () => Api.ouvrirPdf(d.pdf, d.ref), ic: Icons.description_outlined, haut: 46)),
                    if (d.v2 && st == 'valide') ...[const SizedBox(width: 8), Expanded(child: _Gk('Bon de commande', () => Df.e.bonCommande(d.id), ic: Icons.assignment_outlined, haut: 46))],
                  ]),
                ]),
              ),
              if (st == 'valide') _basTelDf(context, [_BoutonV('Transformer en facture', () => s._transformer(d).then((_) { if (context.mounted && Nav.page.value == 'factures') Navigator.pop(context); }), ic: Icons.receipt_long_outlined, plein: true, haut: 50)])
              else if (st == 'attente' || st == 'brouillon') _basTelDf(context, [_BoutonV(st == 'brouillon' ? 'Envoyer le devis' : 'Renvoyer le devis', () => s._envoyer(d), ic: Icons.send_outlined, plein: true, haut: 50)]),
            ]),
          );
        },
      );
}

Future<void> _commentPrevenu(BuildContext context) => showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kD,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFF5ED10F), width: 1.5)),
        title: Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Expanded(child: Text('Comment le client est prévenu', style: titre(19)))]),
        content: Text.rich(TextSpan(style: texte(14), children: [
          TextSpan(text: 'Mail : ', style: texte(14, w: FontWeight.w800)),
          const TextSpan(text: 'le client est invité à ouvrir son espace ou à en créer un avec la même adresse e-mail.\n'),
          TextSpan(text: 'Appli : ', style: texte(14, w: FontWeight.w800)),
          const TextSpan(text: 'une notification s’ajoute si le client est inscrit aux notifications.\n'),
          TextSpan(text: 'Validation : ', style: texte(14, w: FontWeight.w800)),
          const TextSpan(text: 'le client valide son devis dans son espace client, sur le site ou dans l’appli.'),
        ])),
        actions: [FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), onPressed: () => Navigator.pop(c), child: Text('J’ai compris', style: titre(14.5)))],
      ),
    );
