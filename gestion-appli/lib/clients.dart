part of 'prisecommande.dart';

/// Clients (maquette 2.0-D validée) : le menu Clients de la Gestion web, en mode appli.
/// La liste en cartes avec la fiche du client à droite, la fiche en onglets, la création d'un client étape par étape,
/// et les comptes différés. Mêmes accès au serveur que la Gestion web (clients-v2.js) : tout part sur Render,
/// le client voit sa cagnotte d'impression, ses informations et ses contacts sur le site et l'appli.

const _libType = {'particulier': 'Particulier', 'pro': 'Pro', 'association': 'Association', 'administration': 'Administration'};
const _libRole = {'tresorier': 'Trésorier', 'comptable': 'Comptable', 'gestionnaire': 'Gestionnaire', 'collaborateur': 'Collaborateur', 'interim': 'Intérim', 'autre': 'Autre personne'};
const _moisL = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
String _nomC(Map c) => [c['prenom'], c['nom']].where(_v).join(' ').trim();
String _ini(Map c) {
  final p = '${c['prenom'] ?? ''}'.trim(), n = '${c['nom'] ?? ''}'.trim();
  if (p.isNotEmpty && n.isNotEmpty) return (p[0] + n[0]).toUpperCase();
  final m = n.split(RegExp(r'\s+')).where((x) => x.isNotEmpty && x.length > 2 || x == n).toList();
  if (m.length >= 2) return (m[0][0] + m[1][0]).toUpperCase();
  return n.isEmpty ? '?' : n.substring(0, n.length > 1 ? 2 : 1).toUpperCase();
}

num _nb(Object? v) => v is num ? v : num.tryParse('${v ?? ''}'.replaceAll(',', '.')) ?? 0;
String _depuis(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  return d == null ? '' : '${_moisL[d.month - 1]} ${d.year}';
}

class Cli extends ChangeNotifier {
  static final e = Cli();
  List<Map> L = [], majs = [], cds = [], rtd = [], plf = [], pros = [];
  Map dem = {}, chs = {};
  Object? taux;
  bool charge = false, pret = false;
  String filtre = 'tous', rech = '', msg = '', attente = '';
  /// liste · fiche · nouveau · differes
  String vue = 'liste', onglet = 'resume';
  String? sel;
  Map? H, envois;
  String? hNum;

  void maj() => notifyListeners();

  Future<Map> _get(String chemin) async {
    final r = await Api.get(chemin);
    if (!r.ok) throw r.erreur;
    return _m(r.json);
  }

  Future<Map> _post(String chemin, [Map<String, dynamic>? corps]) async {
    final r = await Api.post(chemin, corps ?? {});
    if (!r.ok) throw r.erreur;
    return _m(r.json);
  }

  String _n(String num) => '/api/clients-v2/admin/${Uri.encodeComponent(num)}';

  Future<void> charger() async {
    charge = true;
    maj();
    try {
      L = [for (final c in _l((await _get('/api/clients-v2/admin'))['clients'])) if (c is Map) c];
      msg = '';
    } catch (er) {
      msg = '$er';
    }
    try {
      final r = await Api.get('/caisse/api/comptes');
      majs = [for (final c in (r.json is List ? r.json as List : _l(_m(r.json)['comptes']))) if (c is Map && (_v(c['majDemande']) || _v(c['majInfo']))) c];
    } catch (_) {}
    try {
      dem = await _get('/api/clients-v2/admin/demandes');
    } catch (_) {}
    try {
      cds = [for (final c in _l((await _get('/api/clients-v2/admin/comptes-differes'))['comptes'])) if (c is Map) c];
    } catch (_) {}
    try {
      chs = await _get('/api/clients-v2/admin/chartes');
    } catch (_) {}
    try {
      final r = await _get('/api/clients-v2/admin/retards');
      rtd = [for (final c in _l(r['factures'])) if (c is Map) c];
      taux ??= r['taux'];
    } catch (_) {}
    try {
      plf = [for (final c in _l((await _get('/api/clients-v2/admin/plafond'))['commandes'])) if (c is Map) c];
    } catch (_) {}
    charge = false;
    pret = true;
    maj();
  }

  Map? get client => sel == null ? null : L.cast<Map?>().firstWhere((c) => c!['numero'] == sel, orElse: () => null);
  bool pro(Map c) => c['type'] != 'particulier';
  bool differe(Map c) => c['reglement'] == 'differe';
  String paiement(Map c) => differe(c) ? 'Compte différé' : c['type'] == 'particulier' ? 'Carte de fidélité' : 'Paiement à la commande';
  int get nDemandes => _l(dem['demandes']).length + plf.length;

  int compte(String f) => f == 'tous' ? L.length : L.where((c) => f == 'differe' ? differe(c) : c['type'] == f).length;

  List<Map> liste() {
    final m = _sans(rech);
    return L.where((c) => (filtre == 'tous' || (filtre == 'differe' ? differe(c) : c['type'] == filtre)) && (m.isEmpty || _sans([c['numero'], c['nom'], c['prenom'], c['email'], c['telephone'], c['ville']].join(' ')).contains(m))).toList()
      ..sort((a, b) => '${b['derniere'] ?? ''}'.compareTo('${a['derniere'] ?? ''}'));
  }

  void chercher(String v) {
    rech = v;
    maj();
  }

  void choisir(Map c) {
    sel = '${c['numero']}';
    histo(sel!);
    maj();
  }

  Future<void> histo(String num, {bool force = false}) async {
    if (hNum == num && !force && H != null) return;
    hNum = num;
    H = null;
    envois = null;
    maj();
    try {
      final h = await _get('${_n(num)}/historique').timeout(const Duration(seconds: 25));
      if (hNum == num) H = h;
    } catch (_) {
      if (hNum == num) H = const {'erreur': true};
    }
    try {
      final e = await _get('/caisse/api/clients-envois/${Uri.encodeComponent(num)}');
      if (hNum == num) envois = e;
    } catch (_) {}
    maj();
  }

  void ouvrir(Map c, [String o = 'resume']) {
    choisir(c);
    vue = 'fiche';
    onglet = o;
    msg = '';
    maj();
  }

  void retour() {
    vue = 'liste';
    msg = '';
    maj();
  }

  Future<bool> agir(String titre, Future<void> Function() fn, {bool recharger = true}) async {
    attente = titre;
    msg = '';
    maj();
    var ok = true;
    try {
      await fn();
      if (recharger) await charger();
    } catch (er) {
      msg = '$er';
      ok = false;
    }
    attente = '';
    maj();
    return ok;
  }

  void _remplacer(Map c) {
    final i = L.indexWhere((x) => x['numero'] == c['numero']);
    if (i >= 0) L[i] = c;
  }

  // ——— fiche
  Future<bool> sauver(Map c, Map<String, dynamic> F) => agir('Enregistrement…', () async {
        final r = await Api.put(_n('${c['numero']}'), F);
        if (!r.ok) throw r.erreur;
        final n = _m(_m(r.json)['client']);
        if (n.isNotEmpty) _remplacer(n);
      }, recharger: false);

  Future<bool> supprimer(Map c) => agir('Suppression du compte…', () async {
        final r = await Api.supprimer(_n('${c['numero']}'));
        if (!r.ok) throw r.erreur;
        L.removeWhere((x) => x['numero'] == c['numero']);
        sel = null;
        vue = 'liste';
      }, recharger: false);

  Future<bool> cagnotte(Map c, String mode, String montant, String motif) => agir('Mise à jour de la cagnotte…', () async {
        await _post('${_n('${c['numero']}')}/credit', {'mode': mode, 'montant': montant, 'motif': motif});
        await histo('${c['numero']}', force: true);
      }, recharger: false);

  // 2.0-C3 : compte test (ses commandes arrivent en mode TEST en Production)
  Future<bool> compteTest(Map c, bool on) => agir('Enregistrement…', () async {
        await _post('${_n('${c['numero']}')}/compte-test', {'on': on});
        c['compteTest'] = on ? DateTime.now().toIso8601String() : null;
      }, recharger: false);

  Future<bool> rgpd(Map c, String etat) => agir('Enregistrement…', () async {
        final j = await _post('${_n('${c['numero']}')}/rgpd', {'etat': etat});
        final n = _m(j['client']);
        if (n.isNotEmpty) _remplacer(n);
      });

  Future<bool> masquer(Map c, String cle) => agir('Enregistrement…', () async {
        await _post('${_n('${c['numero']}')}/masquer', {'id': cle});
        await histo('${c['numero']}', force: true);
      }, recharger: false);

  Future<bool> envoyer(Map c, String type) => agir('Envoi en cours…', () async {
        await _post('/caisse/api/clients-envois/${Uri.encodeComponent('${c['numero']}')}', {'type': type});
        await histo('${c['numero']}', force: true);
      }, recharger: false);

  Future<bool> contacts(Map c, List nouvelle) {
    final F = Map<String, dynamic>.from(c)..['contacts'] = nouvelle;
    return sauver(c, F);
  }

  // ——— majs, demandes, différés
  Future<bool> traiterMaj(Map m, String action) => agir('Enregistrement…', () => _post('/caisse/api/comptes/${Uri.encodeComponent('${m['id']}')}/traite', {'action': action}));
  Future<bool> demande(Map d, String action) => agir(action == 'valider' ? 'Validation…' : 'Refus…', () => _post('${_n('${d['numero']}')}/demandes/${Uri.encodeComponent('${d['id']}')}', {'action': action}));
  Future<bool> plafond(Map x, String action) => agir(action == 'valider' ? 'Validation…' : 'Refus…', () => _post('/api/clients-v2/admin/plafond/${Uri.encodeComponent('${x['id']}')}', {'action': action}));
  Future<bool> relancer(Map f) => agir('Relance…', () => _post('/api/clients-v2/admin/retards/${Uri.encodeComponent('${f['id']}')}/relancer'));
  Future<bool> penalites(Map f, String t) => agir('Création de la facture…', () => _post('/api/clients-v2/admin/retards/${Uri.encodeComponent('${f['id']}')}/penalites', {'taux': t.replaceAll(',', '.')}));
  /// Charte 2027 signée : ouvrir l'accès au compte différé ou refuser
  Future<bool> charte(Map x, String action) => agir(action == 'valider' ? 'Ouverture de l’accès…' : 'Refus…', () => _post('${_n('${x['numero']}')}/chartes/${Uri.encodeComponent('${x['id']}')}', {'action': action}));
  Future<bool> charteUn(String numero) => agir('Envoi de la charte…', () => _post('${_n(numero)}/charte-envoi'));
  List<Map> get sansCharte => cds.where((c) => c['reglement'] == 'differe' && !_v(c['envoyeeLe'])).toList();
  Future<bool> charteTous() => agir('Envoi de la charte…', () async {
        for (final c in sansCharte) {
          await _post('${_n('${c['numero']}')}/charte-envoi');
        }
      });

  Future<void> chargerPros() async {
    try {
      pros = [for (final c in _l((await _get('/api/clients-v2/admin/pros'))['clients'])) if (c is Map) c];
    } catch (_) {}
    maj();
  }

  // ——— nouveau client, étape par étape
  Map<String, dynamic> n = {};
  int etapeN = 1;
  List<Map> annu = [];
  String annuMsg = '';
  int annuChoix = -1;
  Map? cree;

  void nouveau() {
    n = {'type': 'pro', 'siret': '', 'nom': '', 'prenom': '', 'email': '', 'telephone': '', 'adresse': '', 'cp': '', 'ville': '', 'tva': '', 'reglement': 'commande', 'tr': <String, dynamic>{'role': 'tresorier', 'prenom': '', 'nom': '', 'email': '', 'telephone': ''}};
    etapeN = 1;
    annu = [];
    annuMsg = '';
    annuChoix = -1;
    cree = null;
    vue = 'nouveau';
    msg = '';
    maj();
  }

  bool get nPart => n['type'] == 'particulier';
  List<String> get etapesN => nPart ? const ['Type de client', 'Coordonnées', 'Envoyer au client'] : const ['Type de client', 'La structure', 'Coordonnées', 'Règlement', 'Envoyer au client'];
  String get etapeId => const {'Type de client': 'type', 'La structure': 'structure', 'Coordonnées': 'coord', 'Règlement': 'reglement', 'Envoyer au client': 'envoi'}[etapesN[etapeN - 1]]!;

  bool get etapeNOk => switch (etapeId) {
        'structure' => '${n['nom']}'.trim().isNotEmpty || n['type'] == 'association',
        'coord' => '${n['nom']}'.trim().isNotEmpty && RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch('${n['email']}'.trim()),
        _ => true,
      };

  Future<void> suivantN() async {
    if (!etapeNOk) {
      msg = etapeId == 'coord' ? 'Indiquez le nom et une adresse e-mail valide.' : 'Choisissez la structure, ou tapez sa raison sociale.';
      return maj();
    }
    msg = '';
    if (etapesN[etapeN] == 'Envoyer au client' && cree == null) {
      final ok = await agir('Création du client…', () async {
        final corps = Map<String, dynamic>.from(n);
        if (nPart) corps.remove('tr');
        final r = await Api.post('/api/clients-v2/admin', corps);
        if (!r.ok || _m(r.json)['client'] is! Map) throw (r.ok ? 'Client non enregistré.' : r.erreur);
        cree = _m(r.json)['client'] as Map;
        L.add(cree!);
      }, recharger: false);
      if (!ok) return;
    }
    etapeN++;
    maj();
  }

  void precedentN() {
    if (etapeN > 1 && cree == null) etapeN--;
    msg = '';
    maj();
  }

