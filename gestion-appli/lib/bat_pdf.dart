// Générer le BAT dans l'appli (même contenu que la Gestion web) : en-tête, client, commande, aperçu des fichiers (4 premières pages), bon pour accord.
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' as rx;
import 'api.dart';

const _v = PdfColor.fromInt(0xFF79FF22), _n = PdfColor.fromInt(0xFF0D0F0D), _g = PdfColor.fromInt(0xFF5B6358), _jaune = PdfColor.fromInt(0xFFFFF8E1), _pale = PdfColor.fromInt(0xFFE9FFD9);

Future<List<Uint8List>> _apercus(Map f) async {
  final url = '${f['url'] ?? ''}';
  if (url.isEmpty) return const [];
  final ext = '${f['nom'] ?? url}'.split('.').last.toLowerCase();
  final b = await Api.octets(url);
  if (b == null) return const [];
  if (['jpg', 'jpeg', 'png'].contains(ext)) return [b];
  if (ext != 'pdf') return const [];
  final out = <Uint8List>[];
  try {
    final doc = await rx.PdfDocument.openData(b);
    for (final p in doc.pages.take(4)) {
      final k = 900 / p.width;
      final img = await p.render(fullWidth: p.width * k, fullHeight: p.height * k, backgroundColor: 0xFFFFFFFF);
      if (img == null) continue;
      final u = await img.createImage();
      img.dispose();
      final d = await u.toByteData(format: ui.ImageByteFormat.png);
      u.dispose();
      if (d != null) out.add(d.buffer.asUint8List());
    }
    await doc.dispose();
  } catch (_) {}
  return out;
}

pw.Widget _carte(String k, pw.Widget corps, {PdfColor fond = PdfColors.white}) => pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(color: fond, border: pw.Border.all(color: PdfColor.fromInt(0xFFDDE2DA)), borderRadius: pw.BorderRadius.circular(8)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text(k, style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: _g, letterSpacing: .6)), pw.SizedBox(height: 3), corps]),
    );

