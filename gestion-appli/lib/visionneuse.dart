import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart' as pf;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';
import 'package:printing/printing.dart';
import 'theme.dart';

/// Visionneuse (maquette 2.0-F validée) : tout PDF ou image ouvert dans la Gestion s'affiche dans l'appli,
/// avec deux boutons : « Imprimer » (imprimante de l'atelier) et « Télécharger » (Téléchargements).
/// Chromebook : par-dessus l'écran ; téléphone : plein écran. Les autres fichiers s'ouvrent avec l'appli du téléphone.

/// Donne le contexte de l'appli (posé par main.dart) : la visionneuse peut s'ouvrir de n'importe où
BuildContext? Function()? contexteVisionneuse;

enum _Sorte { pdf, image, autre }

_Sorte _sorte(Uint8List b, String nom) {
  bool debut(List<int> m) => b.length >= m.length && List.generate(m.length, (i) => b[i] == m[i]).every((x) => x);
  if (debut([0x25, 0x50, 0x44, 0x46])) return _Sorte.pdf;
  if (debut([0x89, 0x50, 0x4E, 0x47]) || debut([0xFF, 0xD8, 0xFF]) || debut([0x47, 0x49, 0x46]) || (debut([0x52, 0x49, 0x46, 0x46]) && b.length > 12 && String.fromCharCodes(b.sublist(8, 12)) == 'WEBP')) return _Sorte.image;
  return _Sorte.autre;
}

String _poids(int n) => n >= 1024 * 1024 ? '${(n / 1024 / 1024).toStringAsFixed(1).replaceAll('.', ',')} Mo' : '${(n / 1024).ceil()} Ko';

String _ext(Uint8List b, String nom) {
  final e = nom.contains('.') ? nom.split('.').last.toUpperCase() : '';
  if (e.isNotEmpty && e.length <= 4) return e == 'JPEG' ? 'JPG' : e;
  if (b.length > 3 && b[0] == 0x89) return 'PNG';
  if (b.length > 3 && b[0] == 0xFF) return 'JPG';
  return 'PDF';
}

/// Ouvre la visionneuse. Retourne false si le fichier n'est ni un PDF ni une image (l'appelant l'ouvre alors autrement).
Future<bool> ouvrirVisionneuse(Uint8List b, String nom, {BuildContext? context}) async {
  final s = _sorte(b, nom);
  final c = context ?? contexteVisionneuse?.call();
  if (s == _Sorte.autre || c == null || !c.mounted) return false;
  if (s == _Sorte.pdf && !nom.toLowerCase().endsWith('.pdf')) nom = '$nom.pdf';
  final large = MediaQuery.of(c).size.width >= kLarge;
  final v = Visionneuse(octets: b, nom: nom, pdf: s == _Sorte.pdf, large: large);
  if (large) {
    await showDialog(context: c, barrierColor: const Color(0x9E0D0F0D), builder: (_) => v);
  } else {
    await Navigator.of(c).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => v));
  }
  return true;
}

class Visionneuse extends StatefulWidget {
  final Uint8List octets;
  final String nom;
  final bool pdf, large;
  const Visionneuse({super.key, required this.octets, required this.nom, required this.pdf, required this.large});
  @override
  State<Visionneuse> createState() => _VisionneuseState();
}

class _VisionneuseState extends State<Visionneuse> {
  final List<Uint8List> pages = [];
  final List<Size> tailles = [];
  int nbPages = 0, page = 0;
  bool charge = true;
  String? ko, info;
  final tc = TransformationController();
  final pc = PageController();
  double zoom = 1;

  @override
  void initState() {
    super.initState();
    widget.pdf ? _lirePdf() : _lireImage();
  }

  @override
  void dispose() {
    tc.dispose();
    pc.dispose();
    super.dispose();
  }

  Future<void> _lirePdf() async {
    try {
      pdfrxFlutterInitialize();
      final doc = await PdfDocument.openData(widget.octets);
      nbPages = doc.pages.length;
      for (final p in doc.pages.take(60)) {
        final k = (150 / 72).clamp(0.5, 4000 / (p.width > p.height ? p.width : p.height));
        final img = await p.render(fullWidth: p.width * k, fullHeight: p.height * k);
        if (img == null) continue;
        final u = await img.createImage();
        img.dispose();
        final bd = await u.toByteData(format: ui.ImageByteFormat.png);
        u.dispose();
        if (bd == null) continue;
        if (!mounted) break;
        setState(() {
          pages.add(bd.buffer.asUint8List());
          tailles.add(Size(p.width, p.height));
        });
      }
      await doc.dispose();
      final f = tailles.isEmpty ? '' : _format(tailles.first);
      info = '$nbPages page${nbPages > 1 ? 's' : ''}${f.isEmpty ? '' : ' · $f'} · ${_poids(widget.octets.length)}';
    } catch (_) {
      ko = 'Ce PDF ne s’ouvre pas dans l’appli. Tu peux le télécharger.';
    }
    if (mounted) setState(() => charge = false);
  }