  Future<void> chercherAnnu(String v) async {
    n['siret'] = v.trim();
    final s = v.trim();
    annuChoix = -1;
    if (s.length < 3) {
      annu = [];
      annuMsg = '';
      return maj();
    }
    annuMsg = 'Recherche dans l’annuaire des entreprises…';
    maj();
    try {
      final r = await http.get(Uri.parse('https://recherche-entreprises.api.gouv.fr/search?q=${Uri.encodeComponent(s.replaceAll(RegExp(r'(?<=\d)\s(?=\d)'), ''))}&limit=5')).timeout(const Duration(seconds: 15));
      if ('${n['siret']}' != s) return;
      annu = [for (final x in _l(jsonDecode(utf8.decode(r.bodyBytes))['results'])) if (x is Map) x];
      annuMsg = annu.isEmpty ? 'Introuvable dans l’annuaire : remplissez à la main à l’étape suivante.' : '';
    } catch (_) {
      annuMsg = 'Annuaire injoignable : remplissez à la main à l’étape suivante.';
    }
    maj();
  }

  void prendreAnnu(int i) {
    final e = annu[i], sg = _m(e['siege']);
    annuChoix = i;
    n['nom'] = '${e['nom_complet'] ?? e['nom_raison_sociale'] ?? ''}';
    n['siret'] = '${sg['siret'] ?? ''}';
    final adr = [sg['numero_voie'], sg['type_voie'], sg['libelle_voie']].where(_v).join(' ');
    if (adr.isNotEmpty) n['adresse'] = adr;
    if (_v(sg['code_postal'])) n['cp'] = '${sg['code_postal']}';
    if (_v(sg['libelle_commune'])) n['ville'] = '${sg['libelle_commune']}';
    maj();
  }
}

String _siret(Object? s) {
  final t = '${s ?? ''}'.replaceAll(RegExp(r'\s'), '');
  return t.length == 14 ? '${t.substring(0, 3)} ${t.substring(3, 6)} ${t.substring(6, 9)} ${t.substring(9)}' : t;
}

// ——————————————————————————————————————————————— écran
class Clients extends StatefulWidget {
  final bool large;
  const Clients({super.key, required this.large});
  @override
  State<Clients> createState() => _ClientsState();
}

class _ClientsState extends State<Clients> {
  final p = Cli.e;
  Map<String, dynamic>? F;
  String? _fNum;
  String _modeC = 'ajouter';
  final _mt = TextEditingController(), _mo = TextEditingController();

  @override
  void initState() {
    super.initState();
    p.addListener(_maj);
    if (!p.pret && !p.charge) p.charger();
  }

  @override
  void dispose() {
    p.removeListener(_maj);
    _mt.dispose();
    _mo.dispose();
    super.dispose();
  }

  void _maj() {
    if (mounted) setState(() {});
  }

  Map<String, dynamic> _f(Map c) {
    if (_fNum != c['numero'] || F == null) {
      _fNum = '${c['numero']}';
      F = Map<String, dynamic>.from(c);
      _mt.clear();
      _mo.clear();
    }
    return F!;
  }

  @override
  Widget build(BuildContext context) {
    final c = p.client;
    if (p.vue == 'nouveau') return widget.large ? _nouveauGrand() : _nouveauTel();
    if (p.vue == 'differes') return widget.large ? _differesGrand() : _differesTel();
    if (p.vue == 'fiche' && c != null) return widget.large ? _ficheGrand(c) : _ficheTel(c);
    return widget.large ? _listeGrand() : _listeTel();
  }

  // ——————————————————— liste
  static const _fil = [('tous', 'Tous'), ('particulier', 'Particuliers'), ('pro', 'Pros'), ('association', 'Associations'), ('administration', 'Administrations'), ('differe', 'Différé')];

