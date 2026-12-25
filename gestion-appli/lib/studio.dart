import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'api.dart';
import 'j_commun.dart';
import 'studio_donnees.dart';
import 'theme.dart';

// 23/12/2026 : plus de bannière sur l'accueil du site et de l'appli depuis la Gestion (Michaël passe par Claude)
final bool _accueilOk = bool.fromEnvironment('ACCUEIL_OK');

/// Studio (maquette 2.0-K validée le 23/12/2026) : créer des visuels à la charte (réseaux sociaux, impression, bannières),
/// avec l'assistant images, et mettre une bannière sur l'accueil du site et de l'appli client.
/// Les créations sont les mêmes que dans le Studio de la Gestion web.

typedef El = Map<String, dynamic>;

class St extends ChangeNotifier {
  static final e = St();

  // ——— accueil ———
  int onglet = 0;
  List<Map> creations = [];
  List<String> images = [];
  List<String> produits = [];
  bool charge = false, tous = false;
  String? erreur;

  Future<void> charger() async {
    final r = await Api.get('/api/studio/admin/creations');
    if (r.ok) {
      creations = [for (final c in (r.json['creations'] as List? ?? [])) c as Map];
      erreur = null;
    } else {
      erreur = r.erreur;
    }
    charge = true;
    notifyListeners();
    final i = await Api.get('/api/studio/admin/images');
    if (i.ok) images = [for (final x in (i.json['images'] as List? ?? [])) '${(x as Map)['cle']}'];
    notifyListeners();
  }

  Future<void> chargerProduits() async {
    if (produits.isNotEmpty) return;
    final r = await Api.get('/api/accueil-photos');
    if (r.ok) {
      produits = [for (final k in ((r.json['photos'] as Map?) ?? {}).keys) if (RegExp(r'^(produit|sup|cre|eph)').hasMatch('$k')) '$k'].take(120).toList();
      notifyListeners();
    }
  }

  void rafraichir() => notifyListeners();

  void voir(int o) {
    onglet = o;
    notifyListeners();
  }

  Future<void> supprimerCreation(String id) async {
    final r = await Api.supprimer('/api/studio/admin/creations/$id');
    if (r.ok) creations.removeWhere((c) => c['id'] == id);
    notifyListeners();
  }

  // ——— éditeur ———
  bool edition = false, capture = false, occupe = false, modifie = false, nouvelleCreation = true;
  String idc = '', nom = '', format = '', banniere = '', outil = 'Texte', dernier = '';
  int w = 1080, h = 1080, pg = 0, version = 0;
  List<Map<String, dynamic>> pages = [];
  String? sel;
  final hist = <String>[], fut = <String>[];
  final capKey = GlobalKey();

  Map<String, dynamic> get page => pages[pg];
  List get els => page['els'] as List;
  String get fond => '${page['fond'] ?? '#FFFFFF'}';
  (double, double)? get mm => impr(format);
  String get nomFormat {
    final f = groupesFmt.expand((g) => g.$2).where((g) => g.dim == format && g.w == w && g.h == h);
    if (banniere.isNotEmpty) return banniere == 'site' ? 'Bannière site' : 'Bannière appli';
    return f.isEmpty ? format : '${f.first.nom} · $format';
  }
  bool get imprime => mm != null;
  double get perdu => mm == null ? 0 : 3 * w / mm!.$1;
  double get marge => mm == null ? math.min(w, h) * 0.05 : 5 * w / mm!.$1;
  bool get fondSombre => coul(fond).computeLuminance() < 0.35;
  String get couleurTexte => fondSombre ? '#FFFFFF' : '#0D0F0D';
  El? get choisi => sel == null ? null : els.cast<El?>().firstWhere((x) => x!['id'] == sel, orElse: () => null);

  void nouveau(Fmt f) {
    idc = 'c${hexId(7)}';
    nom = f.nom;
    format = f.dim;
    banniere = f.banniere;
    w = f.w;
    h = f.h;
    pages = [
      {'fond': '#FFFFFF', 'els': <El>[]}
    ];
    _debut(f.banniere.isNotEmpty ? 'Photos' : 'Texte');
    nouvelleCreation = true;
  }

