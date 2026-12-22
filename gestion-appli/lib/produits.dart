part of 'prisecommande.dart';

/// Produits (maquette 2.0-E validée) : le menu Produits de la Gestion web, en mode appli.
/// Familles → produits → fiche (paliers, séries et lots, photo et texte, délais, en ligne) ; calcul du prix (achat, marge, vente TTC) ;
/// nouveau produit par étapes ; Variants (papiers : grammages et couleurs, tailles, enveloppes).
/// Mêmes accès au serveur que la Gestion web : chaque enregistrement part sur Render, qui met à jour le site et l'appli client.

const _pdPlages = ['1 à 9 ex.', '10 à 99 ex.', '100 à 499 ex.', '500 à 999 ex.', '1000 ex. et +'];
const _pdPhotos = [('10x15', '10×15 brillant'), ('13x18', '13×18 brillant'), ('A4', 'A4 brillant')];
const _pdFams = [('impression', 'Impression à l’atelier'), ('supports', 'Support de com’'), ('creation', 'Création à l’atelier'), ('ephemere', 'Produit de saison'), ('cartouches', 'Cartouches et toners')];
const _pdVis = {'impression': 'impression', 'supports': 'supports', 'creation': 'creation', 'ephemere': 'saison'};
const _pdThemes = {'noel': 'Noël', 'paques': 'Pâques', 'ete': 'Été', 'halloween': 'Halloween', 'black-friday': 'Black Friday'};
const _pdGr = {'80': '80 g', '80R': '80 g recyclé', '90': '90 g', '100': '100 g', '120': '120 g', '160': '160 g', '200': '200 g', '250': '250 g', '300': '300 g', 'G135': 'Gloss 135 g'};
const _pdUsages = [('documents', 'Documents'), ('livretInt', 'Livret int.'), ('livretCouv', 'Livret couv.'), ('depliant', 'Dépliant'), ('catalogue', 'Catalogue')];
const _pdCouleurs = [('#FFFFFF', 'blanc'), ('#F3E9D2', 'ivoire'), ('#FBF3B0', 'jaune'), ('#CFE6F5', 'bleu'), ('#F8D6DE', 'rose'), ('#D5EFC9', 'vert')];
const _pdSections = {'voeux': 'Cartes de vœux', 'correspondance': 'Correspondance', 'marque-pages': 'Marque-pages', 'invitations': 'Invitations', 'stickers': 'Stickers', 'etiquettes': 'Étiquettes'};
const _pdEtapes = ['Famille', 'Le produit', 'Prix', 'Délais', 'Mettre en ligne'];

double _pdR2(num v) => (v * 100).roundToDouble() / 100;
double? _pdNum(Object? v) {
  if (v is num) return v.toDouble();
  final s = '${v ?? ''}'.replaceAll(RegExp(r'[^\d,.\-]'), '').replaceAll(',', '.');
  return s.isEmpty ? null : double.tryParse(s);
}

/// Prix de vente TTC depuis l'achat HT et la marge (marge sur le prix de vente HT : coefficient = 1 / (1 − marge))
double? _pdDepuisMarge(double? pa, double? m) => pa == null || m == null || pa < 0 || m < 0 || m >= 100 ? null : _pdR2(_pdR2(pa / (1 - m / 100)) * 1.2);
double? _pdMargeDe(double? pa, double? ttc) {
  if (pa == null || ttc == null) return null;
  final ht = _pdR2(ttc / 1.2);
  return ht > 0 ? (ht - pa) / ht * 100 : null;
}

String _pdPct(num? v) => v == null ? '—' : '${((v * 10).round() / 10).toString().replaceAll('.', ',').replaceAll(RegExp(r',0$'), '')} %';
String _pdCoef(num? v) => v == null ? '—' : v.toStringAsFixed(2).replaceAll('.', ',');
String _pdSaisie(num? v, {int d = 2}) => v == null ? '' : (d == 1 ? ((v * 10).round() / 10).toString() : v.toStringAsFixed(2)).replaceAll('.', ',');
String _pdNorm(Object? s) {
  const a = 'àâäáãéèêëíìîïóòôöõúùûüçñ', b = 'aaaaaeeeeiiiiooooouuuucn';
  var t = '${s ?? ''}'.toLowerCase();
  for (var i = 0; i < a.length; i++) {
    t = t.replaceAll(a[i], b[i]);
  }
  return t.trim();
}