  Widget _filtres(bool large) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final f in _fil) ...[
            _Onglet(f.$2, n: large && f.$1 != 'tous' ? 0 : p.compte(f.$1), on: p.filtre == f.$1, petit: !large, onTap: () => setState(() => p.filtre = f.$1)),
            const SizedBox(width: 6),
          ],
        ]),
      );

  Widget _bandeauMaj(bool large) {
    if (p.majs.isEmpty) return const SizedBox.shrink();
    final nPro = p.majs.where((c) => _v(c['majDemande'])).length, nPart = p.majs.length - nPro;
    final t = [if (nPro > 0) '$nPro pro${nPro > 1 ? 's' : ''} à valider', if (nPart > 0) '$nPart ${large ? 'particulier${nPart > 1 ? 's' : ''} pour info' : 'pour info'}'].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _CadreFort(
        child: Row(children: [
          Container(width: 32, height: 32, alignment: Alignment.center, decoration: const BoxDecoration(color: kV, shape: BoxShape.circle), child: Text('${p.majs.length}', style: titre(15))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Coordonnées modifiées par des clients', style: titre(large ? 15.5 : 15)),
              Text(large ? '$t (modifiées dans leur appli ou sur le site)' : t, style: texte(12.5, c: kG)),
            ]),
          ),
          const SizedBox(width: 10),
          _BoutonB('Voir', _feuilleMajs, haut: 38),
        ]),
      ),
    );
  }

  static const _libM = {'type': 'Type de compte', 'nom': 'Nom', 'adresse': 'Adresse', 'adresseLivraison': 'Adresse de livraison', 'telephone': 'Téléphone', 'siret': 'SIRET'};
  void _feuilleMajs() => _feuille('Coordonnées modifiées par des clients', (s) => [
        for (final c in p.majs)
          Builder(builder: (_) {
            final pro = _v(c['majDemande']), m = _m(c['majDemande'] ?? c['majInfo']), av = _m(m['avant']), ap = _m(m['apres']);
            final diff = _libM.keys.where((k) => ap[k] != null && '${av[k] ?? ''}' != '${ap[k] ?? ''}');
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _Carte(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${c['nom'] ?? c['email'] ?? ''}', style: titre(15.5)),
                  Text('${c['email'] ?? ''} · ${_jjmm(m['at'])}', style: texte(12.5, c: kG)),
                  Text(pro ? (_v(m['passagePro']) ? 'À valider : passage en compte Pro (SIRET)' : 'À valider (compte ${c['type'] ?? ''})') : 'Déjà appliqué, recopié dans la fiche client', style: texte(12.5, c: pro ? _rouge : kVt, w: FontWeight.w700)),
                  for (final k in diff)
                    Text.rich(TextSpan(children: [
                      TextSpan(text: '${_libM[k]} : ', style: texte(13, w: FontWeight.w700)),
                      TextSpan(text: '${av[k] ?? '—'}', style: texte(13, c: kG2).copyWith(decoration: TextDecoration.lineThrough)),
                      TextSpan(text: ' → ${ap[k] ?? '—'}', style: texte(13)),
                    ])),
                  const SizedBox(height: 8),
                  Row(children: [
                    if (pro) ...[
                      _BoutonV('Valider', () async {
                        Navigator.pop(s);
                        await p.traiterMaj(c, 'maj-ok');
                      }, haut: 40),
                      const SizedBox(width: 8),
                      _BoutonB('Refuser', () async {
                        Navigator.pop(s);
                        if (await _oui('Refuser cette modification ?', 'Les anciennes coordonnées du client sont remises.')) await p.traiterMaj(c, 'maj-refus');
                      }, haut: 40),
                    ] else
                      _BoutonB('Vu', () async {
                        Navigator.pop(s);
                        await p.traiterMaj(c, 'vu');
                      }, haut: 40),
                  ]),
                ]),
              ),
            );
          }),
      ]);

  Widget _ligne(Map c, bool large) {
    final on = large && p.sel == c['numero'];
    final cag = _nb(c['credit'] ?? c['cagnotte']);
    final pm = c['type'] == 'particulier' ? 'Cagnotte ${euros(cag)}' : p.paiement(c);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: kV, spreadRadius: 3)]) : null,
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? kN : kBord, width: on ? 2 : 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => large ? p.choisir(c) : p.ouvrir(c),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: large ? 14 : 10, vertical: large ? 10 : 9),
              child: Row(children: [
                _Av(c, t: large ? 42 : 38),
                SizedBox(width: large ? 12 : 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_nomC(c), style: titre(large ? 16 : 15), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text([c['numero'], c['ville'], if (c['type'] == 'administration' && _v(_m(c['chorus'])['actif'])) 'Chorus Pro'].where(_v).join(' · '), style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                const SizedBox(width: 8),
                _TypeP('${c['type']}'),
                if (large) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 175,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(pm, style: texte(12.5, c: p.differe(c) ? kVt : kN, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(_v(c['derniere']) ? 'dernière commande ${_jjmm(c['derniere'])}' : 'aucune commande', style: texte(12, c: kG, w: FontWeight.w600)),
                    ]),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _lignes(bool large) {
    final L = p.liste();
    if (L.isEmpty) return [Padding(padding: const EdgeInsets.symmetric(vertical: 30), child: Center(child: Text(p.charge && !p.pret ? 'Chargement des clients…' : p.L.isEmpty ? 'Aucun client.' : 'Aucun client ne correspond.', style: texte(14, c: kG))))];
    return [for (final c in L) _ligne(c, large)];
  }

  Widget _listeGrand() {
    final L = p.liste();
    if (p.client == null && L.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (p.client == null && mounted) p.choisir(L.first);
      });
    }
    final c = p.client;
    return Column(children: [
      Container(
        width: double.infinity,
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(children: [
          Expanded(child: _filtres(true)),
          const SizedBox(width: 10),
          _OngletB('Pros et appli', Icons.smartphone_rounded, 0, _feuillePros),
          const SizedBox(width: 6),
          _OngletB('Comptes différés', Icons.draw_outlined, p.nDemandes, () => setState(() => p.vue = 'differes')),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: p.charger,
                child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                  if (p.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.msg, style: texte(14, c: _rouge, w: FontWeight.w700))),
                  _bandeauMaj(true),
                  ..._lignes(true),
                ]),
              ),
            ),
            const SizedBox(width: 18),
            SizedBox(width: 400, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 30, right: 6), child: c == null ? _Carte(child: Text('Choisis un client dans la liste.', style: texte(14, c: kG))) : _panneau(c))),
          ]),
        ),
      ),
      Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(children: [
          Expanded(child: Text('${p.L.length} clients (atelier, site et appli) · triés par dernière commande. Touche un client pour voir sa fiche à droite.', style: texte(12.5, c: kG, w: FontWeight.w600))),
          const SizedBox(width: 12),
          _BoutonN('Scanner une carte client', Icons.qr_code_2_rounded, _scanner),
          const SizedBox(width: 10),
          _BoutonV('Nouveau client', p.nouveau, ic: Icons.add_rounded),
        ]),
      ),
    ]);
  }

  Future<void> _scanner() async {
    final v = await scannerCode(context, consigne: 'Scanne la carte du client, ou tape son numéro (ex. CLI-0042) ou son e-mail');
    if (v == null || v.trim().isEmpty) return;
    final t = v.trim().toUpperCase();
    final c = p.L.cast<Map?>().firstWhere((x) => '${x!['numero']}'.toUpperCase() == t || t.contains('${x['numero']}'.toUpperCase()) || '${x['email']}'.toUpperCase() == t, orElse: () => null);
    if (c == null) {
      if (mounted) message(context, 'Aucun client ne correspond à « ${v.trim()} ».');
      return;
    }
    widget.large ? p.choisir(c) : p.ouvrir(c);
  }

  /// La fiche du client à droite de la liste (Chromebook)
  Widget _panneau(Map c) {
    final h = p.hNum == c['numero'] ? p.H : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: kV, offset: Offset(5, 5))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_nomC(c), style: titre(22)),
        const SizedBox(height: 4),
        _sousTitre(c),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            _BoutonV('Faire un devis', () => _devis(c), ic: Icons.description_outlined, haut: 40),
            if (_v(c['email'])) ...[const SizedBox(width: 8), _BoutonB('Écrire un mail', () => _mail(c), ic: Icons.mail_outline_rounded, haut: 40)],
            const SizedBox(width: 8),
            _BoutonB('Fiche', () => p.ouvrir(c), ic: Icons.edit_outlined, haut: 40),
          ]),
        ),
        const SizedBox(height: 12),
        if (h == null) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(children: [const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 10), Text('Chargement…', style: texte(13.5, w: FontWeight.w700))])) else ...[_fid(c, h), const SizedBox(height: 10)],
        _tuiles(c, h),
        const SizedBox(height: 12),
        _h4('Coordonnées'),
        _coords(c),
        if (p.pro(c) && _l(c['contacts']).isNotEmpty) ...[
          const SizedBox(height: 12),
          _h4('Contacts habilités'),
          for (final x in _l(c['contacts']).take(4)) if (x is Map) _co(_libRole[x['role']] ?? 'Contact', _nomC(x).isEmpty ? '${x['email'] ?? ''}' : _nomC(x)),
        ],
        const SizedBox(height: 12),
        _h4('Dernières commandes'),
        ..._dernieres(h, 4),
      ]),
    );
  }

  Widget _sousTitre(Map c) => Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [
        Text('${c['numero'] ?? ''} ·', style: texte(13, c: kG)),
        _TypeP('${c['type']}'),
        if (_v(c['creeLe'])) Text('· fiche créée en ${_depuis(c['creeLe'])}', style: texte(13, c: kG)),
      ]);

  Widget _h4(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [Transform(transform: Matrix4.skewX(-0.3), child: Container(width: 4, height: 14, color: kV)), const SizedBox(width: 8), Text(t, style: titre(14))]),
      );

  Widget _co(String a, String b) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 92, child: Text(a, style: texte(13, c: kG))), Expanded(child: Text(b, style: texte(13, w: FontWeight.w600)))]),
      );

  Widget _coords(Map c) => Column(children: [
        _co('E-mail', _v(c['email']) ? '${c['email']}' : '—'),
        _co('Téléphone', _v(c['telephone']) ? '${c['telephone']}' : '—'),
        _co('Adresse', [c['adresse'], [c['cp'], c['ville']].where(_v).join(' ')].where(_v).join(', ').ifEmpty('—')),
      ]);

  List<Widget> _dernieres(Map? h, int n) {
    if (h == null) return [];
    final L = [for (final x in _l(h['commandes'])) if (x is Map) x]..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
    if (L.isEmpty) return [Text('Aucune commande.', style: texte(13, c: kG))];
    return [
      for (final x in L.take(n))
        Container(
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EA)))),
          child: Row(children: [Expanded(child: Text('${x['id'] ?? ''}', style: GoogleFonts.robotoMono(fontSize: 12.5, fontWeight: FontWeight.w700, color: kN))), Text('${_jjmm(x['date'])} · ${euros(_nb(x['total']))}', style: texte(13))]),
        ),
    ];
  }

  /// Carte noire : fidélité et cagnotte d'impression (particulier) ou chiffre d'affaires (pro)
  Widget _fid(Map c, Map h, {bool tel = false}) {
    final f = _m(h['fidelite']), ca = _m(h['ca']), cred = _nb(h['credit']);
    if (c['type'] == 'particulier' && f.isNotEmpty) {
      final pal = [for (final x in _l(f['paliers'])) if (x is Map) x];
      final max = pal.isEmpty ? 1 : pal.map((x) => _nb(x['seuil'])).reduce((a, b) => a > b ? a : b);
      final ach = _nb(f['achats']), sv = _m(f['suivant']);
      return _CarteNoire(children: [
        Row(children: [Expanded(child: Text('Carte de fidélité · cagnotte d’impression', style: titre(14.5, c: kV))), if (!tel) Text('${c['numero'] ?? ''}', style: texte(12, c: const Color(0xFFAAB3A5), w: FontWeight.w600))]),
        const SizedBox(height: 4),
        Text.rich(TextSpan(children: [TextSpan(text: euros(cred), style: titre(tel ? 26 : 30, c: Colors.white)), TextSpan(text: '  à utiliser · ${euros(ach)} d’achats', style: texte(13, c: const Color(0xFFC9D2C4), w: FontWeight.w600))])),
        const SizedBox(height: 10),
        _Jauge(ach / (max == 0 ? 1 : max), [for (final x in pal) _nb(x['seuil']) / (max == 0 ? 1 : max)]),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('0', style: texte(11.5, c: const Color(0xFFAAB3A5), w: FontWeight.w600)),
          for (final x in pal) Text('${nombre(_nb(x['seuil']))} € = ${nombre(_nb(x['credit']))} €${ach >= _nb(x['seuil']) ? ' ✓' : ''}', style: texte(11.5, c: ach >= _nb(x['seuil']) ? kV : const Color(0xFFAAB3A5), w: FontWeight.w600)),
        ]),
        const SizedBox(height: 8),
        if (sv.isNotEmpty)
          Text.rich(TextSpan(children: [const TextSpan(text: 'Encore '), TextSpan(text: euros(_nb(sv['reste'])), style: texte(13, c: kV, w: FontWeight.w700)), TextSpan(text: ' pour ${nombre(_nb(sv['credit']))} € sur la cagnotte')]), style: texte(13, c: Colors.white, w: FontWeight.w700))
        else
          Text('Dernier palier atteint.', style: texte(13, c: Colors.white, w: FontWeight.w700)),
      ]);
    }
    if (ca.isNotEmpty) {
      final an = _m(ca['annee']);
      return _CarteNoire(children: [
        Row(children: [Expanded(child: Text(p.differe(c) ? 'Compte différé · facture le 1er du mois' : 'Chiffre d’affaires', style: titre(14.5, c: kV))), Text(_libType[c['type']] ?? '', style: texte(12, c: const Color(0xFFAAB3A5), w: FontWeight.w600))]),
        const SizedBox(height: 4),
        Text.rich(TextSpan(children: [TextSpan(text: euros(_nb(an['ttc'])), style: titre(tel ? 26 : 30, c: Colors.white)), TextSpan(text: '  TTC en ${an['an'] ?? ''} · ${ca['factures'] ?? 0} facture${_nb(ca['factures']) > 1 ? 's' : ''}', style: texte(13, c: const Color(0xFFC9D2C4), w: FontWeight.w600))])),
        const SizedBox(height: 4),
        Text('Réglé : ${euros(_nb(ca['paye']))} TTC${cred > 0 ? ' · cagnotte d’impression : ${euros(cred)}' : ''}', style: texte(12.5, c: const Color(0xFFC9D2C4), w: FontWeight.w600)),
      ]);
    }
    if (_v(h['erreur'])) return Text('Historique indisponible ou trop long à charger : rouvre la fiche pour réessayer.', style: texte(13, c: _rouge));
    return const SizedBox.shrink();
  }

  Widget _tuiles(Map c, Map? h, {bool tel = false}) {
    final an = DateTime.now().year;
    final nDev = h == null ? null : _l(h['devis']).where((d) => RegExp('attente|envoy', caseSensitive: false).hasMatch('${_m(d)['etat'] ?? ''}')).length;
    final dep = h == null ? null : (_m(h['ca']).isNotEmpty ? _nb(_m(_m(h['ca'])['annee'])['ttc']) : _l(h['factures']).where((x) => '${_m(x)['date']}'.startsWith('$an')).fold<num>(0, (t, x) => t + _nb(_m(x)['ttc'])));
    Widget t(String v, String s) => Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
            decoration: BoxDecoration(color: tel ? Colors.white : kFond, border: tel ? Border.all(color: kBord, width: 1.5) : null, borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: titre(tel ? 16 : 18)), Text(s, style: texte(12, c: kG))]),
          ),
        );
    return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      t(h == null ? '—' : '${_l(h['commandes']).length}', 'commandes'),
      const SizedBox(width: 8),
      t(dep == null ? '—' : euros(dep), 'dépensés en $an'),
      const SizedBox(width: 8),
      t(nDev == null ? '—' : '$nDev', 'devis en attente'),
    ]));
  }

  void _devis(Map c) {
    Pc.e.client = c;
    Pc.e.neuf = null;
    Pc.e.maj();
    Nav.aller('prisecommande');
  }

  void _mail(Map c) => launchUrl(Uri.parse('mailto:${c['email']}?subject=${Uri.encodeComponent('Atelier Mika')}'));

  void _feuillePros() {
    p.chargerPros();
    _feuille('Pros, associations, administrations', (s) => [
          Text('Ceux qui ont l’appli Atelier Mika et ceux qui ne l’ont pas. L’appli est détectée dès qu’un téléphone est connecté au compte.', style: texte(13, c: kG)),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: p,
            builder: (_, __) => p.pros.isEmpty
                ? Text('Chargement…', style: texte(13.5, c: kG))
                : Column(children: [
                    for (final c in p.pros)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _Carte(
                          pad: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                          child: Row(children: [
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${c['nom'] ?? ''}', style: titre(15)), Text('${_libType[c['type']] ?? ''}${_v(c['derniere']) ? ' · dernière connexion ${_jjmm(c['derniere'])}' : ''}', style: texte(12.5, c: kG))])),
                            _Statut(_v(c['appli']) ? 'A l’appli' : 'Pas d’appli', _v(c['appli']) ? 'ok' : ''),
                          ]),
                        ),
                      ),
                  ]),
          ),
        ]);
  }

  Widget _listeTel() {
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
              Expanded(child: Text('Clients', style: titre(19))),
              ValueListenableBuilder<int>(valueListenable: Cloche.nonLues, builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, () => ouvrirClocheTel(context), taille: 36, badge: n, aide: 'Notifications')),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _Recherche('Nom, e-mail, tél., CLI-…', p.rech, p.chercher)),
              const SizedBox(width: 8),
              BoutonRond(Icons.qr_code_scanner_rounded, _scanner, aide: 'Scanner'),
            ]),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: p.charger,
            child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
              _filtres(false),
              const SizedBox(height: 10),
              if (p.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.msg, style: texte(14, c: _rouge, w: FontWeight.w700))),
              _bandeauMaj(false),
              if (p.nDemandes > 0)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: _Info('Comptes différés · ${p.nDemandes} demande${p.nDemandes > 1 ? 's' : ''} à valider', jaune: true).enBouton(() => setState(() => p.vue = 'differes'))),
              ..._lignes(false),
            ]),
          ),
        ),
        _basTel([_BoutonV('Nouveau client', p.nouveau, ic: Icons.add_rounded, plein: true, haut: 50)]),
      ]),
    );
  }

  Widget _basTel(List<Widget> w) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
        child: Row(children: [for (final (k, x) in w.indexed) ...[if (k > 0) const SizedBox(width: 10), k == w.length - 1 ? Expanded(child: x) : x]]),
      );

  // ——————————————————— fiche
  List<(String, String)> _ongletsF(Map c) => p.pro(c)
      ? [('resume', 'Résumé'), ('coord', 'Coordonnées'), ('contacts', 'Contacts habilités'), ('differe', 'Compte différé'), ('cagnotte', 'Cagnotte'), ('histo', 'Historique')]
      : [('resume', 'Résumé'), ('coord', 'Coordonnées'), ('cagnotte', 'Cagnotte'), ('histo', 'Historique'), ('rgpd', 'Informations (RGPD)')];

  Widget _ongletsFiche(Map c, bool large) {
    final att = _l(c['contacts']).where((x) => _m(x)['statut'] == 'attente').length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final o in _ongletsF(c)) ...[
          _OngletF(large || o.$1 != 'coord' || !p.pro(c) ? o.$2 : 'Coord.', on: p.onglet == o.$1, n: o.$1 == 'contacts' ? att : 0, petit: !large, onTap: () => setState(() => p.onglet = o.$1)),
          const SizedBox(width: 6),
        ],
      ]),
    );
  }

  Widget _corpsFiche(Map c, bool large) {
    final h = p.hNum == c['numero'] ? p.H : null;
    final w = <Widget>[];
    void q(String t, [String? s]) => w.add(Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [Expanded(child: Text(t, style: titre(large ? 22 : 20))), if (s != null) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)), child: Text(s, style: texte(12, c: kG, w: FontWeight.w700)))]),
        ));
    if (p.attente.isNotEmpty) w.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 10), Text(p.attente, style: texte(13.5, w: FontWeight.w700))])));
    if (p.msg.isNotEmpty) w.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.msg, style: texte(14, c: _rouge, w: FontWeight.w700))));
    switch (p.onglet) {
      case 'cagnotte':
        q('Cagnotte d’impression', large ? _nomC(c) : null);
        if (h != null) w.addAll([_fid(c, h, tel: !large), const SizedBox(height: 12)]);
        w.add(_blocCagnotte(c, h, large));
        final mv = h == null ? const [] : _l(h['mouvements']);
        if (mv.isNotEmpty) {
          w.add(Padding(padding: const EdgeInsets.fromLTRB(0, 16, 0, 6), child: Text('DERNIERS MOUVEMENTS', style: etiquette(10.5))));
          for (final x in mv.take(12)) {
            final m = _m(x), d = _nb(m['delta']);
            w.add(Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EA)))),
              child: Row(children: [
                Expanded(child: Text([_jjmm(m['date']), m['motif']].where(_v).join(' · '), style: texte(13))),
                Text('${d > 0 ? '+' : '−'}${euros(d.abs())} · solde ${euros(_nb(m['solde']))}', style: texte(13, c: d > 0 ? kVt : _rouge, w: FontWeight.w800)),
              ]),
            ));
          }
        }
      case 'coord':
        q('Coordonnées', '${c['numero'] ?? ''}');
        w.add(_formCoord(c, large));
      case 'contacts':
        final L = [for (final x in _l(c['contacts'])) if (x is Map) x];
        final att = L.where((x) => x['statut'] == 'attente').length;
        q('Contacts habilités', '${L.length} personne${L.length > 1 ? 's' : ''}${att > 0 ? ' · $att à autoriser' : ''}');
        if (large) w.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Les personnes qui peuvent venir chercher, commander ou utiliser le compte différé au nom de ${c['nom'] ?? 'ce client'}.', style: texte(13.5, c: kG))));
        if (L.isEmpty) w.add(Text('Aucune personne pour l’instant.', style: texte(13.5, c: kG)));
        for (final x in [...L.where((x) => x['statut'] != 'attente'), ...L.where((x) => x['statut'] == 'attente')]) {
          w.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: _contact(c, x, large)));
        }
        final a1 = L.where((x) => x['statut'] == 'attente').toList();
        if (a1.isNotEmpty) w.add(_Info('${_nomC(a1.first)} reçoit un mail dès que tu l’autorises : connexion avec son e-mail, au nom du client.', jaune: true));
      case 'differe':
        q('Compte différé', p.differe(c) ? 'facture le 1er du mois' : 'paiement à la commande');
        w.add(_blocDiffere(c, h, large));
      case 'histo':
        q('Historique', 'lecture seule');
        w.add(_historique(c, h));
      case 'rgpd':
        q('Informations d’Atelier Mika (RGPD)');
        w.add(_rgpd(c));
      default:
        if (!large) {
          w.add(Row(children: [
            if (_v(c['telephone'])) Expanded(child: _Raccourci(Icons.call_outlined, 'Appeler', () => launchUrl(Uri.parse('tel:${c['telephone']}')))),
            if (_v(c['telephone'])) const SizedBox(width: 8),
            if (_v(c['email'])) Expanded(child: _Raccourci(Icons.mail_outline_rounded, 'Mail', () => _mail(c))),
            if (_v(c['email'])) const SizedBox(width: 8),
            Expanded(child: _Raccourci(Icons.description_outlined, 'Devis', () => _devis(c), vert: true)),
          ]));
          w.add(const SizedBox(height: 12));
        } else {
          q('Résumé', '${c['numero'] ?? ''}');
        }
        if (h == null) {
          w.add(Text('Chargement…', style: texte(13.5, c: kG)));
        } else {
          w.add(_fid(c, h, tel: !large));
        }
        w.addAll([const SizedBox(height: 12), _tuiles(c, h, tel: !large), const SizedBox(height: 14)]);
        if (large) w.addAll([_h4('Coordonnées'), _coords(c), const SizedBox(height: 12)]);
        w.add(_h4('Dernières commandes'));
        w.addAll(_dernieres(h, large ? 6 : 3));
        w.addAll([const SizedBox(height: 14), _blocEnvoi(c), const SizedBox(height: 14), _blocTest(c)]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: w);
  }

  /// Maquette 2.0-C3 : interrupteur « Compte test »
  Widget _blocTest(Map c) {
    final on = _v(c['compteTest']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kN, width: 2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => p.compteTest(c, !on),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 52,
                height: 30,
                padding: const EdgeInsets.all(3),
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(color: on ? kV : const Color(0xFFDDE2D8), border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(99)),
                child: Container(width: 20, height: 20, decoration: BoxDecoration(color: on ? kN : Colors.white, shape: BoxShape.circle, border: on ? null : Border.all(color: kN, width: 1.5))),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Compte test', style: titre(16)),
                  Text('Ses commandes arrivent en mode test : badge TEST en Production, rien n’est envoyé, rien n’est facturé, supprimables d’un bouton.', style: texte(13, c: kG)),
                ]),
              ),
            ]),
          ),
        ),
      ),
      if (on) ...[const SizedBox(height: 10), const _Info('Tu peux en mettre plusieurs (le tien, celui de quelqu’un de l’atelier). Le compte test de la Gestion (mot de passe tournant) reste là aussi.')],
      if (!_v(c['email'])) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Le compte test se reconnaît à l’e-mail : ajoute d’abord l’e-mail du client.', style: texte(12.5, c: kG, w: FontWeight.w600))),
    ]);
  }

  Widget _blocCagnotte(Map c, Map? h, bool large) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: Text('Ajouter ou retirer de la cagnotte', style: titre(16))), Text(euros(_nb(h?['credit'])), style: titre(28))]),
          const SizedBox(height: 10),
          Row(children: [
            SizedBox(width: large ? 150 : 110, child: _ChampC(_mt, 'Montant en €', droite: true)),
            const SizedBox(width: 8),
            Expanded(child: _ChampC(_mo, 'Motif (facultatif)')),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final o in const [('ajouter', 'Ajouter', Icons.add_rounded), ('retirer', 'Retirer', null), ('fixer', 'Fixer le montant', null)])
              _ChoixB(o.$2, on: _modeC == o.$1, ic: o.$3, onTap: () {
                setState(() => _modeC = o.$1);
                // un montant est tapé : le bouton enregistre tout de suite (plus besoin d'aller sur Enregistrer en bas)
                if (_mt.text.trim().isNotEmpty) _enregCagnotte(c);
              }),
            if (large) _BoutonB('Utiliser sur un devis', () => _devis(c), ic: Icons.description_outlined, haut: 44),
          ]),
        ]),
      );

  Future<void> _enregCagnotte(Map c) async {
    if (p.attente.isNotEmpty) return;
    if (_mt.text.trim().isEmpty) {
      message(context, 'Tape d’abord le montant, puis touche Ajouter, Retirer ou Fixer.');
      return;
    }
    if (await p.cagnotte(c, _modeC, _mt.text.trim(), _mo.text.trim())) {
      _mt.clear();
      _mo.clear();
      if (mounted) message(context, 'Cagnotte mise à jour : le client la voit tout de suite.');
    } else if (mounted && p.msg.isNotEmpty) {
      message(context, p.msg);
    }
  }

  Widget _formCoord(Map c, bool large) {
    final F = _f(c), pro = F['type'] != 'particulier';
    Widget ch(String k, String lib, {String? aide, TextInputType? clavier}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lib, style: texte(12.5, c: kG, w: FontWeight.w600)),
              const SizedBox(height: 4),
              _Champ(key: ValueKey('${c['numero']}:$k'), valeur: '${F[k] ?? ''}', aide: aide, clavier: clavier, change: (v) => F[k] = v),
            ]),
          ),
        );
    Widget rg(List<Widget> x) => large ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final (i, y) in x.indexed) ...[if (i > 0) const SizedBox(width: 10), y]]) : Column(children: [for (final y in x) Row(children: [y])]);
    final ch2 = _m(F['chorus']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('TYPE DE CLIENT', style: etiquette(10.5)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final t in _libType.entries) _ChoixB(t.key == 'pro' ? 'Professionnel' : t.value, on: F['type'] == t.key, onTap: () => setState(() => F['type'] = t.key))]),
      const SizedBox(height: 14),
      if (pro) rg([ch('nom', 'Raison sociale'), ch('siret', 'SIRET'), ch('tva', 'N° de TVA (facultatif)')]) else rg([ch('prenom', 'Prénom'), ch('nom', 'Nom')]),
      rg([ch('email', 'E-mail', aide: 'nom@exemple.fr', clavier: TextInputType.emailAddress), ch('telephone', 'Téléphone', clavier: TextInputType.phone)]),
      rg([ch('adresse', 'Adresse'), ch('cp', 'Code postal'), ch('ville', 'Ville')]),
      if (pro) ...[
        const SizedBox(height: 6),
        Text('RÈGLEMENT', style: etiquette(10.5)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _ChoixB('Paiement à la commande', on: F['reglement'] != 'differe', onTap: () => setState(() => F['reglement'] = 'commande')),
          _ChoixB('Compte différé', on: F['reglement'] == 'differe', onTap: () => setState(() => F['reglement'] = 'differe')),
        ]),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text('Compte différé : le formulaire part par e-mail avec la charte 2027. Pas de carte de fidélité pour les professionnels.', style: texte(12.5, c: kG))),
      ],
      if (F['type'] == 'administration') ...[
        const SizedBox(height: 14),
        _Coche('Chorus Pro', 'Les factures partent sur Chorus Pro (service et n° d’engagement si demandés)', 'Administration', on: _v(ch2['actif']), onTap: () => setState(() => F['chorus'] = {...ch2, 'actif': !_v(ch2['actif'])})),
        if (_v(ch2['actif'])) ...[
          const SizedBox(height: 10),
          rg([
            Expanded(child: _Champ(key: ValueKey('${c['numero']}:chs'), valeur: '${ch2['service'] ?? ''}', aide: 'Code service (facultatif)', change: (v) => F['chorus'] = {..._m(F['chorus']), 'service': v})),
            Expanded(child: _Champ(key: ValueKey('${c['numero']}:che'), valeur: '${ch2['engagement'] ?? ''}', aide: 'N° d’engagement (facultatif)', change: (v) => F['chorus'] = {..._m(F['chorus']), 'engagement': v})),
          ]),
        ],
      ],
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () async {
            if (await _oui('Supprimer le compte de ${_nomC(c)} ?', 'Le compte est supprimé du site et de l’appli. Les factures restent dans la comptabilité.')) {
              await p.supprimer(c);
            }
          },
          icon: const Icon(Icons.delete_outline_rounded, color: _rouge, size: 19),
          label: Text('Supprimer le compte', style: texte(13.5, c: _rouge, w: FontWeight.w800)),
        ),
      ),
    ]);
  }

  Widget _contact(Map c, Map x, bool large) {
    final att = x['statut'] == 'attente', d = _m(x['droits']);
    final dr = [if (_v(d['chercher'])) 'Venir chercher', if (_v(d['commander'])) 'Commander', if (_v(d['differe'])) 'Compte différé'];
    final role = _libRole[x['role']] ?? 'Contact';
    final sous = large ? [role, x['email'], if (_v(x['propose'])) 'ajouté par ${x['propose']}'].where(_v).join(' · ') : '$role · ${att ? 'à autoriser' : 'actif${_v(x['valideLe']) ? ' · ${_jjmm(x['valideLe'])}' : ''}'}';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: att ? kN : kBord, width: att ? 2 : 1.5), borderRadius: BorderRadius.circular(16), boxShadow: att ? const [BoxShadow(color: kV, offset: Offset(4, 4))] : null),
      child: Row(children: [
        _Av(x, t: 42, contour: !att),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_nomC(x).isEmpty ? '${x['email'] ?? ''}' : _nomC(x), style: titre(15)),
            Text(sous, style: texte(12.5, c: kG)),
            const SizedBox(height: 5),
            Wrap(spacing: 5, runSpacing: 5, children: [
              for (final t in (att && dr.isEmpty ? ['Aucun droit pour l’instant'] : dr))
                Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: t == 'Compte différé' ? kPale : kGrisBtn, borderRadius: BorderRadius.circular(99)), child: Text(t, style: texte(11, c: t == 'Compte différé' ? kVt : kN, w: FontWeight.w800))),
            ]),
          ]),
        ),
        if (att && large) ...[
          const SizedBox(width: 8),
          _BoutonB('Refuser', () => _retirerContact(c, x), haut: 44),
          const SizedBox(width: 8),
          _BoutonV('Autoriser', () => _autoriser(c, x), ic: Icons.check_rounded, haut: 44),
        ] else if (!att) ...[
          if (large) _Statut('Actif${_v(x['valideLe']) ? ' · ${_jjmm(x['valideLe'])}' : ''}', 'ok'),
          PopupMenuButton<String>(
            tooltip: 'Plus',
            onSelected: (_) => _retirerContact(c, x),
            itemBuilder: (_) => const [PopupMenuItem(value: 'r', child: Text('Retirer cette personne'))],
            icon: const Icon(Icons.more_vert_rounded, size: 19),
          ),
        ],
      ]),
    );
  }

  Future<void> _autoriser(Map c, Map x) async {
    final L = [for (final y in _l(c['contacts'])) y is Map && y['id'] == x['id'] ? {...y, 'statut': 'actif'} : y];
    if (await p.contacts(c, L) && mounted) message(context, '${_nomC(x)} est autorisé·e : un mail part tout de suite.');
  }

  Future<void> _retirerContact(Map c, Map x) async {
    if (!await _oui(x['statut'] == 'attente' ? 'Refuser ${_nomC(x)} ?' : 'Retirer ${_nomC(x)} ?', 'Cette personne ne pourra plus venir chercher ni commander au nom du client.')) return;
    await p.contacts(c, _l(c['contacts']).where((y) => _m(y)['id'] != x['id']).toList());
  }

  void _ajouterContact(Map c) {
    final C = <String, dynamic>{'role': 'autre', 'prenom': '', 'nom': '', 'email': '', 'telephone': '', 'chercher': true, 'commander': true, 'differe': false};
    final diff = p.differe(c);
    _feuille('Ajouter un contact', (s) => [
          StatefulBuilder(
            builder: (_, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: _Champ(valeur: '', aide: 'Prénom', change: (v) => C['prenom'] = v)),
                const SizedBox(width: 8),
                Expanded(child: _Champ(valeur: '', aide: 'Nom', change: (v) => C['nom'] = v)),
              ]),
              const SizedBox(height: 8),
              _Champ(valeur: '', aide: 'E-mail', clavier: TextInputType.emailAddress, change: (v) => C['email'] = v),
              const SizedBox(height: 8),
              _Champ(valeur: '', aide: 'Téléphone', clavier: TextInputType.phone, change: (v) => C['telephone'] = v),
              const SizedBox(height: 12),
              Text('RÔLE DANS LE COMPTE', style: etiquette(10.5)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final r in ['tresorier', 'comptable', if (diff) 'gestionnaire', 'interim', 'autre']) _ChoixB(_libRole[r]!, on: C['role'] == r, onTap: () => set(() => C['role'] = r))]),
              const SizedBox(height: 12),
              Text('CE QU’ELLE A LE DROIT DE FAIRE', style: etiquette(10.5)),
              for (final d in [('chercher', 'Venir chercher une commande', 'Retrait à l’atelier, pièce d’identité vérifiée.'), ('commander', 'Commander sur le site et l’appli', 'Connexion avec son e-mail, au nom du client.'), ('differe', 'Commander sur le compte différé', diff ? 'Paiement à la facture, selon la charte signée.' : 'Réservé aux comptes différés.')])
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: C[d.$1] == true && (d.$1 != 'differe' || diff),
                  onChanged: d.$1 == 'differe' && !diff ? null : (v) => set(() => C[d.$1] = v),
                  activeTrackColor: kV,
                  title: Text(d.$2, style: texte(14, w: FontWeight.w700)),
                  subtitle: Text(d.$3, style: texte(12.5, c: kG)),
                ),
              const SizedBox(height: 8),
              _BoutonV('Ajouter et enregistrer', () async {
                if ('${C['nom']}'.trim().isEmpty || !'${C['email']}'.contains('@')) {
                  message(context, 'Indique le nom et l’e-mail de la personne.');
                  return;
                }
                Navigator.pop(s);
                final x = {'id': 'p${DateTime.now().millisecondsSinceEpoch}', 'role': C['role'], 'prenom': '${C['prenom']}'.trim(), 'nom': '${C['nom']}'.trim(), 'email': '${C['email']}'.trim(), 'telephone': '${C['telephone']}'.trim(), 'statut': 'actif', 'droits': {'chercher': C['chercher'] == true, 'commander': C['commander'] == true, 'differe': diff && C['differe'] == true}};
                await p.contacts(c, [..._l(c['contacts']), x]);
              }, plein: true),
            ]),
          ),
        ]);
  }

  /// Chartes 2027 signées par les personnes du compte (lien charte-2027, site ou appli)
  List<Map> _chartesPers(Map c) => [for (final x in _l(c['contacts'])) if (x is Map && _m(x['charte'])['version'] == '2027' && _v(_m(x['charte'])['signeLe'])) x];

  Widget _blocDiffere(Map c, Map? h, bool large) {
    final ch = [for (final x in _l(p.envois?['chartes'])) if (x is Map) x];
    final cp = _chartesPers(c);
    final env = [for (final x in _l(p.envois?['envois'])) if (x is Map) x];
    const lib = {'compte': 'Création de compte envoyée', 'pro': 'Création de compte pro envoyée', 'differe': 'Formulaire envoyé', 'charte': 'Charte envoyée'};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (h != null) ...[_fid(c, h, tel: !large), const SizedBox(height: 12)],
      _Carte(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Règlement', style: titre(16)),
          Text(p.differe(c) ? 'Compte différé : paiement à la facture, le 1er du mois, selon la charte 2027 signée.' : 'Paiement à la commande. Pour passer en compte différé : onglet Coordonnées, Règlement.', style: texte(13, c: kG)),
          const SizedBox(height: 10),
          for (final x in ch)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Icon(x['etat'] == 'refuse' ? Icons.close_rounded : Icons.draw_outlined, size: 18, color: x['etat'] == 'refuse' ? _rouge : kVt),
                const SizedBox(width: 8),
                Expanded(child: Text(x['etat'] == 'signe' ? 'Charte signée le ${_jjmm(x['signeLe'])} par ${x['signataire'] ?? ''}${_v(x['qualite']) ? ', ${x['qualite']}' : ''}' : x['etat'] == 'refuse' ? 'Charte refusée par le client' : 'Charte envoyée, pas encore signée', style: texte(13, w: FontWeight.w600))),
                if (x['etat'] == 'signe' && _v(x['pdf'])) _BoutonB('PDF signé', () => Api.ouvrirPdf('${x['pdf']}', 'charte-signee'), haut: 34),
              ]),
            ),
          for (final x in cp)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Icon(_m(x['charte'])['etat'] == 'refusee' ? Icons.close_rounded : Icons.draw_outlined, size: 18, color: _m(x['charte'])['etat'] == 'refusee' ? _rouge : kVt),
                const SizedBox(width: 8),
                Expanded(child: Text('Charte 2027 signée le ${_jjmm(_m(x['charte'])['signeLe'])} par ${_nomC(x)}${_libRole[x['role']] != null ? ', ${_libRole[x['role']]}' : ''} · ${switch ('${_m(x['charte'])['etat']}') { 'validee' => 'accès ouvert', 'refusee' => 'refusée', _ => 'accès à valider (Comptes différés)' }}', style: texte(13, w: FontWeight.w600))),
              ]),
            ),
          for (final x in env) Text('${lib[x['type']] ?? x['type']} le ${_jjmm(x['date'])} à ${_heure(x['date'])}', style: texte(12.5, c: kG)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (p.differe(c)) ...[
              _BoutonV('Envoyer la création pro différé', () => _envoyer(c, 'differe'), ic: Icons.mail_outline_rounded, haut: 44),
              _BoutonB('Envoyer la charte à signer', () => _envoyer(c, 'charte'), ic: Icons.draw_outlined, haut: 44),
            ] else
              _BoutonV('Envoyer la création de compte pro', () => _envoyer(c, 'pro'), ic: Icons.mail_outline_rounded, haut: 44),
          ]),
        ]),
      ),
    ]);
  }

  Widget _blocEnvoi(Map c) {
    final type = c['type'] == 'particulier' ? 'compte' : p.differe(c) ? 'differe' : 'pro';
    final txt = c['type'] == 'particulier' ? 'Le client reçoit un lien pour créer son compte et choisir son mot de passe.' : p.differe(c) ? 'Formulaire du compte différé (trésorier et gestionnaires), puis la charte à signer en ligne.' : 'Même lien, avec le formulaire entreprise : raison sociale, SIRET, adresse de facturation.';
    final env = [for (final x in _l(p.envois?['envois'])) if (x is Map) x];
    return _Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Envoyer au client', style: titre(16)),
        Text(txt, style: texte(13, c: kG)),
        if (env.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Dernier envoi le ${_jjmm(env.last['date'])} à ${_heure(env.last['date'])}', style: texte(12.5, c: kVt, w: FontWeight.w700))),
        const SizedBox(height: 10),
        Align(alignment: Alignment.centerLeft, child: _BoutonB(type == 'compte' ? 'Envoyer la création de compte' : type == 'pro' ? 'Envoyer la création de compte pro' : 'Envoyer la création pro différé', () => _envoyer(c, type), ic: Icons.mail_outline_rounded, haut: 42)),
      ]),
    );
  }

  Future<void> _envoyer(Map c, String type) async {
    if (!_v(c['email'])) {
      message(context, 'Ce client n’a pas d’adresse e-mail : ajoute-la dans Coordonnées.');
      return;
    }
    const t = {'compte': 'Envoyer la création de compte ?', 'pro': 'Envoyer la création de compte pro ?', 'differe': 'Envoyer la création pro différé ?', 'charte': 'Envoyer la charte à signer ?'};
    if (!await _oui(t[type]!, 'Un e-mail va partir à ${c['email']} (${_nomC(c)})${type == 'charte' ? ' avec le lien de signature, valable 30 jours.' : ' avec le lien pour continuer.'}')) return;
    if (await p.envoyer(c, type) && mounted) message(context, 'Envoyé à ${c['email']}.');
  }

  Widget _historique(Map c, Map? h) {
    if (h == null) return Text('Chargement de l’historique…', style: texte(13.5, c: kG));
    if (_v(h['erreur'])) return Text('Historique indisponible ou trop long à charger : rouvre la fiche pour réessayer.', style: texte(13.5, c: _rouge));
    Widget bloc(String t, List L, Widget Function(Map) f) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${t.toUpperCase()} (${L.length})', style: etiquette(10.5)),
            const SizedBox(height: 4),
            if (L.isEmpty) Text('Aucun.', style: texte(13, c: kG)),
            for (final x in L)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kBord))),
                child: f(_m(x)),
              ),
          ]),
        );
    Widget pdf(Map x, String t) => _v(x['pdf']) ? _BoutonB('PDF', () => Api.ouvrirPdf('${x['pdf']}', '${x['ref'] ?? t}'), haut: 34) : const SizedBox.shrink();
    Widget l(String a, String b, List<Widget> fin) => Row(children: [Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: a, style: texte(13.5, w: FontWeight.w800)), TextSpan(text: b, style: texte(13.5))]))), ...fin]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Retrouvé par adresse e-mail, compte du site ou téléphone. Rien n’est modifié ici.', style: texte(13, c: kG)),
      const SizedBox(height: 12),
      bloc('Devis', _l(h['devis']), (x) => l('${x['ref'] ?? 'Devis'}', ' · ${_jjmm(x['date'])} · ${euros(_nb(x['ttc']))}${_v(x['etat']) ? ' · ${x['etat']}' : ''}', [pdf(x, 'devis')])),
      bloc('Commandes', _l(h['commandes']), (x) => l('${x['id'] ?? ''}', ' · ${_jjmm(x['date'])} · ${euros(_nb(x['total']))}${_v(x['statut']) ? ' · ${x['statut']}' : ''}${x['origine'] == 'appli' ? ' · Appli' : ''}', [
            TextButton(onPressed: () async {
              if (await _oui('Masquer cette commande ?', 'Elle est seulement cachée sur cette fiche (essai, test). Elle n’est pas supprimée.')) await p.masquer(c, '${x['cle']}');
            }, child: Text('Masquer', style: texte(12.5, c: kG, w: FontWeight.w700))),
          ])),
      bloc('Factures', _l(h['factures']), (x) => l('${x['ref'] ?? ''}', ' · ${_jjmm(x['date'])} · ${euros(_nb(x['ttc']))} · ${x['etat'] == 'payée' || _nb(x['paye']) >= _nb(x['ttc']) - 0.005 ? 'payée' : 'à régler'}', [pdf(x, 'facture')])),
    ]);
  }

  Widget _rgpd(Map c) {
    final et = '${c['rgpd'] ?? 'sans'}';
    final H = _l(c['rgpdHistorique']).reversed.toList();
    final (t, ton) = switch (et) { 'oui' => ('Oui, accepte', 'ok'), 'non' => ('Non, refuse', 'ko'), _ => ('Sans réponse : aucun mailing', '') };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Carte(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Statut(t, ton),
          const SizedBox(height: 8),
          Text('« J’autorise Atelier Mika à m’envoyer des informations ». Les messages sur ses commandes partent toujours.', style: texte(13.5, c: kG)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _ChoixB('Il accepte', on: et == 'oui', onTap: () => p.rgpd(c, 'oui')),
            _ChoixB('Il refuse', on: et == 'non', onTap: () async {
              if (await _oui('Noter que ce client refuse ?', 'Il ne recevra plus aucun mailing d’Atelier Mika.')) await p.rgpd(c, 'non');
            }),
          ]),
        ]),
      ),
      if (H.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text('HISTORIQUE (PREUVE) · ${H.length}', style: etiquette(10.5)),
        const SizedBox(height: 4),
        for (final x in H) Text('${_jjmm(_m(x)['le'])} à ${_heure(_m(x)['le'])} · ${const {'oui': 'oui', 'non': 'non', 'sans': 'pas de réponse'}[_m(x)['etat']] ?? _m(x)['etat']} · ${_m(x)['source'] ?? ''}', style: texte(12.5, c: kG)),
      ],
    ]);
  }

  /// Carte noire à droite de la fiche (Chromebook)
  Widget _resumeFiche(Map c) {
    final h = p.hNum == c['numero'] ? p.H : null;
    Icon ic(IconData d) => Icon(d, size: 17, color: kV);
    Widget l(Icon i, String t, [String? s, String? vert]) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 20, child: i),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: t, style: texte(12.5, c: Colors.white, w: FontWeight.w700)),
                if (s != null && s.isNotEmpty) TextSpan(text: '\n$s', style: texte(12.5, c: kRailTexte, w: FontWeight.w600)),
                if (vert != null) TextSpan(text: '\n● $vert', style: texte(12.5, c: kV, w: FontWeight.w600)),
              ])),
            ),
          ]),
        );
    final ch = [
      for (final x in _l(p.envois?['chartes'])) if (x is Map && x['etat'] == 'signe') x,
      for (final x in _chartesPers(c)) if (_m(x['charte'])['etat'] != 'refusee') {'signeLe': _m(x['charte'])['signeLe'], 'signataire': _nomC(x)},
    ]..sort((a, b) => '${a['signeLe']}'.compareTo('${b['signeLe']}'));
    final ca = _m(h?['ca']), an = _m(ca['annee']);
    final rg = '${c['rgpd'] ?? 'sans'}';
    final part = c['type'] == 'particulier';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('${c['numero'] ?? ''}', style: titre(16, c: kV)),
        const SizedBox(height: 10),
        l(ic(part ? Icons.person_outline_rounded : Icons.apartment_rounded), _nomC(c), '${_libType[c['type']] ?? ''}${!part && _v(c['siret']) ? ' · SIRET ${_siret(c['siret'])}' : _v(c['creeLe']) ? ' · fiche créée en ${_depuis(c['creeLe'])}' : ''}'),
        if (_v(c['telephone']) || _v(c['email'])) l(ic(Icons.call_outlined), '${c['telephone'] ?? ''}'.ifEmpty('${c['email'] ?? ''}'), _v(c['telephone']) ? '${c['email'] ?? ''}' : null),
        if (_v(c['adresse']) || _v(c['ville'])) l(ic(Icons.location_on_outlined), '${c['adresse'] ?? ''}'.ifEmpty('${c['ville'] ?? ''}'), _v(c['adresse']) ? [c['cp'], c['ville']].where(_v).join(' ') : null),
        if (!part) l(ic(Icons.account_balance_wallet_outlined), p.differe(c) ? 'Compte différé' : 'Paiement à la commande', p.differe(c) ? 'facture le 1er du mois' : null),
        if (!part && p.differe(c)) l(ic(Icons.draw_outlined), ch.isEmpty ? 'Charte 2027 pas encore signée' : 'Charte 2027 signée', null, ch.isEmpty ? null : 'le ${_jjmm(ch.last['signeLe'])} par ${ch.last['signataire'] ?? ''}'),
        if (part) l(ic(Icons.shield_outlined), 'Informations d’Atelier Mika', null, rg == 'oui' ? 'Oui, accepte' : rg == 'non' ? 'Non, refuse' : 'Sans réponse : aucun mailing'),
        Container(height: 1.5, color: kRailBord, margin: const EdgeInsets.only(bottom: 10)),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Expanded(child: Text(part ? 'Cagnotte' : 'CA ${an['an'] ?? DateTime.now().year}', style: titre(24, c: Colors.white))),
          Text(h == null ? '—' : euros(part ? _nb(h['credit']) : _nb(an['ttc'])), style: titre(24, c: Colors.white)),
        ]),
        Align(alignment: Alignment.centerRight, child: Text(part ? 'd’impression · à utiliser' : 'TTC · pas de carte de fidélité', style: texte(12, c: const Color(0xFFAAB3A5), w: FontWeight.w600))),
      ]),
    );
  }

  (String, Widget?) _actionFiche(Map c, bool large) {
    switch (p.onglet) {
      case 'cagnotte':
        return ('Le client voit sa cagnotte tout de suite dans l’appli et sur le site.', _BoutonV('Enregistrer', () => _enregCagnotte(c), ic: Icons.check_rounded, plein: !large, haut: large ? 48 : 50, occupe: p.attente.isNotEmpty));
      case 'coord':
        return ('Les nouvelles coordonnées partent sur le site et l’appli.', _BoutonV('Enregistrer', () async {
          if (await p.sauver(c, _f(c)) && mounted) message(context, 'Fiche enregistrée.');
        }, ic: Icons.check_rounded, plein: !large, haut: large ? 48 : 50, occupe: p.attente.isNotEmpty));
      case 'contacts':
        final a = _l(c['contacts']).where((x) => _m(x)['statut'] == 'attente').toList();
        if (!large && a.isNotEmpty) return ('', _BoutonV('Autoriser ${_nomC(_m(a.first))}', () => _autoriser(c, _m(a.first)), ic: Icons.check_rounded, plein: true, haut: 50));
        return ('Ajouter un contact : nom, e-mail, rôle et ce qu’il peut faire.', _BoutonB('Ajouter un contact', () => _ajouterContact(c), ic: Icons.add_rounded, plein: !large, haut: large ? 48 : 50));
      case 'resume':
        if (!large && c['type'] == 'particulier') return ('', _BoutonV('Ajouter à la cagnotte', () => setState(() => p.onglet = 'cagnotte'), ic: Icons.card_giftcard_rounded, plein: true, haut: 50));
        if (!large) return ('', _BoutonV('Faire un devis', () => _devis(c), ic: Icons.description_outlined, plein: true, haut: 50));
        return ('Touche Coordonnées pour modifier la fiche.', null);
      default:
        return ('', null);
    }
  }

  Widget _ficheGrand(Map c) {
    final (aide, bouton) = _actionFiche(c, true);
    return Column(children: [
      Container(
        width: double.infinity,
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: _ongletsFiche(c, true),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 90), child: _corpsFiche(c, true))),
            const SizedBox(width: 18),
            SizedBox(width: 286, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 150), child: _resumeFiche(c))),
          ]),
        ),
      ),
      _barre([_BoutonB('Clients', p.retour, retour: true)], aide, bouton),
    ]);
  }

  Widget _barre(List<Widget> gauche, String aide, Widget? bouton) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(children: [
          ...gauche,
          const SizedBox(width: 12),
          Expanded(child: Text(aide, textAlign: TextAlign.right, style: texte(12.5, c: kG, w: FontWeight.w600))),
          if (bouton != null) ...[const SizedBox(width: 12), bouton],
        ]),
      );

  Widget _teteTel({required String titre_, required VoidCallback retour, Widget? plus, List<Widget> sous = const []}) {
    final haut = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(14, haut + 6, 14, 10),
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          BoutonRond(Icons.chevron_left_rounded, retour, taille: 36, aide: 'Retour'),
          const SizedBox(width: 10),
          Expanded(child: Text(titre_, style: titre(19), maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (plus != null) plus,
        ]),
        for (final s in sous) ...[const SizedBox(height: 8), s],
      ]),
    );
  }

  Widget _ficheTel(Map c) {
    final (_, bouton) = _actionFiche(c, false);
    final a = _l(c['contacts']).where((x) => _m(x)['statut'] == 'attente').toList();
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        _teteTel(
          titre_: _nomC(c),
          retour: p.retour,
          plus: PopupMenuButton<String>(
            tooltip: 'Plus',
            color: Colors.white,
            onSelected: (v) {
              if (v == 'devis') _devis(c);
              if (v == 'mail') _mail(c);
              if (v == 'tel') launchUrl(Uri.parse('tel:${c['telephone']}'));
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'devis', child: Text('Faire un devis')),
              if (_v(c['email'])) const PopupMenuItem(value: 'mail', child: Text('Écrire un mail')),
              if (_v(c['telephone'])) const PopupMenuItem(value: 'tel', child: Text('Appeler')),
            ],
            child: Container(width: 36, height: 36, decoration: const BoxDecoration(color: kGrisBtn, shape: BoxShape.circle), child: const Icon(Icons.more_horiz_rounded, size: 19)),
          ),
          sous: [
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
              Text('${c['numero'] ?? ''} ·', style: texte(12.5, c: kG, w: FontWeight.w600)),
              _TypeP('${c['type']}'),
              Text('· ${p.differe(c) ? 'compte différé' : '${c['telephone'] ?? ''}'}', style: texte(12.5, c: kG, w: FontWeight.w600)),
            ]),
            _ongletsFiche(c, false),
          ],
        ),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 20), children: [_corpsFiche(c, false)])),
        if (bouton != null) _basTel([if (p.onglet == 'contacts' && a.isNotEmpty) _BoutonB('Refuser', () => _retirerContact(c, _m(a.first)), haut: 50), bouton]),
      ]),
    );
  }

  // ——————————————————— nouveau client
  Widget _friseN() {
    final E = p.etapesN;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(children: [
        for (var i = 0; i < E.length; i++) ...[
          if (i > 0) Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(color: i + 1 <= p.etapeN ? kV : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(3)))),
          _RondN(i + 1, p.etapeN),
          const SizedBox(width: 8),
          Text(E[i], style: texte(13, c: i + 1 < p.etapeN ? kVt : i + 1 == p.etapeN ? kN : kG2, w: i + 1 == p.etapeN ? FontWeight.w800 : FontWeight.w700)),
        ],
      ]),
    );
  }

  Widget _corpsN(bool large) {
    final n = p.n, E = p.etapesN, w = <Widget>[];
    w.add(Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [Expanded(child: Text(E[p.etapeN - 1], style: titre(large ? 22 : 20))), if (large) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)), child: Text('Étape ${p.etapeN} sur ${E.length}', style: texte(12, c: kG, w: FontWeight.w700)))]),
    ));
    if (p.msg.isNotEmpty) w.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.msg, style: texte(14, c: _rouge, w: FontWeight.w700))));
    switch (p.etapeId) {
      case 'type':
        const T = [('particulier', Icons.person_outline_rounded, 'Particulier', 'carte de fidélité et cagnotte d’impression'), ('pro', Icons.apartment_rounded, 'Professionnel', 'SIRET, paiement à la commande ou compte différé'), ('association', Icons.groups_outlined, 'Association', 'SIRET facultatif'), ('administration', Icons.account_balance_outlined, 'Administration', 'Chorus Pro possible')];
        final cartes = [
          for (final t in T)
            _CarteChoix(t.$2, t.$3, t.$4, on: n['type'] == t.$1, onTap: () => setState(() {
                  n['type'] = t.$1;
                  if (t.$1 == 'particulier') n['reglement'] = 'commande';
                })),
        ];
        w.add(large ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final (i, x) in cartes.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: x)]]) : Column(children: [for (final x in cartes) Padding(padding: const EdgeInsets.only(bottom: 10), child: x)]));
      case 'structure':
        w.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Tape la raison sociale ou le SIRET : l’annuaire public des entreprises remplit le reste.', style: texte(13.5, c: kG))));
        w.add(_Recherche('Raison sociale ou SIRET', '${n['siret'] ?? ''}', p.chercherAnnu, cle: 'annu'));
        w.add(const SizedBox(height: 10));
        for (final (i, x) in p.annu.indexed) {
          final sg = _m(x['siege']), on = p.annuChoix == i;
          final adr = [[sg['numero_voie'], sg['type_voie'], sg['libelle_voie']].where(_v).join(' '), [sg['code_postal'], sg['libelle_commune']].where(_v).join(' ')].where((s) => s.isNotEmpty).join(' · ');
          w.add(Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: kV, offset: Offset(4, 4))]) : null,
              child: Material(
                color: on ? const Color(0xFFF3FFEA) : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? kN : kBord, width: on ? 2 : 1.5)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => p.prendreAnnu(i),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                    child: Row(children: [
                      const Icon(Icons.apartment_rounded, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${x['nom_complet'] ?? ''}', style: titre(15)),
                          Text([x['nature_juridique'] == null ? null : null, _v(sg['activite_principale']) ? 'activité ${sg['activite_principale']}' : null, x['etat_administratif'] == 'C' ? 'fermée' : null].where(_v).join(' · ').ifEmpty('Établissement principal'), style: texte(12.5, c: kG)),
                          if (adr.isNotEmpty) Text(adr, style: texte(12.5, c: kG)),
                        ]),
                      ),
                      if (large && _v(sg['siret'])) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(8)), child: Text(_siret(sg['siret']), style: GoogleFonts.robotoMono(fontSize: 12, fontWeight: FontWeight.w700, color: kN))),
                      if (on) ...[const SizedBox(width: 10), Container(width: 30, height: 30, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, color: kV, size: 16))],
                    ]),
                  ),
                ),
              ),
            ),
          ));
        }
        w.add(_Info(p.annuMsg.isNotEmpty ? p.annuMsg : 'Un clic remplit la raison sociale, le SIRET, l’adresse, le code postal et la ville. Tu confirmes à l’étape suivante.', jaune: p.annuMsg.isNotEmpty && !p.annuMsg.startsWith('Recherche')));
      case 'coord':
        final pro = !p.nPart;
        Widget ch(String k, String lib, {String? aide, TextInputType? clavier}) => Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(lib, style: texte(12.5, c: kG, w: FontWeight.w600)),
                  const SizedBox(height: 4),
                  _Champ(key: ValueKey('n:$k:${p.annuChoix}'), valeur: '${n[k] ?? ''}', aide: aide, clavier: clavier, change: (v) => n[k] = v),
                ]),
              ),
            );
        Widget rg(List<Widget> x) => large ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final (i, y) in x.indexed) ...[if (i > 0) const SizedBox(width: 10), y]]) : Column(children: [for (final y in x) Row(children: [y])]);
        if (pro) {
  w.add(rg([ch('nom', 'Raison sociale'), ch('siret', 'SIRET${n['type'] == 'association' ? ' (facultatif)' : ''}'), ch('tva', 'N° de TVA (facultatif)')]));
        } else {
          w.add(rg([ch('prenom', 'Prénom'), ch('nom', 'Nom')]));
        }
        w.add(rg([ch('email', 'E-mail', aide: 'nom@exemple.fr', clavier: TextInputType.emailAddress), ch('telephone', 'Téléphone', clavier: TextInputType.phone)]));
        w.add(rg([ch('adresse', 'Adresse'), ch('cp', 'Code postal'), ch('ville', 'Ville')]));
        if (n['type'] == 'administration') w.add(const _Info('Pour envoyer tes factures, demande à la mairie l’adresse du service comptabilité.'));
      case 'reglement':
        final tr = n['tr'] as Map;
        w.add(Wrap(spacing: 8, runSpacing: 8, children: [
          _ChoixB('Paiement à la commande', on: n['reglement'] != 'differe', onTap: () => setState(() => n['reglement'] = 'commande')),
          _ChoixB('Compte différé', on: n['reglement'] == 'differe', onTap: () => setState(() => n['reglement'] = 'differe')),
        ]));
        w.add(Padding(padding: const EdgeInsets.fromLTRB(0, 8, 0, 14), child: Text('Compte différé : le formulaire part par e-mail avec la charte 2027. Pas de carte de fidélité pour les professionnels.', style: texte(12.5, c: kG))));
        w.add(Text('TRÉSORIER OU COMPTABLE · FACULTATIF', style: etiquette(10.5)));
        w.add(Padding(padding: const EdgeInsets.fromLTRB(0, 4, 0, 8), child: Text('Il reçoit et paie les factures du compte. Tu peux le laisser vide et l’ajouter plus tard.', style: texte(12.5, c: kG))));
        w.add(Wrap(spacing: 8, children: [for (final r in const ['tresorier', 'comptable']) _ChoixB(_libRole[r]!, on: tr['role'] == r, onTap: () => setState(() => tr['role'] = r))]));
        w.add(const SizedBox(height: 10));
        Widget c2(String k, String a, [TextInputType? cl]) => Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 8), child: _Champ(key: ValueKey('tr:$k'), valeur: '${tr[k] ?? ''}', aide: a, clavier: cl, change: (v) => tr[k] = v)));
        w.add(Row(children: [c2('prenom', 'Prénom'), const SizedBox(width: 8), c2('nom', 'Nom')]));
        w.add(Row(children: [c2('email', 'E-mail', TextInputType.emailAddress), const SizedBox(width: 8), c2('telephone', 'Téléphone', TextInputType.phone)]));
      case 'envoi':
        final c = p.cree ?? {};
        final type = p.nPart ? 'compte' : n['reglement'] == 'differe' ? 'differe' : 'pro';
        w.add(_Info('${_nomC(c)} est créé : numéro ${c['numero'] ?? ''}. Il est déjà dans Clients, sur le site et l’appli.'));
        w.add(const SizedBox(height: 12));
        w.add(_Carte(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Envoyer au client', style: titre(16)),
            Text(type == 'compte' ? 'Le client reçoit un lien pour créer son compte et choisir son mot de passe.' : type == 'differe' ? 'Formulaire du compte différé (trésorier et gestionnaires), puis la charte à signer en ligne.' : 'Lien avec le formulaire entreprise : raison sociale, SIRET, adresse de facturation.', style: texte(13, c: kG)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _BoutonV(type == 'compte' ? 'Envoyer la création de compte' : type == 'pro' ? 'Envoyer la création de compte pro' : 'Envoyer la création pro différé', () => _envoyer(c, type), ic: Icons.mail_outline_rounded, haut: 44),
              if (type == 'differe') _BoutonB('Envoyer la charte à signer', () => _envoyer(c, 'charte'), ic: Icons.draw_outlined, haut: 44),
            ]),
          ]),
        ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: w);
  }

  Widget _resumeN() {
    final n = p.n, part = p.nPart;
    Widget l(IconData i, String t, [String? s, bool ok = true]) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 17, color: ok ? kV : const Color(0xFF4D564A)),
            const SizedBox(width: 10),
            Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: t, style: texte(12.5, c: ok ? Colors.white : const Color(0xFF6F786A), w: FontWeight.w700)), if (s != null && s.isNotEmpty) TextSpan(text: '\n$s', style: texte(12.5, c: ok ? kRailTexte : const Color(0xFF6F786A), w: FontWeight.w600))]))),
          ]),
        );
    final nom = [n['prenom'], n['nom']].where(_v).join(' ');
    final coordOk = _v(n['email']);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(p.cree == null ? 'Nouveau client' : '${p.cree!['numero'] ?? ''}', style: titre(16, c: kV)),
        const SizedBox(height: 10),
        l(part ? Icons.person_outline_rounded : Icons.apartment_rounded, n['type'] == 'pro' ? 'Professionnel' : _libType[n['type']] ?? '', p.cree == null ? 'numéro donné à la création' : 'créé'),
        if (!part) l(Icons.location_on_outlined, nom.isEmpty ? 'Structure à trouver (SIRET ou nom)' : nom, nom.isEmpty ? null : [if (_v(n['siret'])) 'SIRET ${_siret(n['siret'])}', [n['adresse'], [n['cp'], n['ville']].where(_v).join(' ')].where(_v).join(', ')].where(_v).join('\n'), nom.isNotEmpty),
        l(Icons.call_outlined, coordOk ? (part ? nom : '${n['email']}') : 'Coordonnées à confirmer', coordOk ? [if (part) n['email'], n['telephone']].where(_v).join('\n') : null, coordOk),
        if (!part) l(Icons.account_balance_wallet_outlined, p.etapeN > 3 ? (n['reglement'] == 'differe' ? 'Compte différé' : 'Paiement à la commande') : 'Règlement à choisir', null, p.etapeN > 3),
        l(Icons.mail_outline_rounded, part ? 'Création de compte' : 'Création de compte pro', 'à envoyer au client', p.cree != null),
      ]),
    );
  }

  (String, String) get _aideN => switch (p.etapeId) {
        'type' => ('Le numéro client (CLI-…) est donné à la création.', 'Suivant : ${p.etapesN[1].toLowerCase()} →'),
        'structure' => ('Association : le SIRET est facultatif.', 'Suivant : coordonnées →'),
        'coord' => ('Vérifie le nom et l’e-mail : le client s’en sert pour se connecter.', p.nPart ? 'Créer le client →' : 'Suivant : règlement →'),
        'reglement' => ('Le client est créé à l’étape suivante.', 'Créer le client →'),
        _ => ('Tu peux aussi envoyer plus tard, depuis sa fiche.', 'Terminé'),
      };

  void _suivantN() {
    if (p.etapeId == 'envoi') {
      final c = p.cree;
      if (c != null) p.ouvrir(c);
      return;
    }
    p.suivantN();
  }

  Widget _nouveauGrand() {
    final (aide, lib) = _aideN;
    return Column(children: [
      _friseN(),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 90), child: _corpsN(true))),
            const SizedBox(width: 18),
            SizedBox(width: 286, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 150), child: _resumeN())),
          ]),
        ),
      ),
      _barre([if (p.etapeN > 1 && p.cree == null) _BoutonB(p.etapesN[p.etapeN - 2], p.precedentN, retour: true)], aide, _BoutonV(lib, _suivantN, occupe: p.attente.isNotEmpty)),
    ]);
  }

  Widget _nouveauTel() {
    final E = p.etapesN;
    final (_, lib) = _aideN;
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        _teteTel(
          titre_: 'Nouveau client',
          retour: () => p.etapeN > 1 && p.cree == null ? p.precedentN() : p.retour(),
          sous: [
            Row(children: [
              Expanded(child: Text.rich(TextSpan(children: [const TextSpan(text: 'Étape '), TextSpan(text: '${p.etapeN} sur ${E.length}', style: texte(12, w: FontWeight.w800)), TextSpan(text: ' · ${E[p.etapeN - 1]}')]), style: texte(12, c: kG, w: FontWeight.w700))),
              if (p.etapeN < E.length) Text('Ensuite : ${E[p.etapeN].toLowerCase()}', style: texte(12, c: kG, w: FontWeight.w700)),
            ]),
            Row(children: [for (var i = 0; i < E.length; i++) ...[if (i > 0) const SizedBox(width: 4), Expanded(child: Container(height: 5, decoration: BoxDecoration(color: i + 1 < p.etapeN ? kV : i + 1 == p.etapeN ? kN : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(9))))]]),
          ],
        ),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 20), children: [_corpsN(false)])),
        _basTel([if (p.etapeN > 1 && p.cree == null) SizedBox(width: 64, height: 50, child: Material(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kN, width: 2)), child: InkWell(borderRadius: BorderRadius.circular(14), onTap: p.precedentN, child: const Icon(Icons.chevron_left_rounded, size: 22)))), _BoutonV(lib, _suivantN, plein: true, haut: 50, occupe: p.attente.isNotEmpty)]),
      ]),
    );
  }

  // ——————————————————— comptes différés
  Widget _corpsDiff(bool large) {
    final D = [for (final x in _l(p.dem['demandes'])) if (x is Map) x];
    final dif = p.cds.where((c) => c['reglement'] == 'differe').toList();
    final sig = dif.where((c) => _nb(c['signees']) > 0).length, oui = p.cds.where((c) => _v(_m(c['reponse'])['oui'])).length;
    Widget tuile(String v, String s, bool on) => Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: on ? kN : kBord, width: on ? 2 : 1.5), borderRadius: BorderRadius.circular(14), boxShadow: on ? const [BoxShadow(color: kV, offset: Offset(4, 4))] : null),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: titre(large ? 22 : 19)), Text(s, style: texte(12, c: kG, w: FontWeight.w600))]),
          ),
        );
    Widget sec(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 16, 0, 8), child: Text(t.toUpperCase(), style: etiquette(10.5)));
    final w = <Widget>[
      if (large)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [Expanded(child: Text('Comptes différés', style: titre(22))), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)), child: Text('${dif.length} comptes · facture le 1er du mois', style: texte(12, c: kG, w: FontWeight.w700)))]),
        ),
      if (p.attente.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.attente, style: texte(13.5, w: FontWeight.w700))),
      if (p.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.msg, style: texte(14, c: _rouge, w: FontWeight.w700))),
      Row(children: [tuile('${D.length + p.plf.length}', 'demandes à valider', D.isNotEmpty || p.plf.isNotEmpty), const SizedBox(width: 10), tuile('$sig / ${dif.length}', 'chartes 2027 signées', false), if (large) ...[const SizedBox(width: 10), tuile('${p.rtd.length}', 'facture${p.rtd.length > 1 ? 's' : ''} en retard', false), const SizedBox(width: 10), tuile('$oui', 'ont répondu « oui »', false)]]),
      if (_l(p.chs['aValider']).isNotEmpty) ...[
        sec('Chartes signées · accès à valider'),
        for (final x in [for (final y in _l(p.chs['aValider'])) if (y is Map) y])
          _ligneTab(large, [
            (x['compte'] ?? '', null, true),
            (x['nom'] ?? '', x['roleLib'], true),
            ('Signée le ${_jjmm(x['signeLe'])}', null, false),
          ], [
            _BoutonB('Refuser', () async {
              if (await _oui('Refuser cette charte ?', 'La personne reste sans accès au compte différé.')) await p.charte(x, 'refuser');
            }, haut: 36),
            _BoutonV('Valider l’accès', () => p.charte(x, 'valider'), haut: 36),
          ]),
      ],
      sec('Suivi des chartes 2027'),
      if (dif.isEmpty) Text('Aucun compte différé pour l’instant.', style: texte(13.5, c: kG)),
      for (final c in dif) _suiviCharte(c, large),
      sec('Demandes des comptes · ajout, retrait ou changement de rôle'),
      if (D.isEmpty) Text('Aucune demande à valider.', style: texte(13.5, c: kG)),
      for (final d in D) _ligneDem(d, large),
      if (p.plf.isNotEmpty) ...[
        sec('Commandes au-dessus du plafond'),
        for (final x in p.plf)
          _ligneTab(large, [
            (x['compte'] ?? '', null, true),
            (x['qui'] ?? '', x['role'], false),
            (x['ref'] ?? '', [_jjmm(x['le']), x['libelle']].where(_v).join(' · '), true),
            (euros(_nb(x['montant'])), null, true),
          ], [_BoutonB('Refuser', () async {
            if (await _oui('Refuser cette commande ?', 'Elle ne sera ni réalisée ni facturée, et le client est prévenu.')) await p.plafond(x, 'refuser');
          }, haut: 36), _BoutonV('Valider', () => p.plafond(x, 'valider'), haut: 36)]),
      ],
      sec('Factures en retard'),
      if (p.rtd.isEmpty) Text('Aucune facture en retard.', style: texte(13.5, c: kG)),
      for (final f in p.rtd)
        _ligneTab(large, [
          (f['compte'] ?? '', null, true),
          (f['ref'] ?? '', [f['moisLib'], if (_v(f['relanceLe'])) 'relancé le ${_jjmm(f['relanceLe'])}', if (_v(f['penalites'])) 'pénalités ${_m(f['penalites'])['ref'] ?? ''}'].where(_v).join(' · '), false),
          (euros(_nb(f['reste'])), null, true),
          ('${f['jours'] ?? 0} jour${_nb(f['jours']) > 1 ? 's' : ''}', 'à payer le ${_jjmm('${f['echeance']}T12:00:00')}', true),
        ], [
          _BoutonB('Relancer par mail', () async {
            if (await p.relancer(f) && mounted) message(context, 'Relance envoyée au trésorier et à l’adresse du compte.');
          }, haut: 36),
          if (!_v(f['penalites']) && !_v(f['estPenalite'])) _BoutonB('Créer les pénalités', () => _penalites(f), haut: 36),
        ], rouge: 3),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: w);
  }

  /// Un compte différé : envoi de la charte et état de signature de chaque personne
  Widget _suiviCharte(Map c, bool large) {
    final s = [for (final x in _l(p.chs['suivi'])) if (x is Map && x['numero'] == c['numero']) x];
    final pers = s.isEmpty ? <Map>[] : [for (final x in _l(s.first['personnes'])) if (x is Map) x];
    Widget pastille(String etat) {
      final (t, fond, bord, coul) = switch (etat) {
        'validee' => ('Accès ouvert', kV, kN, kN),
        'signee' => ('Signée, à valider', const Color(0xFFFFF8E6), const Color(0xFFC9A227), const Color(0xFF7A5B00)),
        'refusee' => ('Refusée', Colors.white, _rouge, _rouge),
        _ => ('Pas encore signée', Colors.white, kN, kN),
      };
      return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: fond, border: Border.all(color: bord, width: 1.5), borderRadius: BorderRadius.circular(99)), child: Text(t, style: texte(11.5, c: coul, w: FontWeight.w800)));
    }

    final envoi = _v(c['envoyeeLe']) ? 'Charte envoyée le ${_jjmm(c['envoyeeLe'])}' : 'Charte pas encore envoyée';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _Carte(
        pad: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${c['nom'] ?? ''}', style: titre(15)),
                Text('$envoi · ${_nb(c['signees']).toInt()} / ${_nb(c['personnes']).toInt()} signée${_nb(c['signees']) > 1 ? 's' : ''}', style: texte(12, c: kG, w: FontWeight.w600)),
              ]),
            ),
            _BoutonB(_v(c['envoyeeLe']) ? 'Renvoyer la charte' : 'Envoyer la charte', () async {
              if (await _oui('Envoyer la charte 2027 à ${c['nom']} ?', 'Le compte reçoit le lien de signature par mail, valable 30 jours.') && await p.charteUn('${c['numero']}') && mounted) message(context, 'Charte envoyée ✓');
            }, ic: Icons.draw_outlined, haut: 34),
          ]),
          if (s.isNotEmpty && s.first['fiche'] is Map)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: kBord, width: 1.5))),
              child: Row(children: [
                Expanded(child: Text('Charte signée le ${_jjmm(_m(s.first['fiche'])['signeLe'])} par ${_m(s.first['fiche'])['signataire'] ?? ''}${_v(_m(s.first['fiche'])['qualite']) ? ', ${_m(s.first['fiche'])['qualite']}' : ''}', style: texte(13, w: FontWeight.w700))),
                if (_v(_m(s.first['fiche'])['pdf'])) _BoutonB('PDF signé', () => Api.ouvrirPdf('${_m(s.first['fiche'])['pdf']}', 'charte-signee'), haut: 32),
              ]),
            ),
          if (pers.isEmpty && !(s.isNotEmpty && s.first['fiche'] is Map)) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Aucune personne inscrite sur ce compte.', style: texte(12.5, c: kG))),
          for (final x in pers)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: kBord, width: 1.5))),
              child: Row(children: [
                Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '${x['nom'] ?? ''}', style: texte(13, w: FontWeight.w700)), TextSpan(text: '  ${x['roleLib'] ?? ''}${_v(x['signeLe']) ? ' · signée le ${_jjmm(x['signeLe'])}' : ''}', style: texte(12, c: kG))]))),
                pastille('${x['etat']}'),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _ligneDem(Map d, bool large) {
    final pe = _m(d['personne']), par = _m(d['par']);
    final type = d['type'] == 'ajout' ? 'Ajout' : d['type'] == 'retrait' ? 'Retrait' : 'Rôle';
    return _ligneTab(large, [
      (d['compte'] ?? '', null, true),
      (par['nom'] ?? '', _libRole[par['role']], false),
      (type, null, false),
      (_nomC(pe), d['type'] == 'role' ? '${_libRole[pe['role']] ?? ''} → ${_libRole[d['vers']] ?? ''}' : [_libRole[pe['role']], pe['email']].where(_v).join(' · '), true),
      ('${_jjmm(d['le'])} · ${_heure(d['le']).replaceAll(' h ', ':')}', null, false),
    ], [
      _BoutonB('Refuser', () async {
        if (await _oui('Refuser cette demande ?', 'La liste ne change pas et le gestionnaire est prévenu.')) await p.demande(d, 'refuser');
      }, haut: 36),
      _BoutonV('Valider l’accès', () => p.demande(d, 'valider'), haut: 36),
    ], pill: 2);
  }

  Widget _ligneTab(bool large, List<(Object, Object?, bool)> col, List<Widget> bt, {int pill = -1, int rouge = -1}) {
    Widget cell(int i) {
      final x = col[i];
      final t = '${x.$1}';
      final principal = i == pill
          ? Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: t == 'Ajout' ? kN : Colors.white, border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(99)), child: Text(t, style: titre(11.5, c: t == 'Ajout' ? kV : kN)))
          : Text(t, style: texte(13, c: i == rouge ? _rouge : kN, w: x.$3 || i == rouge ? FontWeight.w800 : FontWeight.w500));
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [principal, if (x.$2 != null && '${x.$2}'.isNotEmpty) Text('${x.$2}', style: texte(12, c: kG))]);
    }

    if (!large) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _Carte(
          pad: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 10, runSpacing: 6, children: [for (var i = 0; i < col.length; i++) cell(i)]),
            const SizedBox(height: 10),
            Row(children: [for (final (k, b) in bt.indexed) ...[if (k > 0) const SizedBox(width: 8), Expanded(child: b)]]),
          ]),
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        for (var i = 0; i < col.length; i++) ...[Expanded(flex: i == 0 || i == 3 ? 13 : 10, child: cell(i)), const SizedBox(width: 10)],
        for (final (k, b) in bt.indexed) ...[if (k > 0) const SizedBox(width: 6), b],
      ]),
    );
  }

  Future<void> _penalites(Map f) async {
    final t = TextEditingController(text: '${p.taux ?? ''}'.replaceAll('.', ','));
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Créer la facture de pénalités', style: titre(20)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${f['compte'] ?? ''} · ${f['ref'] ?? ''} · ${euros(_nb(f['reste']))} · ${f['jours'] ?? 0} jours de retard. Indemnité forfaitaire de recouvrement : 40,00 €.', style: texte(13.5, c: kG)),
          const SizedBox(height: 10),
          _ChampC(t, 'Taux d’intérêt légal du semestre (%)', droite: true),
          const SizedBox(height: 6),
          Text('La facture d’origine reste à encaisser normalement.', style: texte(12.5, c: kG)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: Text('Annuler', style: texte(14, w: FontWeight.w700))), TextButton(onPressed: () => Navigator.pop(d, true), child: Text('Créer', style: texte(14, w: FontWeight.w800)))],
      ),
    );
    if (ok != true) return;
    if (!(_nb(t.text) > 0)) {
      if (mounted) message(context, 'Indique le taux d’intérêt légal du semestre.');
      return;
    }
    p.taux = t.text;
    await p.penalites(f, t.text);
  }

  Future<void> _charteTous() async {
    final n = p.sansCharte.length;
    if (n == 0) {
      message(context, 'La charte 2027 est déjà partie à tous les comptes différés.');
      return;
    }
    if (await _oui('Envoyer la charte 2027 à $n compte${n > 1 ? 's' : ''} différé${n > 1 ? 's' : ''} ?', 'Chaque compte reçoit le lien de signature par mail.')) await p.charteTous();
  }

  Widget _differesGrand() => Column(children: [
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 16, 84, 90), child: _corpsDiff(true))),
        _barre([_BoutonB('Clients', p.retour, retour: true)], 'Le compte reçoit un mail à chaque validation, et la personne voit son accès dans l’appli.', null),
      ]);

  Widget _differesTel() => Scaffold(
        backgroundColor: kFond,
        body: Column(children: [
          _teteTel(titre_: 'Comptes différés', retour: p.retour),
          Expanded(child: RefreshIndicator(onRefresh: p.charger, child: ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 20), children: [_corpsDiff(false)]))),
          _basTel([_BoutonN('Envoyer la charte 2027', Icons.draw_outlined, _charteTous, haut: 50)]),
        ]),
      );

  // ——————————————————— outils
  void _feuille(String t, List<Widget> Function(BuildContext) corps) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (s) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(s).size.height * .85, maxWidth: 720),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + MediaQuery.of(s).viewInsets.bottom),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(t, style: titre(20)), const SizedBox(height: 10), ...corps(s)]),
            ),
          ),
        ),
      );

  Future<bool> _oui(String t, String s) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(t, style: titre(20)),
          content: Text(s, style: texte(14)),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: Text('Annuler', style: texte(14, w: FontWeight.w700))), TextButton(onPressed: () => Navigator.pop(d, true), child: Text('Oui', style: texte(14, w: FontWeight.w800)))],
        ),
      ) ==
      true;
}