  Future<void> _lireImage() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.octets);
      final fr = await codec.getNextFrame();
      info = 'Image · ${fr.image.width} × ${fr.image.height} px · ${_poids(widget.octets.length)}';
      tailles.add(Size(fr.image.width.toDouble(), fr.image.height.toDouble()));
      fr.image.dispose();
    } catch (_) {
      info = 'Image · ${_poids(widget.octets.length)}';
    }
    if (mounted) setState(() => charge = false);
  }

  /// Format d'une page en points (A3, A4, A5, A6) sinon ses dimensions en mm
  String _format(Size s) {
    final a = s.shortestSide / 72 * 25.4, b = s.longestSide / 72 * 25.4;
    for (final (n, x, y) in [('A6', 105, 148), ('A5', 148, 210), ('A4', 210, 297), ('A3', 297, 420)]) {
      if ((a - x).abs() < 4 && (b - y).abs() < 4) return n;
    }
    return '${a.round()} × ${b.round()} mm';
  }

  // ——————————————————— actions
  Future<void> _imprimer() async {
    try {
      Uint8List doc = widget.octets;
      if (!widget.pdf) {
        final d = pw.Document();
        final im = pw.MemoryImage(widget.octets);
        final s = tailles.isEmpty ? const Size(1, 1.414) : tailles.first;
        d.addPage(pw.Page(pageFormat: s.width > s.height ? pf.PdfPageFormat.a4.landscape : pf.PdfPageFormat.a4, margin: const pw.EdgeInsets.all(18), build: (_) => pw.Center(child: pw.Image(im, fit: pw.BoxFit.contain))));
        doc = await d.save();
      }
      await Printing.layoutPdf(name: widget.nom, onLayout: (_) async => doc);
    } catch (_) {
      if (mounted) message(context, 'Impression impossible sur cet appareil.');
    }
  }

  Future<void> _telecharger() async {
    try {
      final r = await FilePicker.platform.saveFile(dialogTitle: 'Télécharger', fileName: widget.nom, bytes: widget.octets);
      if (r != null && mounted) _bandeau();
    } catch (_) {
      if (mounted) message(context, 'Téléchargement impossible sur cet appareil.');
    }
  }

  void _bandeau() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: kN,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(children: [
          const Icon(Icons.check_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 9),
          Expanded(child: Text.rich(TextSpan(children: [const TextSpan(text: 'Enregistré dans '), TextSpan(text: 'Téléchargements', style: texte(13, c: kV, w: FontWeight.w800)), TextSpan(text: ' · ${widget.nom}')]), style: texte(13, c: Colors.white, w: FontWeight.w600))),
        ]),
      ));

  void _aller(int i) {
    if (i < 0 || i >= pages.length) return;
    setState(() => page = i);
    if (pc.hasClients) pc.animateToPage(i, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    tc.value = Matrix4.identity();
    zoom = 1;
  }

  void _zoomer(double f) {
    zoom = (zoom * f).clamp(1.0, 5.0);
    setState(() => tc.value = Matrix4.identity()..scale(zoom));
  }

  // ——————————————————— pièces
  Widget _boutons({bool plein = false}) {
    Widget b(String t, IconData ic, VoidCallback onTap, bool vert) => Container(
          height: plein ? 52 : 46,
          decoration: vert ? BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: kOmbreVerte) : null,
          child: Material(
            color: vert ? kV : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: vert ? BorderSide.none : const BorderSide(color: kBordBouton, width: 1.5)),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: charge ? null : onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(mainAxisSize: plein ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [Icon(ic, size: 19), const SizedBox(width: 9), Text(t, style: titre(15.5))]),
              ),
            ),
          ),
        );
    final dl = b('Télécharger', Icons.download_rounded, _telecharger, false), pr = b('Imprimer', Icons.print_outlined, _imprimer, true);
    return plein ? Row(children: [Expanded(child: dl), const SizedBox(width: 10), Expanded(child: pr)]) : Row(mainAxisSize: MainAxisSize.min, children: [dl, const SizedBox(width: 10), pr]);
  }

  Widget _rond(IconData ic, VoidCallback? onTap, {double t = 36, Color fond = kGrisBtn}) => Material(
        color: fond,
        shape: const CircleBorder(),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: t, height: t, child: Icon(ic, size: t * .5))),
      );

  Widget _icone() => Container(
        width: widget.large ? 40 : 34,
        height: widget.large ? 48 : 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(8)),
        child: Text(_ext(widget.octets, widget.nom), style: titre(11, c: kV)),
      );

  Widget _feuille(Uint8List png) => Container(decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x2E000000), blurRadius: 24, offset: Offset(0, 6))]), child: Image.memory(png, fit: BoxFit.contain, filterQuality: FilterQuality.medium));

  Widget _attente(Color c) => Center(child: ko != null ? Padding(padding: const EdgeInsets.all(24), child: Text(ko!, textAlign: TextAlign.center, style: texte(14, c: c, w: FontWeight.w700))) : const CircularProgressIndicator(color: kV));

  Widget _contenu(EdgeInsets marge) {
    if (!widget.pdf) {
      return InteractiveViewer(transformationController: tc, minScale: 1, maxScale: 6, child: Padding(padding: marge, child: Center(child: Container(decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x2E000000), blurRadius: 24, offset: Offset(0, 6))]), child: Image.memory(widget.octets, fit: BoxFit.contain)))));
    }
    if (pages.isEmpty) return _attente(widget.large ? kG : Colors.white);
    return PageView.builder(
      controller: pc,
      itemCount: pages.length,
      onPageChanged: (i) => setState(() {
        page = i;
        tc.value = Matrix4.identity();
        zoom = 1;
      }),
      itemBuilder: (_, i) => InteractiveViewer(transformationController: i == page ? tc : null, minScale: 1, maxScale: 6, child: Padding(padding: marge, child: Center(child: _feuille(pages[i])))),
    );
  }

  @override
  Widget build(BuildContext context) => widget.large ? _grand() : _tel();

  Widget _grand() => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 60, vertical: 35),
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kMenuBord, width: 1.5), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kV, width: 3))),
              child: Row(children: [
                _icone(),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(widget.nom, style: titre(17), maxLines: 1, overflow: TextOverflow.ellipsis), Text(info ?? 'Ouverture…', style: texte(12.5, c: kG, w: FontWeight.w600))])),
                if (widget.pdf && nbPages > 1)
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)),
                    child: Row(children: [_rond(Icons.chevron_left_rounded, () => _aller(page - 1), t: 28, fond: Colors.white), Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('${page + 1} / $nbPages', style: titre(14))), _rond(Icons.chevron_right_rounded, () => _aller(page + 1), t: 28, fond: Colors.white)]),
                  ),
                const SizedBox(width: 10),
                _rond(Icons.remove_rounded, () => _zoomer(1 / 1.4)),
                const SizedBox(width: 6),
                _rond(Icons.add_rounded, () => _zoomer(1.4)),
                const SizedBox(width: 12),
                _boutons(),
                const SizedBox(width: 12),
                _rond(Icons.close_rounded, () => Navigator.pop(context), t: 42),
              ]),
            ),
            Expanded(
              child: Container(
                color: const Color(0xFFE9ECE6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (widget.pdf && pages.length > 1)
                    SizedBox(
                      width: 128,
                      child: ListView(padding: const EdgeInsets.all(16), children: [
                        for (var i = 0; i < pages.length; i++) ...[
                          GestureDetector(
                            onTap: () => _aller(i),
                            child: Container(
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: i == page ? kV : Colors.transparent, width: 2), boxShadow: i == page ? const [BoxShadow(color: Color(0x6679FF22), spreadRadius: 3)] : null),
                              padding: const EdgeInsets.all(4),
                              child: Image.memory(pages[i], fit: BoxFit.contain),
                            ),
                          ),
                          Padding(padding: const EdgeInsets.only(top: 3, bottom: 10), child: Text('${i + 1}', textAlign: TextAlign.center, style: texte(11, c: kG, w: FontWeight.w700))),
                        ],
                      ]),
                    ),
                  Expanded(child: _contenu(const EdgeInsets.all(16))),
                ]),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
              child: Row(children: [
                Expanded(child: Text(widget.pdf ? 'Pince ou molette pour zoomer · flèches pour changer de page' : 'Pince ou molette pour zoomer', style: texte(12.5, c: kG, w: FontWeight.w600))),
                Text.rich(TextSpan(children: [TextSpan(text: 'Imprimer', style: texte(12.5, w: FontWeight.w800)), const TextSpan(text: ' ouvre l’imprimante de l’atelier · '), TextSpan(text: 'Télécharger', style: texte(12.5, w: FontWeight.w800)), const TextSpan(text: ' range le fichier dans Téléchargements')]), style: texte(12.5, c: kG, w: FontWeight.w600)),
              ]),
            ),
          ]),
        ),
      );

  Widget _tel() {
    final mq = MediaQuery.of(context);
    final sous = widget.pdf ? (nbPages > 0 ? 'Page ${page + 1} sur $nbPages${tailles.isEmpty ? '' : ' · ${_format(tailles.first)}'}' : 'Ouverture…') : (info ?? 'Image');
    return Scaffold(
      backgroundColor: const Color(0xFF2A3027),
      body: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(14, mq.padding.top + 8, 14, 12),
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
          child: Row(children: [
            _rond(Icons.close_rounded, () => Navigator.pop(context)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(widget.nom, style: titre(16), maxLines: 1, overflow: TextOverflow.ellipsis), Text(sous, style: texte(11.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)])),
          ]),
        ),
        Expanded(child: _contenu(const EdgeInsets.all(14))),
        if (widget.pdf && pages.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < pages.length && i < 12; i++) AnimatedContainer(duration: const Duration(milliseconds: 150), margin: const EdgeInsets.symmetric(horizontal: 3), width: i == page ? 22 : 8, height: 8, decoration: BoxDecoration(color: i == page ? kV : kG, borderRadius: BorderRadius.circular(9))),
            ]),
          ),
        Container(color: Colors.white, padding: EdgeInsets.fromLTRB(14, 12, 14, 18 + mq.padding.bottom), child: _boutons(plein: true)),
      ]),
    );
  }
}
