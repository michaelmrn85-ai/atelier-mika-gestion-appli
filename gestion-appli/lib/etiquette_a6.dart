// Bulle Outils · Étiquette A6 (maquette etq-a6 validée le 30/12/2026)
// Tu déposes l'étiquette du transporteur (PDF, JPG, PNG, A4 ou A5) : la Gestion trouve l'étiquette sur la page,
// la recadre (tournée si besoin) et sort une étiquette A6 10 × 15 — ou 4 A6 sur une feuille A4.
// Rien n'est retapé : on découpe l'image de l'original, les codes-barres restent ceux du transporteur.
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

const _transporteurs = [('auto', 'Trouvé tout seul'), ('Chronopost', 'Chronopost'), ('Mondial Relay', 'Mondial Relay'), ('Colissimo', 'Colissimo'), ('Autre', 'Autre')];

/// Une étiquette trouvée : l'image de la page et le cadre (en fractions de la page)
class _Etq {
  final im.Image page;
  double g, h, d, b; // gauche, haut, droite, bas (0..1)
  _Etq(this.page, this.g, this.h, this.d, this.b);
}

class EtiquetteA6 extends StatefulWidget {
  final bool large;
  const EtiquetteA6({super.key, required this.large});
  @override
  State<EtiquetteA6> createState() => _EtiquetteA6State();
}

class _EtiquetteA6State extends State<EtiquetteA6> {
  String transp = 'auto', sortie = 'a6', nom = '', format = '', trouve = '';
  final etq = <_Etq>[];
  Uint8List? apercuOrig; // page d'origine (petite) pour l'aperçu
  Uint8List? resultat; // PDF final
  List<Uint8List> vignettes = [];
  bool charge = false;
  String? msg;
  List<Map> dernieres = [];

  @override
  void initState() {
    super.initState();
    _lireDernieres();
  }

  String get _transpFinal => transp == 'auto' ? (trouve.isEmpty ? 'Transporteur' : trouve) : transp;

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

  Future<void> _lire(Uint8List o, String n) async {
    setState(() {
      charge = true;
      msg = null;
      nom = n;
      etq.clear();
      resultat = null;
      vignettes = [];
      trouve = '';
    });
    try {
      final pages = <im.Image>[];
      final estPdf = o.length > 4 && String.fromCharCodes(o.sublist(0, 4)) == '%PDF';
      if (estPdf) {
        rx.pdfrxFlutterInitialize();
        final doc = await rx.PdfDocument.openData(o);
        for (final pg in doc.pages.take(20)) {
          if (trouve.isEmpty) {
            try {
              final t = (await pg.loadText())?.fullText.toLowerCase() ?? '';
              trouve = t.contains('chronopost') ? 'Chronopost' : t.contains('mondial relay') || t.contains('mondialrelay') ? 'Mondial Relay' : t.contains('colissimo') ? 'Colissimo' : '';
            } catch (_) {}
          }
          final k = 220 / 72;
          final r = await pg.render(fullWidth: pg.width * k, fullHeight: pg.height * k);
          if (r == null) continue;
          final u = await r.createImage();
          r.dispose();
          final bd = await u.toByteData(format: ui.ImageByteFormat.rawRgba);
          final w = u.width, h = u.height;
          u.dispose();
          if (bd == null) continue;
          pages.add(im.Image.fromBytes(width: w, height: h, bytes: bd.buffer, numChannels: 4, order: im.ChannelOrder.rgba));
          if (format.isEmpty) format = _formatPage(pg.width, pg.height);
        }
        await doc.dispose();
      } else {
        final i = im.decodeImage(o);
        if (i != null) pages.add(im.bakeOrientation(i));
        if (pages.isNotEmpty) format = _formatPage(pages.first.width.toDouble(), pages.first.height.toDouble());
      }
      if (trouve.isEmpty) {
        final l = n.toLowerCase();
        trouve = l.contains('chrono') ? 'Chronopost' : l.contains('mondial') || l.contains('relay') ? 'Mondial Relay' : l.contains('colissimo') ? 'Colissimo' : '';
      }
      for (final p in pages) {
        for (final c in _trouver(p)) {
          etq.add(_Etq(p, c.$1, c.$2, c.$3, c.$4));
        }
      }
      if (pages.isNotEmpty) apercuOrig = Uint8List.fromList(im.encodePng(im.copyResize(pages.first, width: 420)));
      if (etq.isEmpty) {
        setState(() {
          charge = false;
          msg = 'Je n’ai pas trouvé d’étiquette dans ce fichier.';
        });
        return;
      }
      await _fabriquer();
    } catch (_) {
      setState(() {
        charge = false;
        msg = 'Fichier illisible.';
      });
    }
  }