extension on String {
  String ifEmpty(String s) => isEmpty ? s : this;
}

extension on _Info {
  Widget enBouton(VoidCallback onTap) => GestureDetector(onTap: onTap, child: this);
}

/// En-tête du Chromebook (dans la barre blanche du haut)
class EnTeteCli extends StatelessWidget {
  const EnTeteCli({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Cli.e,
        builder: (context, _) {
          final p = Cli.e, c = p.client;
          Widget titreB(String t, {bool retour = true, Widget? pill}) => Row(children: [
                if (retour) ...[BoutonRond(Icons.chevron_left_rounded, p.vue == 'nouveau' && p.etapeN > 1 && p.cree == null ? p.precedentN : p.retour, aide: 'Retour'), const SizedBox(width: 12)],
                const TraitVert(h: 22),
                const SizedBox(width: 10),
                Flexible(child: Text(t, style: titre(23), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (pill != null) ...[const SizedBox(width: 12), pill],
              ]);
          if (p.vue == 'nouveau') return Row(children: [Expanded(child: titreB('Nouveau client')), const SizedBox(width: 12)]);
          if (p.vue == 'differes') {
            return Row(children: [
              Expanded(child: titreB('Comptes différés')),
              _BoutonN('Envoyer la charte 2027', Icons.draw_outlined, () => _charteTousTete(context), haut: 42),
              const SizedBox(width: 12),
            ]);
          }
          if (p.vue == 'fiche' && c != null) {
            return Row(children: [
              Expanded(child: titreB(_nomC(c), pill: _TypeP('${c['type']}'))),
              if (p.differe(c))
                _BoutonB('Charte 2027', () {
                  p.onglet = 'differe';
                  p.maj();
                }, ic: Icons.draw_outlined, haut: 42)
              else
                _BoutonB('Faire un devis', () {
                  Pc.e.client = c;
                  Pc.e.neuf = null;
                  Pc.e.maj();
                  Nav.aller('prisecommande');
                }, ic: Icons.description_outlined, haut: 42),
              if (_v(c['email'])) ...[const SizedBox(width: 8), _BoutonB('Mail', () => launchUrl(Uri.parse('mailto:${c['email']}?subject=${Uri.encodeComponent('Atelier Mika')}')), ic: Icons.mail_outline_rounded, haut: 42)],
              const SizedBox(width: 12),
            ]);
          }
          return Row(children: [
            Expanded(child: titreB('Clients', retour: false)),
            SizedBox(width: 300, height: 42, child: _Recherche('Nom, e-mail, téléphone, CLI-…', p.rech, p.chercher, cle: 'cli')),
            const SizedBox(width: 12),
          ]);
        },
      );

  Future<void> _charteTousTete(BuildContext context) async {
    final p = Cli.e, n = p.sansCharte.length;
    if (n == 0) {
      message(context, 'La charte 2027 est déjà partie à tous les comptes différés.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Envoyer la charte 2027 à $n compte${n > 1 ? 's' : ''} ?', style: titre(20)),
        content: Text('Chaque compte différé reçoit le lien de signature par mail.', style: texte(14)),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: Text('Annuler', style: texte(14, w: FontWeight.w700))), TextButton(onPressed: () => Navigator.pop(d, true), child: Text('Envoyer', style: texte(14, w: FontWeight.w800)))],
      ),
    );
    if (ok == true) await p.charteTous();
  }
}