Color _pdHex(Object? s) {
  final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch('${s ?? ''}');
  return m == null ? Colors.white : Color(int.parse('FF${m.group(1)}', radix: 16));
}

/// Une variante : une ligne de prix (palier, format, lot…). [p] est le produit du serveur, ou null tant qu'il n'est pas créé.
class _PdLn {
  final String lib, sous;
  final Map? p;
  final Map<String, dynamic> creer;
  const _PdLn(this.lib, this.p, {this.creer = const {}, this.sous = ''});
  String get ref => '${p?['ref'] ?? ''}';
  double? get ttc => _pdNum(p?['ttc']);
  double? get pa => _pdNum(p?['pa']);
  double? get marge => _pdNum(p?['marge']);
  bool get appli => p != null && p!['actifAppli'] != false && p!['actif'] != false;
  bool get site => p != null && p!['actifSite'] != false && p!['actif'] != false;
}

/// Un groupe de variantes (noir et blanc, couleur, une série de lots…)
class _PdGrp {
  final String titre, col, cle;
  final List<_PdLn> L;
  final bool prix;
  final Map? serie;
  const _PdGrp(this.titre, this.L, {this.col = 'Variante', this.cle = '', this.prix = true, this.serie});
}

/// Un produit de la Gestion : une carte dans la famille, une fiche
class _PdPrd {
  final String id, titre, sous, fam, grp, info;
  final IconData ic;
  final String ton;
  final List<_PdGrp> G;
  final Map? fiche;
  const _PdPrd(this.id, this.titre, this.sous, this.fam, this.ic, this.ton, this.G, {this.grp = '', this.info = '', this.fiche});
  List<_PdLn> get lignes => [for (final g in G) ...g.L];
  List<_PdLn> get crees => lignes.where((l) => l.p != null).toList();
  double? get des {
    final v = lignes.map((l) => l.ttc).whereType<double>().where((x) => x > 0).toList();
    return v.isEmpty ? null : v.reduce(math.min);
  }

  bool get support => id.startsWith('sup:');
  bool get impression => id == 'cop-a4' || id == 'cop-a3';
  bool get unique => fiche != null;
}

class Prd extends ChangeNotifier {
  static final e = Prd();
  List<Map> P = [], libres = [];
  Map vis = {}, vr = {};
  bool charge = false, pret = false;
  String msg = '', attente = '', rech = '';
  DateTime? synchro;

  /// famille : impression, supports, creation, ephemere, cartouches, variants ou lib:<clé> · vue : liste, fiche, nouveau
  String fam = 'impression', vue = 'liste', onglet = '', sousV = 'papiers';
  String? sel;
  int serieOuverte = 0;
  String? papier;

  void maj() => notifyListeners();

  Future<void> charger() async {
    charge = true;
    maj();
    final r = await Api.get('/api/produits-v2/admin');
    if (r.ok) {
      P = [for (final x in _l(_m(r.json)['produits'])) if (x is Map) x];
      msg = '';
      synchro = DateTime.now();
    } else {
      msg = r.erreur;
    }
    final v = await Api.get('/api/produits-v2/visuels');
    if (v.ok) vis = _m(v.json);
    final f = await Api.get('/api/produits-v2/admin/familles');
    if (f.ok) libres = [for (final x in _l(_m(f.json)['familles'])) if (x is Map && x['retiree'] != true) x];
    final w = await Api.get('/api/variants-v2/admin');
    if (w.ok) vr = _m(w.json);
    charge = false;
    pret = true;
    maj();
  }

  Map _visFam(String f) => _m(_m(vis['familles'])[_pdVis[f] ?? '']);
  String photoUrl(Object? cle) => RegExp(r'^produit-[a-f0-9]{32}$').hasMatch('${cle ?? ''}') ? '$base/accueil-photo/$cle' : '';
  String photoFam(String f) => f.startsWith('lib:') ? photoUrl(_m(libres.cast<Map?>().firstWhere((x) => 'lib:${x!['cle']}' == f, orElse: () => null))['photo']) : photoUrl(_visFam(f)['photo']);
  String texteFam(String f) => f.startsWith('lib:') ? '${_m(libres.cast<Map?>().firstWhere((x) => 'lib:${x!['cle']}' == f, orElse: () => null))['texte'] ?? ''}' : '${_visFam(f)['texte'] ?? ''}';
  String photoPrd(_PdPrd d) => d.fiche != null ? photoUrl(d.fiche!['photo']) : photoUrl(_m(vis['groupes'])[d.grp]);