  Future<String?> ouvrir(String id) async {
    final r = await Api.get('/api/studio/admin/creations/$id');
    if (!r.ok) return r.erreur;
    final d = r.json['creation'] as Map;
    idc = id;
    nom = '${d['nom'] ?? 'Sans titre'}';
    format = '${d['format'] ?? ''}';
    w = nb(d['w'], 1080).round();
    h = nb(d['h'], 1080).round();
    final p = d['pages'] as List?;
    pages = p != null && p.isNotEmpty
        ? [for (final x in p) {'fond': '${(x as Map)['fond'] ?? '#FFFFFF'}', 'els': [for (final e in (x['els'] as List? ?? [])) Map<String, dynamic>.from(e as Map)]}]
        : [
            {'fond': '${d['fond'] ?? '#FFFFFF'}', 'els': [for (final e in (d['els'] as List? ?? [])) Map<String, dynamic>.from(e as Map)]}
          ];
    final gb = groupesFmt.expand((g) => g.$2).where((g) => g.w == w && g.h == h && g.banniere.isNotEmpty);
    banniere = gb.isEmpty ? '' : gb.first.banniere;
    _debut('Texte');
    nouvelleCreation = false;
    return null;
  }

  void _debut(String o) {
    pg = 0;
    sel = null;
    hist.clear();
    fut.clear();
    modifie = false;
    outil = o;
    edition = true;
    dernier = snap();
    ia
      ..res = []
      ..choix = -1
      ..info = null
      ..format = banniere.isNotEmpty ? 'banniere' : w > h * 1.15 ? 'paysage' : h > w * 1.15 ? 'portrait' : 'carre';
    notifyListeners();
  }

  void fermer() {
    edition = false;
    sel = null;
    notifyListeners();
    charger();
  }

  String snap() => jsonEncode({'p': pages, 'i': pg});

  /// Garde l'état pour « Annuler » après une modification
  void commit() {
    final s = snap();
    if (s == dernier) return;
    hist.add(dernier);
    if (hist.length > 60) hist.removeAt(0);
    fut.clear();
    dernier = s;
    modifie = true;
    notifyListeners();
  }

  void _restaurer(String s) {
    final o = jsonDecode(s) as Map;
    pages = [for (final p in o['p'] as List) {'fond': '${(p as Map)['fond']}', 'els': [for (final e in p['els'] as List) Map<String, dynamic>.from(e as Map)]}];
    pg = math.min((o['i'] as num).toInt(), pages.length - 1);
    if (choisi == null) sel = null;
    dernier = s;
    modifie = true;
    notifyListeners();
  }

  void annuler() {
    if (hist.isEmpty) return;
    fut.add(dernier);
    _restaurer(hist.removeLast());
  }

  void choisir(String? id) {
    sel = id;
    notifyListeners();
  }

  void setOutil(String o) {
    outil = o;
    notifyListeners();
  }

  /// Change un élément sans garder l'historique (pendant un glissé) ; commit() à la fin
  void bouger(El e, Map<String, dynamic> m) {
    e.addAll(m);
    notifyListeners();
  }

  void changer(El e, Map<String, dynamic> m) {
    e.addAll(m);
    commit();
  }

  void changerPage(String k, Object v) {
    page[k] = v;
    commit();
  }

  void renommer(String n) {
    nom = n;
    modifie = true;
    notifyListeners();
  }

  void poser(El e) {
    e['id'] = 'e${hexId(4)}';
    e['op'] ??= 1;
    els.add(e);
    sel = e['id'] as String;
    commit();
  }

  int get _base => math.sqrt(w * h).round();

  void ajouterTexte(String k) {
    const T = {
      'titre': ['Un titre', 'Outfit', 800, 0.09],
      'sous': ['Un sous-titre', 'Inter', 700, 0.055],
      'corps': ['Un paragraphe', 'Inter', 500, 0.035],
    };
    final t = T[k]!;
    final size = math.max(14, (_base * (t[3] as double)).round());
    final lw = math.min(w * 0.8, math.max(size * 8.0, w * 0.5)).round();
    poser({'t': 'text', 'txt': t[0], 'font': t[1], 'weight': t[2], 'size': size, 'color': couleurTexte, 'align': 'left', 'x': ((w - lw) / 2).round(), 'y': (h * 0.4).round(), 'w': lw});
  }

  void ajouterBadge() {
    final size = math.max(14, (_base * 0.04).round());
    final bw = (size * 6.2).round(), bh = (size * 2).round(), x = ((w - bw) / 2).round(), y = (h * 0.6).round();
    poser({'t': 'rect', 'fill': '#79FF22', 'x': x, 'y': y, 'w': bw, 'h': bh, 'radius': bh ~/ 2});
    poser({'t': 'text', 'txt': 'Un badge', 'font': 'Outfit', 'weight': 800, 'size': size, 'color': '#0D0F0D', 'align': 'center', 'x': x, 'y': (y + (bh - size * 1.2) / 2).round(), 'w': bw});
  }

  void ajouterTitreBarre() {
    final size = math.max(18, (_base * 0.08).round());
    final x = (marge + perdu).round() + size ~/ 2, y = (h * 0.42).round(), lw = (w * 0.7).round();
    poser({'t': 'rect', 'fill': '#79FF22', 'x': x - (size * 0.45).round(), 'y': y + (size * 0.15).round(), 'w': math.max(4, (size * 0.16).round()), 'h': (size * 0.95).round(), 'radius': 2});
    poser({'t': 'text', 'txt': 'Titre de la charte', 'font': 'Outfit', 'weight': 800, 'size': size, 'color': couleurTexte, 'align': 'left', 'x': x, 'y': y, 'w': lw});
  }

  void ajouterAdresse() {
    final size = math.max(12, (_base * 0.026).round()), lw = (w * 0.7).round();
    poser({'t': 'text', 'txt': 'Atelier Mika · 3 rue de la Fragonnette, Chauché\natelier-mika.fr', 'font': 'Inter', 'weight': 600, 'size': size, 'color': couleurTexte, 'align': 'left', 'x': (w * 0.08).round(), 'y': (h * 0.86).round(), 'w': lw});
  }

  void ajouterForme(String k) {
    final m = (math.min(w, h) * 0.3).round();
    final f = fondSombre ? '#79FF22' : '#0D0F0D';
    if (k == 'ligne') {
      poser({'t': 'rect', 'fill': f, 'x': (w * 0.1).round(), 'y': h ~/ 2, 'w': (w * 0.8).round(), 'h': math.max(4, (h * 0.012).round()), 'radius': 0});
    } else if (k == 'rond') {
      poser({'t': 'oval', 'fill': f, 'x': (w - m) ~/ 2, 'y': (h - m) ~/ 2, 'w': m, 'h': m});
    } else {
      poser({'t': 'rect', 'fill': f, 'x': ((w - m * 1.5) / 2).round(), 'y': (h - m) ~/ 2, 'w': (m * 1.5).round(), 'h': m, 'radius': k == 'arrondi' ? m ~/ 4 : 0});
    }
  }

  void ajouterIcone(int i) {
    final m = (math.min(w, h) * 0.2).round();
    poser({'t': 'icon', 'p': icones[i][1], 'name': icones[i][0], 'color': fondSombre ? '#79FF22' : '#0D0F0D', 'sw': 2, 'x': (w - m) ~/ 2, 'y': (h - m) ~/ 2, 'w': m, 'h': m});
  }

  void ajouterEmoji(String c) {
    final s = (math.min(w, h) * 0.2).round();
    poser({'t': 'emoji', 'ch': c, 'size': s, 'x': w ~/ 2 - s ~/ 2, 'y': h ~/ 2 - s ~/ 2, 'w': s, 'h': s});
  }

  void poserImage(String cle, int iw, int ih, {bool plein = false}) {
    double lw, lh;
    if (plein) {
      lw = w + 2 * perdu;
      lh = h + 2 * perdu;
    } else {
      final k = math.min(1.0, math.min(w * 0.6 / iw, h * 0.8 / ih));
      lw = iw * k;
      lh = ih * k;
    }
    poser({'t': 'img', 'cle': cle, 'iw': iw, 'ih': ih, 'x': ((w - lw) / 2).round(), 'y': ((h - lh) / 2).round(), 'w': lw.round(), 'h': lh.round(), 'zoom': 1, 'ox': 50, 'oy': 50, 'br': 100, 'ct': 100, 'sat': 100});
  }

  bool get bannierePleine => banniere.isNotEmpty && !els.any((x) => x['t'] == 'img');

  void supprimer(String id) {
    els.removeWhere((x) => x['id'] == id);
    if (sel == id) sel = null;
    commit();
  }

  void dupliquer(String id) {
    final e = choisi;
    if (e == null) return;
    final c = Map<String, dynamic>.from(jsonDecode(jsonEncode(e)) as Map);
    c['id'] = 'e${hexId(4)}';
    c['x'] = nb(c['x']) + 24;
    c['y'] = nb(c['y']) + 24;
    els.add(c);
    sel = c['id'] as String;
    commit();
  }

  void ordre(String id, int d) {
    final i = els.indexWhere((x) => x['id'] == id), j = i + d;
    if (i < 0 || j < 0 || j >= els.length) return;
    final x = els.removeAt(i);
    els.insert(j, x);
    commit();
  }

  void ajouterPage() {
    pages.add({'fond': fond, 'els': <El>[]});
    pg = pages.length - 1;
    sel = null;
    commit();
  }

  void allerPage(int i) {
    pg = i;
    sel = null;
    dernier = snap();
    notifyListeners();
  }

  void supprimerPage() {
    if (pages.length < 2) return;
    pages.removeAt(pg);
    pg = math.max(0, pg - 1);
    sel = null;
    commit();
  }

  // ——— vérification avant l'impression ———
  /// (prêt, message) : textes dans la marge, photos assez nettes
  (bool, String)? verifier() {
    if (!imprime) return null;
    final mg = marge;
    final probleme = <String>[];
    for (final p in pages) {
      for (final e in p['els'] as List) {
        final x = nb(e['x']), y = nb(e['y']), ew = nb(e['w']);
        if (e['t'] == 'text') {
          final tp = TextPainter(text: TextSpan(text: '${e['txt']}', style: styleTexte(e)), textDirection: TextDirection.ltr)..layout(maxWidth: math.max(10, ew));
          final eh = tp.height;
          if (x < mg - 1 || y < mg - 1 || x + ew > w - mg + 1 || y + eh > h - mg + 1) probleme.add('un texte touche la marge');
        } else if (e['t'] == 'img') {
          final iw = nb(e['iw']), ih = nb(e['ih']), eh = nb(e['h']);
          if (iw > 0 && ih > 0) {
            final k = math.max(ew / iw, eh / ih) * nb(e['zoom'], 1);
            final dpi = (w / mm!.$1) / k * 25.4;
            if (dpi < 150) probleme.add('une photo est trop petite pour être nette (${dpi.round()} dpi)');
          }
        }
      }
    }
    if (probleme.isEmpty) return (true, 'Prêt pour l’impression : textes dans la marge, photos nettes');
    return (false, 'À vérifier : ${probleme.toSet().join(' ; ')}');
  }

  // ——— rendu, enregistrement, téléchargement ———
  /// Image PNG d'une page (avec le fond perdu pour l'impression)
  Future<Uint8List?> rendre(int k, double ratio) async {
    final ancien = pg, ancienSel = sel;
    capture = true;
    sel = null;
    pg = k;
    notifyListeners();
    await WidgetsBinding.instance.endOfFrame;
    final ctx = capKey.currentContext;
    if (ctx == null) {
      capture = false;
      pg = ancien;
      sel = ancienSel;
      notifyListeners();
      return null;
    }
    for (final e in els) {
      if (e['t'] == 'img' && ctx.mounted) {
        try {
          await precacheImage(NetworkImage(urlImg('${e['cle']}')), ctx);
        } catch (_) {}
      }
    }
    await Future.delayed(const Duration(milliseconds: 80));
    await WidgetsBinding.instance.endOfFrame;
    Uint8List? out;
    try {
      final ro = capKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      final img = await ro!.toImage(pixelRatio: ratio);
      out = (await img.toByteData(format: ui.ImageByteFormat.png))?.buffer.asUint8List();
    } catch (_) {}
    capture = false;
    pg = ancien;
    sel = ancienSel;
    notifyListeners();
    return out;
  }

  Future<String?> enregistrer() async {
    occupe = true;
    notifyListeners();
    try {
      final png = await rendre(0, math.min(1, 480 / (w + 2 * perdu)));
      var apercu = '';
      if (png != null) {
        final (b, type) = await allegerRendu(png, jpeg: true, qualite: 80);
        if ((await Api.envoyerBrut('/api/accueil-photos-bin/stu-ap-$idc', b, type)).ok) apercu = 'stu-ap-$idc';
      }
      final r = await Api.put('/api/studio/admin/creations/$idc', {
        'creation': {'nom': nom, 'format': format, 'w': w, 'h': h, 'fond': pages[0]['fond'], 'els': pages[0]['els'], 'pages': pages, 'apercu': apercu}
      });
      if (!r.ok) return r.erreur;
      modifie = false;
      nouvelleCreation = false;
      version++;
      return null;
    } finally {
      occupe = false;
      notifyListeners();
    }
  }

  String get nomFichier {
    final s = nom.replaceAll(RegExp(r'[àâä]'), 'a').replaceAll(RegExp(r'[éèêë]'), 'e').replaceAll(RegExp(r'[îï]'), 'i').replaceAll(RegExp(r'[ôö]'), 'o').replaceAll(RegExp(r'[ùûü]'), 'u').replaceAll('ç', 'c');
    final t = s.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim().replaceAll(RegExp(r'\s+'), '-');
    return t.isEmpty ? 'creation' : t;
  }

  /// Impression : un PDF avec toutes les pages et 3 mm de fond perdu ; sinon une image PNG (ou un PDF si plusieurs pages)
  Future<String?> telecharger() async {
    occupe = true;
    notifyListeners();
    try {
      final m = mm;
      if (m == null && pages.length == 1) {
        final png = await rendre(0, 1);
        if (png == null) return 'Rendu impossible.';
        return await Api.ouvrirOctets(png, '$nomFichier.png');
      }
      final doc = pw.Document();
      final ech = m == null ? 1.0 : math.min(300 / 25.4 / (w / m.$1), 5200 / (math.max(w, h) + 2 * perdu));
      for (var k = 0; k < pages.length; k++) {
        final png = await rendre(k, ech);
        if (png == null) return 'Rendu impossible.';
        final f = m == null ? PdfPageFormat(w.toDouble(), h.toDouble()) : PdfPageFormat((m.$1 + 6) * PdfPageFormat.mm, (m.$2 + 6) * PdfPageFormat.mm);
        doc.addPage(pw.Page(pageFormat: f, margin: pw.EdgeInsets.zero, build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.fill)));
      }
      return await Api.ouvrirOctets(await doc.save(), '$nomFichier.pdf');
    } finally {
      occupe = false;
      notifyListeners();
    }
  }

  /// Envoie une image dans « Mes images » ; retourne sa clé
  Future<String?> envoyerImage(Uint8List b, String type) async {
    final cle = 'studio-${hexId(10)}';
    final r = await Api.envoyerBrut('/api/accueil-photos-bin/$cle', b, type);
    if (!r.ok) return null;
    images.insert(0, cle);
    return cle;
  }

  Future<String?> importer(Uint8List brut) async {
    occupe = true;
    notifyListeners();
    try {
      final p = await preparerImage(brut);
      if (p == null) return 'Image illisible (JPG, PNG ou WebP).';
      final cle = await envoyerImage(p.$1, p.$2);
      if (cle == null) return 'Envoi de l’image impossible.';
      poserImage(cle, p.$3, p.$4, plein: bannierePleine);
      return null;
    } finally {
      occupe = false;
      notifyListeners();
    }
  }

  Future<void> depuisCle(String cle) async {
    try {
      final c = Completer<ui.Image>();
      final s = NetworkImage(urlImg(cle)).resolve(ImageConfiguration.empty);
      late ImageStreamListener l;
      l = ImageStreamListener((i, _) {
        if (!c.isCompleted) c.complete(i.image);
        s.removeListener(l);
      }, onError: (e, _) {
        if (!c.isCompleted) c.completeError(e);
        s.removeListener(l);
      });
      s.addListener(l);
      final i = await c.future.timeout(const Duration(seconds: 30));
      poserImage(cle, i.width, i.height, plein: bannierePleine);
    } catch (_) {}
  }

  /// Logo Atelier Mika (blanc et vert sur fond sombre, noir et vert sur fond clair), envoyé une fois dans « Mes images »
  Future<String?> ajouterLogo() async {
    occupe = true;
    notifyListeners();
    try {
      final blanc = fondSombre;
      final cle = blanc ? 'studio-logo-blanc-vert' : 'studio-logo-noir-vert';
      final info = await vg.loadPicture(SvgAssetLoader(blanc ? 'assets/logo/logo-long-blanc-vert.svg' : 'assets/logo/logo-long-noir-vert.svg'), null);
      const lw = 1600.0;
      final k = lw / info.size.width, lh = info.size.height * k;
      final rec = ui.PictureRecorder();
      ui.Canvas(rec)
        ..scale(k)
        ..drawPicture(info.picture);
      final img = await rec.endRecording().toImage(lw.round(), lh.round());
      info.picture.dispose();
      final png = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      if (!(await Api.envoyerBrut('/api/accueil-photos-bin/$cle', png, 'image/png')).ok) return 'Envoi du logo impossible.';
      final cw = math.min(w * 0.4, 600.0), ch = cw * lh / lw;
      poser({'t': 'img', 'cle': cle, 'iw': lw.round(), 'ih': lh.round(), 'x': (marge + perdu).round(), 'y': (h - marge - perdu - ch).round(), 'w': cw.round(), 'h': ch.round(), 'zoom': 1, 'ox': 50, 'oy': 50, 'br': 100, 'ct': 100, 'sat': 100});
      return null;
    } catch (_) {
      return 'Logo indisponible.';
    } finally {
      occupe = false;
      notifyListeners();
    }
  }

  /// Retouche de la photo choisie : « fond » (enlever un fond uni) ou « ameliorer »
  Future<String?> retoucher(String quoi) async {
    final e = choisi;
    if (e == null || e['t'] != 'img') return 'Choisis d’abord une photo dans la création.';
    occupe = true;
    notifyListeners();
    try {
      final b = await Api.octets('/accueil-photo/${e['cle']}');
      if (b == null) return 'Photo introuvable.';
      final out = quoi == 'fond' ? await enleverFond(b) : await ameliorerImage(b);
      if (out == null) return 'Retouche impossible.';
      final type = out[0] == 0x89 ? 'image/png' : 'image/jpeg';
      final cle = await envoyerImage(out, type);
      if (cle == null) return 'Envoi de la photo impossible.';
      changer(e, {'cle': cle});
      return null;
    } finally {
      occupe = false;
      notifyListeners();
    }
  }

  // ——— bannière sur l'accueil (site et appli client) ———
  Future<String?> publierBanniere(Uint8List png, String du, String au) async {
    occupe = true;
    notifyListeners();
    try {
      final (b, type) = await allegerRendu(png);
      final cle = 'banniere-${hexId(32)}';
      if (!(await Api.envoyerBrut('/api/accueil-photos-bin/$cle', b, type)).ok) return 'Envoi de la bannière impossible.';
      final r = await Api.get('/api/site/admin/bannieres');
      if (!r.ok) return r.erreur;
      final L = [for (final x in (r.json['bannieres'] as List? ?? [])) x as Map];
      L.insert(0, {'id': hexId(16), 'cle': cle, 'cleApp': banniere == 'appli' ? cle : '', 'titre': nom, 'lien': '', 'du': du, 'au': au, 'actif': true, 'seule': au.isNotEmpty});
      final p = await Api.put('/api/site/admin/bannieres', {'bannieres': L.take(12).toList()});
      return p.ok ? null : p.erreur;
    } finally {
      occupe = false;
      notifyListeners();
    }
  }

  // ——— assistant images ———
  final ia = _Ia();

  Future<void> infoIa() async {
    final r = await Api.get('/api/studio/admin/generer');
    if (r.ok) {
      ia.cle = r.json['cle'] == true;
      ia.nb = (r.json['nb'] as num?)?.toInt();
      notifyListeners();
    }
  }

  Future<void> generer() async {
    if (ia.prompt.text.trim().length < 3) {
      ia.info = 'Décris l’image à créer.';
      notifyListeners();
      return;
    }
    ia
      ..occupe = true
      ..info = null
      ..res = []
      ..choix = -1;
    notifyListeners();
    final r = await Api.postLong('/api/studio/admin/generer', {'prompt': ia.prompt.text.trim(), 'style': ia.style, 'format': ia.format, 'n': 4});
    ia.occupe = false;
    if (r.ok) {
      ia.res = [for (final s in (r.json['images'] as List? ?? [])) depuisDataUrl('$s')].whereType<Uint8List>().toList();
      ia.choix = ia.res.isEmpty ? -1 : 0;
      ia.nb = (r.json['nb'] as num?)?.toInt() ?? ia.nb;
    } else {
      ia.info = r.erreur;
    }
    notifyListeners();
  }

  /// L'image choisie : dans la création (dans=true) ou seulement dans « Mes images »
  Future<String?> garderIa({required bool dans}) async {
    if (ia.choix < 0 || ia.choix >= ia.res.length) return 'Choisis une image.';
    occupe = true;
    notifyListeners();
    try {
      final p = await preparerImage(ia.res[ia.choix]);
      if (p == null) return 'Image illisible.';
      final cle = await envoyerImage(p.$1, p.$2);
      if (cle == null) return 'Envoi de l’image impossible.';
      if (dans) {
        poserImage(cle, p.$3, p.$4, plein: bannierePleine);
        ia.res = [];
        ia.choix = -1;
      }
      return null;
    } finally {
      occupe = false;
      notifyListeners();
    }
  }
}

class _Ia {
  final prompt = TextEditingController();
  String style = 'photo', format = 'carre';
  List<Uint8List> res = [];
  int choix = -1;
  bool occupe = false;
  bool? cle;
  int? nb;
  String? info;
}

TextStyle styleTexte(Map e) {
  final wt = nb(e['weight'], 400);
  return GoogleFonts.getFont('${e['font']}' == 'Inter' ? 'Inter' : 'Outfit', fontSize: nb(e['size'], 40), fontWeight: FontWeight.values[((wt / 100).round() - 1).clamp(0, 8)], color: coul(e['color'], kN), height: 1.2);
}

bool get _large => WidgetsBinding.instance.platformDispatcher.views.first.physicalSize.width / WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio >= kLarge;

/// Ouvre une création (ou en crée une) : dans la page sur Chromebook, en plein écran sur téléphone
Future<void> ouvrirEditeur(BuildContext context, {Fmt? f, String? id}) async {
  if (f != null) {
    St.e.nouveau(f);
  } else if (id != null) {
    final err = await St.e.ouvrir(id);
    if (err != null) {
      if (context.mounted) message(context, err);
      return;
    }
  }
  if (!context.mounted) return;
  if (!(MediaQuery.of(context).size.width >= kLarge)) {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StudioTel()));
    St.e.fermer();
  }
}