// ——————————————————————————————— pièces
class _Av extends StatelessWidget {
  final Map c;
  final double t;
  final bool contour;
  const _Av(this.c, {this.t = 42, this.contour = false});
  @override
  Widget build(BuildContext context) {
    final ty = '${c['type'] ?? ''}';
    final (fond, txt, bord) = contour
        ? (Colors.white, kN, kV)
        : switch (ty) { 'pro' => (kN, kV, null), 'association' => (Colors.white, kN, kV), 'administration' => (kPale, kN, null), _ => (kGrisBtn, kN, null) };
    return Container(
      width: t,
      height: t,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fond, shape: BoxShape.circle, border: bord == null ? null : Border.all(color: bord, width: 2)),
      child: Text(_ini(c), style: titre(t * .36, c: txt)),
    );
  }
}

class _TypeP extends StatelessWidget {
  final String t;
  const _TypeP(this.t);
  @override
  Widget build(BuildContext context) {
    final (fond, txt, bord) = switch (t) { 'pro' => (kN, kV, kN), 'association' => (Colors.white, kN, kV), 'administration' => (kPale, kN, const Color(0xFF79C043)), _ => (Colors.white, kN, kN) };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: fond, border: Border.all(color: bord, width: t == 'association' ? 2 : 1.5), borderRadius: BorderRadius.circular(99)),
      child: Text(_libType[t] ?? t, style: titre(11.5, c: txt)),
    );
  }
}