  List<(String, String)> get familles => [..._pdFams, for (final f in libres) ('lib:${f['cle']}', '${f['nom']}')];
  String nomFam(String f) => f == 'variants' ? 'Variants' : familles.firstWhere((x) => x.$1 == f, orElse: () => (f, f)).$2;

  Iterable<Map> _de(String famille) => P.where((p) => p['famille'] == famille);
  Map? _un(bool Function(Map) t) => P.cast<Map?>().firstWhere((p) => t(p!), orElse: () => null);

  /// Les produits d'une famille, regroupés comme dans la Gestion web
  List<_PdPrd> produits(String f) {
    final B = <_PdPrd>[];
    if (f == 'impression') {
      for (final (id, fmt, nom) in [('cop-a4', 'A4A5', 'Impression A5 / A4'), ('cop-a3', 'A3', 'Impression A3')]) {
        _PdGrp g(String c, String t) => _PdGrp(t, [
              for (var i = 0; i < 5; i++)
                _PdLn(_pdPlages[i], _un((p) => p['famille'] == 'impression' && p['couleur'] == c && (p['format'] == 'A3' ? 'A3' : 'A4A5') == fmt && p['palier'] == i), creer: {'famille': 'impression', 'couleur': c, 'format': fmt, 'palier': i}),
            ], col: 'Palier', cle: c);
        B.add(_PdPrd(id, nom, fmt == 'A3' ? '10 variantes · le prix suit l’A5 / A4 × 2' : '10 variantes · N&B et couleur', f, Icons.print_outlined, 'n', [g('NB', 'Noir et blanc'), g('CO', 'Couleur')], grp: 'g|$id-nb'));
      }
      final tr = _de('traceur').toList();
      B.add(_PdPrd('traceur', 'Rouleau traceur', 'Plans et affiches · ${tr.length} formats', f, Icons.view_agenda_outlined, '', [_PdGrp('Formats', [for (final p in tr) _PdLn('${p['nom'] ?? p['ref']}', p)], col: 'Format')], grp: 'g|plan', info: 'Le prix se calcule à partir du papier et de l’encre (affiches comprises). Le réglage complet du rouleau reste dans la Gestion web.'));
      for (final (k, t, s) in [('livret', 'Livret', 'Feuilles A4 pliées, fermé A5'), ('depliant', 'Dépliant', 'A4 recto verso plié en 2'), ('catalogue', 'Catalogue', 'Feuilles A3 pliées, fermé A4')]) {
        final p = _un((x) => x['famille'] == k);
        B.add(_PdPrd(k, t, s, f, k == 'depliant' ? Icons.map_outlined : Icons.menu_book_outlined, 'v', [_PdGrp('Prix', [_PdLn('À partir de', p)], prix: false)], grp: 'g|$k', info: 'Prix calculé à partir des tarifs d’impression et des papiers : rien à saisir ici.'));
      }
      B.add(_PdPrd('photo', 'Photo', '3 formats · tirage brillant', f, Icons.image_outlined, '', [
        _PdGrp('Tirages photo', [for (final (c, l) in _pdPhotos) _PdLn(l, _un((p) => p['famille'] == 'photo' && p['format'] == c), creer: {'famille': 'photo', 'format': c})], col: 'Format'),
      ], grp: 'g|photo'));
      final lv = _de('livre').toList();
      if (lv.isNotEmpty) B.add(_PdPrd('livre', 'Livre photo', 'A5 · ${lv.length} variante${lv.length > 1 ? 's' : ''}', f, Icons.photo_album_outlined, '', [_PdGrp('Livre photo', [for (final p in lv) _PdLn('${p['nom'] ?? 'Livre photo'}', p)])], grp: 'g|livre-photo'));
    } else if (f == 'supports') {
      final par = <String, List<Map>>{};
      for (final p in _de('support')) {
        if (!_v(p['produit'])) continue;
        par.putIfAbsent('${_pdNorm(p['produit'])}|${_pdNorm(p['format'])}', () => []).add(p);
      }
      for (final e in par.entries) {
        final L = e.value, p0 = L.first, series = <String, List<Map>>{};
        for (final p in L) {
          series.putIfAbsent('${p['impression']}|${_pdNorm(p['support'])}|${_pdNorm(p['fournisseur'])}', () => []).add(p);
        }
        final G = [
          for (final s in series.values)
            _PdGrp(
              [s.first['impression'] == 'RV' ? 'Recto/verso' : 'Recto', s.first['support'], s.first['fournisseur']].where(_v).join(' · '),
              [
                for (final p in s..sort((a, b) => _nb(a['qte']).compareTo(_nb(b['qte']))))
                  _PdLn('Lot de ${p['qte'] ?? '?'}', p, sous: _nb(p['qte']) > 0 && _pdNum(p['ttc']) != null ? '${euros(_pdR2(_pdNum(p['ttc'])! / _nb(p['qte'])))} / pièce' : ''),
              ],
              col: 'Lot',
              serie: {'produit': p0['produit'], 'format': p0['format'], 'impression': s.first['impression'], 'support': s.first['support'], 'fournisseur': s.first['fournisseur']},
            ),
        ];
        final id = 'sup:${e.key}', nom = '${p0['produit']} ${p0['format'] ?? ''}'.trim();
        B.add(_PdPrd(id, nom, '${G.length} série${G.length > 1 ? 's' : ''} · ${L.length} lot${L.length > 1 ? 's' : ''}', f, Icons.sell_outlined, 'v', G, grp: 'g|sup-${_pdNorm('${p0['produit']}-${p0['format']}').replaceAll(RegExp(r'[^a-z0-9]+'), '-')}'));
      }
      final b = _un((x) => x['famille'] == 'bache');
      if (b != null) B.add(_PdPrd('bache', 'Bâche', 'Vendue au m²', f, Icons.flag_outlined, '', [_PdGrp('Bâche', [_PdLn('Au m²', b)])], grp: 'g|bache'));
    } else if (f == 'creation') {
      for (final p in _de('creation')) {
        B.add(_PdPrd('cre:${p['ref']}', '${p['nom'] ?? 'Création'}', [p['ref'], if (_m(p['creation'])['quantite'] != null) 'lot de ${_m(p['creation'])['quantite']} pièces'].where(_v).join(' · '), f, Icons.brush_outlined, '', [_PdGrp('Prix', [_PdLn('Le lot', p)])], fiche: p));
      }
    } else if (f == 'ephemere') {
      final th = <String>[];
      for (final p in _de('ephemere')) {
        if (!th.contains('${p['saison'] ?? ''}')) th.add('${p['saison'] ?? ''}');
      }
      for (final k in _m(vis['themes']).keys) {
        if (!th.contains('$k')) th.add('$k');
      }
      for (final t in th) {
        final L = _de('ephemere').where((p) => '${p['saison'] ?? ''}' == t).toList();
        B.add(_PdPrd('th:$t', nomTheme(t), L.isEmpty ? 'vide' : '${L.length} produit${L.length > 1 ? 's' : ''}', f, Icons.celebration_outlined, 'v', [_PdGrp('Produits', [for (final p in L) _PdLn('${p['nom'] ?? 'Produit'}', p)], col: 'Produit')], grp: 'g|th-$t'));
      }
    } else if (f.startsWith('lib:')) {
      final cle = f.substring(4);
      for (final p in _de('libre').where((x) => x['fl'] == cle)) {
        B.add(_PdPrd('lib:${p['ref']}', '${p['nom'] ?? 'Produit'}', '${p['ref'] ?? ''}', f, Icons.inventory_2_outlined, '', [_PdGrp('Prix', [_PdLn('À l’unité', p)])], fiche: p));
      }
    }
    return B;
  }