Future<void> quitterEditeur(BuildContext context) async {
  if (St.e.modifie && !await jConfirmer(context, 'Quitter sans enregistrer ?', 'Les dernières modifications de « ${St.e.nom} » seront perdues.', oui: 'Quitter')) return;
  if (!context.mounted) return;
  if (Navigator.of(context).canPop() && !_large) {
    Navigator.of(context).pop();
  } else {
    St.e.fermer();
  }
}

/// Choix d'un format (bouton « Nouvelle création »)
Future<void> choisirFormat(BuildContext context, {void Function(Fmt)? apres}) async {
  final large = MediaQuery.of(context).size.width >= kLarge;
  Widget liste(BuildContext c) => ListView(padding: const EdgeInsets.all(16), shrinkWrap: true, children: [
        for (final g in groupesFmt) ...[
          JLib(g.$1),
          GridView(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: large ? 5 : 2, mainAxisSpacing: 8, crossAxisSpacing: 8, mainAxisExtent: 140),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final f in g.$2) _TuileFmt(f, onTap: () => Navigator.of(c).pop(f))],
          ),
          const SizedBox(height: 10),
        ],
        _FormatLibre(onOk: (f) => Navigator.of(c).pop(f)),
      ]);
  final f = large
      ? await showDialog<Fmt>(context: context, builder: (c) => Dialog(backgroundColor: kFond, child: SizedBox(width: 820, height: 620, child: Column(children: [Padding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 0), child: JTitre('Nouvelle création', droite: IconButton(onPressed: () => Navigator.of(c).pop(), icon: const Icon(Icons.close)))), Expanded(child: liste(c))]))))
      : await showModalBottomSheet<Fmt>(context: context, isScrollControlled: true, backgroundColor: kFond, builder: (c) => SizedBox(height: MediaQuery.of(c).size.height * 0.85, child: Column(children: [Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: JTitre('Nouvelle création')), Expanded(child: liste(c))])));
  if (f == null || !context.mounted) return;
  if (apres != null) return apres(f);
  await ouvrirEditeur(context, f: f);
}

class _FormatLibre extends StatefulWidget {
  final ValueChanged<Fmt> onOk;
  const _FormatLibre({required this.onOk});
  @override
  State<_FormatLibre> createState() => _FormatLibreState();
}

class _FormatLibreState extends State<_FormatLibre> {
  final lw = TextEditingController(), lh = TextEditingController();
  int unite = 0;
  @override
  Widget build(BuildContext context) => JCarte(
        large: false,
        titre: 'Format libre',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          JSeg(const ['En mm (impression)', 'En px (écran)'], unite, (i) => setState(() => unite = i)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: JChamp(lw, aide: 'Largeur', clavier: TextInputType.number)),
            const SizedBox(width: 8),
            Expanded(child: JChamp(lh, aide: 'Hauteur', clavier: TextInputType.number)),
            const SizedBox(width: 8),
            JBouton('Créer', () {
              final a = double.tryParse(lw.text.replaceAll(',', '.')) ?? 0, b = double.tryParse(lh.text.replaceAll(',', '.')) ?? 0;
              if (unite == 0) {
                if (a < 20 || b < 20 || a > 1500 || b > 1500) return message(context, 'Entre 20 et 1500 mm.');
                final mx = math.max(a, b), k = (mx <= 150 ? 300 : 150) / 25.4;
                widget.onOk(Fmt('Format libre', '${a.toStringAsFixed(0)} × ${b.toStringAsFixed(0)} mm', (a * k).round(), (b * k).round()));
              } else {
                if (a < 50 || b < 50 || a > 8000 || b > 8000) return message(context, 'Entre 50 et 8000 px.');
                widget.onOk(Fmt('Format libre', '${a.round()} × ${b.round()} px', a.round(), b.round()));
              }
            }, style: JStyle.noir),
          ]),
        ]),
      );
}

// ———————————————————————————————— Accueil du Studio ————————————————————————————————