class _CarteNoire extends StatelessWidget {
  final List<Widget> children;
  const _CarteNoire({required this.children});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class _Jauge extends StatelessWidget {
  final double v;
  final List<double> reperes;
  const _Jauge(this.v, this.reperes);
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, k) => SizedBox(
          height: 16,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(left: 0, right: 0, top: 3, child: Container(height: 10, decoration: BoxDecoration(color: const Color(0xFF2A3027), borderRadius: BorderRadius.circular(99)))),
            Positioned(left: 0, top: 3, child: Container(width: k.maxWidth * v.clamp(0, 1), height: 10, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)))),
            for (final r in reperes.take(reperes.length - 1)) Positioned(left: k.maxWidth * r.clamp(0, 1) - 1.5, top: 0, child: Container(width: 3, height: 16, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)))),
          ]),
        ),
      );
}

class _OngletB extends StatelessWidget {
  final String t;
  final IconData ic;
  final int n;
  final VoidCallback onTap;
  const _OngletB(this.t, this.ic, this.n, this.onTap);
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: const BorderSide(color: kN, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(ic, size: 15),
              const SizedBox(width: 7),
              Text(t, style: texte(13, w: FontWeight.w800)),
              if (n > 0) ...[const SizedBox(width: 7), Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('$n', style: titre(11)))],
            ]),
          ),
        ),
      );
}