  String nomTheme(String k) => '${_m(_m(vis['themes'])[k])['nom'] ?? _pdThemes[k] ?? (k.isEmpty ? 'Sans thème' : k)}';

  List<_PdPrd> get tous => [for (final (f, _) in familles) if (f != 'cartouches') ...produits(f)];
  List<_PdPrd> liste() {
    final q = _pdNorm(rech);
    if (q.isEmpty) return produits(fam);
    return tous.where((d) => _pdNorm('${d.titre} ${d.sous} ${d.lignes.map((l) => l.ref).join(' ')}').contains(q)).toList();
  }

  _PdPrd? get prd {
    if (sel == null) return null;
    for (final d in rech.isEmpty ? produits(fam) : tous) {
      if (d.id == sel) return d;
    }
    return null;
  }

  int nbFam(String f) => f == 'variants' || f == 'cartouches' ? 0 : produits(f).length;

  void choisirFam(String f) {
    fam = f;
    rech = '';
    sel = null;
    vue = 'liste';
    maj();
  }

  void chercher(String q) {
    rech = q;
    maj();
  }

  void choisir(_PdPrd d) {
    sel = d.id;
    if (rech.isNotEmpty) fam = d.fam;
    maj();
  }

  void ouvrir(_PdPrd d) {
    sel = d.id;
    fam = d.fam;
    vue = 'fiche';
    onglet = d.impression ? 'NB' : 'prix';
    serieOuverte = 0;
    maj();
  }