class Studio extends StatefulWidget {
  final bool large;
  const Studio({super.key, required this.large});
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> {
  @override
  void initState() {
    super.initState();
    St.e.charger();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: St.e,
        builder: (context, _) {
          final e = St.e, large = widget.large;
          if (large && e.edition) return _Editeur();
          return JPage(
            large: large,
            onglets: JOnglets([('Créer', 0), ('Mes créations', e.creations.length), ('Mes images', e.images.length)], e.onglet, e.voir, large: large),
            aide: 'Tout est enregistré sur le serveur : tu reprends une création sur le Chromebook ou sur le téléphone.',
            basTel: JBouton('Nouvelle création', () => choisirFormat(context), ic: Icons.add_rounded, style: JStyle.vert, haut: 50, plein: true),
            corps: !e.charge
                ? const Center(child: ChargementM())
                : e.erreur != null && e.creations.isEmpty
                    ? JEtat(erreur: e.erreur, reessayer: e.charger)
                    : switch (e.onglet) { 1 => _MesCreations(large: large), 2 => _MesImages(large: large), _ => _Creer(large: large) },
          );
        },
      );
}

class EnTeteStudio extends StatelessWidget {
  const EnTeteStudio({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: St.e,
        builder: (context, _) {
          final e = St.e;
          if (!e.edition) {
            return Row(children: [
              const TraitVert(h: 22),
              const SizedBox(width: 10),
              Text('Studio', style: titre(23)),
              const Spacer(),
              JBouton('Nouvelle création', () => choisirFormat(context), ic: Icons.add_rounded, style: JStyle.vert, haut: 42),
              const SizedBox(width: 12),
            ]);
          }
          return Row(children: [
            JBouton('Studio', () => quitterEditeur(context), ic: Icons.chevron_left_rounded, haut: 42),
            const SizedBox(width: 14),
            const TraitVert(h: 22),
            const SizedBox(width: 10),
            Flexible(flex: 4, child: Text(e.nom, style: titre(21), maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 12),
            Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6), decoration: BoxDecoration(color: const Color(0xFFF1F3EE), borderRadius: BorderRadius.circular(99)), child: Text(e.nomFormat, style: texte(12, w: FontWeight.w700, c: const Color(0xFF3A3F3A)), maxLines: 1)),
            const SizedBox(width: 10),
            if (!e.modifie && !e.nouvelleCreation) Row(children: [const Icon(Icons.check_rounded, size: 15, color: kVt), const SizedBox(width: 4), Text('Enregistré', style: texte(12, c: kVt, w: FontWeight.w600))]),
            const Spacer(),
            JBouton('Annuler', e.hist.isEmpty ? null : e.annuler, ic: Icons.undo_rounded, haut: 42),
            const SizedBox(width: 8),
            JBouton('Télécharger', e.occupe ? null : () => _telecharger(context), ic: Icons.download_rounded, haut: 42),
            if (_accueilOk && e.banniere.isNotEmpty) ...[const SizedBox(width: 8), JBouton('Mettre sur l’accueil', e.occupe ? null : () => mettreSurAccueil(context), ic: Icons.public_rounded, style: JStyle.vert, haut: 42)],
            const SizedBox(width: 8),
            JBouton('Enregistrer', () => _enregistrer(context), ic: Icons.save_outlined, style: JStyle.noir, haut: 42, occupe: e.occupe),
            const SizedBox(width: 4),
          ]);
        },
      );
}

Future<void> _enregistrer(BuildContext context) async {
  final err = await St.e.enregistrer();
  if (context.mounted) message(context, err ?? 'Enregistré ✓ — retrouve-la dans « Mes créations »');
}

Future<void> _telecharger(BuildContext context) async {
  final err = await St.e.telecharger();
  if (err != null && context.mounted) message(context, err);
}

class _TuileFmt extends StatelessWidget {
  final Fmt f;
  final VoidCallback onTap;
  final bool sel;
  const _TuileFmt(this.f, {required this.onTap, this.sel = false});
  @override
  Widget build(BuildContext context) {
    final r = f.w / f.h;
    const m = 42.0;
    final cw = r >= 1 ? math.min(m * 1.5, m * r) : m * r, ch = r >= 1 ? math.min(m * 1.5, m * r) / r : m;
    return Container(
      decoration: BoxDecoration(boxShadow: sel ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null, color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: sel ? kN : kJBord, width: sel ? 2 : 1.5), ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                height: MediaQuery.of(context).size.width >= kLarge ? 62 : 52,
                width: double.infinity,
                decoration: BoxDecoration(color: const Color(0xFFF1F3EE), borderRadius: BorderRadius.circular(10)),
                alignment: Alignment.center,
                child: Container(width: cw, height: ch, decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(3))),
              ),
              const SizedBox(height: 8),
              Text(f.nom, style: titre(12.5), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Text(f.dim, style: texte(11, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Vignette extends StatelessWidget {
  final Map c;
  final VoidCallback onTap;
  final VoidCallback? onSuppr;
  const _Vignette(this.c, {required this.onTap, this.onSuppr});
  @override
  Widget build(BuildContext context) {
    final ap = '${c['apercu'] ?? ''}';
    final maj = DateTime.fromMillisecondsSinceEpoch(nb(c['maj']).toInt());
    final auj = DateTime.now();
    final quand = maj.year == auj.year && maj.month == auj.month && maj.day == auj.day
        ? 'aujourd’hui'
        : maj.year == auj.year && maj.month == auj.month && maj.day == auj.day - 1
            ? 'hier'
            : '${maj.day.toString().padLeft(2, '0')}/${maj.month.toString().padLeft(2, '0')}';
    final f = groupesFmt.expand((g) => g.$2).where((g) => g.dim == '${c['format']}');
    return InkWell(
      onTap: onTap,
      onLongPress: onSuppr,
      borderRadius: BorderRadius.circular(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14), border: Border.all(color: kJBord, width: 1.5)),
            padding: const EdgeInsets.all(8),
            clipBehavior: Clip.antiAlias,
            child: Stack(children: [
              Positioned.fill(child: ap.isEmpty ? const Icon(Icons.image_outlined, color: kG2) : Image.network('${urlImg(ap)}?v=${c['maj']}', fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined, color: kG2))),
              if (onSuppr != null)
                Positioned(
                  top: 0,
                  right: 0,
                  child: PopupMenuButton<int>(
                    icon: Container(width: 26, height: 26, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.more_horiz, size: 18)),
                    padding: EdgeInsets.zero,
                    onSelected: (_) => onSuppr!(),
                    itemBuilder: (_) => [PopupMenuItem(value: 1, child: Text('Supprimer', style: texte(13, c: kJRouge, w: FontWeight.w700)))],
                  ),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 5),
        Text('${c['nom']}', style: texte(12.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
        Text('${f.isEmpty ? c['format'] : f.first.banniere == 'site' ? 'Bannière site' : f.first.banniere == 'appli' ? 'Bannière appli' : f.first.nom} · $quand', style: texte(11, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

Future<void> _supprimerCreation(BuildContext context, Map c) async {
  if (!await jConfirmer(context, 'Supprimer « ${c['nom']} » ?', 'La création est effacée du Studio (web et appli). Cette action ne peut pas être annulée.', oui: 'Supprimer')) return;
  await St.e.supprimerCreation('${c['id']}');
}

class _Creer extends StatelessWidget {
  final bool large;
  const _Creer({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = St.e;
    Widget groupe((String, List<Fmt>) g, int n, int col) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.only(top: 4, bottom: 8), child: Text(g.$1.toUpperCase(), style: etiquette(11, c: kVt))),
          GridView(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: col, mainAxisSpacing: 8, crossAxisSpacing: 10, mainAxisExtent: large ? 140 : 126),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final f in g.$2.take(n)) _TuileFmt(f, sel: f.nom == 'Flyer A5', onTap: () => ouvrirEditeur(context, f: f))],
          ),
          const SizedBox(height: 10),
        ]);
    final reprendre = e.creations.take(large ? 6 : 3).toList();
    final grille = LayoutBuilder(
      builder: (_, bx) => GridView(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 12, crossAxisSpacing: 10, mainAxisExtent: (bx.maxWidth - 20) / 3 + 42),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final c in reprendre) _Vignette(c, onTap: () => ouvrirEditeur(context, id: '${c['id']}'))],
      ),
    );
    if (!large) {
      return ListView(children: [
        if (reprendre.isNotEmpty) ...[Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('REPRENDRE', style: etiquette(11, c: kVt))), grille, const SizedBox(height: 10)],
        for (final g in groupesFmt) groupe(g, 99, 2),
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        flex: 135,
        child: ListView(children: [
          for (final g in groupesFmt) groupe(g, e.tous ? 99 : 4, 4),
          if (!e.tous)
            InkWell(
              onTap: () {
                e.tous = true;
                e.rafraichir();
              },
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('+ 6 autres formats d’impression et « Format libre » (taille en mm ou en px)', style: texte(12.5, c: kG, w: FontWeight.w600))),
            )
          else
            _FormatLibre(onOk: (f) => ouvrirEditeur(context, f: f)),
        ]),
      ),
      const SizedBox(width: 16),
      Expanded(
        flex: 100,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(right: 6, bottom: 8),
          child: JCarte(
            titre: 'Reprendre',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (reprendre.isEmpty) Text('Tes créations enregistrées apparaîtront ici.', style: texte(13, c: kG)) else grille,
              const SizedBox(height: 12),
              JBouton('Voir toutes mes créations', () => e.voir(1)),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _MesCreations extends StatelessWidget {
  final bool large;
  const _MesCreations({required this.large});
  @override
  Widget build(BuildContext context) {
    final l = St.e.creations;
    if (l.isEmpty) return Center(child: Text('Aucune création pour le moment : choisis un format dans « Créer ».', style: texte(14, c: kG)));
    final n = large ? 6 : 3;
    return LayoutBuilder(
      builder: (_, bx) => GridView(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: n, mainAxisSpacing: 14, crossAxisSpacing: 12, mainAxisExtent: (bx.maxWidth - 12 * (n - 1)) / n + 42),
      children: [for (final c in l) _Vignette(c, onTap: () => ouvrirEditeur(context, id: '${c['id']}'), onSuppr: () => _supprimerCreation(context, c))],
    ));
  }
}

class _MesImages extends StatelessWidget {
  final bool large;
  const _MesImages({required this.large});
  @override
  Widget build(BuildContext context) {
    final l = St.e.images;
    if (l.isEmpty) return Center(child: Text('Les images envoyées ou créées par l’assistant arrivent ici.', style: texte(14, c: kG)));
    return GridView.count(
      crossAxisCount: large ? 7 : 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: [
        for (final k in l)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _ouvrirImage(context, k),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14), border: Border.all(color: kJBord, width: 1.5)),
              child: Image.network(urlImg(k), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined, color: kG2)),
            ),
          ),
      ],
    );
  }
}

Future<void> _ouvrirImage(BuildContext context, String cle) async {
  final r = await showDialog<int>(
    context: context,
    builder: (c) => Dialog(
      backgroundColor: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.6), child: Image.network(urlImg(cle), fit: BoxFit.contain)),
          const SizedBox(height: 12),
          Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
            JBouton('Fermer', () => Navigator.of(c).pop()),
            JBouton('Télécharger', () => Navigator.of(c).pop(1), ic: Icons.download_rounded),
            JBouton('Créer avec cette image', () => Navigator.of(c).pop(2), ic: Icons.add_rounded, style: JStyle.noir),
          ]),
        ]),
      ),
    ),
  );
  if (!context.mounted) return;
  if (r == 1) {
    final b = await Api.octets('/accueil-photo/$cle');
    if (b != null) await Api.ouvrirOctets(b, '$cle.${b.isNotEmpty && b[0] == 0x89 ? 'png' : 'jpg'}');
  } else if (r == 2) {
    await choisirFormat(context, apres: (f) async {
      St.e.nouveau(f);
      await St.e.depuisCle(cle);
      if (context.mounted) await ouvrirEditeur(context);
    });
  }
}

// ———————————————————————————————— Éditeur (Chromebook) ————————————————————————————————

const _outils = [('Texte', Icons.title_rounded), ('Photos', Icons.image_outlined), ('Formes', Icons.category_outlined), ('Fond', Icons.format_color_fill_rounded), ('Assistant', Icons.auto_awesome_outlined), ('Calques', Icons.layers_outlined)];
const _fondEd = Color(0xFFE9ECE5);

class _Editeur extends StatelessWidget {
  _Editeur();
  @override
  Widget build(BuildContext context) {
    final e = St.e;
    return Container(
      color: _fondEd,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          width: 78,
          decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: kJBord, width: 1.5))),
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(children: [
            for (final o in _outils)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: GestureDetector(
                  onTap: () => e.setOutil(o.$1),
                  child: Container(
                    margin: const EdgeInsets.only(right: 3, bottom: 2),
                    decoration: e.outil == o.$1 ? BoxDecoration(color: kD, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kV, offset: Offset(3, 3))]) : BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.transparent, width: 2)),
                    child: SizedBox(width: 60, child: Padding(padding: const EdgeInsets.fromLTRB(0, 8, 0, 6), child: Column(children: [Icon(o.$2, size: 21, color: e.outil == o.$1 ? kN : kG), const SizedBox(height: 4), Text(o.$1, style: texte(11, c: e.outil == o.$1 ? kN : kG, w: FontWeight.w700))]))),
                  ),
                ),
              ),
          ]),
        ),
        Container(
          width: e.outil == 'Assistant' ? 270 : 236,
          decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: kJBord, width: 1.5))),
          padding: const EdgeInsets.all(14),
          child: _Panneau(e.outil),
        ),
        Expanded(child: _Zone(large: true)),
        if (e.outil != 'Assistant' || (e.ia.res.isEmpty && !e.ia.occupe)) Container(
          width: 262,
          decoration: const BoxDecoration(color: Colors.white, border: Border(left: BorderSide(color: kJBord, width: 1.5))),
          padding: const EdgeInsets.all(14),
          child: _Proprietes(),
        ),
      ]),
    );
  }
}

class _Titre extends StatelessWidget {
  final String t;
  const _Titre(this.t);
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [Transform(transform: Matrix4.skewX(-0.28), child: Container(width: 5, height: 16, color: kV)), const SizedBox(width: 8), Flexible(child: Text(t, style: titre(16)))]));
}