  String _formatPage(double w, double h) {
    final r = (w > h ? w / h : h / w);
    final grand = w > h ? w : h;
    if ((r - 1.414).abs() < 0.06) return grand > 700 ? 'A4' : 'A5';
    return 'photo';
  }

  // ---------------------------------------------------------------- recherche de l'étiquette sur la page
  // On réduit la page, on repère les bandes blanches qui séparent les blocs, et on garde le ou les blocs
  // les plus denses (codes-barres, cadres) : c'est l'étiquette. Les consignes en petit texte sont écartées.
  List<(double, double, double, double)> _trouver(im.Image p) => trouverEtiquettes(p);

  im.Image _decoupe(_Etq e) {
    final W = e.page.width, H = e.page.height;
    final x = (e.g * W).round(), y = (e.h * H).round();
    var c = im.copyCrop(e.page, x: x, y: y, width: ((e.d - e.g) * W).round().clamp(10, W - x), height: ((e.b - e.h) * H).round().clamp(10, H - y));
    if (c.width > c.height) c = im.copyRotate(c, angle: 90);
    return c;
  }

  // ---------------------------------------------------------------- PDF A6 ou 4 A6 sur A4
  Future<void> _fabriquer() async {
    setState(() => charge = true);
    final imgs = [for (final e in etq) _decoupe(e)];
    final pngs = [for (final i in imgs) Uint8List.fromList(im.encodePng(i))];
    final doc = pw.Document();
    const mm = pp.PdfPageFormat.mm;
    pw.Widget case_(Uint8List b) => pw.Padding(padding: const pw.EdgeInsets.all(3 * mm), child: pw.Center(child: pw.Image(pw.MemoryImage(b), fit: pw.BoxFit.contain)));
    if (sortie == 'a6') {
      for (final b in pngs) {
        doc.addPage(pw.Page(pageFormat: const pp.PdfPageFormat(105 * mm, 148 * mm), margin: pw.EdgeInsets.zero, build: (_) => case_(b)));
      }
    } else {
      for (var k = 0; k < pngs.length; k += 4) {
        final lot = pngs.skip(k).take(4).toList();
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
                    child: r * 2 + c < lot.length ? case_(lot[r * 2 + c]) : pw.SizedBox(),
                  )),
              ])),
          ]),
        ));
      }
    }
    final out = await doc.save();
    if (!mounted) return;
    setState(() {
      resultat = out;
      vignettes = [for (final i in imgs) Uint8List.fromList(im.encodePng(im.copyResize(i, width: 360)))];
      charge = false;
      msg = null;
    });
  }

  String get _nomPdf => 'etiquette-a6-${_transpFinal.toLowerCase().replaceAll(' ', '-')}-${DateTime.now().millisecondsSinceEpoch ~/ 1000}.pdf';

  Future<void> _imprimer() async {
    if (resultat == null) return;
    await _garder(resultat!);
    await Printing.layoutPdf(name: 'Étiquette A6', format: sortie == 'a6' ? const pp.PdfPageFormat(105 * pp.PdfPageFormat.mm, 148 * pp.PdfPageFormat.mm) : pp.PdfPageFormat.a4, onLayout: (_) async => resultat!);
  }

  Future<void> _telecharger() async {
    if (resultat == null) return;
    await _garder(resultat!);
    await Api.ouvrirOctets(resultat!, _nomPdf);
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
      final l = [
        {'t': _transpFinal, 'n': nom.replaceAll(RegExp(r'\.[^.]+$'), ''), 'le': DateTime.now().toIso8601String(), 'f': f.path, 'a4': sortie != 'a6'},
        ...dernieres.where((x) => x['f'] != f.path),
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
      await Printing.layoutPdf(name: 'Étiquette A6', format: x['a4'] == true ? pp.PdfPageFormat.a4 : const pp.PdfPageFormat(105 * pp.PdfPageFormat.mm, 148 * pp.PdfPageFormat.mm), onLayout: (_) async => b);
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

  // ---------------------------------------------------------------- Ajuster le cadre
  Future<void> _ajuster() async {
    if (etq.isEmpty) return;
    var k = 0;
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, ss) {
        final e = etq[k];
        Widget curseur(String lab, double v, void Function(double) ch) => Row(children: [
              SizedBox(width: 64, child: Text(lab, style: texte(13, w: FontWeight.w700))),
              Expanded(child: Slider(value: v, min: 0, max: 1, activeColor: kN, thumbColor: kV, onChanged: (x) => ss(() => ch(x)))),
            ]);
        final ap = Uint8List.fromList(im.encodePng(im.copyResize(e.page, width: 360)));
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Ajuster le cadre${etq.length > 1 ? ' · étiquette ${k + 1}/${etq.length}' : ''}', style: titre(17)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 300,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: e.page.width / e.page.height,
                      child: LayoutBuilder(builder: (_, bc) => Stack(children: [
                            Positioned.fill(child: Image.memory(ap, fit: BoxFit.fill, gaplessPlayback: true)),
                            Positioned(
                              left: e.g * bc.maxWidth,
                              top: e.h * bc.maxHeight,
                              width: ((e.d - e.g) * bc.maxWidth).clamp(4, bc.maxWidth),
                              height: ((e.b - e.h) * bc.maxHeight).clamp(4, bc.maxHeight),
                              child: Container(decoration: BoxDecoration(border: Border.all(color: kV, width: 2.5), color: kV.withValues(alpha: 0.08))),
                            ),
                          ])),
                    ),
                  ),
                ),
                curseur('Haut', e.h, (x) => e.h = x.clamp(0, e.b - 0.05)),
                curseur('Bas', e.b, (x) => e.b = x.clamp(e.h + 0.05, 1)),
                curseur('Gauche', e.g, (x) => e.g = x.clamp(0, e.d - 0.05)),
                curseur('Droite', e.d, (x) => e.d = x.clamp(e.g + 0.05, 1)),
                const SizedBox(height: 8),
                Row(children: [
                  if (etq.length > 1) ...[Expanded(child: _bt('Suivante', () => ss(() => k = (k + 1) % etq.length))), const SizedBox(width: 8)],
                  Expanded(child: _bt('Valider', () => Navigator.pop(c), vert: true)),
                ]),
              ]),
            ),
          ),
        );
      }),
    );
    await _fabriquer();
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

  Widget _options() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Transporteur', style: titre(15.5)),
          const SizedBox(height: 4),
          for (final (i, t) in _transporteurs.indexed)
            _radio(t.$2, transp == t.$1, () => setState(() => transp = t.$1), trait: i > 0, sous: t.$1 == 'auto' && trouve.isNotEmpty ? 'Ici : $trouve' : null),
        ])),
        const SizedBox(height: 12),
        _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Taille de sortie', style: titre(15.5)),
          const SizedBox(height: 4),
          _radio('A6 · 10 × 15 cm', sortie == 'a6', () {
            setState(() => sortie = 'a6');
            if (etq.isNotEmpty) _fabriquer();
          }, sous: 'Imprimante d’étiquettes ou feuille A6', trait: false),
          _radio('4 étiquettes A6 sur une feuille A4', sortie == 'a4', () {
            setState(() => sortie = 'a4');
            if (etq.isNotEmpty) _fabriquer();
          }, sous: 'À découper'),
        ])),
      ]);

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
                Text(tel ? 'PDF ou photo · A4 ou A5' : 'PDF, JPG ou PNG · A4 ou A5 · plusieurs étiquettes dans le même PDF, c’est possible', style: texte(12.5, c: kG)),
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

  Widget _ligneFichier({bool tel = false}) => _carte(
        Row(children: [
          const Icon(Icons.description_outlined, size: 18, color: kG),
          const SizedBox(width: 8),
          Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: nom, style: texte(13.5, w: FontWeight.w700)), if (!tel && format.isNotEmpty) TextSpan(text: '  ·  $format', style: texte(13, c: kG))]), maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          if (charge)
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kN))
          else if (etq.isNotEmpty)
            _pill(tel ? _transpFinal : '${etq.length} étiquette${etq.length > 1 ? 's' : ''} trouvée${etq.length > 1 ? 's' : ''}'),
        ]),
        p: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      );

  Widget _resultat(double haut) => Column(children: [
        Container(
          height: haut,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(6), boxShadow: const [BoxShadow(color: kV, offset: Offset(4, 4))]),
          child: AspectRatio(aspectRatio: 105 / 148, child: vignettes.isEmpty ? const SizedBox() : Image.memory(vignettes.first, fit: BoxFit.contain)),
        ),
        if (vignettes.length > 1) Padding(padding: const EdgeInsets.only(top: 6), child: Text('+ ${vignettes.length - 1} autre${vignettes.length > 2 ? 's' : ''} dans le PDF', style: texte(12, c: kG))),
      ]);

  Widget _apercus() {
    final e = etq.isEmpty ? null : etq.first;
    return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.center, children: [
      Column(children: [
        Container(
          height: 260,
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(4)),
          child: apercuOrig == null || e == null
              ? const SizedBox(width: 184)
              : AspectRatio(
                  aspectRatio: e.page.width / e.page.height,
                  child: LayoutBuilder(builder: (_, bc) => Stack(children: [
                        Positioned.fill(child: Image.memory(apercuOrig!, fit: BoxFit.fill)),
                        for (final x in etq.where((x) => x.page == e.page))
                          Positioned(
                            left: x.g * bc.maxWidth,
                            top: x.h * bc.maxHeight,
                            width: (x.d - x.g) * bc.maxWidth,
                            height: (x.b - x.h) * bc.maxHeight,
                            child: Container(decoration: BoxDecoration(border: Border.all(color: kV, width: 2.5))),
                          ),
                      ])),
                ),
        ),
        const SizedBox(height: 6),
        Text('Ton fichier${format.isNotEmpty && format != 'photo' ? ' ($format)' : ''}', style: texte(12.5, c: kG, w: FontWeight.w700)),
      ]),
      const Icon(Icons.arrow_forward_rounded, color: kN),
      Column(children: [_resultat(260), const SizedBox(height: 6), Text('Étiquette A6 · 10 × 15 cm', style: texte(12.5, c: kG, w: FontWeight.w700))]),
    ]);
  }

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

  Widget _msg() => msg == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(top: 10), child: Text(msg!, style: texte(13, c: const Color(0xFFB3261E), w: FontWeight.w700)));

  @override
  Widget build(BuildContext context) {
    final pret = resultat != null && !charge;
    if (!widget.large) {
      return ListView(padding: const EdgeInsets.all(14), children: [
        _depot(tel: true),
        const SizedBox(height: 10),
        Row(children: [Expanded(child: _bt('Choisir un fichier', _choisirFichier, haut: 40)), const SizedBox(width: 8), Expanded(child: _bt('Prendre en photo', _photo, haut: 40))]),
        if (nom.isNotEmpty) ...[const SizedBox(height: 10), _ligneFichier(tel: true)],
        _msg(),
        if (vignettes.isNotEmpty) ...[const SizedBox(height: 14), Center(child: _resultat(250))],
        if (nom.isNotEmpty) ...[const SizedBox(height: 14), _bt('Imprimer l’étiquette A6', pret ? _imprimer : null, vert: true, haut: 46)],
        if (nom.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [Expanded(child: _bt('Télécharger', pret ? _telecharger : null, haut: 40)), const SizedBox(width: 8), Expanded(child: _bt('Ajuster le cadre', pret ? _ajuster : null, haut: 40))]),
        ],
        const SizedBox(height: 14),
        _options(),
        const SizedBox(height: 12),
        _dernieres(),
      ]);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 230, child: _options()),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _depot(),
            if (nom.isNotEmpty) ...[const SizedBox(height: 10), _ligneFichier()],
            _msg(),
            if (etq.isNotEmpty) ...[const SizedBox(height: 14), _apercus()],
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: [
              IntrinsicWidth(child: _bt('Imprimer l’étiquette A6', pret ? _imprimer : null, vert: true)),
              IntrinsicWidth(child: _bt('Télécharger le PDF', pret ? _telecharger : null)),
              IntrinsicWidth(child: _bt('Ajuster le cadre', pret ? _ajuster : null)),
            ]),
            const SizedBox(height: 14),
            _dernieres(),
          ]),
        ),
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

