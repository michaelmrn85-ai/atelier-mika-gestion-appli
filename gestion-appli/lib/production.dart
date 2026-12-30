part of 'prisecommande.dart';

/// Production (maquette 2.0-C validée) : la Production de la Gestion web, en mode appli.
/// La liste des commandes en cartes (onglets Nouvelles, En production, Prêtes à retirer, En livraison, Terminées, À valider, BAT),
/// puis chaque commande se suit étape par étape : la frise en haut, une seule chose à faire par écran, le bouton vert en bas.
/// Mêmes accès au serveur que la Gestion web (production-v2.js) : chaque étape validée part sur Render et le client la voit sur le site et l'appli.

Map _m(Object? o) => o is Map ? o : const {};
List _l(Object? o) => o is List ? o : const [];
bool _v(Object? x) => x != null && x != false && x != '' && x != 0;
String _jjmm(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  return d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

String _heure(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  return d == null ? '' : '${d.hour} h ${d.minute.toString().padLeft(2, '0')}';
}

String _kg(Object? n) {
  final x = n is num ? n : double.tryParse('${n ?? ''}'.replaceAll(',', '.'));
  return x == null || x == 0 ? '—' : '${x.toStringAsFixed(2).replaceAll('.', ',')} kg';
}

const _jc = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
const _sit = {'nouveau': 'Nouvelle', 'production': 'En production', 'retrait': 'Prête', 'livraison': 'En livraison', 'termine': 'Terminée'};
const _nomPiste = {'atelier': 'Impression à l’atelier', 'four': 'Support de com’', 'saison': 'Produit de saison'};
const _familles = {'impression': 'Impression', 'grammage': 'Impression', 'traceur': 'Traceur', 'photo': 'Photo', 'bache': 'Bâche', 'support': 'Support de com’', 'ephemere': 'Produit éphémère', 'livre': 'Livre photo'};

class _Pas {
  final String id, t;
  final bool ok;
  final String? cle, p;
  const _Pas(this.id, this.t, this.ok, [this.cle, this.p]);
}

class Prod extends ChangeNotifier {
  static final e = Prod();
  /// Commande ouverte (pour l'en-tête du Chromebook)
  static final ouverte = ValueNotifier<String?>(null);
  /// « ⋯ › Supprimer la commande » depuis l'en-tête du Chromebook (2.0-C3)
  static void Function(Map c)? suppr;

  List<Map> L = [];
  Map SV = {}, BT = {}, NUM = {}, RC = {}, EXP = {};
  bool charge = false, pret = false;
  String onglet = '', rech = '', msg = '', attente = '';
  bool seulSans = false, seulAF = false, voirSupp = false;

  // ——— règles de la Gestion web
  String cle(Map c) => 'site:${c['id']}';
  Map sv(Map c) => _m(SV[cle(c)]);
  Map E(Map c) => _m(sv(c)['etapes']);
  bool dev(Map c) => c['source'] == 'devis';
  bool fini(Map c) => _v(sv(c)['termine']) || c['statut'] == 'terminee';
  // 2.0-C3 : commande test (compte test) et commande supprimée (motif, restaurable)
  bool test(Map c) => _v(c['test']);
  bool supprimee(Map c) => _v(sv(c)['supprimee']);
  Future<void> supprimer(Map c, String motif, String texte, bool prevenir) => sPost(c, '/supprimer', {'motif': motif, 'texte': texte, 'prevenir': prevenir && !test(c)});
  String numero(Map c) => '${NUM[c['id']] ?? (dev(c) ? (c['devisRef'] ?? c['id']) : c['id'])}';
  List<Map> lignes(Map c) => [for (final l in _l(c['lignes'])) _m(l)];
  List<Map> fichiers(Map c) => [for (final f in _l(c['fichiers'])) _m(f)];
  bool saisonL(Map l) => (l['famille'] == 'ephemere' && RegExp(r'^EPH', caseSensitive: false).hasMatch('${l['ref'] ?? ''}')) || l['famille'] == 'libre';
  String pisteDe(Map l) => saisonL(l) ? 'saison' : const ['support', 'ephemere', 'bache'].contains(l['famille']) ? 'four' : 'atelier';
  List<String> pistes(Map c) {
    final p = ['atelier', 'four', 'saison'].where((p) => lignes(c).any((l) => pisteDe(l) == p)).toList();
    return p.isEmpty ? ['atelier'] : p;
  }

  bool mixte(Map c) => pistes(c).length > 1;
  List<Map> lignesDe(Map c, String p) => lignes(c).where((l) => pisteDe(l) == p).toList();
  bool flocage(Map c) => lignes(c).any((l) => RegExp('flocage', caseSensitive: false).hasMatch('${l['nom'] ?? ''}'));
  bool commandeSaison(Map c) => sv(c)['saisonMode'] == 'commander';
  List<Map> batV(Map c) => [for (final v in _l(_m(BT[c['id']])['versions'])) _m(v)];
  bool batAccepte(Map c) => batV(c).isNotEmpty && batV(c).last['statut'] == 'accepte';
  static final _reFin = RegExp(r'reli|plastif|agraf', caseSensitive: false);
  bool finitionUtile(Map c) =>
      lignesDe(c, 'atelier').any((l) => _reFin.hasMatch('$l')) ||
      fichiers(c).any((f) {
        final op = _m(f['options']);
        return op['reliure'] == true || op['plastification'] == true || op['agrafage'] == true || (_v(op['agrafage']) && op['agrafage'] != 'aucun' && op['agrafage'] != false);
      });
  /// Ce qu'il faut finir : un élément par fichier (reliure, plastification, agrafe), sinon par ligne dont le nom l'indique
  List<({Map? f, Map? l, List<String> fins})> aFinir(Map c) {
    final r = <({Map? f, Map? l, List<String> fins})>[];
    final L = lignesDe(c, 'atelier').isEmpty ? lignes(c) : lignesDe(c, 'atelier');
    final vus = <String>{};
    for (final f in fichiers(c)) {
      final op = _m(f['options']), fins = <String>[];
      if (op['reliure'] == true) fins.add('Reliure ${op['reliureType'] == 'transparentes' ? 'transparente' : 'classique'}${_l(op['finitions']).contains('couverture') ? ' + couverture' : ''}');
      if (op['plastification'] == true) fins.add('Plastification');
      if (op['agrafage'] == true || (_v(op['agrafage']) && op['agrafage'] != 'aucun' && op['agrafage'] != false)) fins.add(op['agrafage'] is String ? 'Agrafe ${op['agrafage']}' : 'Agrafe sur le côté');
      if (fins.isEmpty) continue;
      final l = L.where((x) => _l(x['fichiers']).map((e) => '$e').contains('${f['id']}') || (_v(f['pour']) && '${f['pour']}' == '${x['nom']}')).firstOrNull;
      if (l != null) vus.add('${l['nom']}');
      r.add((f: f, l: l, fins: fins));
    }
    for (final l in L) {
      final t = '$l';
      if (!_reFin.hasMatch(t) || vus.contains('${l['nom']}')) continue;
      r.add((f: null, l: l, fins: [
        if (RegExp('reli', caseSensitive: false).hasMatch(t)) 'Reliure',
        if (RegExp('plastif', caseSensitive: false).hasMatch(t)) 'Plastification',
        if (RegExp('agraf', caseSensitive: false).hasMatch(t)) 'Agrafes',
      ]));
    }
    return r;
  }

  List<_Pas> etapesPiste(Map c, String p) {
    final e = E(c), s = sv(c);
    List<_Pas> chezFourn(Map f, String cleRecu) => [
          _Pas('choix', 'Fournisseur', _v(f['verifie']), null, p),
          _Pas('commande', 'Commande', _v(f['verifie']) && _v(f['etape']) && f['etape'] != 'a_commander', null, p),
          _Pas('suivi', 'Suivi', _v(e[cleRecu]), cleRecu, p),
        ];
    if (p == 'atelier') {
      return [
        _Pas('fichiers', 'Fichiers', _v(e['fichiers']), 'fichiers', p),
        _Pas('bat', mixte(c) ? 'BAT' : 'BAT d’ensemble', _v(e['bat']) || batAccepte(c), 'bat', p),
        _Pas('impression', 'Impression', _v(e['impression']), 'impression', p),
        // Finition seulement s'il y a un dossier à relier, une feuille à plastifier ou une agrafe (demande du 24/12/2026)
        if (finitionUtile(c) || _v(e['finition'])) _Pas('finition', 'Finition', _v(e['finition']), 'finition', p),
      ];
    }
    if (p == 'four') {
      final k = pistes(c).contains('atelier') ? 'sfichiers' : 'fichiers';
      return [_Pas('fichiers', 'Fichiers', _v(e[k]), k, p), ...chezFourn(_m(s['fournisseur']), 'attente')];
    }
    return commandeSaison(c) ? chezFourn(_m(s['fournisseurSaison']), 'sattente') : [_Pas('preparation', 'Préparer', _v(e['preparation']), 'preparation', p)];
  }

  bool dom(Map c) => c['mode'] == 'domicile' || c['mode'] == 'relais';
  bool parAtelier(Map c) => dom(c) && c['livraison'] == 'gratuit';
  bool relais(Map c) => dom(c) && !parAtelier(c);
  String remiseTxt(Map c) => relais(c) ? 'Mondial Relay' : parAtelier(c) ? 'Livraison par l’atelier' : 'Retrait à l’atelier';
  bool prete(Map c) => pistes(c).every((p) => etapesPiste(c, p).every((x) => x.ok));
  List<_Pas> etapes(Map c) {
    final s = sv(c), mr = _m(s['mr']), t = fini(c);
    final prevenir = _Pas('prevenir', 'Prévenir le client', _v(s['prevenu']) || _v(mr['numero']) || _v(s['colis']) || t);
    final fin = relais(c)
        ? [prevenir, _Pas('envoi', 'Étiquette et envoi', (_v(mr['numero']) && _v(mr['clientPrevenuLe'])) || _v(s['colis']) || t), _Pas('livraison', 'Suivi de livraison', t)]
        : [prevenir, _Pas('remise', parAtelier(c) ? 'Livraison par l’atelier' : 'Remise', t)];
    return [_Pas('bon', 'Bon de commande', _v(E(c)['bon']), 'bon'), for (final p in pistes(c)) ...etapesPiste(c, p), ...fin, _Pas('archive', 'Archivé', t)];
  }

  /// La frise : une commande mixte résume ses lignes de production en une étape
  List<_Pas> frise(Map c) {
    final S = etapes(c);
    if (!mixte(c)) return S;
    return [S[0], _Pas('lignes', 'Production par ligne', prete(c)), ...S.sublist(S.indexWhere((x) => x.id == 'prevenir'))];
  }

  int courante(Map c, [List<_Pas>? S]) {
    S ??= frise(c);
    if (fini(c)) return S.length - 1;
    final i = S.indexWhere((x) => !x.ok);
    return i < 0 ? S.length - 1 : i;
  }

  bool nouvelle(Map c) {
    final s = sv(c), st = c['statut'];
    return (st == null || st == '' || st == 'en_cours') && !_v(s['termine']) && _m(s['etapes']).isEmpty && !_v(s['prevenu']) && !_v(s['fournisseur']) && !_v(s['mr']) && !_v(s['colis']);
  }

  String situation(Map c) {
    if (supprimee(c)) return 'supprimee';
    if (fini(c)) return 'termine';
    if (nouvelle(c)) return 'nouveau';
    if (c['statut'] == 'prete') return dom(c) ? 'livraison' : 'retrait';
    final S = etapes(c), iFin = S.indexWhere((x) => x.id == 'prevenir');
    if (S.sublist(0, iFin + 1).every((x) => x.ok)) return dom(c) ? 'livraison' : 'retrait';
    return 'production';
  }

  String auj() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String quand(Map c) => !dom(c) && _v(c['dateRetrait']) ? '${c['dateRetrait']} ${c['heureRetrait'] ?? '99:99'}' : '';
  String retraitTxt(Map c) {
    final dr = '${c['dateRetrait'] ?? ''}';
    if (dr.length < 10) return '';
    final d = DateTime.tryParse(dr);
    final j = dr == auj() ? 'aujourd’hui' : '${d == null ? '' : _jc[d.weekday - 1]} ${dr.substring(8, 10)}/${dr.substring(5, 7)}';
    return '$j${_v(c['heureRetrait']) ? ' · ${'${c['heureRetrait']}'.replaceAll(':', 'h')}' : ''}';
  }

  bool enRetard(Map c) {
    if (dom(c) || !_v(c['dateRetrait']) || fini(c)) return false;
    final n = DateTime.now();
    final maint = '${auj()} ${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
    return quand(c).compareTo(maint) < 0;
  }

  int resteAF(Map c) => _l(c['aFaire']).where((a) => !_v(_m(a)['faitLe'])).length;
  bool manqueFic(Map c) => fichiers(c).isEmpty && const ['nouveau', 'production'].contains(situation(c)) && etapes(c).any((x) => x.id == 'fichiers' && !x.ok);

  /// Date estimée de retrait ou de livraison (comme la Gestion web)
  String estimee(Map c) {
    if (_v(c['dateRetrait']) && c['mode'] != 'domicile') {
      final d = DateTime.tryParse('${c['dateRetrait']}');
      return d == null ? '' : '${jourLong(d)}${_v(c['heureRetrait']) ? ' à ${c['heureRetrait']}' : ''}';
    }
    final b = DateTime.tryParse('${c['date'] ?? ''}')?.toLocal();
    if (b == null) return '';
    var x = b;
    var k = ((c['delai'] is num ? c['delai'] as num : num.tryParse('${c['delai']}') ?? 0) + (c['mode'] == 'domicile' ? 1 : 0)).round();
    while (k > 0) {
      x = x.add(const Duration(days: 1));
      if (x.weekday < 6) k--;
    }
    return jourLong(x);
  }

  // ——— chargement
  // 29/12/2026 : une nouvelle commande ou un changement s'affiche tout seul (vérification toutes les 20 s, sans tout redessiner si rien n'a changé)
  Timer? _veille;
  String _sig = '';
  void veiller() => _veille ??= Timer.periodic(const Duration(seconds: 20), (_) => _verifier());
  Future<void> _verifier() async {
    if (charge || attente.isNotEmpty || !pret) return;
    final r = await Api.get('/api/production-v2/commandes');
    if (!r.ok) return;
    final s = jsonEncode(_m(r.json)['commandes']);
    if (s == _sig) return;
    try {
      await recharger();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> charger() async {
    veiller();
    charge = true;
    notifyListeners();
    try {
      await recharger();
      msg = '';
    } catch (er) {
      msg = '$er';
    }
    charge = false;
    pret = true;
    notifyListeners();
  }

  Future<void> recharger() async {
    final r = await Api.get('/api/production-v2/commandes');
    if (!r.ok) throw r.erreur;
    _sig = jsonEncode(_m(r.json)['commandes']);
    L = [for (final c in _l(_m(r.json)['commandes'])) _m(c)];
    for (final c in L) {
      if (_v(c['test'])) c['client'] = '${c['client'] ?? ''}'.replaceFirst('[FACTICE] ', '');
    }
    final s = await Api.get('/caisse/api/production-suivi');
    SV = _m(_m(s.json)['commandes']);
    final b = await Api.get('/caisse/api/bat-v2');
    BT = b.ok ? _m(_m(b.json)['bats']) : {};
    final rc = await Api.get('/api/reception/suivi');
    RC = rc.ok ? _m(_m(rc.json)['commandes']) : {};
    EXP = rc.ok ? _m(_m(rc.json)['expeditions']) : {};
    final ids = L.where((c) => !dev(c) && c['source'] != 'appli').map((c) => c['id']).toList().reversed.toList();
    final appli = L.where((c) => !dev(c) && c['source'] == 'appli').map((c) => c['id']).toList().reversed.toList();
    final atelier = L.where(dev).map((c) => c['id']).toList().reversed.toList();
    final exclus = _l(_m(r.json)['exclus']);
    if (ids.isNotEmpty || appli.isNotEmpty || atelier.isNotEmpty || exclus.isNotEmpty) {
      final n = await Api.post('/caisse/api/production-suivi-numeros', {'ids': ids, 'appli': appli, 'atelier': atelier, 'retirer': exclus});
      if (n.ok) NUM = _m(_m(n.json)['numeros']);
    }
    if (onglet.isEmpty) onglet = L.any((c) => situation(c) == 'nouveau') ? 'nouveau' : 'production';
    if (Prod.ouverte.value != null && !L.any((c) => c['id'] == Prod.ouverte.value)) Prod.ouverte.value = null;
  }

  Map? get cmdOuverte => L.cast<Map?>().firstWhere((c) => c!['id'] == Prod.ouverte.value, orElse: () => null);

  List<Map> liste() {
    final t = _sans(rech).trim();
    final r = L.where((c) => t.isNotEmpty ? _sans([numero(c), c['client'], c['email'], c['tel'], ...lignes(c).map((l) => l['nom'])].join(' ')).contains(t) : situation(c) == (onglet == 'termine' && voirSupp ? 'supprimee' : onglet)).where((c) => t.isNotEmpty || !seulSans || manqueFic(c)).where((c) => t.isNotEmpty || !seulAF || resteAF(c) > 0).toList();
    r.sort((a, b) {
      if (onglet == 'termine') return '${b['date']}'.compareTo('${a['date']}');
      final qa = quand(a), qb = quand(b);
      if (qa.isNotEmpty && qb.isNotEmpty) return qa.compareTo(qb);
      if (qa.isNotEmpty || qb.isNotEmpty) return qa.isNotEmpty ? -1 : 1;
      return '${a['date']}'.compareTo('${b['date']}');
    });
    return r;
  }

  void chercher(String v) {
    rech = v;
    notifyListeners();
  }

  int compte(String k) => L.where((c) => situation(c) == k).length;

  // ——— actions (mêmes adresses que la Gestion web)
  Future<bool> agir(String titre, Future<void> Function() fn) async {
    attente = titre;
    msg = '';
    notifyListeners();
    var ok = true;
    try {
      await fn();
      await recharger();
    } catch (er) {
      msg = '$er';
      ok = false;
    }
    attente = '';
    notifyListeners();
    return ok;
  }

  Future<Map> _post(String chemin, [Map<String, dynamic>? corps]) async {
    final r = await Api.post(chemin, corps ?? {});
    if (!r.ok) throw r.erreur;
    return _m(r.json);
  }

  Future<Map> sPost(Map c, String chemin, [Map<String, dynamic>? corps]) => _post('/caisse/api/production-suivi/${Uri.encodeComponent(cle(c))}$chemin', corps);
  Future<void> statut(Map c, String st, [String? motif]) async {
    if (dev(c)) return;
    await _post('/api/orders/${Uri.encodeComponent('${c['id']}')}/statut', {'statut': st, if (motif != null) 'motif': motif});
  }

  Map<String, dynamic> P(Map c, String? piste) => (piste == 'saison' || (piste == null && !mixte(c) && pistes(c).first == 'saison')) ? {'piste': 'saison'} : {};

  Future<void> etape(Map c, String k, {bool fait = true}) => agir('Enregistrement…', () async {
        await sPost(c, '/etape', {'etape': k, 'fait': fait});
        if (k == 'bon' && fait && flocage(c)) await _post('/caisse/api/guide-pose/${Uri.encodeComponent('${c['id']}')}');
      });

  Future<void> precedente(Map c) async {
    final S = etapes(c), i = S.indexWhere((x) => !x.ok);
    final j = (i < 0 ? S.length : i) - 1;
    if (j < 0 || S[j].cle == null) return;
    await etape(c, S[j].cle!, fait: false);
  }

  String modePrevenu(Map c) => relais(c) ? 'livraison' : parAtelier(c) ? 'livraison_atelier' : 'retrait';
  String resultatPrevenu(Map p) => _v(p['mail'])
      ? 'Client prévenu : e-mail${_v(p['appli']) ? ' et notification envoyés.' : ' envoyé (pas d’appli).'}'
      : 'E-mail non envoyé${_v(p['erreur']) ? ' (${p['erreur']})' : ''}${_v(p['appli']) ? ' · notification envoyée' : ''} : préviens-le par téléphone.';
}

// ——————————————————————————————— icônes de remise : Mondial Relay, ou le M de l'atelier
class IconeMode extends StatelessWidget {
  final String mode; // relais · livraison · retrait
  final double t;
  final bool legende;
  const IconeMode(this.mode, {super.key, this.t = 38, this.legende = true});
  @override
  Widget build(BuildContext context) {
    final ic = mode == 'relais'
        ? ClipRRect(borderRadius: BorderRadius.circular(t * 0.26), child: Image.asset('assets/logo/mondial-relay-icone.png', width: t, height: t, fit: BoxFit.cover))
        : Container(width: t, height: t, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(t * 0.26)), child: SvgPicture.asset('assets/logo/m-vert.svg', width: t * 0.68));
    if (!legende) return ic;
    return Column(mainAxisSize: MainAxisSize.min, children: [ic, const SizedBox(height: 3), Text(mode, style: texte(t < 44 ? 10.5 : 12, w: FontWeight.w800))]);
  }
}

String _modeDe(Prod p, Map c) => p.relais(c) ? 'relais' : p.parAtelier(c) ? 'livraison' : 'retrait';

// ——————————————————————————————— la page
class Production extends StatefulWidget {
  final bool large;
  const Production({super.key, required this.large});
  @override
  State<Production> createState() => _ProductionState();
}

/// Étiquette et envoi : Auto (API Sendcloud) ou Manuel (lien + n° de suivi), retenu sur l'appareil
bool _manuel = false;

class _ProductionState extends State<Production> {
  final p = Prod.e;
  final _defile = ScrollController();
  final Set<String> _coches = {};
  final _com = TextEditingController();
  final _code = TextEditingController();
  final _poids = TextEditingController();
  final Map<String, TextEditingController> _pa = {};
  final _fo = TextEditingController();
  // 29/12/2026 (maquette validée) : fournisseur choisi dans une liste (Paramètres › Fournisseurs)
  List<Map>? _fourn;
  bool _foOuvert = false, _foAutre = false;
  // 30/12/2026 (maquette validée) : remise au client choisie par l'atelier + date de retrait
  bool _remOuvert = false;
  String _remMode = '', _ptId = '', _rHeure = '';
  DateTime? _rJour;
  List<Map> _pts = const [];
  final _remAdr = TextEditingController(), _remCp = TextEditingController(), _remTel = TextEditingController();
  (String, Uint8List)? _batFic;
  final Set<String> _mrKo = {}, _scOn = {};
  final _lien = TextEditingController();
  final _numSc = TextEditingController();
  String? _vu;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((x) { if (mounted && (x.getBool('envoiManuel') ?? false) != _manuel) setState(() => _manuel = x.getBool('envoiManuel') ?? false); });
    p.addListener(_maj);
    Prod.ouverte.addListener(_maj);
    Prod.suppr = (c) => _supprimer(c);
    if (!p.pret && !p.charge) WidgetsBinding.instance.addPostFrameCallback((_) { if (!p.pret && !p.charge) p.charger(); });   // Production = page de départ (Gestion 2027) : chargement après la première image
  }

  @override
  void dispose() {
    p.removeListener(_maj);
    Prod.ouverte.removeListener(_maj);
    for (final c in [_defile, _com, _code, _poids, _fo, _lien, _numSc, _remAdr, _remCp, _remTel, ..._pa.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _maj() {
    if (!mounted) return;
    final c = p.cmdOuverte;
    final cle = c == null ? null : '${c['id']}:${p.courante(c)}';
    if (cle != _vu) {
      _vu = cle;
      _batFic = null;
      _com.clear();
      _code.clear();
      _poids.clear();
      _fo.clear();
      _foOuvert = false;
      _foAutre = false;
      _remOuvert = false;
      _remMode = '';
      _ptId = '';
      _rHeure = '';
      _rJour = null;
      _pts = const [];
      _remAdr.clear();
      _remCp.clear();
      _remTel.clear();
      _pa.clear();
      _lien.clear();
      _numSc.clear();
      if (_defile.hasClients) _defile.jumpTo(0);
    }
    setState(() {});
  }

  void _rafr(VoidCallback f) => setState(f);

  void _ouvrir(Map c) {
    p.msg = '';
    Prod.ouverte.value = '${c['id']}';
  }

  void _fermer() {
    p.msg = '';
    Prod.ouverte.value = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = p.cmdOuverte;
    if (widget.large) return c == null ? _listeGrand() : _commandeGrand(c);
    return c == null ? _listeTel() : _commandeTel(c);
  }

  // ——————————————————— liste
  static const _ong = [('nouveau', 'Nouvelles'), ('production', 'En production'), ('retrait', 'Prêtes à retirer'), ('livraison', 'En livraison'), ('termine', 'Terminées'), ('valider', 'À valider'), ('bat', 'BAT')];

  Widget _onglets(bool large) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final o in _ong) ...[
            _Onglet(o.$2, n: o.$1 == 'termine' || o.$1 == 'bat' || o.$1 == 'valider' ? 0 : p.compte(o.$1), on: p.rech.isEmpty && p.onglet == o.$1, petit: !large, onTap: () {
              setState(() {
                p.onglet = o.$1;
                p.rech = '';
                p.voirSupp = false;
              });
            }),
            const SizedBox(width: 6),
          ],
        ]),
      );

  List<Map> get _attendent => p.L.where((c) => p.RC[c['id']] != null && !const ['termine', 'supprimee'].contains(p.situation(c)) && !const ['annulee', 'livree', 'retiree'].contains(c['statut']) && const ['a_choisir', 'demandee'].contains(_m(p.RC[c['id']])['etat'])).toList();

  Widget _bandeaux(bool large) {
    final att = _attendent;
    final enProd = p.rech.isEmpty && const ['nouveau', 'production'].contains(p.onglet);
    final nSans = enProd ? p.L.where((c) => p.situation(c) == p.onglet && p.manqueFic(c)).length : 0;
    final nAF = enProd ? p.L.where((c) => p.situation(c) == p.onglet && p.resteAF(c) > 0).length : 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _bandeauTests(large),
      if (p.onglet == 'termine' && p.rech.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(spacing: 8, children: [
            _Puce('Terminées', on: !p.voirSupp, rond: true, onTap: () => setState(() => p.voirSupp = false)),
            _Puce('Supprimées${p.compte('supprimee') > 0 ? ' · ${p.compte('supprimee')}' : ''}', on: p.voirSupp, rond: true, onTap: () => setState(() => p.voirSupp = true)),
          ]),
        ),
      if (p.onglet == 'production' && p.rech.isEmpty && att.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _CadreFort(
            child: Row(children: [
              const Icon(Icons.location_on_outlined, size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${att.length} commande${att.length > 1 ? 's attendent' : ' attend'} le choix du client', style: titre(large ? 16 : 15)),
                  Text('retrait, livraison par l’atelier ou point relais · demande envoyée dans l’appli ou par mail', style: texte(12.5, c: kG)),
                ]),
              ),
              const SizedBox(width: 10),
              _BoutonB('Voir', () => _feuilleChoix(att), haut: 38),
            ]),
          ),
        ),
      if (nSans > 0 || p.seulSans) _filtre('${nSans > 0 ? '$nSans commande${nSans > 1 ? 's' : ''} sans fichier' : 'Plus aucune commande sans fichier'}', p.seulSans, const Color(0xFFFDE7E5), const Color(0xFFB3261E), () => setState(() => p.seulSans = !p.seulSans)),
      if (nAF > 0 || p.seulAF) _filtre(nAF > 0 ? 'À faire par l’atelier · $nAF commande${nAF > 1 ? 's' : ''}' : 'Plus rien à faire par l’atelier', p.seulAF, const Color(0xFFFFFBEB), const Color(0xFF92400E), () => setState(() => p.seulAF = !p.seulAF)),
    ]);
  }

  Widget _filtre(String t, bool on, Color fond, Color c, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          decoration: BoxDecoration(color: fond, border: Border.all(color: c.withValues(alpha: .4), width: 1.5), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Expanded(child: Text(t, style: titre(15, c: c))),
            TextButton(onPressed: onTap, child: Text(on ? 'Tout voir' : 'Voir seulement celles-ci', style: texte(13, c: c, w: FontWeight.w800))),
          ]),
        ),
      );

  Widget _grilleCartes(bool large) {
    if (p.onglet == 'bat' && p.rech.isEmpty) return _listeBat(large);
    if (p.onglet == 'valider' && p.rech.isEmpty) return const _LAValider();
    final L = p.liste();
    if (L.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Center(child: Text(p.charge && !p.pret ? 'Chargement…' : p.rech.isNotEmpty ? 'Aucune commande pour « ${p.rech} ».' : p.onglet == 'termine' && p.voirSupp ? 'Aucune commande supprimée.' : 'Aucune commande dans « ${_sit[p.onglet] ?? ''} ».', style: texte(14, c: kG))),
      );
    }
    if (!large) return Column(children: [for (final c in L) Padding(padding: const EdgeInsets.only(bottom: 10), child: _CarteCommande(p, c, onTap: () => _ouvrir(c), onSupprimer: () => _supprimerTest(c)))]);
    return LayoutBuilder(builder: (_, k) {
      final n = k.maxWidth > 1000 ? 3 : 2, w = (k.maxWidth - 12 * (n - 1)) / n;
      return Wrap(spacing: 12, runSpacing: 12, children: [for (final c in L) SizedBox(width: w, child: _CarteCommande(p, c, onTap: () => _ouvrir(c), onSupprimer: () => _supprimerTest(c)))]);
    });
  }

  Widget _listeGrand() => Column(children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: _onglets(true),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: p.charger,
            child: ListView(controller: _defile, padding: const EdgeInsets.fromLTRB(24, 16, 24, 100), children: [
              if (p.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(p.msg, style: texte(14, c: _rouge, w: FontWeight.w700))),
              _bandeaux(true),
              _grilleCartes(true),
            ]),
          ),
        ),
        Container(
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Row(children: [
            Expanded(child: Text('Triées par date de retrait : la plus urgente en premier. Touche une commande pour la suivre étape par étape.', style: texte(12.5, c: kG, w: FontWeight.w600))),
            const SizedBox(width: 12),
            _BoutonN('Scanner un bon de commande', Icons.qr_code_2_rounded, () => scannerCommande(context)),
          ]),
        ),
      ]);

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
              const TraitVert(h: 22),
              const SizedBox(width: 10),
              Expanded(child: Text('Production', style: titre(19))),
              ValueListenableBuilder<int>(valueListenable: Cloche.nonLues, builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, () => ouvrirClocheTel(context), taille: 36, badge: n, aide: 'Notifications')),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _Recherche('Commande, client…', p.rech, (v) => setState(() => p.rech = v))),
              const SizedBox(width: 8),
              BoutonRond(Icons.qr_code_scanner_rounded, () => scannerCommande(context), aide: 'Scanner'),
            ]),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: p.charger,
            child: ListView(controller: _defile, padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
              _onglets(false),
              const SizedBox(height: 10),
              if (p.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.msg, style: texte(14, c: _rouge, w: FontWeight.w700))),
              _bandeaux(false),
              _grilleCartes(false),
            ]),
          ),
        ),
      ]),
    );
  }

  void _feuilleChoix(List<Map> att) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (s) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Le choix du client', style: titre(20)),
              Text('Retrait, livraison par l’atelier ou point relais, sans surcoût.', style: texte(13, c: kG)),
              const SizedBox(height: 10),
              for (final c in att)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _Carte(
                    pad: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${p.numero(c)} · ${c['client'] ?? ''}', style: titre(15)),
                          Text(_m(p.RC[c['id']])['etat'] == 'demandee' ? 'Demande envoyée le ${_jjmm(_m(p.RC[c['id']])['le'])}' : 'Pas encore demandé', style: texte(12.5, c: kG)),
                        ]),
                      ),
                      _BoutonB(_m(p.RC[c['id']])['etat'] == 'demandee' ? 'Relancer' : 'Demander', () async {
                        Navigator.pop(s);
                        await p.agir('Envoi de la demande…', () async {
                          final j = await p._post('/api/reception/${Uri.encodeComponent('${c['id']}')}/demander');
                          final e = _m(j['envoi']);
                          p.msg = _v(e['mail']) || _v(e['appli']) ? '' : '${c['client']} n’a ni e-mail ni appli : appelle-le pour lui demander.';
                        });
                        if (mounted && p.msg.isEmpty) message(context, 'Demande envoyée à ${c['client']}.');
                      }, haut: 40),
                    ]),
                  ),
                ),
              const SizedBox(height: 6),
              _BoutonV('Demander à tous ceux qui n’ont pas choisi', () async {
                Navigator.pop(s);
                await p.agir('Envoi des demandes…', () => p._post('/api/reception/demander-tout'));
                if (mounted && p.msg.isEmpty) message(context, 'Demandes envoyées.');
              }, plein: true),
            ]),
          ),
        ),
      );

  Widget _listeBat(bool large) {
    final R = <(Map, Map)>[];
    for (final c in p.L) {
      for (final v in p.batV(c)) {
        if (v['statut'] != 'remplace') R.add((c, v));
      }
    }
    R.sort((a, b) => '${b.$2['envoye']}'.compareTo('${a.$2['envoye']}'));
    if (R.isEmpty) return Padding(padding: const EdgeInsets.all(30), child: Center(child: Text('Aucun BAT envoyé pour le moment.', style: texte(14, c: kG))));
    return Column(children: [
      for (final (c, v) in R)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _Carte(
            child: Wrap(spacing: 14, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SizedBox(width: large ? 260 : double.infinity, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${p.numero(c)} · ${c['client'] ?? ''}', style: titre(15)), Text('BAT n° ${v['num'] ?? v['n']} · envoyé le ${_jjmm(v['envoye'])}', style: texte(12.5, c: kG))])),
              _Statut(v['statut'] == 'accepte' ? 'Accepté le ${_jjmm(_m(v['reponse'])['le'])}${_v(v['signe']) ? ' · signé' : ''}' : v['statut'] == 'refuse' ? 'Refusé${_v(_m(v['reponse'])['texte']) ? ' : « ${_m(v['reponse'])['texte']} »' : ''}' : 'En attente du client', v['statut'] == 'accepte' ? 'ok' : v['statut'] == 'refuse' ? 'ko' : ''),
              if (_v(v['fichier'])) _BoutonB('Voir le BAT', () => _voir('/caisse/api/bat-v2/${Uri.encodeComponent('${c['id']}')}/${v['n']}/fichier', 'BAT-${p.numero(c)}'), haut: 38, ic: Icons.visibility_outlined),
              if (_v(v['signe'])) _BoutonB('Certificat', () => Api.ouvrirPdf('/caisse/api/bat-v2/${Uri.encodeComponent('${c['id']}')}/${v['n']}/signe', 'certificat-${p.numero(c)}'), haut: 38, ic: Icons.download_rounded),
            ]),
          ),
        ),
    ]);
  }

  // 2.2-K : imprimer le fichier d'une ligne (PDF : directement ; photo : par la visionneuse)
  Future<void> _imprimerF(Map f) async {
    final nom = '${f['nom'] ?? 'fichier'}';
    if (!RegExp(r'\.pdf$', caseSensitive: false).hasMatch(nom) && '${f['mimetype']}' != 'application/pdf') return _voir('${f['url']}', nom);
    final b = await Api.octets('${f['url']}');
    if (b == null) {
      if (mounted) message(context, 'Fichier introuvable sur le serveur.');
      return;
    }
    await Printing.layoutPdf(name: nom, onLayout: (_) async => b);
  }

  Future<void> _voir(String url, String nom) async {
    final b = await Api.octets(url);
    if (b == null) {
      if (mounted) message(context, 'Fichier introuvable sur le serveur.');
      return;
    }
    final err = await Api.ouvrirOctets(b, nom.contains('.') ? nom : '$nom.${_ext(b)}');
    if (err != null && mounted) message(context, err);
  }

  String _ext(Uint8List b) => b.length > 4 && b[0] == 0x25 ? 'pdf' : b.length > 2 && b[0] == 0xFF ? 'jpg' : 'png';

  // ——————————————————— une commande, étape par étape
  Widget _frise(Map c) {
    final S = p.frise(c), i = p.courante(c, S), t = p.fini(c);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var k = 0; k < S.length; k++) ...[
          if (k > 0) Expanded(child: Container(height: 3, margin: const EdgeInsets.fromLTRB(4, 12, 4, 0), decoration: BoxDecoration(color: S[k].ok || k <= i ? kV : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(3)))),
          Column(children: [
            _Rond(k + 1, fait: S[k].ok, on: k == i && !t),
            const SizedBox(height: 4),
            Text(S[k].t, style: texte(11, c: S[k].ok ? kVt : k == i && !t ? kN : kG2, w: k == i ? FontWeight.w800 : FontWeight.w700)),
          ]),
        ],
      ]),
    );
  }

  Widget _commandeGrand(Map c) {
    final S = p.frise(c), i = p.courante(c, S);
    return Column(children: [
      _frise(c),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: SingleChildScrollView(controller: _defile, padding: const EdgeInsets.only(bottom: 90), child: _corps(c, true))),
            const SizedBox(width: 18),
            SizedBox(width: 286, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 150), child: _Resume(p, c))),
          ]),
        ),
      ),
      Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(children: [
          if (_peutRevenir(c)) _BoutonB(S[i - 1].t, () => p.precedente(c), retour: true),
          const SizedBox(width: 12),
          Expanded(child: Text(_aide(c, S[i]), textAlign: TextAlign.right, style: texte(12.5, c: kG, w: FontWeight.w600))),
          ..._actions(c, S[i], true),
        ]),
      ),
    ]);
  }

  Widget _commandeTel(Map c) {
    final haut = MediaQuery.of(context).padding.top;
    final S = p.frise(c), i = p.courante(c, S), m = _modeDe(p, c);
    final court = {'Bon de commande': 'Bon de commande', 'Prévenir le client': 'Prévenir', 'Étiquette et envoi': 'Étiquette', 'Suivi de livraison': 'Suivi', 'Production par ligne': 'Production', 'Livraison par l’atelier': 'Livraison'};
    String cn(String t) => court[t] ?? t;
    final acts = _actions(c, S[i], false);
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(14, haut + 6, 14, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              BoutonRond(Icons.chevron_left_rounded, _fermer, taille: 36, aide: 'Commandes'),
              const SizedBox(width: 10),
              Expanded(child: Text(p.numero(c), style: titre(19), overflow: TextOverflow.ellipsis)),
              _Plus(p, c, onRevenir: _peutRevenir(c) ? () => p.precedente(c) : null, onSupprimer: p.supprimee(c) ? null : () => _supprimer(c)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Flexible(child: Text('${c['client'] ?? ''}', style: texte(12.5, w: FontWeight.w800), overflow: TextOverflow.ellipsis)),
              Text(' · ', style: texte(12.5, c: kG)),
              IconeMode(m, t: 16, legende: false),
              const SizedBox(width: 4),
              Flexible(child: Text(_modeCourt(c), style: texte(12.5, c: kG, w: FontWeight.w600), overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text.rich(TextSpan(children: [const TextSpan(text: 'Étape '), TextSpan(text: '${i + 1} sur ${S.length}', style: texte(12, w: FontWeight.w800)), TextSpan(text: ' · ${cn(S[i].t)}')]), style: texte(12, c: kG, w: FontWeight.w700))),
              if (i < S.length - 1) Text('Ensuite : ${cn(S[i + 1].t).toLowerCase()}', style: texte(12, c: kG, w: FontWeight.w700)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              for (var k = 0; k < S.length; k++) ...[
                if (k > 0) const SizedBox(width: 4),
                Expanded(child: Container(height: 5, decoration: BoxDecoration(color: S[k].ok && k != i ? kV : k == i ? kN : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(9)))),
              ],
            ]),
          ]),
        ),
        Expanded(child: RefreshIndicator(onRefresh: p.charger, child: SingleChildScrollView(controller: _defile, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), child: _corps(c, false)))),
        if (acts.isNotEmpty || _peutRevenir(c))
          Container(
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
            padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
            child: Row(children: [
              if (_peutRevenir(c)) ...[SizedBox(width: 52, child: _BoutonB('', () => p.precedente(c), retour: true, haut: 50)), const SizedBox(width: 10)],
              for (final (k, a) in acts.where((w) => w is! SizedBox).indexed) ...[if (k > 0) const SizedBox(width: 8), Expanded(child: a is _BoutonV ? _BoutonV(a.t, a.onTap, ic: a.ic, plein: true, haut: 50, occupe: a.occupe) : a)],
            ]),
          ),
      ]),
    );
  }

  String _modeCourt(Map c) {
    if (p.relais(c)) {
      final pt = _m(_m(p.EXP[c['id']])['point']);
      return _v(pt['nom']) ? 'Point relais ${pt['nom']}' : 'Point relais à choisir';
    }
    if (p.parAtelier(c)) return 'Livraison par l’atelier';
    final r = p.retraitTxt(c);
    return r.isEmpty ? 'Retrait à l’atelier' : 'Retrait $r';
  }

  bool _peutRevenir(Map c) {
    if (p.fini(c) || (p.mixte(c) && _v(p.E(c)['bon']))) return false;
    final S = p.etapes(c), i = S.indexWhere((x) => !x.ok);
    final j = (i < 0 ? S.length : i) - 1;
    return j >= 0 && S[j].cle != null;
  }

  String _aide(Map c, _Pas st) => p.supprimee(c)
      ? 'Commande supprimée : restaure-la pour la reprendre.'
      : p.test(c) && const ['bat', 'prevenir', 'envoi', 'fichiers'].contains(st.id)
          ? 'Commande test : le client n’est pas prévenu.'
          : st.id == 'envoi' && _modeSc(c)
              ? 'Le lien de suivi part au client (mail + appli + site).'
              : st.id == 'envoi' && _scA4(c)
                  ? 'Le lien de suivi part au client (mail + appli + site).'
              : st.id == 'envoi' && _mrEnPanne(c)
                  ? 'L’étiquette n’a pas pu être créée.'
                  : _aideEtape(c, st);

  String _aideEtape(Map c, _Pas st) => switch (st.id) {
        'bon' => 'La commande passe en production : le client le voit sur le site et l’appli.',
        'fichiers' => 'Le client voit « Fichiers vérifiés » sur le site et l’appli.',
        'bat' => 'Le client reçoit le BAT dans l’appli et par mail.',
        'impression' => 'Coche chaque ligne imprimée.',
        'finition' => 'Fais chaque finition, puis coche-la.',
        'prevenir' => 'Mail et notification au client (horaires du Paramétrage).',
        'envoi' => 'Le n° de suivi part au client (mail + appli).',
        'livraison' => 'La livraison est aussi constatée par Mondial Relay.',
        'remise' => p.parAtelier(c) ? 'Code, QR code ou photo de la boîte aux lettres.' : 'Code du client ou QR code de son appli.',
        'lignes' => '« Prévenir le client » s’ouvre quand toutes les lignes sont prêtes.',
        'archive' => 'Commande terminée.',
        _ => 'Le client suit l’avancement sur le site et l’appli.',
      };

  // ——— boutons de l'étape (barre du bas)
  List<Widget> _actions(Map c, _Pas st, bool large) {
    final o = p.attente.isNotEmpty;
    Widget v(String t, VoidCallback? f, [IconData? ic]) => _BoutonV(t, f, ic: ic, occupe: o);
    final g = large ? const SizedBox(width: 12) : const SizedBox(width: 10);
    if (p.supprimee(c)) return [g, v('Restaurer la commande', () => _restaurer(c), Icons.restore_rounded)];
    if (st.id == 'envoi' && _modeSc(c)) {
      final et = p.sv(c)['etiquette'] != null;
      return [if (et) ...[g, _BoutonB(large ? 'Réimprimer' : '', () => Api.ouvrirPdf('/caisse/api/production-suivi/${Uri.encodeComponent(p.cle(c))}/etiquette', 'etiquette-${p.numero(c)}'), ic: Icons.download_rounded, haut: large ? 48 : 50)], g, v('Colis déposé →', _lienSc().isEmpty ? null : () => _colisSc(c))];
    }
    if (st.id == 'envoi' && _mrEnPanne(c)) return [g, _BoutonB('Réessayer', () => _etiquetteMr(c), ic: Icons.local_offer_outlined, haut: large ? 48 : 50), g, v(large ? 'Faire avec Sendcloud' : 'Sendcloud', () => _ouvrirSendcloud(c))];
    return switch (st.id) {
      'bon' => [g, v('Valider le bon de commande →', () => p.etape(c, 'bon'))],
      'fichiers' => [g, v('Fichiers validés →', () => p.etape(c, st.cle ?? 'fichiers'))],
      'bat' => p.batAccepte(c) ? [g, v('Étape suivante →', () => p.etape(c, 'bat'))] : [g, v('Envoyer le BAT', () => _envoyerBat(c), Icons.send_outlined)],
      'impression' => [g, v('Impression terminée →', () => p.etape(c, 'impression'))],
      'finition' => [g, v('Finition terminée →', () => p.etape(c, 'finition'))],
      'choix' => [g, v('Enregistrer la commande fournisseur', () => _fournisseur(c, st.p))],
      'commande' => [g, v('Commande passée →', () => p.agir('Enregistrement…', () => p.sPost(c, '/avancement', {'etape': 'commandee', ...p.P(c, st.p)})))],
      'suivi' => [g, v('Reçue à l’atelier →', () => _recue(c, st.p))],
      'preparation' => [g, v('Commande préparée →', () => p.etape(c, 'preparation'))],
      'prevenir' => [g, v('Prévenir le client', () => _prevenir(c), Icons.notifications_active_outlined)],
      'envoi' => [
          if (large && _v(_m(p.sv(c)['mr'])['numero'])) ...[g, _BoutonB('Réimprimer', () => Api.ouvrirPdf('/caisse/api/production-suivi/${Uri.encodeComponent(p.cle(c))}/etiquette', 'etiquette-${p.numero(c)}'), ic: Icons.download_rounded)],
          g,
          _v(_m(p.sv(c)['mr'])['numero'])
              ? v(_v(_m(p.sv(c)['mr'])['clientPrevenuLe']) ? 'Étape suivante →' : _scA4(c) ? 'Colis déposé →' : 'Envoyer le suivi au client', () => _suiviClient(c))
              : v('Créer l’étiquette', () => _etiquetteMr(c), Icons.local_offer_outlined),
        ],
      'livraison' => p.sv(c)['colis'] == null ? [g, v('Colis déposé →', () => _colis(c))] : [if (large) ...[g, _BoutonB('Actualiser le suivi', () => p.agir('Vérification chez Mondial Relay…', () => p._post('/caisse/api/production-suivi/verifier')))], g, v('Marquer livrée', () => _livree(c))],
      'remise' => [g, v(p.parAtelier(c) ? 'Livré au client' : 'Remis au client', () => _remise(c), Icons.check_rounded)],
      'archive' => [g, _BoutonB('Rouvrir la commande', () => p.agir('Réouverture…', () async {
                await p.sPost(c, '/rouvrir');
                await p.statut(c, 'en_cours', 'Commande rouverte');
              }))],
      _ => const [],
    };
  }

  // ——— contenu de l'étape
  Widget _corps(Map c, bool large) {
    final S = p.frise(c), i = p.courante(c, S), st = S[i];
    final (t, d) = _titre(c, st);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (p.test(c) && !p.supprimee(c)) _bandeauTest(c, large),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Text(t, style: titre(large ? 22 : 20))),
        if (large) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)), child: Text('Étape ${i + 1} sur ${S.length}', style: texte(11.5, c: kG, w: FontWeight.w800))),
      ]),
      if (d.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(d, style: texte(13.5, c: kG))),
      const SizedBox(height: 12),
      if (p.supprimee(c)) _bandeauSupprimee(c),
      if (p.attente.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: 10), Text(p.attente, style: texte(13.5, w: FontWeight.w700))])),
      if (p.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.msg, style: texte(14, c: _rouge, w: FontWeight.w700))),
      ..._contenu(c, st, large),
      if (_v(c['aFaire']) && const ['bon', 'fichiers', 'bat', 'impression', 'finition', 'preparation', 'prevenir', 'lignes'].contains(st.id)) ...[const SizedBox(height: 12), _aFaire(c)],
    ]);
  }

  (String, String) _titre(Map c, _Pas st) => switch (st.id) {
        'bon' => ('Bon de commande', 'Vérifie le client, les lignes et le mode de retrait ou de livraison.'),
        'fichiers' => ('Validation des fichiers', p.fichiers(c).isEmpty ? 'Aucun fichier avec cette commande. Ajoute-les ici : reçus par mail, sur clé USB ou dans le chat.' : 'Vérifie-les (convertis ou rogne si besoin) puis valide. Tu peux en ajouter : reçus par mail, sur clé USB ou dans le chat.'),
        'bat' => (p.mixte(c) ? 'BAT (bon à tirer)' : 'BAT d’ensemble', p.mixte(c) ? 'La commande reste bloquée tant que le client n’a pas accepté le BAT.' : 'Un seul BAT pour toutes les lignes. La commande attend que le client l’accepte.'),
        'impression' => ('Impression à l’atelier', ''),
        'finition' => ('Finition', 'Fais la finition de chaque document, puis coche-le.'),
        'choix' => ('Choix du fournisseur', 'Le fournisseur et le prix d’achat viennent de la fiche du produit : corrige-les ici si besoin.'),
        'commande' => ('Commande fournisseur', 'Passe la commande chez ${_m(p.sv(c)[st.p == 'saison' ? 'fournisseurSaison' : 'fournisseur'])['nom'] ?? 'le fournisseur'}.'),
        'suivi' => ('Suivi fournisseur', 'Le client voit l’avancement dans son espace (sans le nom du fournisseur).'),
        'preparation' => ('Préparation de commande', 'Rassemble les articles et emballe-les.'),
        'lignes' => ('Production par ligne', 'Chaque ligne avance à son rythme.'),
        'prevenir' => ('Prévenir le client', 'Le message suit le mode de remise : ${p.remiseTxt(c).toLowerCase()}.'),
        'envoi' => ('Étiquette et envoi', _modeSc(c) ? (_manuel ? 'Envoi manuel : colle le lien de suivi ou tape le n° de suivi, la Gestion suit le colis toute seule.' : 'L’étiquette est faite sur Sendcloud : dépose-la ici et colle le lien de suivi.') : 'Pèse le colis, édite l’étiquette Mondial Relay (A6), puis le suivi part au client.'),
        'livraison' => ('Suivi de livraison', ''),
        'remise' => (p.parAtelier(c) ? 'Livraison par l’atelier' : 'Remise au client', ''),
        _ => ('Commande archivée', _v(p.sv(c)['termine']) ? 'Terminée le ${_jjmm(_m(p.sv(c)['termine'])['le'])}.' : 'Commande terminée.'),
      };

  List<Widget> _contenu(Map c, _Pas st, bool large) {
    final s = p.sv(c);
    switch (st.id) {
      case 'bon':
        return [_tableLignes(c), const SizedBox(height: 10), Wrap(spacing: 10, runSpacing: 8, children: [_BoutonB('Bon de commande en PDF', () => _bonPdf(c), ic: Icons.description_outlined, haut: 42)])];
      case 'fichiers':
        return [_ajoutFichiers(c, large), for (final f in p.fichiers(c)) Padding(padding: const EdgeInsets.only(top: 10), child: _Fichier(f, onTap: () => _voir('${f['url']}', '${f['nom'] ?? 'fichier'}'), onX: _v(f['atelier']) && _v(f['id']) ? () => _retirerFichier(c, f) : null)), const SizedBox(height: 10), const _Info('Le client est prévenu quand tu valides : il le voit en temps réel sur le site et l’appli.')];
      case 'bat':
        return _bat(c, large);
      case 'impression':
        final F = p.fichiers(c);
        final L = p.mixte(c) ? p.lignesDe(c, 'atelier') : p.lignes(c);
        // 2.2-K : chaque ligne avec son fichier, son aperçu et ses caractéristiques
        List<Map> fDe(int k) {
          final ids = [for (final x in _l(L[k]['fichiers'])) '$x'];
          final r = ids.isEmpty ? <Map>[] : F.where((f) => ids.contains('${f['id']}')).toList();
          if (r.isNotEmpty) return r;
          return F.where((f) => (_v(f['pour']) && '${f['pour']}' == '${L[k]['nom']}') || L.length == 1).toList();
        }
        final faites = [for (var k = 0; k < L.length; k++) if (_coches.contains('${c['id']}:$k')) k].length;
        return [
          if (L.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _Carte(
                pad: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  Text('$faites / ${L.length} imprimée${faites > 1 ? 's' : ''}', style: titre(15)),
                  const SizedBox(width: 16),
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: L.isEmpty ? 0 : faites / L.length, minHeight: 10, backgroundColor: const Color(0xFFEEF1EB), color: kV))),
                  if (F.isNotEmpty) ...[
                    const SizedBox(width: 14),
                    // les fichiers s'ouvrent l'un après l'autre (fermer la visionneuse ouvre le suivant)
                    _BoutonB('Tout ouvrir', () async {
                      final vus = <String>{};
                      for (var k = 0; k < L.length; k++) {
                        for (final f in fDe(k).take(1)) {
                          if (!vus.add('${f['url']}') || !mounted) continue;
                          await _voir('${f['url']}', '${f['nom'] ?? 'fichier'}');
                        }
                      }
                    }, haut: 38, ic: Icons.grid_view_rounded),
                  ],
                ]),
              ),
            ),
          for (var k = 0; k < L.length; k++)
            if (_familles[L[k]['famille']] == 'Impression' || L[k]['famille'] == 'document' || fDe(k).isNotEmpty && L[k]['fabrication'] == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _LigneImp(
                  l: L[k],
                  fichiers: fDe(k),
                  tag: _familles[L[k]['famille']] ?? 'Atelier',
                  large: large,
                  on: _coches.contains('${c['id']}:$k'),
                  onTap: () => setState(() => _coches.contains('${c['id']}:$k') ? _coches.remove('${c['id']}:$k') : _coches.add('${c['id']}:$k')),
                  ouvrir: (f) => _voir('${f['url']}', '${f['nom'] ?? 'fichier'}'),
                  imprimer: (f) => _imprimerF(f),
                ),
              )
            else
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Coche(
                '${L[k]['nom'] ?? ''}${(L[k]['qte'] ?? 1) != 1 ? ' × ${L[k]['qte']}' : ''}',
                [
                  for (final f in F)
                    if (_v(f['pour']) && '${f['pour']}' == '${L[k]['nom']}' || L.length == 1) [f['nom'], f['format'] != null ? '${f['format']}'.toUpperCase() : null, f['papier'], _v(f['qte']) ? '${f['qte']} ex.' : null, _v(f['bord']) ? 'bord ${f['bord']}' : null].where((x) => x != null && '$x'.isNotEmpty).join(' · '),
                  if (L[k]['fabrication'] != null) '${_m(L[k]['fabrication'])['pieces']} pièces · ${_m(L[k]['fabrication'])['feuilles']} feuille(s) ${_m(L[k]['fabrication'])['format'] ?? ''}',
                ].where((x) => x.isNotEmpty).join('\n'),
                _familles[L[k]['famille']] ?? 'Atelier',
                on: _coches.contains('${c['id']}:$k'),
                onTap: () => setState(() => _coches.contains('${c['id']}:$k') ? _coches.remove('${c['id']}:$k') : _coches.add('${c['id']}:$k')),
              ),
            ),
          if (L.isEmpty) Text('Aucune ligne : voir le bon de commande.', style: texte(14, c: kG)),
        ];
      case 'finition':
        // Maquette 2.2-N : seulement les documents à finir, la finition demandée en pastille, une case par document
        final FF = p.aFinir(c);
        final ff = [for (var k = 0; k < FF.length; k++) if (_coches.contains('${c['id']}:fin:$k')) k].length;
        return [
          if (FF.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _Carte(
                pad: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  Text('$ff / ${FF.length} finition${FF.length > 1 ? 's' : ''} faite${ff > 1 ? 's' : ''}', style: titre(15)),
                  const SizedBox(width: 16),
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: ff / FF.length, minHeight: 10, backgroundColor: const Color(0xFFEEF1EB), color: kV))),
                ]),
              ),
            ),
          for (var k = 0; k < FF.length; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _LigneFin(
                x: FF[k],
                on: _coches.contains('${c['id']}:fin:$k'),
                onTap: () => setState(() => _coches.contains('${c['id']}:fin:$k') ? _coches.remove('${c['id']}:fin:$k') : _coches.add('${c['id']}:fin:$k')),
                ouvrir: (f) => _voir('${f['url']}', '${f['nom'] ?? 'fichier'}'),
              ),
            ),
          if (FF.isEmpty) _tableLignes(c),
        ];
      case 'choix':
        return _choixFournisseur(c, st.p);
      case 'commande':
        final f = _m(s[st.p == 'saison' ? 'fournisseurSaison' : 'fournisseur']);
        return [_tableLignes(c, piste: st.p), if (_v(f['numeros'])) Padding(padding: const EdgeInsets.only(top: 10), child: _Info('N° ${_m(f['numeros']).values.join(', ')}'))];
      case 'suivi':
        final f = _m(s[st.p == 'saison' ? 'fournisseurSaison' : 'fournisseur']);
        const lib = {'a_commander': 'à commander', 'commandee': 'commandée', 'production': 'en production', 'livraison': 'en livraison'};
        return [
          _Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Chez ${f['nom'] ?? 'le fournisseur'}', style: titre(16)), Text('Actuellement : ${lib[f['etape']] ?? '—'}', style: texte(13.5, c: kG)), Text('${p.dom(c) ? 'Livraison' : 'Retrait'} estimé : ${p.estimee(c)}', style: texte(13.5, c: kVt, w: FontWeight.w700))])),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _Puce('En production', on: f['etape'] == 'production', onTap: () => p.agir('Enregistrement…', () => p.sPost(c, '/avancement', {'etape': 'production', ...p.P(c, st.p)}))),
            _Puce('En livraison', on: f['etape'] == 'livraison', onTap: () => p.agir('Enregistrement…', () => p.sPost(c, '/avancement', {'etape': 'livraison', ...p.P(c, st.p)}))),
          ]),
          const SizedBox(height: 14),
          _remiseClient(c),
          if (!p.dom(c)) ...[const SizedBox(height: 12), _dateRetrait(c)],
        ];
      case 'preparation':
        return [
          _tableLignes(c, piste: 'saison'),
          if (!p.mixte(c)) ...[const SizedBox(height: 10), Align(alignment: Alignment.centerLeft, child: _BoutonB('Je commande chez un fournisseur', () => p.agir('Enregistrement…', () => p.sPost(c, '/saison', {'mode': 'commander'})), haut: 42))],
        ];
      case 'lignes':
        return [for (final pi in p.pistes(c)) Padding(padding: const EdgeInsets.only(bottom: 12), child: _piste(c, pi, large))];
      case 'prevenir':
        final msgPret = 'Bonjour, votre commande ${p.numero(c)}${p.relais(c) ? ' est prête : nous préparons son expédition via Mondial Relay.' : p.parAtelier(c) ? ' est prête : l’atelier vous la livre dans la journée.' : ' est prête à l’atelier.'}';
        return [
          _blocMode(c),
          ..._lignesG27(c),
          const SizedBox(height: 10),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(14)), child: Text(msgPret, style: texte(14))),
          const SizedBox(height: 8),
          Text('Ensuite : ${p.relais(c) ? 'étiquette, envoi et suivi → Archivé' : p.parAtelier(c) ? 'livraison avec code, QR code ou photo de la boîte aux lettres → Archivé' : 'remise avec le code ou le QR code → Archivé'}', style: texte(12, c: kG, w: FontWeight.w700)),
          if (!_v(c['email'])) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Pas d’adresse e-mail : préviens-le par téléphone.', style: texte(12.5, c: _rouge, w: FontWeight.w700))),
        ];
      case 'envoi':
        if (_modeSc(c)) return _envoiSendcloud(c, large);
        if (_scA4(c)) return _envoiA4(c, large);
        final X = _m(p.EXP[c['id']]), mr = _m(s['mr']);
        if (_poids.text.isEmpty && _v(X['poidsPese'])) _poids.text = '${X['poidsPese']}'.replaceAll('.', ',');
        return [
          _blocMode(c),
          ..._lignesG27(c),
          const SizedBox(height: 10),
          if (!_v(mr['numero'])) ...[_choixEnvoi(c), const SizedBox(height: 12)],
          Row(children: [
            Expanded(child: _Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Poids estimé', style: texte(12, c: kG, w: FontWeight.w600)), const SizedBox(height: 4), Text(_kg(X['poidsKg']), style: titre(24, w: FontWeight.w900))]))),
            const SizedBox(width: 12),
            Expanded(
              child: _Carte(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Poids pesé', style: texte(12, c: kG, w: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Row(children: [
                    SizedBox(
                      width: 96,
                      child: TextField(
                        controller: _poids,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: titre(22),
                        onSubmitted: (v) => _pese(c, v),
                        onTapOutside: (_) => _pese(c, _poids.text),
                        decoration: InputDecoration(isDense: true, hintText: '${X['poidsKg'] ?? ''}'.replaceAll('.', ','), hintStyle: titre(22, c: kG2), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kN, width: 2)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kV, width: 2))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('kg', style: texte(14, w: FontWeight.w700)),
                  ]),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          if (_mrEnPanne(c)) ..._envoiPanne(c) else Wrap(spacing: 8, runSpacing: 8, children: [
            _Puce('Étiquette Mondial Relay', s: _v(mr['numero']) ? 'colis n° ${mr['numero']}' : 'page A4 · à créer', on: true, onTap: () => _v(mr['numero']) ? Api.ouvrirPdf('/caisse/api/production-suivi/${Uri.encodeComponent(p.cle(c))}/etiquette', 'etiquette-${p.numero(c)}') : _etiquetteMr(c)),
            _Puce('Étiquette demi-A4', s: 'logo + nom du client', on: false, onTap: () => Api.ouvrirPdf('/api/reception/etiquettes.pdf?ids=${Uri.encodeComponent('${c['id']}')}', 'etiquette-${p.numero(c)}')),
          ]),
          if (_v(mr['clientPrevenuLe'])) Padding(padding: const EdgeInsets.only(top: 10), child: _Info('Suivi envoyé au client le ${_jjmm(mr['clientPrevenuLe'])} à ${_heure(mr['clientPrevenuLe'])}')),
        ];
      case 'livraison':
        final co = _m(s['colis']), mr = _m(s['mr']);
        return [
          _blocMode(c),
          ..._lignesG27(c),
          const SizedBox(height: 10),
          _Info(s['colis'] == null ? 'Dépose le colis chez Mondial Relay puis confirme-le ici.' : 'Colis déposé le ${_jjmm(co['deposeLe'])}${_v(co['statutTransporteur']) ? ' · ${co['statutTransporteur']}' : ''}. ${co['manuel'] == true ? 'Envoi manuel : la Gestion suit le lien de suivi toute seule.' : 'La livraison est aussi constatée automatiquement par Mondial Relay.'}'),
          if (_v(mr['url']) || _v(co['url'])) Padding(padding: const EdgeInsets.only(top: 10), child: Align(alignment: Alignment.centerLeft, child: _BoutonB('Suivre le colis', () => launchUrl(Uri.parse('${_v(mr['url']) ? mr['url'] : co['url']}'), mode: LaunchMode.externalApplication), ic: Icons.open_in_new_rounded, haut: 42))),
          if (!large && s['colis'] != null) Padding(padding: const EdgeInsets.only(top: 10), child: _BoutonB('Actualiser le suivi', () => p.agir('Vérification chez Mondial Relay…', () => p._post('/caisse/api/production-suivi/verifier')), plein: true)),
          if (s['colis'] != null) _LSuiviColis(p.cle(c), co, apresLivre: () => p.charger()),
        ];
      case 'remise':
        final pv = _m(s['prevenu']);
        return [
          _blocMode(c),
          ..._lignesG27(c),
          const SizedBox(height: 10),
          if (_v(c['qrObligatoire'])) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Statut('QR code de l’appli obligatoire (compte différé)', 'ok')),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () async {
              final v = await scannerCode(context);
              if (v != null) setState(() => _code.text = v);
            },
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
              child: Column(children: [
                const Icon(Icons.qr_code_scanner_rounded, size: 64, color: kVt),
                const SizedBox(height: 6),
                Text('Scanne le QR code du client', style: titre(17, c: kN)),
                Text('dans son appli, ou tape son code', style: texte(12.5, c: kG)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Text('CODE DU CLIENT', style: etiquette(10.5)),
          const SizedBox(height: 6),
          TextField(
            controller: _code,
            textAlign: TextAlign.center,
            style: titre(24, w: FontWeight.w900).copyWith(letterSpacing: 10),
            decoration: InputDecoration(hintText: '— — — —', filled: true, fillColor: Colors.white, enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kN, width: 2)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2))),
          ),
          if (_v(pv['le'])) Padding(padding: const EdgeInsets.only(top: 10), child: _Info('Prévenu le ${_jjmm(pv['le'])} à ${_heure(pv['le'])}${pv['mail'] == null ? '' : ' · mail ${_v(pv['mail']) ? '✓' : '✗'}'}${pv['appli'] == null ? '' : ' · appli ${_v(pv['appli']) ? '✓' : '✗'}'}')),
          if (p.parAtelier(c)) Padding(padding: const EdgeInsets.only(top: 10), child: _BoutonB('Photo de la boîte aux lettres', () => _photoBoite(c), ic: Icons.photo_camera_outlined, plein: true)),
        ];
      default:
        return [_tableLignes(c), if (p.fichiers(c).isNotEmpty) ...[const SizedBox(height: 12), for (final f in p.fichiers(c)) Padding(padding: const EdgeInsets.only(bottom: 8), child: _Fichier(f, onTap: () => _voir('${f['url']}', '${f['nom'] ?? 'fichier'}')))]];
    }
  }

  // Gestion 2027 (maquette 3.0) : paiement (carte, Crédit Mutuel en ligne) et facture Tiime, avec le lien vers Facturation
  static final _g27 = DateTime.now().isAfter(DateTime.utc(2026, 12, 31, 23));
  List<Widget> _lignesG27(Map c) {
    final fac = '${c['factureRef'] ?? ''}', don = '${c['don'] ?? ''}';
    final A = c['acompte'] is Map ? c['acompte'] as Map : null;
    if (!_g27 && fac.isEmpty && A == null) return const [];
    const moyens = {'carte': 'terminal atelier', 'especes': 'espèces', 'cheque': 'chèque', 'virement': 'virement', 'differe': 'compte différé', 'chorus': 'Chorus Pro', 'SumUp': 'SumUp en ligne', 'Monetico': 'carte en ligne (Crédit Mutuel)', 'Monetico (lien)': 'lien de paiement (Crédit Mutuel)', 'SumUp (atelier)': 'terminal atelier'};
    final moyen = moyens[c['moyenPaiement']] ?? '${c['moyenPaiement'] ?? ''}', tot = c['total'] is num ? '${(c['total'] as num).toStringAsFixed(2).replaceAll('.', ',')} € TTC' : '';
    Widget pill(String t, Color fond, Color bord, Color txt) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1), decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(7), border: Border.all(color: bord, width: 1.5)), child: Text(t, style: titre(11.5, c: txt)));
    Widget ligne(String k, List<Widget> v) => Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT, width: 1.5))),
          child: Row(children: [SizedBox(width: 96, child: Text(k, style: texte(14, c: kG))), Expanded(child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: v))]),
        );
    final lien = GestureDetector(
      onTap: () { Facturation.voulu = '${c['id']}'; Nav.aller('facturation'); },
      child: Text(fac.isEmpty ? 'Ouvrir Facturation' : 'Voir dans Facturation', style: texte(14, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline)),
    );
    return [
      const SizedBox(height: 6),
      ligne('Paiement', don.isNotEmpty
          ? [pill('Don', const Color(0xFFE7DBFF), const Color(0xFF6B4FBF), const Color(0xFF3B2A7A)), Text('rien à encaisser', style: texte(14))]
          : c['paye'] == true
              ? [pill('Payée${moyen.isEmpty ? '' : ' · $moyen'}', kV, kN, kN), Text(tot, style: texte(14))]
              : [
                  pill(c['moyenPaiement'] == 'differe' ? 'Compte différé' : 'À payer', const Color(0xFFFFE9D6), const Color(0xFFFF8A1F), const Color(0xFF8A3B00)),
                  Text(tot, style: texte(14)),
                  // Déjà réglée hors du site (28/12/2026) : l'atelier la marque payée
                  if (c['moyenPaiement'] != 'differe' && c['moyenPaiement'] != 'chorus' && c['aRegler'] != true) ...[
                    Text('· déjà réglée ?', style: texte(14, c: kG)),
                    for (final m in const [('carte', 'Carte'), ('especes', 'Espèces'), ('cheque', 'Chèque'), ('virement', 'Virement')])
                      GestureDetector(
                        onTap: () => p.agir('Commande marquée payée…', () async { await p._post('/api/production-v2/commandes/${Uri.encodeComponent('${c['id']}')}/paye', {'moyen': m.$1}); }),
                        child: Text(m.$2, style: texte(14, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline)),
                      ),
                  ],
                ]),
      // Acompte (28/12/2026) : prix d'achat HT des supports et cartouches ; par virement instantané, l'atelier le marque reçu
      if (A != null)
        ligne('Acompte', [
          A['recu'] == true ? pill('Reçu', kV, kN, kN) : pill('À recevoir', const Color(0xFFFFE9D6), const Color(0xFFFF8A1F), const Color(0xFF8A3B00)),
          Text('${(A['montant'] as num).toStringAsFixed(2).replaceAll('.', ',')} € · ${A['moyen'] == 'virement_instantane' ? 'virement instantané' : 'carte'}${A['resteEnCompte'] == true ? ' · reste sur la facture du mois' : ''}', style: texte(14)),
          if (A['moyen'] == 'virement_instantane')
            GestureDetector(
              onTap: () => p.agir(A['recu'] == true ? 'Acompte marqué non reçu…' : 'Acompte marqué reçu…', () async { await p._post('/api/production-v2/commandes/${Uri.encodeComponent('${c['id']}')}/acompte-recu', {'recu': A['recu'] != true}); }),
              child: Text(A['recu'] == true ? 'Annuler' : 'Virement reçu', style: texte(14, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline)),
            ),
        ]),
      ligne('Facture', don.isNotEmpty ? [Text('Pas de facture : bon de don $don', style: texte(14))] : [Text(fac.isEmpty ? 'À déposer ·' : '$fac déposée ·', style: texte(14, w: fac.isEmpty ? FontWeight.w500 : FontWeight.w700)), lien]),
    ];
  }

  Widget _blocMode(Map c) {
    final large = widget.large;
    final m = _modeDe(p, c), X = _m(p.EXP[c['id']]), pt = _m(X['point']);
    final (t, s, d) = switch (m) {
      'relais' => (_v(pt['nom']) ? '${pt['nom']}' : 'Point relais à choisir par le client', [pt['adresse'], [pt['cp'], pt['ville']].where(_v).join(' ')].where((x) => _v(x)).join(' · '), _v(X['choisiLe']) ? 'Point relais choisi par le client le ${_jjmm(X['choisiLe'])}' : 'livraison offerte'),
      'livraison' => ('Livraison par l’atelier', '${c['adresse'] ?? X['adresse'] ?? 'Adresse non renseignée'}', 'livraison gratuite'),
      _ => ('Retrait à l’atelier', p.estimee(c), _v(c['codeRetrait']) ? 'code ${c['codeRetrait']}' : ''),
    };
    return _CadreFort(
      child: Row(children: [
        if (m == 'relais') Image.asset('assets/logo/mondial-relay.png', height: large ? 36 : 26) else IconeMode(m, t: large ? 48 : 42),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: titre(16)),
            if (s.isNotEmpty) Text(s, style: texte(12.5, c: kG)),
            if (d.isNotEmpty) Text(d, style: texte(12.5, c: kVt, w: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }

  Widget _tableLignes(Map c, {String? piste}) {
    final L = piste == null ? p.lignes(c) : p.lignesDe(c, piste);
    return _Carte(
      pad: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(children: [
        for (var k = 0; k < L.length; k++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(border: k == 0 ? null : const Border(top: BorderSide(color: Color(0xFFEEF1EA)))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${L[k]['nom'] ?? ''}', style: texte(14, w: FontWeight.w700)),
                  Text([L[k]['ref'], _familles[L[k]['famille']], for (final d in _l(L[k]['detail'])) _m(d)['libelle']].where(_v).join(' · '), style: texte(12, c: kG)),
                ]),
              ),
              Text('× ${L[k]['qte'] ?? 1}', style: titre(14)),
              const SizedBox(width: 14),
              SizedBox(width: 80, child: Text(euros(L[k]['prix'] is num ? L[k]['prix'] as num : num.tryParse('${L[k]['prix']}')), textAlign: TextAlign.right, style: texte(14, w: FontWeight.w700))),
            ]),
          ),
      ]),
    );
  }

  Widget _aFaire(Map c) {
    final A = [for (final a in _l(c['aFaire'])) _m(a)];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      decoration: BoxDecoration(color: const Color(0xFFFFFBEB), border: Border.all(color: const Color(0xFFF59E0B), width: 2), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('! À faire par l’atelier · ${p.resteAF(c)}', style: titre(14.5, c: const Color(0xFF92400E))),
        for (final a in A)
          InkWell(
            onTap: () => p.agir(_v(a['faitLe']) ? 'Case décochée…' : 'C’est noté…', () => p._post('/api/production-v2/commandes/${Uri.encodeComponent('${c['id']}')}/a-faire', {'cle': a['cle'], 'fait': !_v(a['faitLe'])})),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                _CaseC(_v(a['faitLe'])),
                const SizedBox(width: 10),
                Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '${a['texte'] ?? ''}', style: texte(13.5, w: FontWeight.w600)), TextSpan(text: _v(a['faitLe']) ? '  fait le ${_jjmm(a['faitLe'])}' : '  demandé par le client', style: texte(11.5, c: const Color(0xFF92400E)))]))),
              ]),
            ),
          ),
      ]),
    );
  }

  Widget _ajoutFichiers(Map c, bool large) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(color: const Color(0xFFF6FFF0), border: Border.all(color: const Color(0xFF79C043), width: 2), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.upload_rounded, size: 24),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(large ? 'Ajouter des fichiers' : 'Ajouter', style: titre(14.5)), Text('PDF, JPG ou PNG · 10 maximum', style: texte(12, c: kG))])),
          _BoutonN('Choisir', null, () => _ajouter(c, photo: false), haut: 38),
          if (!large) ...[const SizedBox(width: 6), BoutonRond(Icons.photo_camera_outlined, () => _ajouter(c, photo: true), taille: 38, aide: 'Photo')],
          if (large) ...[const SizedBox(width: 8), BoutonsTelephone(petit: true, libelle: 'Commande ${p.numero(c)}', recu: (n, b) => _ajouterTel(c, n, b))],   // 2.2-H
        ]),
      );

  Future<void> _ajouterTel(Map c, String nom, Uint8List b) async {
    final L1 = p.lignes(c), pour = L1.length == 1 ? '${L1[0]['nom'] ?? ''}' : '';
    await p.agir('Envoi du fichier…', () async {
      final err = await Api.envoyerFichiers('/api/production-v2/commandes/${Uri.encodeComponent('${c['id']}')}/fichiers', [(nom, b, pour)]);
      if (err != null) throw 'Fichier non envoyé : $err';
    });
    if (mounted && p.msg.isEmpty) message(context, 'Fichier ajouté à la commande ${p.numero(c)}.');
  }

  Future<void> _ajouter(Map c, {required bool photo}) async {
    final F = <(String, Uint8List, String)>[];
    final L1 = p.lignes(c), pour = L1.length == 1 ? '${L1[0]['nom'] ?? ''}' : '';
    if (photo) {
      final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 92);
      if (x == null) return;
      F.add((x.name.isEmpty ? 'photo.jpg' : x.name, await x.readAsBytes(), pour));
    } else {
      final r = await FilePicker.platform.pickFiles(allowMultiple: true, withData: true, type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png']);
      if (r == null) return;
      for (final f in r.files.take(10)) {
        if (f.bytes != null) F.add((f.name, f.bytes!, pour));
      }
    }
    if (F.isEmpty) return;
    await p.agir('Envoi des fichiers…', () async {
      final err = await Api.envoyerFichiers('/api/production-v2/commandes/${Uri.encodeComponent('${c['id']}')}/fichiers', F);
      if (err != null) throw 'Fichiers non envoyés : $err';
    });
    if (mounted && p.msg.isEmpty) message(context, '${F.length} fichier${F.length > 1 ? 's ajoutés' : ' ajouté'} à la commande ${p.numero(c)}.');
  }

  Future<void> _retirerFichier(Map c, Map f) async {
    if (!await _oui('Retirer « ${f['nom']} » de la commande ?')) return;
    await p.agir('Retrait du fichier…', () async {
      final r = await Api.supprimer('/api/production-v2/commandes/${Uri.encodeComponent('${c['id']}')}/fichiers/${Uri.encodeComponent('${f['id']}')}');
      if (!r.ok) throw r.erreur;
    });
  }

  List<Widget> _bat(Map c, bool large) {
    final V = p.batV(c);
    const lib = {'attente': 'En attente de la réponse du client', 'accepte': 'Accepté par le client', 'refuse': 'Refusé par le client', 'remplace': 'Remplacé par une nouvelle version'};
    return [
      for (final v in V)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _Carte(
            pad: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('BAT n° ${v['num'] ?? v['n']} · envoyé le ${_jjmm(v['envoye'])}', style: titre(15)),
                  Text(lib[v['statut']] ?? '${v['statut']}', style: texte(12.5, c: v['statut'] == 'accepte' ? kVt : v['statut'] == 'refuse' ? _rouge : kG, w: FontWeight.w700)),
                  if (_v(_m(v['reponse'])['texte'])) Text('« ${_m(v['reponse'])['texte']} »', style: texte(12.5, c: kG)),
                ]),
              ),
              if (_v(v['fichier'])) _BoutonB('Voir', () => _voir('/caisse/api/bat-v2/${Uri.encodeComponent('${c['id']}')}/${v['n']}/fichier', 'BAT-${p.numero(c)}'), haut: 38, ic: Icons.visibility_outlined),
              // Certificat d'acceptation (BAT signé par le client), aussi dans l'étape BAT de la commande
              if (_v(v['signe'])) ...[
                const SizedBox(width: 8),
                _BoutonB('Certificat', () async {
                  final e = await Api.ouvrirPdf('/caisse/api/bat-v2/${Uri.encodeComponent('${c['id']}')}/${v['n']}/signe', 'certificat-BAT-${p.numero(c)}');
                  if (e != null && mounted) message(context, e);
                }, haut: 38, ic: Icons.verified_outlined),
              ],
            ]),
          ),
        ),
      if (p.batAccepte(c))
        const _Info('BAT accepté : l’étape suivante est ouverte.')
      else ...[
        _CadreFort(
          child: Row(children: [
            Container(width: 54, height: 66, decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: kBord, width: 1.5), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kN, kN, kV, Colors.white], stops: [0, .45, .45, .55]))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_batFic == null ? 'BAT n° ${V.length + 1} · à joindre' : 'BAT n° ${V.length + 1} · prêt à envoyer', style: titre(17)),
                Text(_batFic == null ? 'PDF, JPG ou PNG' : _batFic!.$1, style: texte(12.5, c: kG)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _BoutonV('Générer le BAT', () => _genererBat(c), ic: Icons.auto_awesome_outlined, haut: 38),
                  _BoutonB(_batFic == null ? 'Joindre le BAT' : 'Changer', _joindreBat, ic: Icons.attach_file_rounded, haut: 38),
                  if (_batFic != null) _BoutonB('Voir le BAT', () => Api.ouvrirOctets(_batFic!.$2, _batFic!.$1), ic: Icons.visibility_outlined, haut: 38),
                ]),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Text('COMMENTAIRE POUR LE CLIENT', style: etiquette(10.5)),
        const SizedBox(height: 6),
        TextField(controller: _com, maxLines: 3, maxLength: 2000, style: texte(13.5), decoration: InputDecoration(hintText: 'Bonjour, voici le BAT de votre commande. Merci de vérifier le texte et les couleurs.', hintStyle: texte(13.5, c: kG2), filled: true, fillColor: Colors.white, counterText: '', enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kN, width: 2)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)))),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Puce('Envoyer au client', s: _v(c['email']) ? 'dans l’appli et par mail' : 'dans son espace (pas d’e-mail)', on: true, onTap: () => _envoyerBat(c)),
          _Puce('Le client a accepté', s: 'au téléphone, au comptoir', on: false, onTap: () async {
            if (await _oui('Le client a accepté le BAT (par téléphone, au comptoir) ?')) p.etape(c, 'bat');
          }),
        ]),
      ],
    ];
  }

  Future<void> _genererBat(Map c) async {
    await p.agir('Préparation du BAT…', () async {
      final b = await fabriquerBat(numero: p.numero(c), client: '${c['client'] ?? ''}', lignes: p.mixte(c) ? p.lignesDe(c, 'atelier') : p.lignes(c), fichiers: p.fichiers(c));
      if (mounted) setState(() => _batFic = ('BAT ${p.numero(c)}.pdf', b));
    });
    if (_batFic != null) Api.ouvrirOctets(_batFic!.$2, _batFic!.$1);
  }

  Future<void> _joindreBat() async {
    final r = await FilePicker.platform.pickFiles(withData: true, type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png']);
    final f = r?.files.firstOrNull;
    if (f?.bytes != null) setState(() => _batFic = (f!.name, f.bytes!));
  }

  Future<void> _envoyerBat(Map c) async {
    if (_batFic == null && !await _oui('Aucun BAT joint : le client verra seulement ton message. Envoyer quand même ?')) return;
    final ok = await p.agir('Envoi du BAT au client…', () async {
      final r = await Api.postLong('/caisse/api/bat-v2/${Uri.encodeComponent('${c['id']}')}/envoyer', {'commentaire': _com.text.trim(), 'email': c['email'] ?? '', 'nom': p.lignes(c).firstOrNull?['nom'] ?? '', 'numero': p.numero(c), 'nomFichier': _batFic?.$1 ?? '', 'donnees': _batFic == null ? '' : base64Encode(_batFic!.$2)});
      if (!r.ok) throw r.erreur;
      p.msg = '';
      if (mounted) message(context, _v(_m(r.json)['mail']) ? 'BAT envoyé : le client a reçu un e-mail.' : 'BAT enregistré dans l’espace du client (aucun e-mail envoyé).');
    });
    if (ok) setState(() => _batFic = null);
  }

  List<Widget> _choixFournisseur(Map c, String? piste) {
    final s = p.sv(c), sais = piste == 'saison';
    final f = _m(s[sais ? 'fournisseurSaison' : 'fournisseur']);
    final L2 = _l(f['lignes']).isNotEmpty
        ? [for (final l in _l(f['lignes'])) _m(l)]
        : [for (final l in p.lignesDe(c, sais ? 'saison' : 'four')) {'ref': l['ref'], 'nom': l['nom'], 'qte': l['famille'] == 'bache' ? 1 : l['qte'], 'paHt': l['pa'] != null && (num.tryParse('${l['pa']}') ?? 0) > 0 && l['famille'] != 'bache' ? l['pa'] : '', 'fournisseur': l['fournisseur'] ?? ''}];
    if (_fo.text.isEmpty) _fo.text = '${f['nom'] ?? L2.map((l) => l['fournisseur']).firstWhere(_v, orElse: () => '')}';
    for (var i = 0; i < L2.length; i++) {
      _pa.putIfAbsent('$i', () => TextEditingController(text: '${L2[i]['paHt'] ?? ''}'.replaceAll('.', ',')));
    }
    _lignesFo = L2;
    return [
      if (sais && !p.mixte(c)) Padding(padding: const EdgeInsets.only(bottom: 10), child: Align(alignment: Alignment.centerLeft, child: _BoutonB('Finalement je produis à l’atelier', () => p.agir('Enregistrement…', () => p.sPost(c, '/saison', {'mode': 'produire'})), haut: 40))),
      Text('FOURNISSEUR', style: etiquette(10.5)),
      const SizedBox(height: 6),
      _listeFourn('${L2.map((l) => l['fournisseur']).firstWhere(_v, orElse: () => '')}'),
      const SizedBox(height: 12),
      for (var i = 0; i < L2.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: Text('${L2[i]['qte'] ?? 1} × ${L2[i]['nom'] ?? ''}', style: texte(14, w: FontWeight.w600))),
            SizedBox(width: 120, child: _ChampC(_pa['$i']!, 'prix d’achat HT', droite: true)),
            const SizedBox(width: 6),
            Text('€ HT', style: texte(13, c: kG, w: FontWeight.w700)),
          ]),
        ),
    ];
  }

  Widget _listeFourn(String fiche) {
    if (_fourn == null) {
      _fourn = [];
      Api.get('/api/fournisseurs/admin').then((r) {
        if (!r.ok || !mounted) return;
        setState(() => _fourn = [for (final x in _l(_m(r.json)['fournisseurs'])) if (_m(x)['actif'] != false) _m(x)]);
      });
    }
    if (_foAutre) return _ChampC(_fo, 'Nom du fournisseur');
    final nom = _fo.text.trim();
    final noms = <(String, int)>[for (final x in _fourn!) ('${x['nom'] ?? ''}', (x['produits'] as num?)?.toInt() ?? 0)];
    for (final x in [fiche, nom]) {
      if (x.isNotEmpty && !noms.any((y) => y.$1.toLowerCase() == x.toLowerCase())) noms.add((x, -1));
    }
    Widget ligne((String, int) x) {
      final on = x.$1 == nom;
      return InkWell(
        onTap: () => setState(() {
          _fo.text = x.$1;
          _foOuvert = false;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(color: on ? kV : Colors.white, border: const Border(bottom: BorderSide(color: Color(0xFFE6E9E3)))),
          child: Row(children: [
            Expanded(child: Text(x.$1, style: texte(14.5, w: FontWeight.w600))),
            Text(x.$1 == fiche ? '✓ fiche du produit' : x.$2 > 0 ? '${x.$2} produit${x.$2 > 1 ? 's' : ''}' : '', style: texte(12, c: on ? kN : kG)),
          ]),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => setState(() => _foOuvert = !_foOuvert),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: kV, width: 2)),
            child: Row(children: [
              Expanded(child: Text(nom.isEmpty ? 'Choisir le fournisseur' : nom, style: texte(15, w: FontWeight.w600, c: nom.isEmpty ? kG : kN))),
              Text('▾', style: texte(13)),
            ]),
          ),
        ),
        if (_foOuvert)
          Container(
            margin: const EdgeInsets.only(top: 6),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kN, offset: Offset(3, 3))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final x in noms) ligne(x),
              InkWell(
                onTap: () => setState(() {
                  _foAutre = true;
                  _foOuvert = false;
                  _fo.clear();
                }),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11), child: Text('+ Autre fournisseur (taper un nom)', style: texte(14.5, w: FontWeight.w700, c: const Color(0xFF2F7A0C)))),
              ),
            ]),
          ),
      ]),
    );
  }

  // ——— 30/12/2026 (maquette validée) : « Remise au client » : le client choisit, ou l'atelier indique lui-même (le dernier choix enregistré compte)
  Widget _remiseClient(Map c) {
    final rc = _m(p.RC[c['id']]), e = '${rc['etat'] ?? ''}';
    final etat = e == 'choisie'
        ? ('${rc['par'] == 'atelier' ? 'Choisi par l’atelier' : 'Choisi par le client'} : ${rc['libelle'] ?? ''}', kVt)
        : e == 'demandee'
            ? ('En attente du choix du client · demande envoyée le ${_jjmm(rc['le'])}', const Color(0xFF8A5A00))
            : e == 'a_choisir'
                ? ('En attente du choix du client', const Color(0xFF8A5A00))
                : (p.dom(c) ? 'Livraison' : 'Retrait à l’atelier', kG);
    final actuel = _remMode.isNotEmpty ? _remMode : (rc['mode'] ?? (p.relais(c) ? 'relais' : p.dom(c) ? 'atelier' : 'retrait'));
    const modes = [('retrait', 'Retrait à l’atelier', 'Chauché'), ('atelier', 'Livraison par l’atelier', 'offerte · adresse à taper'), ('relais', 'Point relais', 'offert · code postal puis point')];
    final lib = modes.firstWhere((m) => m.$1 == actuel, orElse: () => modes[0]).$2;
    Widget ligne((String, String, String) m) {
      final on = m.$1 == actuel;
      return InkWell(
        onTap: () => setState(() {
          _remMode = m.$1;
          _remOuvert = false;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(color: on ? kV : Colors.white, border: const Border(top: BorderSide(color: Color(0xFFE6E9E3)))),
          child: Row(children: [Expanded(child: Text(m.$2, style: texte(14.5, w: FontWeight.w600))), Text(m.$3, style: texte(12, c: on ? kN : kG))]),
        ),
      );
    }

    final change = _remMode.isNotEmpty && !(e == 'choisie' && rc['mode'] == _remMode && _remMode == 'retrait');
    return _Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Remise au client', style: titre(16)),
        Text(etat.$1, style: texte(13.5, c: etat.$2, w: FontWeight.w700)),
        const SizedBox(height: 10),
        Text('OU C’EST TOI QUI CHOISIS', style: etiquette(10.5)),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => setState(() => _remOuvert = !_remOuvert),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: kV, width: 2)),
            child: Row(children: [Expanded(child: Text(lib, style: texte(15, w: FontWeight.w600))), Text('▾', style: texte(13))]),
          ),
        ),
        if (_remOuvert)
          Container(
            margin: const EdgeInsets.only(top: 6),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kN, offset: Offset(3, 3))]),
            child: Column(children: [for (final m in modes) ligne(m)]),
          ),
        if (_remMode == 'atelier') ...[const SizedBox(height: 10), _ChampC(_remAdr, 'Adresse de livraison : n°, rue, code postal, ville')],
        if (_remMode == 'relais') ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _ChampC(_remCp, 'Code postal')),
            const SizedBox(width: 8),
            _BoutonB('Chercher', () async {
              final r = await Api.post('/api/reception/${Uri.encodeComponent('${c['id']}')}/points', {'cp': _remCp.text.trim()});
              if (!mounted) return;
              if (!r.ok) return message(context, r.erreur);
              setState(() {
                _pts = [for (final x in _l(_m(r.json)['points'])) _m(x)];
                _ptId = '';
              });
            }, haut: 44),
          ]),
          for (final x in _pts)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _ptId = '${x['id']}'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: _ptId == '${x['id']}' ? kV : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)),
                  child: Text('${x['nom'] ?? ''} · ${[x['adresse'], x['cp'], x['ville']].where(_v).join(' ')}', style: texte(13, w: FontWeight.w600)),
                ),
              ),
            ),
          const SizedBox(height: 8),
          _ChampC(_remTel, 'Portable du client (SMS Mondial Relay) : ${c['tel'] ?? ''}'),
        ],
        if (change) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: BoutonM('Enregistrer : $lib', () async {
              final ok = await p.agir('Enregistrement…', () async {
                final r = await Api.post('/api/reception/${Uri.encodeComponent('${c['id']}')}/choisir', {
                  'mode': _remMode,
                  if (_remMode == 'atelier') 'adresse': _remAdr.text.trim(),
                  if (_remMode == 'relais') ...{'cp': _remCp.text.trim(), 'pointId': _ptId, 'telephone': _remTel.text.trim().isEmpty ? '${c['tel'] ?? ''}' : _remTel.text.trim()},
                });
                if (!r.ok) throw r.erreur;
              });
              if (ok && mounted) setState(() => _remMode = '');
            }, vert: true, haut: 44),
          ),
        ],
        const SizedBox(height: 8),
        Text('Le choix du client et le tien arrivent au même endroit : le dernier enregistré compte.', style: texte(12.5, c: kG)),
      ]),
    );
  }

  // ——— Date de retrait : jour + heure, le client reçoit un e-mail et une notification
  Widget _dateRetrait(Map c) {
    const jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
    const moisN = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
    String jourTxt(DateTime d, {bool an = false}) => '${jours[d.weekday - 1]} ${d.day} ${moisN[d.month - 1]}${an ? ' ${d.year}' : ''}';
    final dr = DateTime.tryParse('${c['dateRetrait'] ?? ''}');
    final heures = ['10:00', '11:00', '14:00', '15:00', '16:00', '17:00'];
    final h0 = '${c['heureRetrait'] ?? ''}';
    final h = _rHeure.isNotEmpty ? _rHeure : h0;
    Widget puceH(String x, {String? t}) => InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () async {
            if (t != null) {
              final r = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 14, minute: 0));
              if (r != null) setState(() => _rHeure = '${'${r.hour}'.padLeft(2, '0')}:${'${r.minute}'.padLeft(2, '0')}');
              return;
            }
            setState(() => _rHeure = x);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(color: x == h ? kV : Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kN, offset: Offset(2, 2))]),
            child: Text(t ?? x.replaceAll(':', 'h'), style: texte(13, w: FontWeight.w700)),
          ),
        );
    final pret = (_rJour ?? dr) != null && h.isNotEmpty && (_rJour != null || _rHeure.isNotEmpty);
    return _Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Date de retrait', style: titre(16)),
        Text(dr == null ? 'Pas encore de date' : 'Retrait estimé : ${jourTxt(dr)}${h0.isNotEmpty ? ' à ${h0.replaceAll(':', 'h')}' : ''}', style: texte(13.5, c: kVt, w: FontWeight.w700)),
        const SizedBox(height: 10),
        Text('NOUVEAU JOUR', style: etiquette(10.5)),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(context: context, initialDate: _rJour ?? (dr != null && dr.isAfter(now) ? dr : now), firstDate: DateTime(now.year, now.month, now.day), lastDate: now.add(const Duration(days: 180)));
            if (d != null) setState(() => _rJour = d);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: kN, width: 2)),
            child: Row(children: [Expanded(child: Text(_rJour == null ? (dr == null ? 'Choisir le jour' : jourTxt(dr, an: true)) : jourTxt(_rJour!, an: true), style: texte(15, w: FontWeight.w600))), const Text('📅')]),
          ),
        ),
        const SizedBox(height: 10),
        Text('HEURE', style: etiquette(10.5)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final x in heures) puceH(x), puceH(heures.contains(h) || h.isEmpty ? '' : h, t: heures.contains(h) || h.isEmpty ? 'Autre…' : h.replaceAll(':', 'h'))]),
        const SizedBox(height: 14),
        BoutonM('Déplacer le retrait · prévenir le client', !pret
            ? null
            : () async {
                final j = _rJour ?? dr!;
                final ok = await p.agir('Retrait déplacé, client prévenu…', () async {
                  final r = await Api.post('/api/orders/${Uri.encodeComponent('${c['id']}')}/retrait', {'dateRetrait': '${j.year}-${'${j.month}'.padLeft(2, '0')}-${'${j.day}'.padLeft(2, '0')}', 'heureRetrait': h});
                  if (!r.ok) throw r.erreur;
                });
                if (ok && mounted) {
                  setState(() {
                    _rJour = null;
                    _rHeure = '';
                  });
                  message(context, 'Retrait déplacé : le client a reçu un e-mail et une notification.');
                }
              }, vert: true, plein: true),
        const SizedBox(height: 8),
        Text('Seulement pour le retrait à l’atelier. Le client reçoit un e-mail et une notification avec la nouvelle date.', style: texte(12.5, c: kG)),
      ]),
    );
  }

  List<Map> _lignesFo = const [];
  Future<void> _fournisseur(Map c, String? piste) async {
    final nom = _fo.text.trim();
    if (nom.isEmpty) return setState(() => p.msg = 'Choisis le fournisseur.');
    final lignes = <Map<String, dynamic>>[];
    for (var i = 0; i < _lignesFo.length; i++) {
      final t = _pa['$i']?.text.trim() ?? '';
      final v = double.tryParse(t.replaceAll(',', '.'));
      if (t.isEmpty || v == null || v < 0) return setState(() => p.msg = 'Indique le prix d’achat HT de chaque ligne.');
      final l = _lignesFo[i];
      lignes.add({'ref': l['ref'], 'nom': l['nom'], 'qte': num.tryParse('${l['qte']}') ?? 1, 'paHt': v, 'fournisseur': nom});
    }
    await p.agir('Enregistrement de la commande fournisseur…', () => p.sPost(c, '/fournisseur', {'nom': nom, 'lignes': lignes, 'verifie': true, ...p.P(c, piste)}));
  }

  Future<void> _recue(Map c, String? piste) => p.agir('Enregistrement…', () async {
        await p.sPost(c, '/avancement', {'etape': 'livraison', ...p.P(c, piste)});
        await p.sPost(c, '/etape', {'etape': piste == 'saison' || (piste == null && p.P(c, null).isNotEmpty) ? 'sattente' : 'attente', 'fait': true});
      });

  Widget _piste(Map c, String pi, bool large) {
    final T = p.etapesPiste(c, pi), i = T.indexWhere((x) => !x.ok), fin = i < 0;
    return _CadreFort(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(_nomPiste[pi]!, style: titre(17))),
          if (fin) _Statut('Prêt', 'ok'),
        ]),
        for (final l in p.lignesDe(c, pi)) Text('${l['nom'] ?? l['ref'] ?? ''} × ${l['qte'] ?? 1}', style: texte(13, c: kG)),
        const SizedBox(height: 10),
        Row(children: [
          for (var k = 0; k < T.length; k++) ...[
            if (k > 0) Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 4), color: T[k].ok ? kV : const Color(0xFFE1E7DC))),
            Tooltip(message: T[k].t, child: _Rond(k + 1, fait: T[k].ok, on: k == i, petit: true)),
          ],
        ]),
        const SizedBox(height: 4),
        Text(fin ? 'Toutes les étapes sont faites.' : 'Ensuite : ${T[i].t}', style: texte(12.5, c: kG, w: FontWeight.w700)),
        if (!fin) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (T[i].id == 'choix' || T[i].id == 'bat' || T[i].id == 'fichiers')
              _BoutonB('Ouvrir l’étape ${T[i].t}', () => _feuilleEtape(c, T[i]), haut: 42)
            else
              ..._actions(c, T[i], true).where((w) => w is! SizedBox),
            if (pi == 'saison') _BoutonB(p.commandeSaison(c) ? 'Je produis' : 'Je commande', () => p.agir('Enregistrement…', () => p.sPost(c, '/saison', {'mode': p.commandeSaison(c) ? 'produire' : 'commander'})), haut: 42),
            if (i > 0 && T[i - 1].cle != null) TextButton(onPressed: () => p.etape(c, T[i - 1].cle!, fait: false), child: Text('Revenir en arrière', style: texte(12.5, c: kG, w: FontWeight.w700))),
          ]),
        ],
      ]),
    );
  }

  void _feuilleEtape(Map c, _Pas st) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: kFond,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (s) => ListenableBuilder(
          listenable: p,
          builder: (_, __) {
            final (t, d) = _titre(c, st);
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(s).viewInsets.bottom),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(t, style: titre(20)),
                  if (d.isNotEmpty) Text(d, style: texte(13, c: kG)),
                  const SizedBox(height: 12),
                  ..._contenu(c, st, widget.large),
                  const SizedBox(height: 12),
                  Row(children: [for (final a in _actions(c, st, true)) a is SizedBox ? const SizedBox(width: 8) : Expanded(child: a)]),
                ]),
              ),
            );
          },
        ),
      ).then((_) => setState(() {}));

  Future<void> _prevenir(Map c) async {
    final n = p.resteAF(c);
    if (n > 0 && !await _oui('Il reste $n ${n > 1 ? 'choses' : 'chose'} à faire par l’atelier sur ${p.numero(c)}. Continuer quand même ?')) return;
    await p.agir('Le client est prévenu…', () async {
      final r = await p.sPost(c, '/prevenu', {'mode': p.modePrevenu(c), 'envoyer': true});
      if (!p.dom(c) && !p.dev(c)) await p.statut(c, 'prete');
      if (mounted) message(context, p.resultatPrevenu(_m(r['prevenu'])));
    });
  }

  Future<void> _pese(Map c, String v) async {
    final t = v.trim();
    final X = _m(p.EXP[c['id']]);
    if (t.isEmpty || t.replaceAll(',', '.') == '${X['poidsPese'] ?? ''}') return;
    await p.agir('Enregistrement du poids…', () => p._post('/api/reception/${Uri.encodeComponent('${c['id']}')}/poids', {'kg': t}));
  }

  Future<void> _etiquetteMr(Map c) async {
    final X = _m(p.EXP[c['id']]);
    final pk = _poids.text.trim().replaceAll(',', '.');
    final v = pk.isNotEmpty ? pk : '${X['poidsPese'] ?? X['poidsKg'] ?? ''}';
    final ok = await p.agir('Création de l’étiquette…', () => p.sPost(c, '/etiquette-mr', v.isNotEmpty && v != 'null' ? {'poidsKg': v} : {}));
    // 2.0-C2 : Mondial Relay en panne → message rouge + « Faire l’étiquette avec Sendcloud »
    if (!ok && !RegExp('poids', caseSensitive: false).hasMatch(p.msg)) setState(() {
      _mrKo.add('${c['id']}');
      p.msg = '';
    });
    if (ok) _mrKo.remove('${c['id']}');
    if (ok && !_scA4(c)) Api.ouvrirPdf('/caisse/api/production-suivi/${Uri.encodeComponent(p.cle(c))}/etiquette', 'etiquette-${p.numero(c)}');
  }

  Future<void> _suiviClient(Map c) async {
    final mr = _m(p.sv(c)['mr']);
    if (_v(mr['clientPrevenuLe'])) return; // l'étape est faite : la frise passe au suivi de livraison
    await p.agir('Envoi du suivi au client…', () async {
      final r = await p.sPost(c, '/suivi-client');
      if (mounted) message(context, 'Suivi envoyé à ${r['to'] ?? 'le client'}.');
    });
  }

  Future<void> _colis(Map c) async {
    final mr = _m(p.sv(c)['mr']);
    await p.agir('Enregistrement…', () => p.sPost(c, '/colis', {'numero': mr['numero'] ?? '', 'url': mr['url'] ?? ''}));
  }

  Future<void> _livree(Map c) async {
    if (!await _oui('Colis livré au client ?')) return;
    await p.agir('Enregistrement…', () async {
      await p.sPost(c, '/termine', {'raison': 'livre'});
      await p.statut(c, 'terminee');
    });
  }

  Future<void> _remise(Map c) async {
    final saisi = _code.text.trim(), attendu = '${c['codeRetrait'] ?? ''}'.toUpperCase();
    if (_v(c['qrObligatoire'])) {
      if (saisi.isEmpty) return setState(() => p.msg = 'QR code obligatoire : scanne le QR code affiché dans l’appli du collaborateur.');
      if (!await _oui('Commande remise au collaborateur ?')) return;
      await p.agir('Enregistrement…', () async {
        final r = await p.sPost(c, '/termine', {'raison': 'remise', 'qr': saisi});
        await p.statut(c, 'terminee');
        if (mounted) message(context, 'Remise signée au nom de ${_m(r['termine'])['signePar'] ?? 'le collaborateur'}.');
      });
      return;
    }
    final k = p.cle(c);
    final qrOk = saisi.isNotEmpty && (saisi.contains(Uri.encodeComponent(k)) || saisi.contains(k) || saisi.toUpperCase() == p.numero(c).toUpperCase());
    if (saisi.isNotEmpty && !qrOk && saisi.toUpperCase() != attendu) return setState(() => p.msg = 'Ce code ou ce QR code ne correspond pas à la commande.');
    if (attendu.isNotEmpty && saisi.isEmpty) return setState(() => p.msg = 'Saisis le code du client ou scanne son QR code.');
    if (!await _oui(p.parAtelier(c) ? 'Commande livrée au client ?' : 'Commande remise au client ?')) return;
    await p.agir('Enregistrement…', () async {
      await p.sPost(c, '/termine', {'raison': p.parAtelier(c) ? 'livre' : 'remise'});
      await p.statut(c, 'terminee');
    });
  }

  Future<void> _photoBoite(Map c) async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 1600);
    if (x == null) return;
    final b = await x.readAsBytes();
    await p.agir('Enregistrement de la photo…', () async {
      await p.sPost(c, '/preuve', {'mode': 'boite', 'raison': 'livre', 'donnees': 'data:image/jpeg;base64,${base64Encode(b)}', 'email': c['email'] ?? '', 'prenom': '', 'numero': p.numero(c)});
      await p.statut(c, 'terminee');
    });
  }

  void _bonPdf(Map c) => Api.ouvrirPdf('/api/orders/${Uri.encodeComponent('${c['id']}')}/bon-commande.pdf', 'bon-${p.numero(c)}');

  Future<bool> _oui(String q) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          content: Text(q, style: texte(15, w: FontWeight.w600)),
          actions: [BoutonM('Annuler', () => Navigator.pop(d, false)), TextButton(onPressed: () => Navigator.pop(d, true), child: Text('Oui', style: texte(14, w: FontWeight.w800)))],
        ),
      ) ??
      false;
}