  void retour() {
    vue = 'liste';
    maj();
  }

  // ——————————————————— enregistrements (tout part sur Render)
  Future<String?> _ok(Rep r, [String? fait]) async {
    if (!r.ok) {
      msg = r.erreur;
      maj();
      return r.erreur;
    }
    msg = fait ?? 'Enregistré · déjà à jour sur le site et l’appli.';
    return null;
  }

  void _remplacer(Object? p) {
    if (p is! Map) return;
    final i = P.indexWhere((x) => x['ref'] == p['ref']);
    if (i >= 0) {
      P[i] = p;
    } else {
      P.add(p);
    }
  }

  /// Prix d'une variante. Une impression A5 / A4 remplit aussi le palier A3 (× 2).
  Future<String?> sauverPrix(_PdLn l, double? pa, double? m, double ttc) async {
    final corps = <String, dynamic>{'pa': pa, 'marge': m, 'ttc': ttc};
    final Rep r;
    if (l.creer.isNotEmpty) {
      corps.addAll(l.creer);
      if (l.p != null) corps.addAll({'nom': l.p!['nom'], 'actifAppli': l.appli, 'actifSite': l.site});
      r = await Api.post('/api/produits-v2/admin', corps);
    } else if (l.p != null) {
      r = await Api.put('/api/produits-v2/admin/${Uri.encodeComponent(l.ref)}', corps);
    } else {
      return 'Produit inconnu.';
    }
    final e = await _ok(r, 'Prix enregistré · déjà à jour sur le site et l’appli.');
    if (e != null) return e;
    _remplacer(_m(r.json)['produit']);
    if (l.creer['famille'] == 'impression' && l.creer['format'] == 'A4A5') {
      final a3 = _un((p) => p['famille'] == 'impression' && p['couleur'] == l.creer['couleur'] && p['format'] == 'A3' && p['palier'] == l.creer['palier']);
      final r3 = await Api.post('/api/produits-v2/admin', {
        'famille': 'impression', 'couleur': l.creer['couleur'], 'format': 'A3', 'palier': l.creer['palier'],
        'pa': pa == null ? null : _pdR2(pa * 2), 'marge': m, 'ttc': _pdR2(ttc * 2),
        if (a3 != null) ...{'nom': a3['nom'], 'actifAppli': a3['actifAppli'] != false, 'actifSite': a3['actifSite'] != false},
      });
      if (r3.ok) {
        final q = _m(_m(r3.json)['produit']);
        _remplacer(q);
        msg = 'Prix enregistré. Le palier A3 suit tout seul : ${q['ref']} · ${euros(_pdNum(q['ttc']))} TTC.';
      }
    }
    maj();
    return null;
  }