/// Cadres des étiquettes trouvées sur une page (fractions 0..1 : gauche, haut, droite, bas)
List<(double, double, double, double)> trouverEtiquettes(im.Image p) {
    final s = im.copyResize(p, width: 300);
    final w = s.width, h = s.height;
    final noir = List.generate(h, (_) => List.filled(w, false));
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final px = s.getPixel(x, y);
        noir[y][x] = (px.r + px.g + px.b) / 3 < 150;
      }
    }
    List<(int, int)> blocs(List<int> profil, int ecartMin) {
      final r = <(int, int)>[];
      int? deb;
      var vide = 0;
      for (var i = 0; i < profil.length; i++) {
        if (profil[i] > 0) {
          deb ??= i;
          vide = 0;
        } else if (deb != null) {
          vide++;
          if (vide >= ecartMin) {
            r.add((deb, i - vide));
            deb = null;
            vide = 0;
          }
        }
      }
      if (deb != null) r.add((deb, profil.length - 1 - vide));
      return r;
    }

    final lignes = [for (var y = 0; y < h; y++) noir[y].where((e) => e).length];
    final bandes = blocs(lignes, (h * 0.035).round().clamp(4, 40));
    final cand = <(int, int, int, int, double)>[];
    for (final bd in bandes) {
      if (bd.$2 - bd.$1 < h * 0.06) continue;
      final cols = [for (var x = 0; x < w; x++) [for (var y = bd.$1; y <= bd.$2; y++) noir[y][x]].where((e) => e).length];
      for (final c in blocs(cols, (w * 0.05).round().clamp(4, 30))) {
        if (c.$2 - c.$1 < w * 0.15) continue;
        var n = 0;
        for (var y = bd.$1; y <= bd.$2; y++) {
          for (var x = c.$1; x <= c.$2; x++) {
            if (noir[y][x]) n++;
          }
        }
        final aire = (bd.$2 - bd.$1 + 1) * (c.$2 - c.$1 + 1);
        cand.add((c.$1, bd.$1, c.$2, bd.$2, n * (n / aire)));
      }
    }
    if (cand.isEmpty) return [];
    cand.sort((a, b) => b.$5.compareTo(a.$5));
    final garde = cand.where((c) => c.$5 >= cand.first.$5 * 0.45).take(4).toList()..sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1));
    const m = 0.012; // ~2,5 mm de marge
    return [
      for (final c in garde) ((c.$1 / w - m).clamp(0.0, 1.0), (c.$2 / h - m).clamp(0.0, 1.0), ((c.$3 + 1) / w + m).clamp(0.0, 1.0), ((c.$4 + 1) / h + m).clamp(0.0, 1.0)),
    ];
  }