/// En-tête du Chromebook pour la Production : titre et recherche (liste), ou n° de commande et boutons (commande ouverte)
class EnTeteProd extends StatelessWidget {
  const EnTeteProd({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Prod.e, Prod.ouverte]),
        builder: (context, _) {
          final p = Prod.e, c = p.cmdOuverte;
          if (c == null) {
            return Row(children: [
              const TraitVert(h: 22),
              const SizedBox(width: 10),
              Text('Production', style: titre(23)),
              const Spacer(),
              SizedBox(width: 300, height: 42, child: _RechercheProd()),
              const SizedBox(width: 10),
              _BoutonN('Scanner', Icons.qr_code_2_rounded, () => scannerCommande(context), haut: 42),
              const SizedBox(width: 12),
            ]);
          }
          final pi = p.pistes(c);
          return Row(children: [
            BoutonRond(Icons.chevron_left_rounded, () {
              p.msg = '';
              Prod.ouverte.value = null;
            }, aide: 'Commandes'),
            const SizedBox(width: 12),
            const TraitVert(h: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Row(children: [
                Flexible(child: Text('${p.numero(c)} · ${c['client'] ?? ''}', style: titre(23), maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 12),
                Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: kPale, border: Border.all(color: const Color(0xFF79C043), width: 1.5), borderRadius: BorderRadius.circular(99)), child: Text(pi.length > 1 ? 'Commande mixte' : _nomPiste[pi.first]!, style: texte(12, w: FontWeight.w800))),
              ]),
            ),
            const SizedBox(width: 12),
            _BoutonB('Bon de commande', () => Api.ouvrirPdf('/api/orders/${Uri.encodeComponent('${c['id']}')}/bon-commande.pdf', 'bon-${p.numero(c)}'), ic: Icons.description_outlined, haut: 42),
            if (_v(c['email'])) ...[const SizedBox(width: 8), _BoutonB('Mail', () => _mailClient(context, p, c), ic: Icons.mail_outline_rounded, haut: 42)],
            if (!p.supprimee(c)) ...[const SizedBox(width: 8), _Plus(p, c, onSupprimer: () => Prod.suppr?.call(c))],
            const SizedBox(width: 12),
          ]);
        },
      );
}

