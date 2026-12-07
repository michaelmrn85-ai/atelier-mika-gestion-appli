import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'theme.dart';
import 'api.dart';
import 'data.dart';
import 'viewer.dart';

/// Étape « Validation des fichiers » (maquette P06) : le fichier du client page par page, Zoom, Rogner, Convertir en PDF, Télécharger, puis la liste des vérifications.
class ApercuFichiers extends StatefulWidget {
  final Cmd c;
  final bool tablette;
  final Widget? droite;
  const ApercuFichiers(this.c, {super.key, this.tablette = false, this.droite});
  @override
  State<ApercuFichiers> createState() => _ApercuState();
}

class _ApercuState extends State<ApercuFichiers> {
  int i = 0, page = 1, pages = 1;
  Uint8List? octets;
  bool charge = false, zoome = false;
  PdfViewerController ctl = PdfViewerController();

  List<Map> get _f => widget.c.fichiers;
  Map? get _cour => _f.isEmpty ? null : _f[i.clamp(0, _f.length - 1)];

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final f = _cour;
    if (f == null) return;
    final chemin = '${f['cheminRelatif'] ?? ''}';
    setState(() {
      charge = false;
      octets = null;
      page = 1;
      pages = 1;
      zoome = false;
      ctl = PdfViewerController();
    });
    if (chemin.isEmpty) {
      if (mounted) setState(() => charge = true);
      return;
    }
    final b = await Api.octets(Uri.encodeFull(chemin));
    if (mounted) setState(() {
          octets = b;
          charge = true;
        });
  }

  String get _nom => '${_cour?['nomFichier'] ?? _cour?['nom'] ?? 'Fichier'}';
  String get _type => '${_cour?['mimetype'] ?? ''}';

  Widget _bouton(String t, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: Container(height: 36, alignment: Alignment.center, decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF5A6455), width: 1.5)), child: Text(t, style: texte(12, c: Colors.white, w: FontWeight.w700))),
        ),
      );

  Widget _action(String t, VoidCallback f, {int flex = 10}) => Expanded(
        flex: flex,
        child: GestureDetector(
          onTap: f,
          child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text(t, style: texte(13, w: FontWeight.w800))),
        ),
      );

  Widget _ligne(bool ok, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Container(width: 20, height: 20, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? kV : Colors.white, border: Border.all(color: kN, width: 1.5)), child: Text(ok ? '✓' : '!', style: texte(11, w: FontWeight.w800))),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: texte(13))),
        ]),
      );

  Widget _visuel() {
    final f = _cour;
    if (f == null) return Text('Aucun fichier.', style: texte(12, c: kG));
    if (!charge) return const Center(child: CircularProgressIndicator(color: kV));
    if (octets == null) return Center(child: Padding(padding: const EdgeInsets.all(10), child: Text('Fichier introuvable.', textAlign: TextAlign.center, style: texte(12, c: kG))));
    if (Visionneuse.estPdf(_nom, _type)) {
      return PdfViewer.data(
        octets!,
        sourceName: _nom,
        controller: ctl,
        params: PdfViewerParams(
          onViewerReady: (doc, c) {
            if (mounted) setState(() => pages = doc.pages.length);
          },
          onPageChanged: (n) {
            if (mounted && n != null) setState(() => page = n);
          },
        ),
      );
    }
    if (Visionneuse.estImage(_nom, _type)) return InteractiveViewer(maxScale: 8, child: Image.memory(octets!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Center(child: Text('Image illisible.', style: texte(12, c: kG)))));
    return Center(child: Text('Ce type de fichier s’ouvre avec une autre appli : touchez « Télécharger ».', textAlign: TextAlign.center, style: texte(12, c: kG)));
  }

  @override
  Widget build(BuildContext context) {
    final f = _cour ?? {};
    final cfg = f['config'] is Map ? f['config'] as Map : {};
    final opt = f['options'] is Map ? f['options'] as Map : {};
    final format = '${f['format'] ?? opt['format'] ?? ''}'.toUpperCase();
    final coul = '${cfg['couleur'] ?? opt['couleur'] ?? ''}';
    final n = pages;
    final pl = n > 1 ? 'pages' : 'page';
    final plusieurs = _f.length > 1;
    final liste = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        _ligne(format.isNotEmpty, format.isNotEmpty ? 'Format $format · $n $pl' : 'Format à vérifier · $n $pl'),
        _ligne(coul.isNotEmpty, coul == 'nb' ? '$n $pl en noir et blanc' : coul == 'couleur' ? '$n $pl en couleur' : coul == 'mixte' ? '$n $pl en couleur / noir et blanc' : 'Couleur à vérifier'),
        _ligne(false, 'Bord blanc : à vérifier'),
      ]),
    );
    if (widget.tablette) {
      // Maquette T02 : visualisateur à gauche, bon de commande et vérifications à droite
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFF2A3027), borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              GestureDetector(
                onTap: plusieurs
                    ? () {
                        i = (i + 1) % _f.length;
                        _charger();
                      }
                    : null,
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Expanded(child: Text('Visualisateur · ${plusieurs ? '${i + 1}/${_f.length} · ' : ''}$_nom', style: texte(13, c: Colors.white, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Text('Page $page / $n', style: texte(13, c: Colors.white, w: FontWeight.w600)),
                ]),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 250 / 350,
                    child: Container(
                      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFCFD6C8))),
                      child: Stack(children: [
                        Positioned.fill(child: Padding(padding: const EdgeInsets.all(7), child: ClipRect(child: _visuel()))),
                        Positioned(left: 9, top: 9, right: 9, bottom: 9, child: IgnorePointer(child: Container(decoration: BoxDecoration(border: Border.all(color: kV, width: 1.5))))),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                for (final b in <(String, VoidCallback)>[
                  ('‹ Page', () {
                    if (page > 1) ctl.goToPage(pageNumber: page - 1);
                  }),
                  ('Zoom', () {
                    if (Visionneuse.estPdf(_nom, _type)) {
                      zoome ? ctl.zoomDown() : ctl.zoomUp();
                      setState(() => zoome = !zoome);
                    }
                  }),
                  ('Rogner', () => message(context, 'Le rognage arrive avec une prochaine mise à jour.')),
                  ('Convertir en PDF', () => message(context, 'La conversion en PDF arrive avec une prochaine mise à jour.')),
                  ('Page ›', () {
                    if (page < pages) ctl.goToPage(pageNumber: page + 1);
                  }),
                ])
                  GestureDetector(
                    onTap: b.$2,
                    child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF5A6455), width: 1.5)),
                        child: Text(b.$1, style: texte(12.5, c: Colors.white, w: FontWeight.w700))),
                  ),
              ]),
            ]),
          ),
        ),
        const SizedBox(width: 14),
        SizedBox(
          width: 300,
          child: ListView(padding: EdgeInsets.zero, children: [
            if (widget.droite != null) ...[widget.droite!, const SizedBox(height: 12)],
            liste,
          ]),
        ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFF2A3027), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          GestureDetector(
            onTap: plusieurs
                ? () {
                    i = (i + 1) % _f.length;
                    _charger();
                  }
                : null,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(child: Text('${plusieurs ? '${i + 1}/${_f.length} · ' : ''}$_nom', style: texte(12, c: Colors.white, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text('Page $page / $n', style: texte(12, c: Colors.white, w: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 8),
          Container(
            width: 190,
            height: 262,
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFCFD6C8))),
            child: Stack(children: [
              Positioned.fill(child: Padding(padding: const EdgeInsets.all(5), child: ClipRect(child: _visuel()))),
              Positioned(left: 7, top: 7, right: 7, bottom: 7, child: IgnorePointer(child: Container(decoration: BoxDecoration(border: Border.all(color: kV, width: 1.5))))),
            ]),
          ),
          const SizedBox(height: 8),
          Row(children: [
            _bouton('‹ Page', () {
              if (page > 1) ctl.goToPage(pageNumber: page - 1);
            }),
            const SizedBox(width: 8),
            _bouton('Zoom', () {
              if (Visionneuse.estPdf(_nom, _type)) {
                zoome ? ctl.zoomDown() : ctl.zoomUp();
                setState(() => zoome = !zoome);
              }
            }),
            const SizedBox(width: 8),
            _bouton('Page ›', () {
              if (page < pages) ctl.goToPage(pageNumber: page + 1);
            }),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        _action('Rogner', () => message(context, 'Le rognage arrive avec une prochaine mise à jour.')),
        const SizedBox(width: 8),
        _action('Convertir en PDF', () => message(context, 'La conversion en PDF arrive avec une prochaine mise à jour.'), flex: 14),
        const SizedBox(width: 8),
        _action('Télécharger', () async {
          if (octets == null) return;
          final e = await Api.ouvrirOctets(octets!, _nom);
          if (e != null && context.mounted) message(context, e);
        }),
      ]),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          _ligne(format.isNotEmpty, format.isNotEmpty ? 'Format $format · $n $pl' : 'Format à vérifier · $n $pl'),
          _ligne(coul.isNotEmpty, coul == 'nb' ? '$n $pl en noir et blanc' : coul == 'couleur' ? '$n $pl en couleur' : coul == 'mixte' ? '$n $pl en couleur / noir et blanc' : 'Couleur à vérifier'),
          _ligne(false, 'Bord blanc : à vérifier'),
        ]),
      ),
    ]);
  }
}