class _Ajout extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final bool vert;
  const _Ajout(this.child, this.onTap, {this.vert = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: vert ? kV : Colors.white,
          shape: vert ? const StadiumBorder() : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kJBord, width: 1.5)),
          child: InkWell(customBorder: vert ? const StadiumBorder() : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), child: child)),
        ),
      );
}

class _Puce extends StatelessWidget {
  final String t;
  final bool on;
  final VoidCallback? onTap;
  final IconData? ic;
  final Color? c;
  const _Puce(this.t, this.onTap, {this.on = false, this.ic, this.c});
  @override
  Widget build(BuildContext context) => Material(
        color: on ? kV : Colors.white,
        shape: StadiumBorder(side: BorderSide(color: on ? kN : kJBord, width: 1.5)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (ic != null) ...[Icon(ic, size: 14, color: on ? kN : (c ?? kN)), const SizedBox(width: 5)],
              Text(t, style: texte(12, c: on ? kN : (onTap == null ? kG2 : c ?? kN), w: FontWeight.w700)),
            ]),
          ),
        ),
      );
}

Future<void> _act(BuildContext context, Future<String?> f) async {
  final err = await f;
  if (err != null && context.mounted) message(context, err);
}

class _Panneau extends StatelessWidget {
  final String outil;
  const _Panneau(this.outil);
  @override
  Widget build(BuildContext context) {
    final e = St.e;
    switch (outil) {
      case 'Photos':
        return _PanPhotos();
      case 'Formes':
        return ListView(children: [
          const _Titre('Formes'),
          GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 0, crossAxisSpacing: 8, childAspectRatio: 2.3, children: [
            for (final f in const [('rect', 'Rectangle'), ('arrondi', 'Arrondi'), ('rond', 'Rond'), ('ligne', 'Trait')]) _Ajout(Text(f.$2, style: texte(12.5, w: FontWeight.w700), textAlign: TextAlign.center), () => e.ajouterForme(f.$1)),
          ]),
          const JLib('Icônes'),
          GridView.count(crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 6, crossAxisSpacing: 6, children: [
            for (var i = 0; i < icones.length; i++)
              InkWell(
                onTap: () => e.ajouterIcone(i),
                borderRadius: BorderRadius.circular(10),
                child: Container(decoration: BoxDecoration(border: Border.all(color: kJBord, width: 1.5), borderRadius: BorderRadius.circular(10)), padding: const EdgeInsets.all(10), child: SvgPicture.string(_svg(icones[i][1], '#0D0F0D', 2))),
              ),
          ]),
          const JLib('Emojis'),
          GridView.count(crossAxisCount: 5, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), children: [for (final c in emojis) InkWell(onTap: () => e.ajouterEmoji(c), child: Center(child: Text(c, style: const TextStyle(fontSize: 22))))]),
        ]);
      case 'Fond':
        return ListView(children: [
          const _Titre('Fond de la page'),
          _Nuancier(e.fond, (c) => e.changerPage('fond', c), tout: true),
          const SizedBox(height: 12),
          JInfo('La charte : fond blanc ou noir, avec le vert #79FF22 en accent.', ic: Icons.info_outline),
        ]);
      case 'Assistant':
        return _PanIa();
      case 'Calques':
        return _Calques();
      default:
        return ListView(children: [
          const _Titre('Ajouter du texte'),
          _Ajout(Text('Un titre', style: titre(22)), () => e.ajouterTexte('titre')),
          _Ajout(Text('Un sous-titre', style: texte(15, w: FontWeight.w700)), () => e.ajouterTexte('sous')),
          _Ajout(Text('Un paragraphe', style: texte(12.5)), () => e.ajouterTexte('corps')),
          Align(alignment: Alignment.centerLeft, child: _Ajout(Text('Un badge', style: titre(14)), e.ajouterBadge, vert: true)),
          const SizedBox(height: 6),
          const JLib('Déjà prêts à la charte'),
          _Ajout(Row(children: [Transform(transform: Matrix4.skewX(-0.28), child: Container(width: 5, height: 15, color: kV)), const SizedBox(width: 8), Text('Titre avec barre verte', style: titre(14))]), e.ajouterTitreBarre),
          _Ajout(Text('Adresse de l’atelier', style: texte(12, c: kG, w: FontWeight.w600)), e.ajouterAdresse),
          _Ajout(Text('Logo Atelier Mika', style: texte(12, c: kG, w: FontWeight.w600)), () => _act(context, e.ajouterLogo())),
        ]);
    }
  }
}

String _svg(String p, String c, num sw) => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="$c" stroke-width="$sw" stroke-linecap="round" stroke-linejoin="round">$p</svg>';

class _Nuancier extends StatelessWidget {
  final String val;
  final ValueChanged<String> onTap;
  final bool tout;
  const _Nuancier(this.val, this.onTap, {this.tout = false});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 7, runSpacing: 7, children: [
        for (final c in [...charte, ...(tout ? saisons : saisons.take(2))])
          GestureDetector(
            onTap: () => onTap(c),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: coul(c),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFC9CFC4), width: 1.5),
                boxShadow: val.toUpperCase() == c.toUpperCase() ? const [BoxShadow(color: Colors.white, spreadRadius: 2), BoxShadow(color: kN, spreadRadius: 4.5)] : null,
              ),
            ),
          ),
      ]);
}

class _PanPhotos extends StatefulWidget {
  @override
  State<_PanPhotos> createState() => _PanPhotosState();
}

class _PanPhotosState extends State<_PanPhotos> {
  int o = 0;
  @override
  Widget build(BuildContext context) {
    final e = St.e;
    final l = o == 0 ? e.images : e.produits;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Titre('Photos'),
      JBouton('Envoyer une photo', e.occupe ? null : () async {
        final f = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
        final b = f?.files.single.bytes;
        if (b != null && context.mounted) await _act(context, e.importer(b));
      }, ic: Icons.upload_rounded, style: JStyle.vert, occupe: e.occupe, plein: true),
      const SizedBox(height: 10),
      JSeg(const ['Mes images', 'Produits'], o, (i) {
        setState(() => o = i);
        if (i == 1) e.chargerProduits();
      }),
      const SizedBox(height: 10),
      Expanded(
        child: l.isEmpty
            ? Text(o == 0 ? 'Aucune image pour le moment.' : 'Chargement des photos des produits…', style: texte(12.5, c: kG))
            : GridView.count(crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, children: [
                for (final k in l)
                  InkWell(
                    onTap: () => e.depuisCle(k),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(clipBehavior: Clip.antiAlias, decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(10)), child: Image.network(urlImg(k), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())),
                  ),
              ]),
      ),
    ]);
  }
}

class _Calques extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final e = St.e;
    String nomEl(Map x) => switch (x['t']) { 'text' => '${x['txt']}'.split('\n').first, 'img' => 'Image', 'icon' => 'Icône ${x['name'] ?? ''}', 'emoji' => 'Emoji ${x['ch']}', 'oval' => 'Rond', _ => 'Forme' };
    final l = e.els.reversed.toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Titre('Calques'),
      Text('Le calque du haut de la liste est devant.', style: texte(12, c: kG)),
      const SizedBox(height: 8),
      Expanded(
        child: ListView(children: [
          for (final x in l)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(color: x['id'] == e.sel ? kD : Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: x['id'] == e.sel ? kN : kJBord, width: 1.5)),
              child: InkWell(
                onTap: () => e.choisir('${x['id']}'),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 2, 4),
                  child: Row(children: [
                    Expanded(child: Text(nomEl(x), style: texte(12.5, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    IconButton(visualDensity: VisualDensity.compact, onPressed: () => e.ordre('${x['id']}', 1), icon: const Icon(Icons.arrow_upward_rounded, size: 16)),
                    IconButton(visualDensity: VisualDensity.compact, onPressed: () => e.ordre('${x['id']}', -1), icon: const Icon(Icons.arrow_downward_rounded, size: 16)),
                    IconButton(visualDensity: VisualDensity.compact, onPressed: () => e.supprimer('${x['id']}'), icon: const Icon(Icons.delete_outline, size: 16, color: kJRouge)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

class _PanIa extends StatefulWidget {
  final bool tel;
  _PanIa({this.tel = false});
  @override
  State<_PanIa> createState() => _PanIaState();
}

class _PanIaState extends State<_PanIa> {
  @override
  void initState() {
    super.initState();
    St.e.infoIa();
  }

  @override
  Widget build(BuildContext context) {
    final e = St.e, ia = e.ia;
    final compteur = ia.cle == false ? 'L’assistant images n’est pas branché sur le serveur.' : ia.nb == null ? '' : '${ia.nb} image${ia.nb! > 1 ? 's' : ''} créée${ia.nb! > 1 ? 's' : ''} ce mois-ci';
    final champs = <Widget>[
      JChamp(ia.prompt, aide: 'Décris l’image : un atelier d’impression chaleureux, ambiance de Noël…', lignes: 4),
      const SizedBox(height: 10),
      const JLib('Style'),
      Wrap(spacing: 6, runSpacing: 6, children: [for (final s in const [('photo', 'Photo'), ('illustration', 'Illustration'), ('aquarelle', 'Aquarelle'), ('3d', '3D')]) _Puce(s.$2, () => setState(() => ia.style = s.$1), on: ia.style == s.$1)]),
      if (!widget.tel) ...[
        const SizedBox(height: 10),
        const JLib('Format'),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final s in const [('carre', 'Carré'), ('portrait', 'Portrait'), ('paysage', 'Paysage'), ('banniere', 'Bannière')]) _Puce(s.$2, () => setState(() => ia.format = s.$1), on: ia.format == s.$1)]),
        const SizedBox(height: 12),
        JBouton(ia.occupe ? 'Création en cours…' : 'Proposer 4 images', ia.occupe ? null : e.generer, ic: Icons.auto_awesome, style: JStyle.vert, plein: true, occupe: ia.occupe),
      ],
      if (!widget.tel) ...[const SizedBox(height: 8), Text(compteur, style: texte(12, c: kG, w: FontWeight.w600))],
      if (ia.info != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(ia.info!, style: texte(12.5, c: kJRouge, w: FontWeight.w600))),
    ];
    if (widget.tel) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: champs);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Titre('Créer une image'),
      Expanded(child: ListView(children: champs)),
      const JLib('Retoucher une photo'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        _Puce('Enlever le fond', e.occupe ? null : () => _act(context, e.retoucher('fond')), ic: Icons.content_cut_rounded),
        _Puce('Améliorer', e.occupe ? null : () => _act(context, e.retoucher('ameliorer')), ic: Icons.auto_awesome_outlined),
      ]),
    ]);
  }
}

/// Les 4 propositions de l'assistant
class _Propositions extends StatelessWidget {
  final bool tel;
  _Propositions({this.tel = false});
  @override
  Widget build(BuildContext context) {
    final e = St.e, ia = e.ia;
    if (ia.occupe) return const Center(child: ChargementM(legende: 'L’assistant prépare 4 images…'));
    final ratio = tel ? 16 / 9 : switch (ia.format) { 'portrait' => 3 / 4, 'paysage' => 4 / 3, 'banniere' => 16 / 9, _ => 1.0 };
    final grille = GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: tel ? 8 : 12,
      crossAxisSpacing: tel ? 8 : 12,
      childAspectRatio: ratio,
      children: [
        for (var i = 0; i < ia.res.length; i++)
          GestureDetector(
            onTap: () {
              ia.choix = i;
              e.rafraichir();
            },
            child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: ia.choix == i ? kV : Colors.transparent, width: 2), ),
              clipBehavior: Clip.antiAlias,
              child: Stack(fit: StackFit.expand, children: [
                Image.memory(ia.res[i], fit: BoxFit.cover),
                if (ia.choix == i) Positioned(top: 8, right: 8, child: Container(width: 24, height: 24, decoration: const BoxDecoration(color: kV, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, size: 16, color: kN))),
              ]),
            ),
          ),
      ],
    );
    if (tel) return grille;
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            grille,
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              JBouton('Mettre dans la création', e.occupe ? null : () => _act(context, e.garderIa(dans: true)), ic: Icons.add_rounded, style: JStyle.noir, occupe: e.occupe),
              JBouton('Garder dans Mes images', e.occupe ? null : () async {
                final err = await e.garderIa(dans: false);
                if (context.mounted) message(context, err ?? 'Enregistrée dans Mes images ✓');
              }, ic: Icons.image_outlined),
              JBouton('4 autres', e.generer, ic: Icons.refresh_rounded),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// La page au centre, à la bonne taille, avec les pages en bas