class _RechercheProd extends StatefulWidget {
  @override
  State<_RechercheProd> createState() => _RechercheProdState();
}

class _RechercheProdState extends State<_RechercheProd> {
  late final c = TextEditingController(text: Prod.e.rech);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        onChanged: Prod.e.chercher,
        style: texte(13.5, w: FontWeight.w600),
        decoration: InputDecoration(
          hintText: 'Chercher une commande, un client…',
          hintStyle: texte(13.5, c: kG2, w: FontWeight.w600),
          prefixIcon: const Icon(Icons.search_rounded, color: kG2, size: 19),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kN, width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
        ),
      );
}

/// Scan du QR code d'un bon de commande (douchette ou caméra) : ouvre la commande
Future<void> scannerCommande(BuildContext context) async {
  final v = await scannerCode(context, consigne: 'Scanne le QR code du bon de commande, ou tape le numéro (ex. CMDWEB031)');
  if (v == null || v.trim().isEmpty) return;
  final p = Prod.e, t = v.trim().toUpperCase();
  final c = p.L.cast<Map?>().firstWhere((x) => p.numero(x!).toUpperCase() == t || '${x['id']}'.toUpperCase() == t || t.contains(p.numero(x).toUpperCase()) || t.contains(Uri.encodeComponent(p.cle(x)).toUpperCase()) || t.contains(p.cle(x).toUpperCase()), orElse: () => null);
  if (c == null) {
    if (context.mounted) message(context, 'Aucune commande ne correspond à « ${v.trim()} ».');
    return;
  }
  p.msg = '';
  Prod.ouverte.value = '${c['id']}';
}

