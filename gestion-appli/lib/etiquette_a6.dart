// Bulle Outils · Étiquette A6 refaite au propre (maquette v2 validée le 30/12/2026)
// Tu déposes l'étiquette du transporteur (PDF, JPG, PNG, A4 ou A5, même à l'envers) :
//  1. le serveur lit les infos (expéditeur, destinataire, codes de tri, n°, poids, date) et situe les codes-barres ;
//  2. l'appli recopie les codes-barres et le code 2D de l'original (jamais redessinés), remis à l'endroit ;
//  3. elle refait une étiquette A6 10 × 15 propre, toujours dans le même ordre — ou 4 par feuille A4.
// Les infos lues sont affichées et se corrigent avant d'imprimer.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as im;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' as pp;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' as rx;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'theme.dart';

const _mm = pp.PdfPageFormat.mm;
const _a6 = pp.PdfPageFormat(105 * _mm, 148 * _mm);

/// Une étiquette lue : les infos (modifiables) et les codes recopiés de l'original
class _Lu {
  String transporteur, service, numero, codeTexte, poids, date;
  List<String> expediteur, destinataire, routage;
  Uint8List? barres, code2D; // PNG noir et blanc, à l'endroit
  _Lu.de(Map m)
      : transporteur = '${m['transporteur'] ?? 'Autre'}',
        service = '${m['service'] ?? ''}',
        numero = '${m['numero'] ?? ''}',
        codeTexte = '${m['codeTexte'] ?? ''}',
        poids = '${m['poids'] ?? ''}',
        date = '${m['date'] ?? ''}',
        expediteur = [for (final x in (m['expediteur'] as List? ?? const [])) '$x'],
        destinataire = [for (final x in (m['destinataire'] as List? ?? const [])) '$x'],
        routage = [for (final x in (m['routage'] as List? ?? const [])) '$x'];
}

class EtiquetteA6 extends StatefulWidget {
  final bool large;
  const EtiquetteA6({super.key, required this.large});
  @override
  State<EtiquetteA6> createState() => _EtiquetteA6State();
}

class _EtiquetteA6State extends State<EtiquetteA6> {
  String sortie = 'a6', nom = '', etape = '';
  final lus = <_Lu>[];
  int k = 0; // étiquette affichée
  Uint8List? original; // page d'origine (petite) pour « Voir l'original »
  Uint8List? resultat; // PDF final
  Uint8List? apercu; // 1re page du PDF final en image
  bool charge = false;
  String? msg;
  List<Map> dernieres = [];
  Timer? _refaire;

  @override
  void initState() {
    super.initState();
    _lireDernieres();
  }

  @override
  void dispose() {
    _refaire?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------- dépôt
  Future<void> _choisirFichier() async {
    final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'], withData: true);
    final x = f?.files.firstOrNull;
    if (x == null) return;
    final o = x.bytes ?? (x.path != null ? await File(x.path!).readAsBytes() : null);
    if (o == null) return;
    await _lire(o, x.name);
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 95);
    if (x == null) return;
    await _lire(await x.readAsBytes(), 'photo-etiquette.jpg');
  }

  Future<im.Image?> _rendre(rx.PdfPage pg) async {
    final k = 300 / 72;
    final r = await pg.render(fullWidth: pg.width * k, fullHeight: pg.height * k, backgroundColor: 0xFFFFFFFF);
    if (r == null) return null;
    final u = await r.createImage();
    r.dispose();
    final bd = await u.toByteData(format: ui.ImageByteFormat.rawRgba);
    final w = u.width, h = u.height;
    u.dispose();
    if (bd == null) return null;
    return im.Image.fromBytes(width: w, height: h, bytes: bd.buffer, numChannels: 4, order: im.ChannelOrder.rgba);
  }