class _Zone extends StatelessWidget {
  final bool large;
  _Zone({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = St.e;
    final b = e.perdu, W = e.w + 2 * b, H = e.h + 2 * b;
    if (!e.capture && e.outil == 'Assistant' && (e.ia.res.isNotEmpty || e.ia.occupe) && large) return Padding(padding: const EdgeInsets.fromLTRB(24, 14, 96, 14), child: _Propositions());
    return Padding(
      padding: large ? const EdgeInsets.fromLTRB(14, 14, 14, 14) : const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: LayoutBuilder(builder: (_, bx) {
        final s = math.min(bx.maxWidth / W, (bx.maxHeight - 56) / H) * (large ? 0.8 : 0.94);
        return Stack(children: [
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => e.choisir(null))),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                onTap: () => e.choisir(null),
                child: Container(
                width: W * s,
                height: H * s,
                decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x2E000000), blurRadius: 30, offset: Offset(0, 10))]),
                child: FittedBox(child: SizedBox(width: W, height: H, child: _Scene(s: s))),
              ),
              ),
              const SizedBox(height: 14),
              _Pages(large: large),
            ]),
          ),
          if (large)
            Positioned(
              left: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kJBord, width: 1.5)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (e.imprime) ...[const Icon(Icons.content_cut_rounded, size: 14, color: kG), const SizedBox(width: 6)],
                  Text('${e.imprime ? 'Coupe — Marge' : '${e.w} × ${e.h} px'} · ${(s * 100).round()} %', style: texte(12, c: kG, w: FontWeight.w700)),
                ]),
              ),
            ),
        ]);
      }),
    );
  }
}

class _Pages extends StatelessWidget {
  final bool large;
  _Pages({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = St.e;
    Widget p(Widget c, {bool on = false, VoidCallback? onTap, bool pointille = false}) => GestureDetector(
          onTap: onTap,
          child: Container(
            width: 30,
            height: 40,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(5), border: Border.all(color: on ? kV : const Color(0xFFC9CFC4), width: on ? 3 : 1.5)),
            alignment: Alignment.center,
            child: c,
          ),
        );
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (var i = 0; i < e.pages.length; i++) p(Text('${i + 1}', style: titre(11, c: i == e.pg ? kN : kG)), on: i == e.pg, onTap: () => e.allerPage(i)),
      if (e.pages.length < 40) p(const Icon(Icons.add_rounded, size: 14, color: kG), onTap: e.ajouterPage, pointille: true),
      if (large) Text(e.pages.length == 2 ? 'Recto · verso' : e.pages.length == 1 ? 'Ajouter une page (verso)' : '${e.pages.length} pages', style: texte(11.5, c: kG, w: FontWeight.w600)),
    ]);
  }
}

/// La création elle-même (même rendu que le Studio web) ; « capture » enlève la sélection et les repères pour l'export
class _Scene extends StatelessWidget {
  final double s;
  _Scene({required this.s});
  @override
  Widget build(BuildContext context) {
    final e = St.e;
    final b = e.perdu, W = e.w + 2 * b, H = e.h + 2 * b, m = e.marge;
    return Stack(clipBehavior: Clip.none, children: [
      RepaintBoundary(
        key: e.capKey,
        child: Container(
          width: W,
          height: H,
          color: coul(e.fond),
          child: Stack(clipBehavior: Clip.hardEdge, children: [for (final x in e.els) _Element(x as El, b: b, s: s, edit: false)]),
        ),
      ),
      if (!e.capture) ...[
        if (e.imprime) Positioned(left: b, top: b, width: e.w.toDouble(), height: e.h.toDouble(), child: IgnorePointer(child: CustomPaint(painter: _Pointille(const Color(0xD9FF5050), 1.5 / s)))),
        Positioned(left: b + m, top: b + m, width: e.w - 2 * m, height: e.h - 2 * m, child: IgnorePointer(child: CustomPaint(painter: _Pointille(const Color(0xE679FF22), 1.5 / s)))),
        for (final x in e.els) _Element(x as El, b: b, s: s, edit: true),
      ],
    ]);
  }
}

class _Pointille extends CustomPainter {
  final Color c;
  final double ep;
  _Pointille(this.c, this.ep);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = c
      ..strokeWidth = ep
      ..style = PaintingStyle.stroke;
    final d = ep * 4, g = ep * 3;
    void ligne(Offset a, Offset z) {
      final l = (z - a).distance, u = (z - a) / l;
      for (var t = 0.0; t < l; t += d + g) {
        canvas.drawLine(a + u * t, a + u * math.min(t + d, l), p);
      }
    }

    ligne(Offset.zero, Offset(size.width, 0));
    ligne(Offset(size.width, 0), Offset(size.width, size.height));
    ligne(Offset(size.width, size.height), Offset(0, size.height));
    ligne(Offset(0, size.height), Offset.zero);
  }

  @override
  bool shouldRepaint(_Pointille o) => o.c != c || o.ep != ep;
}

/// Un élément : rendu (edit=false) ou calque de manipulation transparent au-dessus (edit=true)
class _Element extends StatefulWidget {
  final El e;
  final double b, s;
  final bool edit;
  const _Element(this.e, {required this.b, required this.s, required this.edit});
  @override
  State<_Element> createState() => _ElementState();
}

class _ElementState extends State<_Element> {
  Offset? g0;
  Map<String, double>? d0;

  @override
  Widget build(BuildContext context) {
    final e = widget.e, b = widget.b, s = widget.s;
    final t = e['t'];
    final x = nb(e['x']), y = nb(e['y']), w = nb(e['w'], 100), h = nb(e['h'], 100);
    final op = nb(e['op'], 1).clamp(0.0, 1.0);
    Widget contenu;
    if (t == 'text') {
      contenu = SizedBox(width: w, child: Text('${e['txt']}', textAlign: switch ('${e['align']}') { 'center' => TextAlign.center, 'right' => TextAlign.right, _ => TextAlign.left }, style: styleTexte(e)));
    } else if (t == 'rect' || t == 'oval') {
      contenu = Container(width: w, height: h, decoration: t == 'oval' ? ShapeDecoration(color: coul(e['fill'], kV), shape: const OvalBorder()) : BoxDecoration(color: coul(e['fill'], kV), borderRadius: BorderRadius.circular(math.min(nb(e['radius']), math.min(w, h) / 2))));
    } else if (t == 'icon') {
      contenu = SizedBox(width: w, height: h, child: SvgPicture.string(_svg('${e['p']}', '${e['color'] ?? '#0D0F0D'}', nb(e['sw'], 2))));
    } else if (t == 'emoji') {
      contenu = SizedBox(width: w, height: h, child: FittedBox(child: Text('${e['ch']}', style: TextStyle(fontSize: nb(e['size'], 100)))));
    } else if (t == 'img') {
      final iw = nb(e['iw']), ih = nb(e['ih']);
      Widget image;
      if (iw > 0 && ih > 0) {
        final k = math.max(w / iw, h / ih) * nb(e['zoom'], 1), W = iw * k, H = ih * k;
        image = Stack(clipBehavior: Clip.hardEdge, children: [Positioned(left: -(W - w) * nb(e['ox'], 50) / 100, top: -(H - h) * nb(e['oy'], 50) / 100, width: W, height: H, child: Image.network(urlImg('${e['cle']}'), fit: BoxFit.fill, gaplessPlayback: true))]);
      } else {
        image = Image.network(urlImg('${e['cle']}'), fit: BoxFit.cover, gaplessPlayback: true);
      }
      if (e['flip'] == true) image = Transform.flip(flipX: true, child: image);
      contenu = ClipRect(child: SizedBox(width: w, height: h, child: ColorFiltered(colorFilter: ColorFilter.matrix(matriceFiltre(nb(e['br'], 100), nb(e['ct'], 100), nb(e['sat'], 100))), child: image)));
    } else {
      contenu = const SizedBox();
    }
    if (!widget.edit) return Positioned(left: x + b, top: y + b, child: Opacity(opacity: op, child: contenu));

    final st = St.e, sel = st.sel == e['id'];
    final poignee = 14 / s;
    Widget coin(int cx, int cy) => Positioned(
          left: cx < 0 ? -poignee / 2 : null,
          right: cx > 0 ? -poignee / 2 : null,
          top: cy < 0 ? -poignee / 2 : null,
          bottom: cy > 0 ? -poignee / 2 : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (d) => _debut(d.globalPosition),
            onPanUpdate: (d) => _taille(d.globalPosition, cx, cy),
            onPanEnd: (_) => st.commit(),
            child: Container(width: poignee, height: poignee, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: kN, width: 2 / s))),
          ),
        );
    return Positioned(
      left: x + b,
      top: y + b,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => st.choisir('${e['id']}'),
        onDoubleTap: t == 'text' ? () => _editerTexte(context, e) : null,
        onPanStart: (d) {
          st.choisir('${e['id']}');
          _debut(d.globalPosition);
        },
        onPanUpdate: (d) {
          final g = (d.globalPosition - g0!) / s;
          st.bouger(e, {'x': (d0!['x']! + g.dx).round(), 'y': (d0!['y']! + g.dy).round()});
        },
        onPanEnd: (_) => st.commit(),
        child: Stack(clipBehavior: Clip.none, children: [
          Opacity(opacity: 0, child: contenu),
          if (sel) ...[
            Positioned.fill(child: IgnorePointer(child: Container(decoration: BoxDecoration(border: Border.all(color: kV, width: 2.5 / s))))),
            coin(-1, -1),
            coin(1, -1),
            coin(-1, 1),
            coin(1, 1),
          ],
        ]),
      ),
    );
  }

  void _debut(Offset g) {
    final e = widget.e;
    g0 = g;
    d0 = {'x': nb(e['x']), 'y': nb(e['y']), 'w': nb(e['w'], 100), 'h': nb(e['h'], 100), 'size': nb(e['size'], 40)};
  }

  void _taille(Offset g, int cx, int cy) {
    final e = widget.e, d = (g - g0!) / widget.s, t = e['t'];
    final w0 = d0!['w']!, h0 = d0!['h']!;
    var nw = math.max(10.0, w0 + d.dx * cx);
    if (t == 'text') {
      final r = nw / w0;
      St.e.bouger(e, {'w': nw.round(), 'size': math.max(6, (d0!['size']! * r).round()), 'x': (cx < 0 ? d0!['x']! + w0 - nw : d0!['x']!).round()});
      return;
    }
    var nh = math.max(10.0, h0 + d.dy * cy);
    if (t == 'img' || t == 'icon' || t == 'emoji') {
      final r = nw / w0;
      nh = h0 * r;
    }
    if (nw < 10 || nh < 10) return;
    final m = <String, dynamic>{'w': nw.round(), 'h': nh.round(), 'x': (cx < 0 ? d0!['x']! + w0 - nw : d0!['x']!).round(), 'y': (cy < 0 ? d0!['y']! + h0 - nh : d0!['y']!).round()};
    if (t == 'emoji') m['size'] = nw.round();
    St.e.bouger(e, m);
  }
}