/// Lit un code : la douchette tape dans le champ, ou la caméra du téléphone lit le QR code
Future<String?> scannerCode(BuildContext context, {String consigne = 'Scanne le QR code ou tape le code'}) {
  final t = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text('Scanner', style: titre(20)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(consigne, style: texte(13.5, c: kG)),
        const SizedBox(height: 10),
        TextField(controller: t, autofocus: true, onSubmitted: (v) => Navigator.pop(d, v), style: texte(16, w: FontWeight.w700)),
        const SizedBox(height: 12),
        _BoutonN('Caméra', Icons.photo_camera_outlined, () async {
          final v = await Navigator.of(d).push<String>(MaterialPageRoute(builder: (_) => const _Camera()));
          if (v != null && d.mounted) Navigator.pop(d, v);
        }),
      ]),
      actions: [BoutonM('Annuler', () => Navigator.pop(d)), TextButton(onPressed: () => Navigator.pop(d, t.text), child: Text('Valider', style: texte(14, w: FontWeight.w800)))],
    ),
  );
}

class _Camera extends StatefulWidget {
  const _Camera();
  @override
  State<_Camera> createState() => _CameraState();
}

class _CameraState extends State<_Camera> {
  bool _fini = false;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kN,
        appBar: AppBar(backgroundColor: kN, foregroundColor: Colors.white, title: Text('Scanne le QR code', style: titre(18, c: Colors.white))),
        body: MobileScanner(onDetect: (cap) {
          final v = cap.barcodes.map((b) => b.rawValue).firstWhere((x) => x != null && x.isNotEmpty, orElse: () => null);
          if (v != null && !_fini) {
            _fini = true;
            Navigator.pop(context, v);
          }
        }),
      );
}