  Future<void> _lire(Uint8List o, String n) async {
    setState(() {
      charge = true;
      etape = 'Lecture du fichier…';
      msg = null;
      nom = n;
      lus.clear();
      k = 0;
      resultat = null;
      apercu = null;
      original = null;
    });
    try {
      final pages = <im.Image>[];
      if (o.length > 4 && String.fromCharCodes(o.sublist(0, 4)) == '%PDF') {
        rx.pdfrxFlutterInitialize();
        final doc = await rx.PdfDocument.openData(o);
        for (final pg in doc.pages.take(8)) {
          final i = await _rendre(pg);
          if (i != null) pages.add(i);
        }
        await doc.dispose();
      } else {
        final i = im.decodeImage(o);
        if (i != null) pages.add(im.bakeOrientation(i));
      }
      if (pages.isEmpty) throw 'Fichier illisible.';
      original = Uint8List.fromList(im.encodeJpg(im.copyResize(pages.first, width: 900), quality: 85));
      for (final (i, p) in pages.indexed) {
        setState(() => etape = 'Lecture de l’étiquette${pages.length > 1 ? ' (page ${i + 1}/${pages.length})' : ''}…');
        final petite = p.width > 2000 || p.height > 2000 ? im.copyResize(p, width: p.width >= p.height ? 2000 : null, height: p.height > p.width ? 2000 : null) : p;
        final r = await Api.postLong('/api/outils/etiquette-lire', {'base64': base64Encode(im.encodeJpg(petite, quality: 88))});
        if (!r.ok) throw r.erreur;
        for (final e in (r.json['etiquettes'] as List? ?? const [])) {
          if (e is! Map) continue;
          final l = _Lu.de(e);
          final rot = (e['rotation'] as num?)?.toInt() ?? 0;
          l.barres = _recopier(p, e['codeBarres'], rot, barres: true);
          l.code2D = _recopier(p, e['code2D'], rot, barres: false);
          lus.add(l);
        }
      }
      if (lus.isEmpty) throw 'Je n’ai pas trouvé d’étiquette dans ce fichier.';
      await _fabriquer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        charge = false;
        msg = e is String ? e : 'Fichier illisible.';
      });
    }
  }

  /// Recopie un code (barres ou 2D) de l'original : on découpe autour de la zone donnée par le serveur,
  /// on resserre sur l'encre, on passe en noir et blanc net, on le remet à l'endroit et on garde une marge blanche.
  Uint8List? _recopier(im.Image p, dynamic b, int rot, {required bool barres}) {
    if (b is! List || b.length != 4) return null;
    final W = p.width, H = p.height;
    final v = [for (final x in b) (x as num).toDouble() / 1000];
    final ex = barres ? 0.015 : 0.01;
    var x1 = ((v[1] - ex) * W).floor().clamp(0, W - 1), y1 = ((v[0] - ex) * H).floor().clamp(0, H - 1);
    var x2 = ((v[3] + ex) * W).ceil().clamp(x1 + 1, W), y2 = ((v[2] + ex) * H).ceil().clamp(y1 + 1, H);
    var c = im.copyCrop(p, x: x1, y: y1, width: x2 - x1, height: y2 - y1);
    // noir et blanc net + resserrage sur l'encre
    int mx = c.width, my = c.height, Mx = -1, My = -1;
    for (final px in c) {
      final noir = (px.r + px.g + px.b) / 3 < 140;
      final g = noir ? 0 : 255;
      px
        ..r = g
        ..g = g
        ..b = g;
      if (noir) {
        if (px.x < mx) mx = px.x;
        if (px.x > Mx) Mx = px.x;
        if (px.y < my) my = px.y;
        if (px.y > My) My = px.y;
      }
    }
    if (Mx < 0 || Mx - mx < 10 || My - my < 10) return null;
    c = im.copyCrop(c, x: mx, y: my, width: Mx - mx + 1, height: My - my + 1);
    if (rot != 0) c = im.copyRotate(c, angle: rot);
    if (barres) c = _bandeBarres(c);
    // marge blanche (zone de silence) autour du code
    final mx2 = barres ? 40 : 12, my2 = barres ? 4 : 12; // zone de silence à gauche et à droite des barres
    final f = im.Image(width: c.width + 2 * mx2, height: c.height + 2 * my2, numChannels: 3);
    im.fill(f, color: im.ColorRgb8(255, 255, 255));
    im.compositeImage(f, c, dstX: mx2, dstY: my2);
    return Uint8List.fromList(im.encodePng(f));
  }

  /// Code-barres à l'endroit : on ne garde que la bande des barres (lignes identiques), sans les chiffres dessous
  im.Image _bandeBarres(im.Image c) {
    if (c.width < c.height) c = im.copyRotate(c, angle: 90); // barres verticales, code couché
    final w = c.width, h = c.height;
    final lignes = [for (var y = 0; y < h; y++) [for (var x = 0; x < w; x++) c.getPixel(x, y).r < 128]];
    int trans(List<bool> l) {
      var n = 0;
      for (var i = 1; i < l.length; i++) {
        if (l[i] != l[i - 1]) n++;
      }
      return n;
    }
    // ligne de référence : celle qui a le plus de passages noir/blanc (au milieu des barres)
    var ref = 0, best = -1;
    for (var y = 0; y < h; y++) {
      final t = trans(lignes[y]);
      if (t > best) {
        best = t;
        ref = y;
      }
    }
    double pareil(int y) {
      var k = 0;
      for (var x = 0; x < w; x++) {
        if (lignes[y][x] == lignes[ref][x]) k++;
      }
      return k / w;
    }
    var y1 = ref, y2 = ref;
    while (y1 > 0 && pareil(y1 - 1) > 0.9) {
      y1--;
    }
    while (y2 < h - 1 && pareil(y2 + 1) > 0.9) {
      y2++;
    }
    if (y2 - y1 < h * 0.25) return c; // pas sûr : on garde tout
    return im.copyCrop(c, x: 0, y: y1, width: w, height: y2 - y1 + 1);
  }

  // ---------------------------------------------------------------- l'étiquette A6
  String _l1(String s) => s.replaceAll('’', "'").replaceAll('‘', "'").replaceAll(RegExp(r'[“”]'), '"').replaceAll(RegExp(r'[–—]'), '-').replaceAll(RegExp(r'[^\x20-\x7E\xA0-\xFF]'), '');

  pw.Widget _etq(_Lu l, pw.Font f, pw.Font fb) {
    pw.TextStyle st(double t, {bool g = false, pp.PdfColor? c}) => pw.TextStyle(font: g ? fb : f, fontSize: t, color: c);
    final noN = l.transporteur.toLowerCase().contains('mondial') ? 'N° Expédition :' : 'N° colis :';
    final infos = [if (l.numero.isNotEmpty) (noN, l.numero), if (l.poids.isNotEmpty) ('Poids :', l.poids), if (l.date.isNotEmpty) ('Date d\'envoi :', l.date)];
    return pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.7 * _mm)),
      padding: const pw.EdgeInsets.fromLTRB(4 * _mm, 4 * _mm, 4 * _mm, 3 * _mm),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('EXPÉDITEUR', style: st(8.5, g: true)),
            for (final x in l.expediteur.take(4)) pw.Text(_l1(x), style: st(7.5), maxLines: 1),
          ])),
          pw.SizedBox(width: 3 * _mm),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [for (final x in l.routage) pw.Text(_l1(x), style: st(10.5, g: true))]),
        ]),
        pw.SizedBox(height: 3 * _mm),
        if (l.barres != null) pw.SizedBox(height: 22 * _mm, child: pw.Image(pw.MemoryImage(l.barres!), fit: pw.BoxFit.fill)),
        if ((l.codeTexte.isNotEmpty ? l.codeTexte : l.numero).isNotEmpty) pw.Center(child: pw.Text(_l1(l.codeTexte.isNotEmpty ? l.codeTexte : l.numero), style: st(8.5))),
        pw.SizedBox(height: 3 * _mm),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          if (l.code2D != null) ...[pw.SizedBox(width: 24 * _mm, height: 24 * _mm, child: pw.Image(pw.MemoryImage(l.code2D!), fit: pw.BoxFit.contain)), pw.SizedBox(width: 4 * _mm)],
          pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            for (final i in infos)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 1.5 * _mm),
                child: pw.Row(children: [pw.SizedBox(width: 23 * _mm, child: pw.Text(i.$1, style: st(8, g: true))), pw.Expanded(child: pw.Text(_l1(i.$2), style: st(8)))]),
              ),
          ])),
        ]),
        pw.SizedBox(height: 3 * _mm),
        pw.Expanded(
          child: pw.Container(
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.6 * _mm)),
            padding: const pw.EdgeInsets.all(3 * _mm),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('DESTINATAIRE', style: st(9, g: true)),
              pw.SizedBox(height: 1.2 * _mm),
              for (final (i, x) in l.destinataire.indexed) pw.Padding(padding: const pw.EdgeInsets.only(bottom: 0.8 * _mm), child: pw.Text(_l1(x), style: st(i == 0 ? 11 : 9.5, g: i == 0))),
            ]),
          ),
        ),
        pw.SizedBox(height: 2.5 * _mm),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(_l1(l.transporteur), style: st(13, g: true, c: pp.PdfColors.grey700)),
          if (l.service.isNotEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 2 * _mm, vertical: 0.5 * _mm),
              decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.6 * _mm)),
              child: pw.Text(_l1(l.service), style: st(14, g: true)),
            ),
        ]),
      ]),
    );
  }

  Future<void> _fabriquer() async {
    if (lus.isEmpty) return;
    setState(() {
      charge = true;
      etape = 'Je refais l’étiquette…';
    });
    final f = pw.Font.helvetica(), fb = pw.Font.helveticaBold();
    final doc = pw.Document();
    if (sortie == 'a6') {
      for (final l in lus) {
        doc.addPage(pw.Page(pageFormat: _a6, margin: const pw.EdgeInsets.all(2.5 * _mm), build: (_) => _etq(l, f, fb)));
      }
    } else {
      for (var i = 0; i < lus.length; i += 4) {
        final lot = lus.skip(i).take(4).toList();
        doc.addPage(pw.Page(
          pageFormat: pp.PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Column(children: [
            for (var r = 0; r < 2; r++)
              pw.Expanded(
                  child: pw.Row(children: [
                for (var c = 0; c < 2; c++)
                  pw.Expanded(
                    child: pw.Container(
                      decoration: pw.BoxDecoration(border: pw.Border.all(color: pp.PdfColors.grey400, width: 0.3)),
                      padding: const pw.EdgeInsets.all(2.5 * _mm),
                      child: r * 2 + c < lot.length ? _etq(lot[r * 2 + c], f, fb) : pw.SizedBox(),
                    ),
                  ),
              ])),
          ]),
        ));
      }
    }
    final out = await doc.save();
    Uint8List? ap;
    try {
      rx.pdfrxFlutterInitialize();
      final d = await rx.PdfDocument.openData(out);
      final pg = d.pages[sortie == 'a6' ? k.clamp(0, d.pages.length - 1) : 0];
      final r = await pg.render(fullWidth: pg.width * 2, fullHeight: pg.height * 2, backgroundColor: 0xFFFFFFFF);
      if (r != null) {
        final u = await r.createImage();
        r.dispose();
        ap = (await u.toByteData(format: ui.ImageByteFormat.png))?.buffer.asUint8List();
        u.dispose();
      }
      await d.dispose();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      resultat = out;
      apercu = ap;
      charge = false;
      msg = null;
    });
  }

  void _modifie() {
    _refaire?.cancel();
    _refaire = Timer(const Duration(milliseconds: 700), _fabriquer);
  }

  String get _nomPdf {
    final t = lus.isEmpty ? 'etiquette' : lus.first.transporteur.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return 'etiquette-a6-$t-${DateTime.now().millisecondsSinceEpoch ~/ 1000}.pdf';
  }

  Future<void> _imprimer() async {
    if (resultat == null) return;
    await _garder(resultat!);
    await Printing.layoutPdf(name: 'Étiquette A6', format: sortie == 'a6' ? _a6 : pp.PdfPageFormat.a4, onLayout: (_) async => resultat!);
  }

  Future<void> _telecharger() async {
    if (resultat == null) return;
    await _garder(resultat!);
    await Api.ouvrirOctets(resultat!, _nomPdf);
  }

  void _voirOriginal() {
    if (original == null) return;
    showDialog(
      context: context,
      builder: (c) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Étiquette d’origine', style: titre(16)),
            const SizedBox(height: 10),
            Flexible(child: InteractiveViewer(maxScale: 5, child: Image.memory(original!, fit: BoxFit.contain))),
            const SizedBox(height: 10),
            _bt('Fermer', () => Navigator.pop(c)),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Dernières étiquettes (20)
  Future<void> _lireDernieres() async {
    final sp = await SharedPreferences.getInstance();
    try {
      final l = jsonDecode(sp.getString('etqA6') ?? '[]');
      if (l is List && mounted) setState(() => dernieres = [for (final x in l) if (x is Map) x]);
    } catch (_) {}
  }

  Future<void> _garder(Uint8List b) async {
    try {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/etiquettes-a6');
      await dir.create(recursive: true);
      final f = File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}.pdf');
      await f.writeAsBytes(b);
      final l0 = lus.isEmpty ? null : lus.first;
      final l = [
        {'t': l0?.transporteur ?? 'Étiquette', 'n': (l0 != null && l0.destinataire.isNotEmpty) ? l0.destinataire.first : nom, 'le': DateTime.now().toIso8601String(), 'f': f.path, 'a4': sortie != 'a6'},
        ...dernieres,
      ];
      for (final x in l.skip(20)) {
        try {
          await File('${x['f']}').delete();
        } catch (_) {}
      }
      final garde = l.take(20).toList();
      (await SharedPreferences.getInstance()).setString('etqA6', jsonEncode(garde));
      if (mounted) setState(() => dernieres = garde);
    } catch (_) {}
  }

  Future<void> _reimprimer(Map x) async {
    try {
      final b = await File('${x['f']}').readAsBytes();
      await Printing.layoutPdf(name: 'Étiquette A6', format: x['a4'] == true ? pp.PdfPageFormat.a4 : _a6, onLayout: (_) async => b);
    } catch (_) {
      setState(() => msg = 'Cette étiquette n’est plus sur l’appareil.');
    }
  }

  String _quand(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    final n = DateTime.now();
    final hh = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final j = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (j == 0) return 'Aujourd’hui $hh';
    if (j == 1) return 'Hier $hh';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} $hh';
  }

  // ---------------------------------------------------------------- éléments charte
  Widget _bt(String t, VoidCallback? tap, {bool vert = false, double haut = 44}) => GestureDetector(
        onTap: tap,
        child: Opacity(
          opacity: tap == null ? 0.45 : 1,
          child: Container(
            height: haut,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: vert ? kV : Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(13), boxShadow: const [BoxShadow(color: kN, offset: Offset(3, 3))]),
            child: Text(t, style: titre(14), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      );

  Widget _carte(Widget child, {EdgeInsets p = const EdgeInsets.all(14)}) => Container(
        padding: p,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  Widget _radio(String lab, bool on, VoidCallback tap, {String? sous, bool trait = true}) => GestureDetector(
        onTap: tap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: trait ? const Border(top: BorderSide(color: kT)) : null),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 18,
              height: 18,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: kN, width: 2)),
              alignment: Alignment.center,
              child: on ? Container(width: 9, height: 9, decoration: const BoxDecoration(color: kV, shape: BoxShape.circle)) : null,
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lab, style: texte(14, w: on ? FontWeight.w700 : FontWeight.w600)),
              if (sous != null) Text(sous, style: texte(12.5, c: kG)),
            ])),
          ]),
        ),
      );

  Widget _taille() => _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Taille de sortie', style: titre(15.5)),
        const SizedBox(height: 4),
        _radio('A6 · 10 × 15 cm', sortie == 'a6', () {
          setState(() => sortie = 'a6');
          _fabriquer();
        }, sous: 'Imprimante d’étiquettes ou feuille A6', trait: false),
        _radio('4 étiquettes A6 sur une feuille A4', sortie == 'a4', () {
          setState(() => sortie = 'a4');
          _fabriquer();
        }, sous: 'À découper'),
      ]));

  Widget _depot({bool tel = false}) => GestureDetector(
        onTap: _choisirFichier,
        child: CustomPaint(
          painter: _Pointilles(),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.download_rounded, size: 22, color: kN),
              ),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tel ? 'Dépose l’étiquette' : 'Dépose l’étiquette ici', style: titre(15.5)),
                Text(tel ? 'PDF ou photo · A4 ou A5' : 'PDF, JPG ou PNG · A4 ou A5 · même à l’envers, plusieurs étiquettes dans le même PDF, c’est possible', style: texte(12.5, c: kG)),
              ])),
            ]),
          ),
        ),
      );

  Widget _pill(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xFFF1FFE5), border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: titre(11)),
      );

  Widget _ligneFichier() => _carte(
        Row(children: [
          const Icon(Icons.description_outlined, size: 18, color: kG),
          const SizedBox(width: 8),
          Expanded(child: Text(nom, style: texte(13.5, w: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          if (charge && lus.isEmpty)
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kN))
          else if (lus.isNotEmpty)
            _pill('${lus.first.transporteur} · lue${lus.length > 1 ? ' · ${lus.length} étiquettes' : ''}'),
        ]),
        p: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      );

  // Infos lues, modifiables (une ligne par adresse)
  Widget _champ(String lab, String val, void Function(String) ch, {int lignes = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 104, child: Padding(padding: const EdgeInsets.only(top: 9), child: Text(lab, style: texte(13, c: kG, w: FontWeight.w600)))),
          Expanded(
            child: TextFormField(
              key: ValueKey('$k$lab$nom'),
              initialValue: val,
              minLines: 1,
              maxLines: lignes,
              style: texte(13.5),
              onChanged: (v) {
                ch(v);
                _modifie();
              },
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kT, width: 1.5)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kN, width: 1.5)),
              ),
            ),
          ),
        ]),
      );

  List<String> _lignes(String v) => v.split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();

  Widget _infos() {
    final l = lus[k];
    final codes = (l.barres != null ? 1 : 0) + (l.code2D != null ? 1 : 0);
    return _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('Infos lues sur l’étiquette', style: titre(15.5))),
        if (lus.length > 1)
          for (var i = 0; i < lus.length; i++)
            GestureDetector(
              onTap: () {
                setState(() => k = i);
                _fabriquer();
              },
              child: Container(
                margin: const EdgeInsets.only(left: 4),
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: i == k ? kV : Colors.white, border: Border.all(color: kN, width: 1.5), shape: BoxShape.circle),
                child: Text('${i + 1}', style: titre(12)),
              ),
            ),
      ]),
      const SizedBox(height: 10),
      _champ('Destinataire', l.destinataire.join('\n'), (v) => l.destinataire = _lignes(v), lignes: 5),
      _champ('Expéditeur', l.expediteur.join('\n'), (v) => l.expediteur = _lignes(v), lignes: 4),
      _champ('N° de colis', l.numero, (v) => l.numero = v.trim()),
      _champ('Codes de tri', l.routage.join('\n'), (v) => l.routage = _lignes(v).take(3).toList(), lignes: 3),
      _champ('Poids', l.poids, (v) => l.poids = v.trim()),
      _champ('Date', l.date, (v) => l.date = v.trim()),
      _champ('Transporteur', l.transporteur, (v) => l.transporteur = v.trim()),
      Row(children: [
        SizedBox(width: 104, child: Text('Codes-barres', style: texte(13, c: kG, w: FontWeight.w600))),
        Expanded(
          child: Row(children: [
            Flexible(child: Text(codes == 0 ? 'Aucun code trouvé : utilise l’original' : '$codes recopié${codes > 1 ? 's' : ''}', style: texte(13.5, w: FontWeight.w600, c: codes == 0 ? const Color(0xFFB3261E) : kN))),
            if (codes > 0) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF2E9E00))),
          ]),
        ),
      ]),
    ]));
  }

  Widget _resultat(double haut) => Container(
        height: haut,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(6), boxShadow: const [BoxShadow(color: kV, offset: Offset(4, 4))]),
        child: AspectRatio(
          aspectRatio: sortie == 'a6' ? 105 / 148 : 210 / 297,
          child: apercu == null ? const Center(child: CircularProgressIndicator(color: kN)) : Image.memory(apercu!, fit: BoxFit.contain, gaplessPlayback: true),
        ),
      );

  Widget _dernieres() => _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Dernières étiquettes', style: titre(15.5)),
        const SizedBox(height: 4),
        if (dernieres.isEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Les 20 dernières étiquettes imprimées restent ici.', style: texte(13, c: kG))),
        for (final (i, x) in dernieres.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: kT)) : null),
            child: Row(children: [
              const Icon(Icons.inventory_2_outlined, size: 18, color: Color(0xFF9A6B3A)),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x['t']} · ${x['n']}', style: texte(13.5, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(_quand('${x['le']}'), style: texte(12.5, c: kG)),
              ])),
              IntrinsicWidth(child: _bt('Réimprimer', () => _reimprimer(x), haut: 36)),
            ]),
          ),
      ]));

  Widget _etat() => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: msg != null
            ? Text(msg!, style: texte(13, c: const Color(0xFFB3261E), w: FontWeight.w700))
            : charge
                ? Row(children: [const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: kN)), const SizedBox(width: 8), Text(etape, style: texte(13, c: kG, w: FontWeight.w600))])
                : const SizedBox.shrink(),
      );

  @override
  Widget build(BuildContext context) {
    final pret = resultat != null && !charge;
    if (!widget.large) {
      return ListView(padding: const EdgeInsets.all(14), children: [
        _depot(tel: true),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: _bt('Choisir un fichier', _choisirFichier, haut: 40)), const SizedBox(width: 8), Expanded(child: _bt('Prendre en photo', _photo, haut: 40))]),
        if (nom.isNotEmpty) ...[const SizedBox(height: 10), _ligneFichier()],
        _etat(),
        if (lus.isNotEmpty) ...[const SizedBox(height: 10), _infos()],
        if (resultat != null) ...[const SizedBox(height: 14), Center(child: _resultat(300))],
        if (lus.isNotEmpty) ...[
          const SizedBox(height: 14),
          _bt('Imprimer l’étiquette A6', pret ? _imprimer : null, vert: true, haut: 46),
          const SizedBox(height: 10),
          Row(children: [Expanded(child: _bt('Télécharger', pret ? _telecharger : null, haut: 40)), const SizedBox(width: 8), Expanded(child: _bt('Voir l’original', original != null ? _voirOriginal : null, haut: 40))]),
        ],
        const SizedBox(height: 14),
        _taille(),
        const SizedBox(height: 12),
        _dernieres(),
      ]);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _depot(),
        if (nom.isNotEmpty) ...[const SizedBox(height: 10), _ligneFichier()],
        _etat(),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (lus.isNotEmpty) ...[_infos(), const SizedBox(height: 12)],
              _taille(),
            ]),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 300,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (resultat != null) ...[Center(child: _resultat(400)), const SizedBox(height: 6), Center(child: Text(sortie == 'a6' ? 'Étiquette A6 · 10 × 15 cm' : '4 étiquettes sur A4', style: texte(12.5, c: kG, w: FontWeight.w700))), const SizedBox(height: 14)],
              if (lus.isNotEmpty) ...[
                _bt('Imprimer l’étiquette A6', pret ? _imprimer : null, vert: true),
                const SizedBox(height: 10),
                Row(children: [Expanded(child: _bt('Télécharger', pret ? _telecharger : null)), const SizedBox(width: 8), Expanded(child: _bt('Voir l’original', original != null ? _voirOriginal : null))]),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        _dernieres(),
      ]),
    );
  }
}

/// Bord en pointillés de la zone de dépôt
class _Pointilles extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = kN
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final ch = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16)));
    for (final m in ch.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        c.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}