  /// Interrupteur Appli ou Site d'une ou de plusieurs variantes
  Future<void> basculer(List<_PdLn> L, String canal, bool on) async {
    for (final l in L.where((x) => x.p != null)) {
      final r = await Api.put('/api/produits-v2/admin/${Uri.encodeComponent(l.ref)}', {canal == 'appli' ? 'actifAppli' : 'actifSite': on});
      if (await _ok(r, on ? 'Visible ${canal == 'appli' ? 'dans l’appli' : 'sur le site'}.' : 'Retiré ${canal == 'appli' ? 'de l’appli' : 'du site'}.') != null) return;
      _remplacer(_m(r.json)['produit']);
    }
    maj();
  }

  Future<String?> sauverDelais(_PdPrd d, Object? prepaH, Object? delai, Object? finH) async {
    for (final l in d.crees) {
      final r = await Api.put('/api/produits-v2/admin/${Uri.encodeComponent(l.ref)}', {'prepaH': prepaH, 'delai': delai, 'finH': finH});
      final e = await _ok(r, 'Délais enregistrés · déjà à jour sur le site et l’appli.');
      if (e != null) return e;
      _remplacer(_m(r.json)['produit']);
    }
    maj();
    return null;
  }

  Future<String?> sauverChamps(Map p, Map<String, dynamic> corps) async {
    final r = await Api.put('/api/produits-v2/admin/${Uri.encodeComponent('${p['ref']}')}', corps);
    final e = await _ok(r);
    if (e == null) _remplacer(_m(r.json)['produit']);
    maj();
    return e;
  }

  /// Photo : envoyée au serveur, puis rangée sur la famille, le groupe (photo du produit) ou la fiche
  Future<String?> envoyerPhoto(Uint8List b, String type, {String? famille, _PdPrd? d}) async {
    attente = 'Envoi de la photo…';
    maj();
    final rnd = math.Random();
    final cle = 'produit-${List.generate(32, (_) => '0123456789abcdef'[rnd.nextInt(16)]).join()}';
    final r = await Api.envoyerBrut('/api/accueil-photos-bin/$cle', b, type);
    attente = '';
    if (!r.ok) return _ok(r);
    final Rep r2;
    if (famille != null && famille.startsWith('lib:')) {
      r2 = await Api.put('/api/produits-v2/admin/familles/${Uri.encodeComponent(famille.substring(4))}', {'photo': cle});
    } else if (famille != null) {
      r2 = await Api.put('/api/produits-v2/admin/visuels', {'type': 'famille', 'cle': _pdVis[famille], 'photo': cle});
    } else if (d != null && d.fiche != null) {
      r2 = await Api.put('/api/produits-v2/admin/${Uri.encodeComponent('${d.fiche!['ref']}')}', {'photo': cle});
    } else {
      r2 = await Api.put('/api/produits-v2/admin/visuels', {'type': 'groupe', 'cle': d!.grp, 'photo': cle});
    }
    final e = await _ok(r2, 'Photo enregistrée · déjà à jour sur le site et l’appli.');
    if (e == null) await charger();
    return e;
  }

  Future<String?> sauverTexteFam(String f, String t) async {
    final r = f.startsWith('lib:') ? await Api.put('/api/produits-v2/admin/familles/${Uri.encodeComponent(f.substring(4))}', {'texte': t}) : await Api.put('/api/produits-v2/admin/visuels', {'type': 'famille', 'cle': _pdVis[f], 'texte': t});
    final e = await _ok(r, 'Texte enregistré · déjà à jour sur le site et l’appli.');
    if (e == null) await charger();
    return e;
  }

  Future<String?> nouvelleFamille(String nom, String code, String t) async {
    final r = await Api.post('/api/produits-v2/admin/familles', {'nom': nom, 'code': code, 'texte': t});
    final e = await _ok(r, 'Famille « $nom » créée.');
    if (e == null) {
      await charger();
      choisirFam('lib:${_m(_m(r.json)['famille'])['cle']}');
    }
    return e;
  }

  /// Un lot de support de com' (même série, ou nouvelle série)
  Future<String?> ajouterLot(Map serie, int qte, double? pa, double? m, double ttc) async {
    final r = await Api.post('/api/produits-v2/admin', {'famille': 'support', ...serie, 'qte': qte, 'pa': pa, 'marge': m, 'ttc': ttc, 'actifAppli': true, 'actifSite': true});
    final e = await _ok(r, 'Lot ajouté · déjà à jour sur le site et l’appli.');
    if (e == null) _remplacer(_m(r.json)['produit']);
    maj();
    return e;
  }