/// Fabrique le PDF du BAT. [lignes] : lignes de la commande, [fichiers] : fichiers du client.
Future<Uint8List> fabriquerBat({required String numero, required String client, required List<Map> lignes, required List<Map> fichiers}) async {
  final logo = await rootBundle.loadString('assets/logo/logo-long-noir-vert.svg');
  final jour = () { final d = DateTime.now(); const m = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre']; return '${d.day} ${m[d.month - 1]} ${d.year}'; }();
  final reg = pw.Font.ttf(await rootBundle.load('assets/polices/inter.ttf')), gras = pw.Font.ttf(await rootBundle.load('assets/polices/inter-gras.ttf'));
  final theme = pw.ThemeData.withFont(base: reg, bold: gras);
  final doc = pw.Document(title: 'BAT $numero', theme: theme);
  final fiches = fichiers.isEmpty ? <Map?>[null] : fichiers.cast<Map?>();
  for (var i = 0; i < fiches.length; i++) {
    final f = fiches[i];
    final pages = f == null ? const <Uint8List>[] : await _apercus(f);
    final nb = f != null && (f['config'] is Map) && (f['config'] as Map)['couleur'] == 'nb';
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 0, 28, 24),
      header: (_) => pw.Column(children: [
        pw.Container(height: 6, color: _v),
        pw.SizedBox(height: 14),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SvgImage(svg: logo, height: 30),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('BON À TIRER${fiches.length > 1 ? ' · FICHIER ${i + 1}/${fiches.length}' : ''}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _g, letterSpacing: .8)),
            pw.Text(numero, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: _n)),
            pw.Text(jour, style: const pw.TextStyle(fontSize: 9, color: _g)),
          ]),
        ]),
        pw.SizedBox(height: 12),
      ]),
      footer: (_) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _n, width: 1.5))),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('EI Michaël Moreno – Atelier Mika · 3 rue de la Fragonnette, 85140 Chauché', style: const pw.TextStyle(fontSize: 7.5, color: _g)),
          pw.Text('02 59 15 42 75 · atelier-mika.fr', style: const pw.TextStyle(fontSize: 7.5, color: _g)),
        ]),
      ),
      build: (_) => [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: _carte('CLIENT', pw.Text(client.isEmpty ? 'Client' : client, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)))),
          pw.SizedBox(width: 8),
          pw.Expanded(child: _carte('À VÉRIFIER', pw.Text('Texte, orthographe, couleurs, dimensions, coupe et position.', style: const pw.TextStyle(fontSize: 9)))),
        ]),
        _carte('COMMANDE', pw.Column(children: [
          if (lignes.isEmpty) pw.Text('Aucune ligne', style: const pw.TextStyle(fontSize: 9)),
          for (final l in lignes)
            pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 2), child: pw.Row(children: [
              pw.SizedBox(width: 60, child: pw.Text('${l['ref'] ?? ''}', style: const pw.TextStyle(fontSize: 8, color: _g))),
              pw.Expanded(child: pw.Text('${l['nom'] ?? ''}', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold))),
              pw.Text('× ${'${l['qte'] ?? 1}'.replaceAll('.', ',')}', style: const pw.TextStyle(fontSize: 9.5)),
            ])),
        ])),
        if (f != null && f['avert'] is List && (f['avert'] as List).isNotEmpty) _carte('POINTS À SAVOIR SUR VOTRE FICHIER', pw.Text((f['avert'] as List).join('\n'), style: const pw.TextStyle(fontSize: 9)), fond: _jaune),
        pw.Text('Fichier${fiches.length > 1 ? 's' : ''} à imprimer${nb ? ' · impression en noir et blanc' : ''}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        if (f == null) _carte('FICHIER', pw.Text('Aucun fichier joint à cette commande.', style: const pw.TextStyle(fontSize: 9)))
        else _carte('${f['face'] == 'recto' ? 'RECTO · ' : f['face'] == 'verso' ? 'VERSO · ' : ''}${f['nom'] ?? 'Fichier'}'.toUpperCase(), pages.isEmpty
            ? pw.Text('Aperçu non disponible pour ce format : le fichier est joint à l’envoi.', style: const pw.TextStyle(fontSize: 9))
            : pw.Column(children: [for (final (k, im) in pages.indexed) pw.Padding(padding: const pw.EdgeInsets.only(top: 6), child: pw.Column(children: [if (pages.length > 1) pw.Text('Page ${k + 1}', style: const pw.TextStyle(fontSize: 8, color: _g)), pw.Container(constraints: const pw.BoxConstraints(maxHeight: 420), decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColor.fromInt(0xFFDDE2DA))), child: pw.Image(pw.MemoryImage(im), fit: pw.BoxFit.contain))]))])),
        _carte('BON POUR ACCORD', pw.Text('Je valide le fichier ci-dessus : l’impression sera réalisée à l’identique. Après validation, les erreurs restantes ne peuvent pas être corrigées.', style: const pw.TextStyle(fontSize: 9)), fond: _pale),
        pw.SizedBox(height: 10),
        pw.Row(children: [
          pw.Expanded(child: pw.Container(height: 50, padding: const pw.EdgeInsets.all(6), decoration: pw.BoxDecoration(border: pw.Border.all(color: _n)), child: pw.Text('DATE ET SIGNATURE DU CLIENT', style: const pw.TextStyle(fontSize: 7.5, color: _g)))),
          pw.SizedBox(width: 8),
          pw.Expanded(child: pw.Container(height: 50, padding: const pw.EdgeInsets.all(6), decoration: pw.BoxDecoration(border: pw.Border.all(color: _n)), child: pw.Text('« BON POUR ACCORD » ET NOM', style: const pw.TextStyle(fontSize: 7.5, color: _g)))),
        ]),
      ],
    ));
  }
  return doc.save();
}