// ——————————————————————————————— pièces de l'écran
class _CarteCommande extends StatelessWidget {
  final Prod p;
  final Map c;
  final VoidCallback onTap;
  final VoidCallback? onSupprimer;
  const _CarteCommande(this.p, this.c, {required this.onTap, this.onSupprimer});
  @override
  Widget build(BuildContext context) {
    final S = p.frise(c), i = p.courante(c, S), s = p.situation(c), m = _modeDe(p, c);
    final pill = s == 'production' ? S[i].t : _sit[s]!;
    final L = p.lignes(c);
    final X = _m(p.EXP[c['id']]), pt = _m(X['point']), rc = _m(p.RC[c['id']]);
    final mode = p.relais(c)
        ? 'Point relais${_v(pt['nom']) ? ' · ${pt['nom']}${_v(pt['ville']) ? ', ${pt['ville']}' : ''}' : ''}${_v(X['poidsPese'] ?? X['poidsKg']) && !_v(pt['nom']) ? ' · ${_kg(X['poidsPese'] ?? X['poidsKg'])}' : ''}'
        : p.parAtelier(c)
            ? 'Livraison par l’atelier'
            : 'Retrait${p.retraitTxt(c).isEmpty ? ' à l’atelier' : ' ${p.retraitTxt(c)}'}';
    final retard = p.enRetard(c), jour = !p.dom(c) && c['dateRetrait'] == p.auj();
    final on = Prod.ouverte.value == '${c['id']}', t = p.test(c), sup = p.supprimee(c);
    final x = _m(p.sv(c)['suppression']);
    final carte = Material(
      color: t ? const Color(0xFFFBFFF7) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: t ? BorderSide.none : BorderSide(color: on ? kN : kBord, width: on ? 2 : 1.5)),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 13, 14, 13),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(p.numero(c), style: GoogleFonts.robotoMono(fontSize: 13, fontWeight: FontWeight.w800, color: kN))),
              if (t) const BadgeTest(t: 11.5)
              else if (sup) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFFDE7E5), borderRadius: BorderRadius.circular(99)), child: Text('Supprimée', style: texte(11.5, c: _rouge, w: FontWeight.w800)))
              else Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(99)), child: Text(pill, style: texte(11.5, c: kV, w: FontWeight.w800))),
            ]),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${c['client'] ?? ''}${t ? ' · compte test' : ''}', style: titre(17), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${L.isEmpty ? 'Commande' : L.first['nom'] ?? ''}${L.length > 1 ? ' + ${L.length - 1}' : ''}', style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  Row(children: [
                    for (var k = 0; k < S.length; k++) ...[
                      if (k > 0) const SizedBox(width: 3),
                      Expanded(child: Container(height: 6, decoration: BoxDecoration(color: k == i && !p.fini(c) ? kN : S[k].ok ? kV : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(9)))),
                    ],
                  ]),
                ]),
              ),
              const SizedBox(width: 12),
              IconeMode(m),
            ]),
            const SizedBox(height: 8),
            if (t) ...[
              const _Chip('Rien n’est envoyé · pas de facture', ''),
              if (onSupprimer != null && !sup) ...[
                const SizedBox(height: 6),
                Material(
                  color: const Color(0xFFFDE7E5),
                  borderRadius: BorderRadius.circular(99),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: onSupprimer,
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.close_rounded, size: 14, color: _rouge), const SizedBox(width: 4), Text('Supprimer', style: texte(11.5, c: _rouge, w: FontWeight.w700))])),
                  ),
                ),
              ],
            ] else if (sup)
              _Chip([if (_v(x['libelle'])) '${x['libelle']}', 'le ${_jjmm(p.sv(c)['supprimee'])}', if (_v(x['prevenu'])) 'client prévenu'].join(' · '), 'r')
            else Wrap(spacing: 6, runSpacing: 6, children: [
              _Chip(mode, retard ? 'r' : jour ? 'v' : '', icone: IconeMode(m, t: 16, legende: false)),
              if (rc['etat'] == 'a_choisir' || rc['etat'] == 'demandee') _Chip(rc['etat'] == 'demandee' ? 'À choisir · demandé le ${_jjmm(rc['le'])}' : 'À choisir par le client', 'o'),
              if (p.dev(c)) const _Chip('Devis', ''),
              if (p.manqueFic(c)) const _Chip('Fichier manquant', 'r'),
              if (_l(c['aFaire']).isNotEmpty) p.resteAF(c) > 0 ? _Chip('! ${p.resteAF(c)} à faire', 'o') : const _Chip('✓ fait', 'v'),
              if (p.mixte(c)) const _Chip('Commande mixte', ''),
            ]),
          ]),
        ),
      ),
    );
    return t ? CadrePointille(child: carte) : carte;
  }
}