  Future<String?> modifierSerie(_PdGrp g, Map ch) async {
    for (final l in g.L.where((x) => x.p != null)) {
      final r = await Api.put('/api/produits-v2/admin/${Uri.encodeComponent(l.ref)}', ch.cast<String, dynamic>());
      final e = await _ok(r, 'Série enregistrée · déjà à jour sur le site et l’appli.');
      if (e != null) return e;
      _remplacer(_m(r.json)['produit']);
    }
    maj();
    return null;
  }

  // ——————————————————— variants · papiers
  /// Les papiers : un code (80, 120, P1…), ses fiches A5 / A4 et A3
  List<String> get papiers {
    final c = <String>[];
    for (final p in _de('grammage')) {
      if (!c.contains('${p['grammage']}')) c.add('${p['grammage']}');
    }
    int g(String x) => (_pdNum(_fichePap(x)?['gNum']) ?? double.tryParse(x.replaceAll(RegExp(r'\D'), '')) ?? 0).round();
    final base = _pdGr.keys.where(c.contains).toList(), perso = c.where((x) => !_pdGr.containsKey(x)).toList()..sort((a, b) => g(a).compareTo(g(b)));
    return [...base, ...perso];
  }

  Map? papierFiche(String c, String f) => _un((p) => p['famille'] == 'grammage' && '${p['grammage']}' == c && (p['format'] == 'A3' ? 'A3' : 'A4A5') == f);
  Map? _fichePap(String c) => papierFiche(c, 'A4A5') ?? papierFiche(c, 'A3');
  bool papierPerso(String c) => RegExp(r'^P\d+$').hasMatch(c);
  String libPapier(String c) {
    final m = _fichePap(c) ?? {};
    final g = papierPerso(c) ? '${m['gNum'] ?? '?'} g' : _pdGr[c] ?? '$c g';
    return '$g ${_v(m['nomPapier']) ? m['nomPapier'] : 'blanc'}';
  }

  Color couleurPapier(String c) => _pdHex(_fichePap(c)?['couleurPapier']);
  List<String> usagesPapier(String c) {
    final m = _fichePap(c) ?? {};
    if (m['pour'] is List) return [for (final u in m['pour'] as List) '$u'];
    const couv = ['80', '90', '100', '120', '160', '200'], cat = ['100', '120', '160', '200'];
    return ['documents', if (c == '80') 'livretInt', if (couv.contains(c)) ...['livretCouv', 'depliant'], if (cat.contains(c)) 'catalogue'];
  }

  List<_PdLn> lignesPapier(String c) => [for (final f in ['A4A5', 'A3']) if (papierFiche(c, f) != null) _PdLn(f == 'A3' ? 'A3' : 'A5 / A4', papierFiche(c, f), creer: {'famille': 'grammage', 'format': f, 'grammage': c})];

  Future<String?> sauverPapier(Map<String, dynamic> corps) async {
    final r = await Api.post('/api/produits-v2/admin/papier', corps);
    final e = await _ok(r, 'Papier ${_m(r.json)['nom'] ?? ''} ${corps['code'] == null ? 'ajouté' : 'enregistré'} : déjà à jour sur le site et l’appli.');
    if (e == null) {
      papier = null;
      await charger();
    }
    return e;
  }

  // ——————————————————— nouveau produit par étapes
  int etapeN = 1;
  Map<String, dynamic> n = {};
  Uint8List? nPhoto;
  String nType = 'image/jpeg';

  void nouveau() {
    vue = 'nouveau';
    etapeN = 1;
    nPhoto = null;
    n = {
      'fam': fam.startsWith('lib:') ? fam : fam == 'ephemere' ? 'ephemere' : 'support',
      'impression': 'RV',
      'lots': <Map<String, dynamic>>[{'qte': '100', 'pa': '', 'm': '40', 'ttc': ''}],
      'prepaH': '', 'delai': '3', 'finH': '14', 'appli': true, 'site': true, 'saison': '',
    };
    msg = '';
    maj();
  }