Future<void> _editerTexte(BuildContext context, El e) async {
  final c = TextEditingController(text: '${e['txt']}');
  final r = await showDialog<String>(
    context: context,
    builder: (x) => AlertDialog(
      backgroundColor: Colors.white,
      title: Text('Le texte', style: titre(18)),
      content: SizedBox(width: 420, child: JChamp(c, lignes: 3)),
      actions: [JBouton('Annuler', () => Navigator.of(x).pop()), JBouton('OK', () => Navigator.of(x).pop(c.text), style: JStyle.noir)],
    ),
  );
  if (r != null) St.e.changer(e, {'txt': r});
}

// ——— Propriétés de l'élément choisi ———

class _Curseur extends StatelessWidget {
  final String lib;
  final double v, min, max;
  final ValueChanged<double> onChanged;
  final String? val;
  const _Curseur(this.lib, this.v, this.min, this.max, this.onChanged, {this.val});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        JLib(lib),
        Row(children: [
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 5, activeTrackColor: kV, inactiveTrackColor: const Color(0xFFE3E8DF), thumbColor: Colors.white, overlayShape: SliderComponentShape.noOverlay, thumbShape: const _Pouce()),
              child: Slider(value: v.clamp(min, max), min: min, max: max, onChanged: onChanged, onChangeEnd: (_) => St.e.commit()),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 34, child: Text(val ?? v.round().toString(), style: texte(12.5, w: FontWeight.w600), textAlign: TextAlign.right)),
        ]),
      ]);
}

class _Pouce extends SliderComponentShape {
  const _Pouce();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(15, 15);
  @override
  void paint(PaintingContext context, Offset center, {required Animation<double> activationAnimation, required Animation<double> enableAnimation, required bool isDiscrete, required TextPainter labelPainter, required RenderBox parentBox, required SliderThemeData sliderTheme, required TextDirection textDirection, required double value, required double textScaleFactor, required Size sizeWithOverflow}) {
    context.canvas
      ..drawCircle(center, 7.5, Paint()..color = Colors.white)
      ..drawCircle(
          center,
          7.5,
          Paint()
            ..color = kN
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
  }
}

class _Proprietes extends StatelessWidget {
  final bool tel;
  _Proprietes({this.tel = false});
  @override
  Widget build(BuildContext context) {
    final st = St.e, e = st.choisi;
    final v = st.verifier();
    final verif = v == null ? null : (v.$1 ? JInfo(v.$2) : JInfo(v.$2, ic: Icons.warning_amber_rounded, or: true));
    final l = <Widget>[];
    String titreP = 'Page';
    if (e == null) {
      l.addAll([
        const JLib('Nom de la création'),
        _ChampNom(key: ValueKey('nom${st.idc}')),
        const JLib('Format'),
        Text('${st.format} (${st.w} × ${st.h} px)', style: texte(12.5, c: kG, w: FontWeight.w600)),
        const JLib('Fond'),
        _Nuancier(st.fond, (c) => st.changerPage('fond', c), tout: true),
        const SizedBox(height: 10),
        Text('Touche un élément pour le modifier, touche deux fois un texte pour l’écrire.', style: texte(12, c: kG)),
        if (st.pages.length > 1) ...[const SizedBox(height: 10), Align(alignment: Alignment.centerLeft, child: _Puce('Supprimer la page ${st.pg + 1}', st.supprimerPage, ic: Icons.delete_outline, c: kJRouge))],
        if (tel) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            JBouton('Télécharger', st.occupe ? null : () => _telecharger(context), ic: Icons.download_rounded),
            if (_accueilOk && st.banniere.isNotEmpty) JBouton('Mettre sur l’accueil', st.occupe ? null : () => mettreSurAccueil(context), ic: Icons.public_rounded, style: JStyle.vert),
          ]),
        ],
        if (!st.nouvelleCreation) ...[
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: JBouton('Supprimer cette création', () async {
              if (!await jConfirmer(context, 'Supprimer « ${st.nom} » ?', 'La création est effacée du Studio (web et appli).', oui: 'Supprimer')) return;
              await st.supprimerCreation(st.idc);
              st.modifie = false;
              if (context.mounted) await quitterEditeur(context);
            }, style: JStyle.rouge, ic: Icons.delete_outline),
          ),
        ],
      ]);
    } else {
      final t = e['t'];
      titreP = switch (t) { 'text' => 'Texte', 'img' => 'Photo', 'icon' => 'Icône', 'emoji' => 'Emoji', _ => 'Forme' };
      if (t == 'text') {
        l.addAll([
          _ChampTexte(e, key: ValueKey('tx${e['id']}')),
          const JLib('Police'),
          JSeg(const ['Outfit', 'Inter'], '${e['font']}' == 'Inter' ? 1 : 0, (i) => st.changer(e, {'font': i == 1 ? 'Inter' : 'Outfit'})),
          _Curseur('Taille', nb(e['size'], 40), 6, math.max(400, nb(e['size'], 40)), (x) => st.bouger(e, {'size': x.round()})),
          const JLib('Couleur (charte)'),
          _Nuancier('${e['color']}', (c) => st.changer(e, {'color': c})),
          const JLib('Alignement'),
          _SegIc(const [Icons.format_align_left_rounded, Icons.format_align_center_rounded, Icons.format_align_right_rounded], switch ('${e['align']}') { 'center' => 1, 'right' => 2, _ => 0 }, (i) => st.changer(e, {'align': ['left', 'center', 'right'][i]})),
        ]);
      } else if (t == 'rect' || t == 'oval') {
        l.addAll([
          const JLib('Couleur'),
          _Nuancier('${e['fill']}', (c) => st.changer(e, {'fill': c})),
          if (t == 'rect') _Curseur('Arrondi', nb(e['radius']), 0, math.max(1, math.min(nb(e['w']), nb(e['h'])) / 2), (x) => st.bouger(e, {'radius': x.round()})),
          _Curseur('Opacité', nb(e['op'], 1) * 100, 5, 100, (x) => st.bouger(e, {'op': x / 100}), val: '${(nb(e['op'], 1) * 100).round()} %'),
        ]);
      } else if (t == 'icon') {
        l.addAll([
          const JLib('Couleur'),
          _Nuancier('${e['color']}', (c) => st.changer(e, {'color': c})),
          _Curseur('Épaisseur', nb(e['sw'], 2), 0.5, 4, (x) => st.bouger(e, {'sw': (x * 10).round() / 10}), val: nb(e['sw'], 2).toStringAsFixed(1)),
        ]);
      } else if (t == 'emoji') {
        l.add(_Curseur('Taille', nb(e['w'], 100), 10, math.max(2000, nb(e['w'], 100)), (x) => st.bouger(e, {'w': x.round(), 'h': x.round(), 'size': x.round()})));
      } else if (t == 'img') {
        const filtres = [('Aucun', 100, 100, 100), ('Noir et blanc', 100, 100, 0), ('Vif', 100, 110, 150), ('Doux', 105, 90, 90)];
        l.addAll([
          _Curseur('Zoom', nb(e['zoom'], 1) * 100, 100, 400, (x) => st.bouger(e, {'zoom': x / 100}), val: '${(nb(e['zoom'], 1) * 100).round()} %'),
          _Curseur('Cadrage gauche ↔ droite', nb(e['ox'], 50), 0, 100, (x) => st.bouger(e, {'ox': x.round()})),
          _Curseur('Cadrage haut ↕ bas', nb(e['oy'], 50), 0, 100, (x) => st.bouger(e, {'oy': x.round()})),
          const JLib('Filtre'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final f in filtres) _Puce(f.$1, () => st.changer(e, {'br': f.$2, 'ct': f.$3, 'sat': f.$4}), on: nb(e['br'], 100) == f.$2 && nb(e['ct'], 100) == f.$3 && nb(e['sat'], 100) == f.$4),
          ]),
          _Curseur('Luminosité', nb(e['br'], 100), 50, 150, (x) => st.bouger(e, {'br': x.round()}), val: '${nb(e['br'], 100).round()} %'),
          _Curseur('Opacité', nb(e['op'], 1) * 100, 5, 100, (x) => st.bouger(e, {'op': x / 100}), val: '${(nb(e['op'], 1) * 100).round()} %'),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _Puce('Retourner', () => st.changer(e, {'flip': e['flip'] != true}), ic: Icons.flip_rounded),
            _Puce('Enlever le fond', st.occupe ? null : () => _act(context, st.retoucher('fond')), ic: Icons.content_cut_rounded),
            _Puce('Améliorer', st.occupe ? null : () => _act(context, st.retoucher('ameliorer')), ic: Icons.auto_awesome_outlined),
          ]),
        ]);
      }
      l.addAll([
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          _Puce('Dupliquer', () => st.dupliquer('${e['id']}'), ic: Icons.copy_rounded),
          _Puce('Devant', () => st.ordre('${e['id']}', 1), ic: Icons.layers_outlined),
          _Puce('Supprimer', () => st.supprimer('${e['id']}'), ic: Icons.delete_outline, c: kJRouge),
        ]),
      ]);
    }
    if (tel) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [Expanded(child: Text(titreP, style: titre(15))), if (verif != null) Flexible(child: _VerifCourte(v!))]),
        const SizedBox(height: 4),
        ...l,
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Titre(titreP),
      Expanded(child: ListView(children: l)),
      if (verif != null) ...[const SizedBox(height: 8), verif],
    ]);
  }
}

class _VerifCourte extends StatelessWidget {
  final (bool, String) v;
  const _VerifCourte(this.v);
  @override
  Widget build(BuildContext context) => Tooltip(
        message: v.$2,
        triggerMode: TooltipTriggerMode.tap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: v.$1 ? kD : kJOrFond, borderRadius: BorderRadius.circular(12), border: Border.all(color: v.$1 ? const Color(0xFFCFEEB8) : const Color(0xFFF3DFA5), width: 1.5)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(v.$1 ? Icons.check : Icons.warning_amber_rounded, size: 14, color: v.$1 ? const Color(0xFF2B4A17) : kJOrTexte),
            const SizedBox(width: 5),
            Flexible(child: Text(v.$1 ? 'Prêt à imprimer' : 'À vérifier', style: texte(12, c: v.$1 ? const Color(0xFF2B4A17) : kJOrTexte, w: FontWeight.w600), maxLines: 1)),
          ]),
        ),
      );
}

class _ChampNom extends StatefulWidget {
  const _ChampNom({super.key});
  @override
  State<_ChampNom> createState() => _ChampNomState();
}

class _ChampNomState extends State<_ChampNom> {
  late final c = TextEditingController(text: St.e.nom);
  @override
  Widget build(BuildContext context) => JChamp(c, onChanged: (v) => St.e.renommer(v.trim().isEmpty ? 'Sans titre' : v.trim()));
}

class _ChampTexte extends StatefulWidget {
  final El e;
  const _ChampTexte(this.e, {super.key});
  @override
  State<_ChampTexte> createState() => _ChampTexteState();
}