class _Resume extends StatelessWidget {
  final Prod p;
  final Map c;
  const _Resume(this.p, this.c);
  @override
  Widget build(BuildContext context) {
    final m = _modeDe(p, c), X = _m(p.EXP[c['id']]), pt = _m(X['point']);
    Widget l(Widget ic, String t, [String? s, String? vert]) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 20, child: ic),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: t, style: texte(12.5, w: FontWeight.w700)),
                if (s != null && s.isNotEmpty) TextSpan(text: '\n$s', style: texte(12.5, c: kG, w: FontWeight.w600)),
                if (vert != null) TextSpan(text: '\n● $vert', style: texte(12.5, c: kVt, w: FontWeight.w700)),
              ])),
            ),
          ]),
        );
    Icon ic(IconData d) => Icon(d, size: 17, color: kVt);
    final L = p.lignes(c), F = p.fichiers(c);
    final total = c['total'] is num ? c['total'] as num : num.tryParse('${c['total']}');
    return Container(
      // 2.2-L : carte blanche, barre verte à gauche (plus d'aplat noir)
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [Text(p.numero(c), style: titre(17)), if (p.test(c)) ...[const SizedBox(width: 8), const BadgeTest(t: 11)]]),
        const SizedBox(height: 10),
        l(ic(Icons.person_outline_rounded), '${c['client'] ?? ''}', '${p.test(c) ? 'compte test · ' : ''}commande du ${_jjmm(c['date'])}${p.dev(c) ? ' · devis validé' : ''}'),
        m == 'relais'
            ? l(IconeMode('relais', t: 20, legende: false), 'Point relais Mondial Relay', [pt['nom'], pt['ville']].where(_v).join(', '), _v(X['choisiLe']) ? 'choisi par le client · offert' : 'à choisir par le client')
            : m == 'livraison'
                ? l(IconeMode('livraison', t: 20, legende: false), 'Livraison par l’atelier', '${c['adresse'] ?? 'adresse non renseignée'}', 'gratuite')
                : l(IconeMode('retrait', t: 20, legende: false), 'Retrait à l’atelier', p.retraitTxt(c), _v(c['codeRetrait']) ? 'code ${c['codeRetrait']}' : null),
        if (m == 'relais' && _v(X['poidsKg'])) l(ic(Icons.scale_outlined), 'Poids estimé ${_kg(X['poidsKg'])}', _v(X['poidsPese']) ? 'pesé ${_kg(X['poidsPese'])}' : null),
        l(ic(Icons.inventory_2_outlined), L.isEmpty ? 'Aucune ligne' : '${L.first['nom'] ?? ''} × ${L.first['qte'] ?? 1}', L.skip(1).take(3).map((x) => '${x['nom'] ?? ''} × ${x['qte'] ?? 1}').join('\n') + (L.length > 4 ? '\n+ ${L.length - 4} autre(s)' : '')),
        if (F.isNotEmpty) l(ic(Icons.description_outlined), '${F.first['nom'] ?? ''}', F.skip(1).take(3).map((x) => '${x['nom'] ?? ''}').join('\n')),
        if (!p.fini(c)) l(ic(Icons.schedule_rounded), p.parAtelier(c) ? 'Livraison estimée' : p.relais(c) ? 'Prête le' : 'Retrait', p.estimee(c)),
        Container(height: 1.5, color: const Color(0xFFEEF1EB), margin: const EdgeInsets.only(bottom: 10)),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [Expanded(child: Text('Total', style: titre(24))), Text(euros(total), style: titre(24))]),
        Align(alignment: Alignment.centerRight, child: Text(p.test(c) ? 'TTC · commande test, non facturée' : 'TTC', style: texte(12, c: kG, w: FontWeight.w600))),
      ]),
    );
  }
}