  bool get nSupport => n['fam'] == 'support';
  String? get manqueN {
    switch (etapeN) {
      case 2:
        if (!_v(n['nom'])) return nSupport ? 'Indique le nom du produit (ex. Flyers).' : 'Indique le nom du produit.';
        if (nSupport && !_v(n['format'])) return 'Indique le format (ex. A5 ou 85 × 55).';
        if (nSupport && !_v(n['support'])) return 'Indique le papier.';
        if (nSupport && !_v(n['fournisseur'])) return 'Indique le fournisseur.';
      case 3:
        final L = (n['lots'] as List).cast<Map>();
        if (L.isEmpty) return 'Ajoute au moins un lot.';
        for (final l in L) {
          if (nSupport && !((_pdNum(l['qte']) ?? 0) >= 1)) return 'Indique la quantité de chaque lot.';
          if (!((_pdNum(l['ttc']) ?? 0) > 0)) return 'Indique le prix TTC (ou l’achat et la marge).';
        }
    }
    return null;
  }

  void precedentN() {
    if (etapeN > 1) etapeN--;
    msg = '';
    maj();
  }

  Future<void> suivantN() async {
    final e = manqueN;
    if (e != null) {
      msg = e;
      maj();
      return;
    }
    msg = '';
    if (etapeN < 5) {
      etapeN++;
      maj();
      return;
    }
    attente = 'Création du produit…';
    maj();
    String? photo;
    if (nPhoto != null) {
      final rnd = math.Random();
      final cle = 'produit-${List.generate(32, (_) => '0123456789abcdef'[rnd.nextInt(16)]).join()}';
      if ((await Api.envoyerBrut('/api/accueil-photos-bin/$cle', nPhoto!, nType)).ok) photo = cle;
    }
    final lib = '${n['fam']}'.startsWith('lib:');
    Map? dernier;
    for (final l in (n['lots'] as List).cast<Map>()) {
      final corps = <String, dynamic>{
        'famille': lib ? 'libre' : n['fam'], if (lib) 'fl': '${n['fam']}'.substring(4),
        'nom': n['nom'], 'pa': _pdNum(l['pa']), 'marge': _pdNum(l['m']), 'ttc': _pdNum(l['ttc']),
        'actifAppli': n['appli'] == true, 'actifSite': n['site'] == true,
        if (_v(n['prepaH'])) 'prepaH': _pdNum(n['prepaH']), if (_v(n['delai'])) 'delai': _pdNum(n['delai']), if (_v(n['finH'])) 'finH': _pdNum(n['finH']),
        if (nSupport) ...{'produit': n['nom'], 'format': n['format'], 'impression': n['impression'], 'support': n['support'], 'fournisseur': n['fournisseur'], 'qte': (_pdNum(l['qte']) ?? 1).round()},
        if (n['fam'] == 'ephemere') ...{'saison': n['saison'], 'description': n['description'] ?? '', if (photo != null) 'photo': photo},
        if (lib && photo != null) 'photo': photo,
      };
      final r = await Api.post('/api/produits-v2/admin', corps);
      if (await _ok(r) != null) {
        attente = '';
        maj();
        return;
      }
      dernier = _m(r.json)['produit'];
      _remplacer(dernier);
    }
    if (nSupport && photo != null && dernier != null) {
      await Api.put('/api/produits-v2/admin/visuels', {'type': 'groupe', 'cle': 'g|sup-${_pdNorm('${n['nom']}-${n['format']}').replaceAll(RegExp(r'[^a-z0-9]+'), '-')}', 'photo': photo});
    }
    attente = '';
    await charger();
    final f = nSupport ? 'supports' : '${n['fam']}';
    fam = f;
    final id = nSupport ? 'sup:${_pdNorm(n['nom'])}|${_pdNorm(n['format'])}' : f == 'ephemere' ? 'th:${n['saison'] ?? ''}' : 'lib:${dernier?['ref']}';
    final d = produits(f).cast<_PdPrd?>().firstWhere((x) => x!.id == id, orElse: () => null);
    msg = 'Produit créé · ${dernier?['ref'] ?? ''} · déjà sur le site et l’appli.';
    if (d != null) {
      ouvrir(d);
    } else {
      vue = 'liste';
      maj();
    }
  }
}