class _OngletF extends StatelessWidget {
  final String t;
  final bool on, petit;
  final int n;
  final VoidCallback onTap;
  const _OngletF(this.t, {required this.on, required this.onTap, this.n = 0, this.petit = false});
  @override
  Widget build(BuildContext context) => Material(
        color: on ? kN : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kN, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: petit ? 11 : 16, vertical: petit ? 7 : 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(t, style: texte(petit ? 12.5 : 13.5, c: on ? kV : kN, w: FontWeight.w800)),
              if (n > 0) ...[const SizedBox(width: 7), Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('$n', style: titre(11)))],
            ]),
          ),
        ),
      );
}

class _ChoixB extends StatelessWidget {
  final String t;
  final bool on;
  final IconData? ic;
  final VoidCallback onTap;
  const _ChoixB(this.t, {required this.on, required this.onTap, this.ic});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: Material(
          color: on ? kV : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: kN, width: on ? 2 : 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisSize: MainAxisSize.min, children: [if (ic != null) ...[Icon(ic, size: 17), const SizedBox(width: 6)], Text(t, style: titre(14))]),
            ),
          ),
        ),
      );
}

class _CarteChoix extends StatelessWidget {
  final IconData ic;
  final String t, s;
  final bool on;
  final VoidCallback onTap;
  const _CarteChoix(this.ic, this.t, this.s, {required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => Container(
        decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: kV, offset: Offset(4, 4))]) : null,
        child: Material(
          color: on ? const Color(0xFFF3FFEA) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? kN : kBord, width: on ? 2 : 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(ic, size: 24), const SizedBox(height: 6), Text(t, style: titre(15)), const SizedBox(height: 4), Text(s, style: texte(12, c: kG))]),
            ),
          ),
        ),
      );
}

class _Raccourci extends StatelessWidget {
  final IconData ic;
  final String t;
  final VoidCallback onTap;
  final bool vert;
  const _Raccourci(this.ic, this.t, this.onTap, {this.vert = false});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 54,
        child: Material(
          color: vert ? kV : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: kN, width: vert ? 2 : 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(ic, size: 18), const SizedBox(height: 2), Text(t, style: titre(12))]),
          ),
        ),
      );
}

class _RondN extends StatelessWidget {
  final int k, etape;
  const _RondN(this.k, this.etape);
  @override
  Widget build(BuildContext context) {
    final fait = k < etape, on = k == etape;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on ? kN : fait ? kPale : kGrisBtn, border: fait ? Border.all(color: kV, width: 2) : null, boxShadow: on ? const [BoxShadow(color: Color(0x5979FF22), spreadRadius: 4)] : null),
      child: fait ? const Icon(Icons.check_rounded, size: 15, color: kVt) : Text('$k', style: titre(13, c: on ? kV : kG2)),
    );
  }
}