class _Plus extends StatelessWidget {
  final Prod p;
  final Map c;
  final VoidCallback? onRevenir, onSupprimer;
  const _Plus(this.p, this.c, {this.onRevenir, this.onSupprimer});
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Plus',
        color: Colors.white,
        onSelected: (v) {
          if (v == 'bon') Api.ouvrirPdf('/api/orders/${Uri.encodeComponent('${c['id']}')}/bon-commande.pdf', 'bon-${p.numero(c)}');
          if (v == 'mail') _mailClient(context, p, c);
          if (v == 'tel') launchUrl(Uri.parse('tel:${c['tel']}'));
          if (v == 'prec') onRevenir?.call();
          if (v == 'suppr') onSupprimer?.call();
          if (v == 'detail') {
            showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (s) => Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + MediaQuery.of(s).padding.bottom), child: SingleChildScrollView(child: _Resume(p, c))));
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'detail', child: Text('Voir la commande')),
          const PopupMenuItem(value: 'bon', child: Text('Bon de commande en PDF')),
          if (_v(c['email'])) const PopupMenuItem(value: 'mail', child: Text('Écrire un mail')),
          if (_v(c['tel'])) const PopupMenuItem(value: 'tel', child: Text('Appeler le client')),
          if (onRevenir != null) const PopupMenuItem(value: 'prec', child: Text('Revenir à l’étape précédente')),
          if (onSupprimer != null) PopupMenuItem(value: 'suppr', child: Text(p.test(c) ? 'Supprimer la commande test' : 'Supprimer la commande', style: texte(14, c: _rouge, w: FontWeight.w700))),
        ],
        child: Container(width: 36, height: 36, decoration: const BoxDecoration(color: kGrisBtn, shape: BoxShape.circle), child: const Icon(Icons.more_horiz_rounded, size: 19)),
      );
}