class _ChampTexteState extends State<_ChampTexte> {
  late final c = TextEditingController(text: '${widget.e['txt']}');
  @override
  void didUpdateWidget(_ChampTexte o) {
    super.didUpdateWidget(o);
    if ('${widget.e['txt']}' != c.text) c.text = '${widget.e['txt']}';
  }

  @override
  Widget build(BuildContext context) => Focus(
        onFocusChange: (f) {
          if (!f) St.e.commit();
        },
        child: JChamp(c, onChanged: (v) => St.e.bouger(widget.e, {'txt': v})),
      );
}

// ——— Bannière sur l'accueil du site et de l'appli client ———

Future<void> mettreSurAccueil(BuildContext context) async {
  final png = await St.e.rendre(0, 1);
  if (png == null || !context.mounted) return;
  await dialogueAccueil(context, png);
}

Future<void> dialogueAccueil(BuildContext context, Uint8List png) async {
  final st = St.e;
  final auj = DateTime.now();
  var du = DateTime(auj.year, auj.month, auj.day), au = du.add(const Duration(days: 7));
  final large = MediaQuery.of(context).size.width >= kLarge;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      Future<void> date(bool debut) async {
        final d = await showDatePicker(context: c, initialDate: debut ? du : au, firstDate: DateTime(auj.year, auj.month, auj.day), lastDate: DateTime(auj.year + 1, 12, 31), helpText: debut ? 'Début' : 'Fin');
        if (d == null) return;
        set(() {
          if (debut) {
            du = d;
            if (au.isBefore(du)) au = du;
          } else {
            au = d.isBefore(du) ? du : d;
          }
        });
      }

      final jj = (DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
      final site = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const JLib('Site (ordinateur)'),
        Container(
          decoration: BoxDecoration(border: Border.all(color: kJBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(height: 22, color: const Color(0xFFF1F3EE), padding: const EdgeInsets.symmetric(horizontal: 9), child: Row(children: [for (var i = 0; i < 3; i++) Container(width: 7, height: 7, margin: const EdgeInsets.only(right: 5), decoration: const BoxDecoration(color: Color(0xFFC9CFC4), shape: BoxShape.circle))])),
            Container(height: 28, padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.centerLeft, decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 2))), child: SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: 11)),
            AspectRatio(aspectRatio: 1920 / 470, child: Image.memory(png, fit: BoxFit.cover)),
            Padding(padding: const EdgeInsets.all(8), child: Row(children: [for (var i = 0; i < 4; i++) Expanded(child: Container(height: 42, margin: EdgeInsets.only(right: i < 3 ? 6 : 0), decoration: BoxDecoration(color: const Color(0xFFF1F3EE), borderRadius: BorderRadius.circular(9))))])),
          ]),
        ),
      ]);
      final appli = Column(children: [
        const JLib('Appli client'),
        Container(
          width: 170,
          decoration: BoxDecoration(border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            Container(height: 30, alignment: Alignment.center, decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 2))), child: SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: 10)),
            SizedBox(height: 70, width: double.infinity, child: Image.memory(png, fit: BoxFit.cover)),
            Padding(padding: const EdgeInsets.all(8), child: GridView.count(crossAxisCount: 2, shrinkWrap: true, mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 1.6, physics: const NeverScrollableScrollPhysics(), children: [for (var i = 0; i < 4; i++) Container(decoration: BoxDecoration(color: const Color(0xFFF1F3EE), borderRadius: BorderRadius.circular(9)))])),
          ]),
        ),
      ]);
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Container(
          width: 760,
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: kMenuBord, width: 1.5), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const JTitre('Mettre sur l’accueil', taille: 20),
              const SizedBox(height: 12),
              if (large) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 17, child: site), const SizedBox(width: 14), Expanded(flex: 10, child: appli)]) else ...[site, const SizedBox(height: 12), appli],
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('QUAND', style: etiquette(11, c: kVt)),
                _Puce('Du ${jj(du)}', () => date(true), ic: Icons.calendar_today_outlined, on: true),
                _Puce('au ${jj(au)}', () => date(false), ic: Icons.calendar_today_outlined),
                Text('Ensuite, la bannière d’avant revient toute seule.', style: texte(12.5, c: kG, w: FontWeight.w600)),
              ]),
              const SizedBox(height: 10),
              const JInfo('Le texte est gardé loin des bords : sur téléphone, la bannière est un peu coupée à gauche et à droite.', ic: Icons.warning_amber_rounded, or: true),
              const SizedBox(height: 12),
              Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
                JBouton('Annuler', () => Navigator.of(c).pop(false)),
                JBouton('Publier sur le site et l’appli', () => Navigator.of(c).pop(true), ic: Icons.check_rounded, style: JStyle.vert),
              ]),
            ]),
          ),
        ),
      );
    }),
  );
  if (ok != true || !context.mounted) return;
  final err = await st.publierBanniere(png, jIso(du), jIso(au));
  if (context.mounted) message(context, err ?? 'Bannière en ligne sur le site et l’appli du ${du.day}/${du.month} au ${au.day}/${au.month} ✓');
}

// ———————————————————————————————— Éditeur (téléphone) ————————————————————————————————

class StudioTel extends StatelessWidget {
  const StudioTel({super.key});
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (pop, _) {
          if (!pop) quitterEditeur(context);
        },
        child: ListenableBuilder(
          listenable: St.e,
          builder: (context, _) {
            final st = St.e;
            return Scaffold(
              backgroundColor: _fondEd,
              body: Column(children: [
                Container(
                  padding: EdgeInsets.fromLTRB(4, MediaQuery.of(context).padding.top + 4, 10, 6),
                  decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
                  child: Row(children: [
                    IconButton(onPressed: () => quitterEditeur(context), icon: const Icon(Icons.chevron_left_rounded, size: 26)),
                    Expanded(child: Text(st.nom, style: titre(16), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    IconButton(onPressed: st.hist.isEmpty ? null : st.annuler, icon: const Icon(Icons.undo_rounded, size: 20)),
                    JBouton('Enregistrer', () => _enregistrer(context), style: JStyle.noir, haut: 34, occupe: st.occupe),
                  ]),
                ),
                Expanded(child: _Zone(large: false)),
                Container(
                  constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.36),
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(22)), border: Border(top: BorderSide(color: kBordBouton, width: 1.5)), boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, -6))]),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: const Color(0xFFC9CFC4), borderRadius: BorderRadius.circular(9)))),
                    Flexible(child: SingleChildScrollView(child: _Proprietes(tel: true))),
                  ]),
                ),
                Container(
                  padding: EdgeInsets.fromLTRB(4, 6, 4, 10 + MediaQuery.of(context).padding.bottom),
                  decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kJBord, width: 1.5))),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                    for (final o in _outils.take(5))
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _outilTel(context, o.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(color: st.outil == o.$1 ? kV : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                          child: Column(children: [Icon(o.$2, size: 19, color: st.outil == o.$1 ? kN : kG), const SizedBox(height: 3), Text(o.$1, style: texte(10.5, c: st.outil == o.$1 ? kN : kG, w: FontWeight.w700))]),
                        ),
                      ),
                  ]),
                ),
              ]),
            );
          },
        ),
      );
}

Future<void> _outilTel(BuildContext context, String o) async {
  St.e.setOutil(o);
  if (o == 'Assistant') {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _IaTel()));
    return;
  }
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SizedBox(
      height: MediaQuery.of(c).size.height * 0.6,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ListenableBuilder(
          listenable: St.e,
          builder: (c, _) => NotificationListener<_Ferme>(child: _PanneauTel(o)),
        ),
      ),
    ),
  );
}

class _Ferme extends Notification {}

/// Sur téléphone : le panneau se ferme après un ajout pour voir l'élément posé
class _PanneauTel extends StatelessWidget {
  final String o;
  const _PanneauTel(this.o);
  @override
  Widget build(BuildContext context) {
    final n = St.e.els.length;
    return _FermerApresAjout(n: n, child: _Panneau(o));
  }
}

class _FermerApresAjout extends StatefulWidget {
  final int n;
  final Widget child;
  const _FermerApresAjout({required this.n, required this.child});
  @override
  State<_FermerApresAjout> createState() => _FermerApresAjoutState();
}

class _FermerApresAjoutState extends State<_FermerApresAjout> {
  late int n0 = widget.n;
  @override
  void didUpdateWidget(_FermerApresAjout o) {
    super.didUpdateWidget(o);
    if (widget.n > n0) {
      n0 = widget.n;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _IaTel extends StatelessWidget {
  const _IaTel();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: St.e,
        builder: (context, _) {
          final st = St.e, ia = st.ia;
          return Scaffold(
            backgroundColor: kFond,
            body: Column(children: [
              Container(
                padding: EdgeInsets.fromLTRB(4, MediaQuery.of(context).padding.top + 4, 10, 6),
                decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
                child: Row(children: [IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.chevron_left_rounded, size: 26)), Text('Assistant images', style: titre(16))]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.all(12), children: [
                  _PanIa(tel: true),
                  const SizedBox(height: 10),
                  if (ia.occupe) const SizedBox(height: 260, child: Center(child: ChargementM(legende: 'L’assistant prépare 4 images…'))) else if (ia.res.isNotEmpty) _Propositions(tel: true),
                  if (ia.nb != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${ia.nb} image${ia.nb! > 1 ? 's' : ''} créée${ia.nb! > 1 ? 's' : ''} ce mois-ci', style: texte(12, c: kG, w: FontWeight.w600))),
                  const SizedBox(height: 12),
                  const JLib('Retoucher la photo choisie'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _Puce('Enlever le fond', st.occupe ? null : () => _act(context, st.retoucher('fond')), ic: Icons.content_cut_rounded),
                    _Puce('Améliorer', st.occupe ? null : () => _act(context, st.retoucher('ameliorer')), ic: Icons.auto_awesome_outlined),
                  ]),
                ]),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(12, 10, 12, 12 + MediaQuery.of(context).padding.bottom),
                decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kJBord, width: 1.5))),
                child: Row(children: [
                  Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kBordBouton, width: 1.5)),
                    child: InkWell(borderRadius: BorderRadius.circular(14), onTap: ia.occupe ? null : st.generer, child: const SizedBox(width: 50, height: 50, child: Icon(Icons.refresh_rounded, size: 22))),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ia.res.isEmpty
                        ? JBouton(ia.occupe ? 'Création en cours…' : 'Proposer 4 images', ia.occupe ? null : st.generer, ic: Icons.auto_awesome, style: JStyle.vert, haut: 50, plein: true, occupe: ia.occupe)
                        : JBouton('Mettre dans la création', st.occupe ? null : () async {
                            final err = await st.garderIa(dans: true);
                            if (!context.mounted) return;
                            if (err != null) return message(context, err);
                            Navigator.of(context).pop();
                          }, ic: Icons.add_rounded, style: JStyle.vert, haut: 50, plein: true, occupe: st.occupe),
                  ),
                ]),
              ),
            ]),
          );
        },
      );
}

class _SegIc extends StatelessWidget {
  final List<IconData> l;
  final int sel;
  final ValueChanged<int> onTap;
  const _SegIc(this.l, this.sel, this.onTap);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (var i = 0; i < l.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Material(
                color: i == sel ? kV : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                child: InkWell(borderRadius: BorderRadius.circular(9), onTap: () => onTap(i), child: Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Icon(l[i], size: 17, color: i == sel ? kN : kG))),
              ),
            ),
          ],
        ]),
      );
}