class _Onglet extends StatelessWidget {
  final String t;
  final int n;
  final bool on, petit;
  final VoidCallback onTap;
  const _Onglet(this.t, {required this.n, required this.on, required this.onTap, this.petit = false});
  @override
  Widget build(BuildContext context) => Material(
        color: on ? kV : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: BorderSide(color: on ? kN : kBord, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: petit ? 11 : 14, vertical: petit ? 7 : 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(t, style: texte(petit ? 12.5 : 13, c: kN, w: FontWeight.w800)),
              if (n > 0) ...[const SizedBox(width: 7), Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('$n', style: titre(11)))],
            ]),
          ),
        ),
      );
}

class _Chip extends StatelessWidget {
  final String t, ton;
  final Widget? icone;
  const _Chip(this.t, this.ton, {this.icone});
  @override
  Widget build(BuildContext context) {
    final (fond, c) = switch (ton) { 'v' => (kPale, kVt), 'r' => (const Color(0xFFFDE7E5), _rouge), 'o' => (const Color(0xFFFEF3C7), const Color(0xFF92400E)), _ => (kGrisBtn, kN) };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [if (icone != null) ...[icone!, const SizedBox(width: 5)], Flexible(child: Text(t, style: texte(11.5, c: c, w: FontWeight.w700), overflow: TextOverflow.ellipsis))]),
    );
  }
}

class _Statut extends StatelessWidget {
  final String t, ton;
  const _Statut(this.t, this.ton);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: ton == 'ok' ? kPale : ton == 'ko' ? const Color(0xFFFDE7E5) : const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: texte(12, c: ton == 'ok' ? kVt : ton == 'ko' ? _rouge : kN, w: FontWeight.w800)),
      );
}

class _CadreFort extends StatelessWidget {
  final Widget child;
  const _CadreFort({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
        child: child,
      );
}

class _Rond extends StatelessWidget {
  final int k;
  final bool fait, on, petit;
  const _Rond(this.k, {required this.fait, required this.on, this.petit = false});
  @override
  Widget build(BuildContext context) {
    final t = petit ? 24.0 : 26.0;
    return Container(
      width: t,
      height: t,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: on ? kN : fait ? kPale : kGrisBtn, border: fait && !on ? Border.all(color: kV, width: 2) : null, boxShadow: on ? const [BoxShadow(color: Color(0x5979FF22), spreadRadius: 4)] : null),
      child: fait && !on ? const Icon(Icons.check_rounded, size: 14, color: kVt) : Text('$k', style: titre(12, c: on ? kV : kG2)),
    );
  }
}

class _Fichier extends StatelessWidget {
  final Map f;
  final VoidCallback onTap;
  final VoidCallback? onX;
  const _Fichier(this.f, {required this.onTap, this.onX});
  @override
  Widget build(BuildContext context) {
    final nom = '${f['nom'] ?? 'fichier'}', ext = nom.contains('.') ? nom.split('.').last.toUpperCase().replaceAll('JPEG', 'JPG') : 'PDF';
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBord, width: 1.5)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(children: [
            Container(width: 42, height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(8)), child: Text(ext, style: titre(11, c: kV))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nom, style: texte(14, w: FontWeight.w700), overflow: TextOverflow.ellipsis),
                Text([_v(f['pages']) ? '${f['pages']} page${(f['pages'] as num? ?? 1) > 1 ? 's' : ''}' : null, f['format'] != null ? '${f['format']}'.toUpperCase() : null, f['papier'], _v(f['atelier']) ? 'ajouté par l’atelier' : null].where((x) => x != null && '$x'.isNotEmpty).join(' · '), style: texte(12, c: kG)),
                if (_v(f['pour'])) Container(margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(8)), child: Text('pour ${f['pour']}', style: texte(11.5, w: FontWeight.w700))),
              ]),
            ),
            const Icon(Icons.visibility_outlined, size: 18, color: kG),
            if (onX != null) IconButton(onPressed: onX, icon: const Icon(Icons.close_rounded, color: _rouge, size: 19), tooltip: 'Retirer ce fichier'),
          ]),
        ),
      ),
    );
  }
}

/// 2.2-K : une ligne de l'étape Impression : case, aperçu du fichier, caractéristiques, Ouvrir / Imprimer
class _LigneImp extends StatelessWidget {
  final Map l;
  final List<Map> fichiers;
  final String tag;
  final bool large, on;
  final VoidCallback onTap;
  final void Function(Map) ouvrir, imprimer;
  const _LigneImp({required this.l, required this.fichiers, required this.tag, required this.large, required this.on, required this.onTap, required this.ouvrir, required this.imprimer});

  static String _poids(num o) => o >= 1e6 ? '${(o / 1e6).toStringAsFixed(1).replaceAll('.', ',')} Mo' : '${(o / 1e3).round()} Ko';

  List<(String, String, int)> _carac(Map f) {
    // (libellé, valeur en gras, ton : 0 blanc, 1 noir, 2 vert)
    final cf = _m(f['config']), op = _m(f['options']);
    final r = <(String, String, int)>[];
    if (_v(f['format'])) r.add(('Format ', '${f['format']}'.toUpperCase(), 1));
    if (_v(f['papier'])) r.add(('Papier ', '${f['papier']}', 1));
    final coul = '${cf['couleur'] ?? ''}', pc = [for (final x in _l(cf['pagesCouleur'])) '$x'];
    if (coul == 'couleur') {
      r.add(('', 'Couleur', 2));
    } else if (coul.isNotEmpty) {
      r.add(('', pc.isNotEmpty ? 'Noir et blanc · couleur p. ${pc.join(', ')}' : 'Noir et blanc', 0));
    }
    if (_v(cf['recto'])) r.add(('', cf['recto'] == 'recto_verso' ? 'Recto verso' : 'Recto', cf['recto'] == 'recto_verso' ? 2 : 0));
    if (_v(f['plage'])) {
      r.add(('Pages ', '${f['plage']}'.replaceAll(',', ', '), 0));
    } else if (((f['pages'] as num?) ?? 0) > 1) {
      r.add(('Pages ', '1 à ${f['pages']}', 0));
    }
    if (((cf['parFeuille'] as num?) ?? 1) > 1) r.add(('', '${cf['parFeuille']} pages par feuille', 0));
    if (_v(cf['orientation'])) r.add(('Orientation ', '${cf['orientation']}', 0));
    if (_v(cf['taille'])) r.add(('Taille ', cf['taille'] == 'reelle' ? 'réelle' : 'adaptée', 0));
    if (_v(f['bord']) && f['bord'] != 'standard') r.add(('Bord ', '${f['bord']}', 0));
    if (f['larg'] != null && f['haut'] != null) r.add(('Sur mesure ', '${f['larg']} × ${f['haut']} mm', 0));
    final q = (f['qte'] as num?) ?? 1;
    r.add(('', '$q exemplaire${q > 1 ? 's' : ''}', 0));
    if (op['reliure'] == true) r.add(('Reliure ', '${op['reliureType'] == 'transparentes' ? 'transparente' : 'classique'}${_l(op['finitions']).contains('couverture') ? ' + couverture' : ''}', 2));
    if (op['plastification'] == true) r.add(('', 'Plastification', 2));
    return r;
  }

  Widget _vignette(Map f, double w) {
    final nom = '${f['nom'] ?? ''}', pdf = RegExp(r'\.pdf$', caseSensitive: false).hasMatch(nom) || '${f['mimetype']}' == 'application/pdf';
    final ext = pdf ? 'PDF' : (nom.contains('.') ? nom.split('.').last.toUpperCase().replaceAll('JPEG', 'JPG') : 'FICHIER');
    final pg = (f['pagesTotal'] as num?) ?? (f['pages'] as num?) ?? 0;
    final h = w * 1.36;
    return InkWell(
      onTap: () => ouvrir(f),
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned.fill(child: pdf ? FittedBox(fit: BoxFit.cover, alignment: Alignment.topCenter, child: ApercuPdf('${f['url']}', largeur: w)) : _ImgF('${f['url']}', w)),
          Positioned(left: 6, bottom: 6, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kV, width: 1.5), borderRadius: BorderRadius.circular(6)), child: Text(pdf && pg > 0 ? 'PDF · $pg p.' : ext, style: titre(10.5)))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f0 = fichiers.isEmpty ? null : fichiers.first;
    Widget chip((String, String, int) x) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: x.$3 == 1 ? const Color(0xFFEEF1EA) : x.$3 == 2 ? kD : Colors.white, border: Border.all(color: x.$3 == 1 ? const Color(0xFFDCE3D5) : x.$3 == 2 ? const Color(0xFFBDF59A) : kBord, width: 1.5), borderRadius: BorderRadius.circular(10)),
          child: Text.rich(TextSpan(style: texte(13, w: FontWeight.w500), children: [TextSpan(text: x.$1), TextSpan(text: x.$2, style: const TextStyle(fontWeight: FontWeight.w800))])),
        );
    Widget bouton(String t, IconData ic, bool vert, VoidCallback f) => BoutonM(t, f, ic: ic, vert: vert, haut: 40);   // 2.2-Z5
    final avert = [for (final f in fichiers) for (final a in _l(f['avert'])) '$a'];
    final infoF = [
      for (final f in fichiers)
        [
          '${f['nom'] ?? 'fichier'}',
          if (((f['pagesTotal'] as num?) ?? (f['pages'] as num?) ?? 0) > 0) '${f['pagesTotal'] ?? f['pages']} page${(((f['pagesTotal'] as num?) ?? (f['pages'] as num?) ?? 1) > 1) ? 's' : ''}',
          if (((f['taille'] as num?) ?? 0) > 0) _poids(f['taille'] as num),
        ].join(' · '),
    ];
    final corps = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
        Text('${l['nom'] ?? ''}${(l['qte'] ?? 1) != 1 ? ' × ${l['qte']}' : ''}', style: titre(large ? 16.5 : 15)),
        Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: kD, border: Border.all(color: kV, width: 1.5), borderRadius: BorderRadius.circular(99)), child: Text(tag, style: texte(11, w: FontWeight.w800))),
      ]),
      const SizedBox(height: 3),
      for (final t in infoF) Row(children: [const Icon(Icons.description_outlined, size: 15, color: kG), const SizedBox(width: 5), Flexible(child: Text(t, style: texte(13, c: kG), overflow: TextOverflow.ellipsis))]),
      if (fichiers.isEmpty) Text('Aucun fichier relié à cette ligne : voir l’étape Fichiers.', style: texte(13, c: kG)),
      if (f0 != null) ...[const SizedBox(height: 9), Wrap(spacing: 7, runSpacing: 7, children: [for (final x in _carac(f0)) chip(x)])],
      for (final a in avert.take(3))
        Container(
          margin: const EdgeInsets.only(top: 9),
          padding: const EdgeInsets.fromLTRB(11, 7, 11, 7),
          decoration: BoxDecoration(color: const Color(0xFFFFFBEB), border: Border.all(color: const Color(0xFFE8A33A), width: 2), borderRadius: BorderRadius.circular(12)),
          child: Text('⚠ $a', style: texte(13, c: const Color(0xFF5A3A00), w: FontWeight.w600)),
        ),
    ]);
    final boutons = f0 == null ? <Widget>[] : [bouton('Ouvrir', Icons.visibility_outlined, true, () => ouvrir(f0)), bouton('Imprimer', Icons.print_outlined, false, () => imprimer(f0))];
    return Container(
      padding: EdgeInsets.all(large ? 14 : 12),
      decoration: BoxDecoration(color: on ? const Color(0xFFF4FFEC) : Colors.white, border: Border.all(color: on ? const Color(0xFFBDF59A) : kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: large
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.only(top: 4), child: _CaseC(on))),
              const SizedBox(width: 14),
              if (f0 != null) ...[_vignette(f0, 112), const SizedBox(width: 16)],
              Expanded(child: corps),
              const SizedBox(width: 12),
              if (boutons.isNotEmpty) SizedBox(width: 132, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [for (final b in boutons) Padding(padding: const EdgeInsets.only(bottom: 8), child: b)])),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                InkWell(onTap: onTap, child: _CaseC(on)),
                const SizedBox(width: 12),
                if (f0 != null) ...[_vignette(f0, 84), const SizedBox(width: 12)],
                Expanded(child: corps),
              ]),
              if (boutons.isNotEmpty) ...[const SizedBox(height: 10), Row(children: [Expanded(child: boutons[0]), const SizedBox(width: 8), Expanded(child: boutons[1])])],
            ]),
    );
  }
}

/// Aperçu d'une photo du serveur (gardé en mémoire)
class _ImgF extends StatefulWidget {
  final String url;
  final double w;
  const _ImgF(this.url, this.w);
  @override
  State<_ImgF> createState() => _ImgFState();
}

class _ImgFState extends State<_ImgF> {
  static final _cache = <String, Future<Uint8List?>>{};
  late final Future<Uint8List?> f = _cache.putIfAbsent(widget.url, () => Api.octets(widget.url));
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
        future: f,
        builder: (_, s) => s.data == null
            ? Center(child: s.connectionState == ConnectionState.done ? const Icon(Icons.image_outlined, color: kG) : const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kN)))
            : Image.memory(s.data!, fit: BoxFit.cover, cacheWidth: (widget.w * 3).round(), errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.image_outlined, color: kG))),
      );
}

class _Coche extends StatelessWidget {
  final String t, s, tag;
  final bool on;
  final VoidCallback onTap;
  const _Coche(this.t, this.s, this.tag, {required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: on ? const Color(0xFFF6FFF0) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? const Color(0xFF79C043) : kBord, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(children: [
              _CaseC(on),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: texte(14, w: FontWeight.w700)), if (s.isNotEmpty) Text(s, style: texte(12.5, c: kG))])),
              const SizedBox(width: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: kD, border: Border.all(color: const Color(0xFF79C043), width: 1.5), borderRadius: BorderRadius.circular(99)), child: Text(tag, style: texte(11, w: FontWeight.w800))),
            ]),
          ),
        ),
      );
}

class _CaseC extends StatelessWidget {
  final bool on;
  const _CaseC(this.on);
  @override
  Widget build(BuildContext context) => Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: on ? kV : Colors.white, border: Border.all(color: on ? kV : const Color(0xFFB9C2B2), width: 2), borderRadius: BorderRadius.circular(8)),
        child: on ? const Icon(Icons.check_rounded, size: 16, color: kN) : null,
      );
}

class _ChampC extends StatelessWidget {
  final TextEditingController c;
  final String aide;
  final bool droite;
  const _ChampC(this.c, this.aide, {this.droite = false});
  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        textAlign: droite ? TextAlign.right : TextAlign.left,
        keyboardType: droite ? const TextInputType.numberWithOptions(decimal: true) : null,
        style: texte(14.5, w: FontWeight.w600),
        decoration: InputDecoration(isDense: true, hintText: aide, hintStyle: texte(13.5, c: kG2), filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kV, width: 2))),
      );
}

/// Bouton noir à texte vert (Scanner, Choisir)
class _BoutonN extends StatelessWidget {
  final String t;
  final IconData? ic;
  final VoidCallback onTap;
  final double haut;
  const _BoutonN(this.t, this.ic, this.onTap, {this.haut = 48});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: haut,
        child: Material(
          color: kN,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [if (ic != null) ...[Icon(ic, size: 19, color: kV), const SizedBox(width: 8)], Text(t, style: titre(14.5, c: kV))]),
            ),
          ),
        ),
      );
}


// ——————————————————————————————— 2.2-N : une ligne de l'étape Finition (vignette, document, finition demandée, case)
class _LigneFin extends StatelessWidget {
  final ({Map? f, Map? l, List<String> fins}) x;
  final bool on;
  final VoidCallback onTap;
  final void Function(Map) ouvrir;
  const _LigneFin({required this.x, required this.on, required this.onTap, required this.ouvrir});
  @override
  Widget build(BuildContext context) {
    final f = x.f, l = x.l;
    final pg = f == null ? 0 : ((f['pagesTotal'] as num?) ?? (f['pages'] as num?) ?? 0);
    final titreL = f != null ? '${f['nom'] ?? 'Fichier'}${pg > 0 ? ' · $pg page${pg > 1 ? 's' : ''}' : ''}' : '${l?['nom'] ?? ''}';
    final sousL = f != null && l != null ? '${l['nom'] ?? ''}${(l['qte'] ?? 1) != 1 ? ' × ${l['qte']}' : ''}' : (l != null && (l['qte'] ?? 1) != 1 ? 'Quantité ${l['qte']}' : '');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(color: on ? const Color(0xFFF4FFEC) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? const Color(0xFFBDF59A) : kMenuBord, width: 1.5)),
        child: Row(children: [
          if (f != null)
            _LigneImp(l: l ?? const {}, fichiers: [f], tag: '', large: true, on: on, onTap: onTap, ouvrir: ouvrir, imprimer: (_) {})._vignette(f, 46)
          else
            Container(width: 46, height: 62, decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(10), border: Border.all(color: kMenuBord, width: 1.5)), child: const Icon(Icons.auto_stories_outlined, color: kN)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titreL, style: texte(14.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (sousL.isNotEmpty) Text(sousL, style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in x.fins)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0xFFBDF59A), width: 1.5)),
                    child: Text(t, style: titre(12.5)),
                  ),
              ]),
            ]),
          ),
          const SizedBox(width: 12),
          _CaseC(on),
        ]),
      ),
    );
  }
}
