part of 'prisecommande.dart';

// Mail · écrire (maquette 2.0-H) : Répondre, Transférer, Nouveau message (et le groupe en Cci)

class _MlEcrire extends StatelessWidget {
  final Ml e;
  final _MlEcr f;
  final bool tel;
  const _MlEcrire(this.e, this.f, {this.tel = false});

  @override
  Widget build(BuildContext context) {
    final corps = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!tel) ...[
        Row(children: [
          Transform(transform: Matrix4.skewX(-0.28), child: Container(width: 5, height: 18, color: kV)),
          const SizedBox(width: 9),
          Expanded(child: Text(f.nouveau ? 'Nouveau message' : f.titre == 'Répondre' ? 'Répondre à ${f.qui}' : 'Transférer', style: titre(19), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 4),
      ],
      _MlDest(e, f, 'À', f.to, tel: tel),
      if (f.groupe != null) _MlGroupeBloc(e, f),
      if (f.ccVu) _MlDest(e, f, 'Cc', f.cc, tel: tel),
      if (f.cciVu || f.groupe != null) _MlDest(e, f, 'Cci', f.cci, tel: tel),
      _MlLg(
        l: 'Objet',
        tel: tel,
        child: TextField(
          controller: f.sujet,
          onChanged: (_) => e.garderBrouillon(),
          style: texte(tel ? 14 : 14.5, w: FontWeight.w700),
          decoration: InputDecoration.collapsed(hintText: 'Objet du message', hintStyle: texte(14, c: kG2, w: FontWeight.w500)),
        ),
      ),
      if (!tel) _MlOutils(e, f),
      _MlEditeur(e, f, tel: tel),
      _MlSignature(e, f, tel: tel),
      if (f.cite != null) _MlCite(e, f),
      if (f.pj.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10, top: 2),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in f.pj)
              _MlPjChip(
                nom: p.$1,
                retirer: () {
                  f.pj.remove(p);
                  e.maj();
                },
              ),
          ]),
        ),
      if (!tel) _MlBasEcr(e, f),
    ]);
    if (tel) return corps;
    return _MlCarte(pad: const EdgeInsets.fromLTRB(20, 14, 20, 14), child: corps);
  }
}

/// Une ligne du formulaire (hlg) : libellé à gauche, contenu, trait en dessous
class _MlLg extends StatelessWidget {
  final String l;
  final Widget child;
  final List<Widget> droite;
  final bool haut, tel;
  const _MlLg({required this.l, required this.child, this.droite = const [], this.haut = false, this.tel = false});
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _mlGrisL, width: 1.5))),
        child: Row(crossAxisAlignment: haut ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
          SizedBox(width: tel ? 44 : 52, child: Padding(padding: EdgeInsets.only(top: haut ? 8 : 0), child: Text(l, style: texte(13, c: kG, w: FontWeight.w700)))),
          const SizedBox(width: 10),
          Expanded(child: child),
          for (final w in droite) ...[const SizedBox(width: 10), w],
        ]),
      );
}

class _MlPb extends StatelessWidget {
  final String t;
  final VoidCallback onTap;
  final bool on;
  const _MlPb(this.t, this.onTap, {this.on = false});
  @override
  Widget build(BuildContext context) => Material(
        color: on ? kV : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: const BorderSide(color: kBordBouton, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [if (on) ...[const Icon(Icons.check_rounded, size: 12), const SizedBox(width: 4)], Text(t, style: titre(12.5))]),
          ),
        ),
      );
}

class _MlPill extends StatelessWidget {
  final String t;
  final VoidCallback? retirer;
  final bool soi;
  final bool? appli;
  const _MlPill(this.t, {this.retirer, this.soi = false, this.appli});
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(12, 4, retirer == null ? 12 : 8, 4),
        decoration: BoxDecoration(color: soi ? kFond : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kBord, width: 1.5)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(t, style: texte(13, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (appli != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(color: appli! ? kN : kGrisBtn, borderRadius: BorderRadius.circular(99)),
              child: Text(appli! ? 'appli' : 'sans appli', style: titre(10.5, c: appli! ? kV : kG)),
            ),
          ],
          if (retirer != null) ...[const SizedBox(width: 6), InkWell(onTap: retirer, child: const Text('×', style: TextStyle(color: Color(0xFF8A9285), fontSize: 15)))],
        ]),
      );
}

/// À / Cc / Cci : les destinataires en pastilles, un champ pour en ajouter (avec les clients proposés)
class _MlDest extends StatefulWidget {
  final Ml e;
  final _MlEcr f;
  final String l;
  final List<String> liste;
  final bool tel;
  const _MlDest(this.e, this.f, this.l, this.liste, {this.tel = false});
  @override
  State<_MlDest> createState() => _MlDestState();
}

class _MlDestState extends State<_MlDest> {
  final c = TextEditingController(), fo = FocusNode();
  bool saisie = false;
  List<(String, String, String)> props = [];

  @override
  void initState() {
    super.initState();
    fo.addListener(() {
      if (!fo.hasFocus) {
        _ajouter(c.text);
        setState(() {
          saisie = false;
          props = [];
        });
      }
    });
  }

  @override
  void dispose() {
    c.dispose();
    fo.dispose();
    super.dispose();
  }

  void _ajouter(String v) {
    for (final a in v.split(RegExp(r'[,;\s]+'))) {
      final x = a.trim().toLowerCase();
      if (x.isNotEmpty && !widget.liste.contains(x)) widget.liste.add(x);
    }
    c.clear();
    props = [];
    widget.e.garderBrouillon();
    widget.e.maj();
  }

  String _lib(String a) {
    final n = widget.e.nomCarnet(a);
    if (widget.tel) return n.isNotEmpty ? n : a;
    return n.isNotEmpty ? '$n · $a' : a;
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.e, f = widget.f, a = widget.l == 'À', cci = widget.l == 'Cci';
    final g = f.groupe;
    final pills = <Widget>[];
    if (a && g != null && widget.liste.isEmpty) {
      pills.add(const _MlPill('Atelier Mika (vous-même)', soi: true));
    }
    for (final x in widget.liste) {
      pills.add(_MlPill(_lib(x), retirer: () {
        widget.liste.remove(x);
        e.garderBrouillon();
        e.maj();
      }));
    }
    if (cci && g != null) {
      final ch = g.choisis;
      for (final r in ch.take(4)) {
        pills.add(_MlPill(r.$2, appli: r.$3, retirer: () {
          g.retires.add(r.$1);
          e.maj();
        }));
      }
      if (ch.length > 4) pills.add(Text('+ ${ch.length - 4} autres', style: texte(12.5, w: FontWeight.w700)));
    }
    final champ = saisie || (widget.liste.isEmpty && !(a && g != null) && !(cci && g != null))
        ? ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 140, maxWidth: 320),
            child: IntrinsicWidth(
              child: TextField(
                controller: c,
                focusNode: fo,
                autofocus: saisie,
                keyboardType: TextInputType.emailAddress,
                onChanged: (v) {
                  if (RegExp(r'[,;\s]$').hasMatch(v)) return _ajouter(v);
                  setState(() => props = e.proposer(v));
                },
                onSubmitted: (v) {
                  _ajouter(v);
                  fo.requestFocus();
                },
                style: texte(13.5, w: FontWeight.w600),
                decoration: InputDecoration.collapsed(hintText: a ? 'Adresse ou nom du client' : 'Ajouter une adresse', hintStyle: texte(13, c: const Color(0xFF9AA394), w: FontWeight.w500)),
              ),
            ),
          )
        : InkWell(onTap: () => setState(() => saisie = true), child: Text('+ ajouter', style: texte(13, c: const Color(0xFF9AA394), w: FontWeight.w500)));
    final droite = <Widget>[
      if (a && f.nouveau && !widget.tel) _MlPb('Groupe', () => e.basculerGroupe(), on: g != null),
      if (a && widget.tel && (!f.ccVu || !f.cciVu))
        _MlPb('Cc · Cci', () {
          f.ccVu = true;
          f.cciVu = true;
          e.maj();
        }),
      if (a && !widget.tel && !f.ccVu)
        _MlPb('+ Cc', () {
          f.ccVu = true;
          e.maj();
        }),
      if (a && !widget.tel && !f.cciVu && g == null)
        _MlPb('+ Cci', () {
          f.cciVu = true;
          e.maj();
        }),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _MlLg(
        l: widget.l,
        tel: widget.tel,
        haut: cci && g != null,
        droite: droite,
        child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          ...pills,
          if (!(cci && g != null) || saisie) champ else InkWell(onTap: () => setState(() => saisie = true), child: Text('+ ajouter', style: texte(13, c: const Color(0xFF9AA394), w: FontWeight.w500))),
          if (cci && g != null) _MlGroupeResume(g),
        ]),
      ),
      if (props.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(left: 62, top: 4, bottom: 4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kMenuBord, width: 1.5), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
          child: Column(children: [
            for (final p in props)
              InkWell(
                onTap: () {
                  _ajouter(p.$1);
                  fo.requestFocus();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(children: [
                    Expanded(child: Text(p.$2.isEmpty ? p.$1 : '${p.$2} · ${p.$1}', style: texte(13, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(p.$3, style: texte(11.5, c: kG, w: FontWeight.w600)),
                  ]),
                ),
              ),
          ]),
        ),
    ]);
  }
}

class _MlGroupeResume extends StatelessWidget {
  final _MlGroupe g;
  const _MlGroupeResume(this.g);
  @override
  Widget build(BuildContext context) {
    final ch = g.choisis, a = ch.where((r) => r.$3).length;
    return CustomPaint(
      painter: _Tirets(),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(12)),
        child: Text.rich(TextSpan(style: texte(12.5, w: FontWeight.w500).copyWith(height: 1.45), children: [
          TextSpan(text: '${ch.length} destinataire${ch.length > 1 ? 's' : ''} en Cci', style: texte(12.5, w: FontWeight.w800)),
          TextSpan(text: ' : $a avec l’appli + ${ch.length - a} sans l’appli. Jamais un désinscrit ni une adresse en échec. Le × retire une personne pour cet envoi.'),
        ])),
      ),
    );
  }
}

class _Tirets extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = kV
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final chemin = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(12)));
    for (final m in chemin.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        c.drawPath(m.extractPath(d, math.min(d + 4, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Le groupe « Pros, associations, administrations »
class _MlGroupeBloc extends StatelessWidget {
  final Ml e;
  final _MlEcr f;
  const _MlGroupeBloc(this.e, this.f);
  @override
  Widget build(BuildContext context) {
    final g = f.groupe!;
    final a = g.liste.where((r) => r.$3).length, s = g.liste.length - a;
    Widget ch(String t, String n, bool on, VoidCallback onTap) => Material(
          color: on ? kV : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: const BorderSide(color: kBordBouton, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 34),
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(color: on ? kV : Colors.white, borderRadius: BorderRadius.circular(5), border: Border.all(color: kN, width: 2)),
                  child: on ? const Icon(Icons.check_rounded, size: 11, color: kN) : null,
                ),
                const SizedBox(width: 6),
                Text(t, style: titre(13.5, c: kN)),
                const SizedBox(width: 6),
                Text(n, style: texte(12, c: on ? _mlBordC : kG, w: FontWeight.w500)),
              ]),
            ),
          ),
        );
    return _MlLg(
      l: 'Groupe',
      haut: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: const Color(0xFFFCFFFA), borderRadius: BorderRadius.circular(16), border: Border.all(color: kV, width: 2)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(children: [ch('Pros, associations, administrations', '${g.liste.length} comptes', true, () => e.basculerGroupe())]),
          const SizedBox(height: 7),
          Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Parmi eux', style: texte(12.5, c: const Color(0xFF4A4F4A), w: FontWeight.w700)),
            ch('Ont l’appli', '$a', g.appli, () {
              g.appli = !g.appli;
              e.maj();
            }),
            ch('N’ont pas l’appli', '$s', g.sans, () {
              g.sans = !g.sans;
              e.maj();
            }),
          ]),
          const SizedBox(height: 7),
          Row(children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(8)), child: Text('CCI', style: titre(11.5, c: kV))),
            const SizedBox(width: 8),
            Expanded(child: Text('Tout le groupe part en copie cachée : chacun ne voit que sa propre adresse.', style: texte(12.5, w: FontWeight.w600))),
          ]),
        ]),
      ),
    );
  }
}

/// Barre d'outils (tbx) : G I S • lien photo · Modèles · Assistant
class _MlOutils extends StatelessWidget {
  final Ml e;
  final _MlEcr f;
  const _MlOutils(this.e, this.f);
  @override
  Widget build(BuildContext context) {
    Widget hf(Widget w, String aide, VoidCallback onTap) => Tooltip(
          message: aide,
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9), side: const BorderSide(color: kBord, width: 1.5)),
            child: InkWell(borderRadius: BorderRadius.circular(9), onTap: onTap, child: SizedBox(width: 32, height: 30, child: Center(child: w))),
          ),
        );
    final st = GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: kN);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _mlGrisL, width: 1.5))),
      child: Row(children: [
        hf(Text('G', style: st), 'Gras', () => _mlEntourer(f, '**', '**')),
        const SizedBox(width: 6),
        hf(Text('I', style: st.copyWith(fontStyle: FontStyle.italic)), 'Italique', () => _mlEntourer(f, '_', '_')),
        const SizedBox(width: 6),
        hf(Text('S', style: st.copyWith(decoration: TextDecoration.underline)), 'Souligné', () => _mlEntourer(f, '__', '__')),
        const SizedBox(width: 6),
        hf(Text('•', style: st), 'Liste', () => _mlPuce(f)),
        const SizedBox(width: 6),
        hf(const Icon(Icons.link_rounded, size: 16), 'Lien', () => _mlLien(context, f)),
        const SizedBox(width: 6),
        hf(const Icon(Icons.image_outlined, size: 16), 'Coller ou ajouter une photo', () => _mlPhoto(context, e, f)),
        const Spacer(),
        _MlModeles(e, f),
        const SizedBox(width: 6),
        _MlMd('Assistant', () => _mlAssistant(context, e, f), ic: Icons.auto_awesome_outlined, noir: true),
      ]),
    );
  }
}

class _MlMd extends StatelessWidget {
  final String t;
  final VoidCallback? onTap;
  final IconData? ic;
  final bool noir, fleche;
  const _MlMd(this.t, this.onTap, {this.ic, this.noir = false, this.fleche = false});
  @override
  Widget build(BuildContext context) {
    final w = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(color: noir ? const Color(0xFFF1FFE5) : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: noir ? const Color(0xFFBDF59A) : kBordBouton, width: 1.5)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (ic != null) ...[Icon(ic, size: 13, color: kN), const SizedBox(width: 5)],
        Text(t, style: titre(12, c: kN)),
        if (fleche) ...[const SizedBox(width: 5), Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: kN)],
      ]),
    );
    return onTap == null ? w : InkWell(borderRadius: BorderRadius.circular(99), onTap: onTap, child: w);
  }
}

class _MlModeles extends StatelessWidget {
  final Ml e;
  final _MlEcr f;
  const _MlModeles(this.e, this.f);
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Modèles de message',
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBordBouton, width: 1.5)),
        onSelected: (k) => _mlModele(e, f, k),
        itemBuilder: (_) => [for (final m in _mlModeles) PopupMenuItem(value: m.$1, child: Text(m.$2, style: texte(14, w: FontWeight.w700)))],
        child: const _MlMd('Modèles', null, fleche: true),
      );
}

void _mlModele(Ml e, _MlEcr f, String k) {
  final m = _mlModeles.firstWhere((x) => x.$1 == k);
  final b = f.blocs.first.t!;
  b.text = 'Bonjour${f.prenom.isEmpty ? '' : ' ${f.prenom}'},\n\n${m.$3}\n\nBonne journée,';
  if (f.nouveau && f.sujet.text.trim().isEmpty) f.sujet.text = m.$2;
  e.garderBrouillon();
  e.maj();
}

void _mlEntourer(_MlEcr f, String a, String b) {
  final t = f.blocActif.t!;
  final s = t.selection;
  if (!s.isValid) {
    t.text = '${t.text}$a$b';
    t.selection = TextSelection.collapsed(offset: t.text.length - b.length);
    return;
  }
  final avant = t.text.substring(0, s.start), mil = t.text.substring(s.start, s.end), apres = t.text.substring(s.end);
  t.text = '$avant$a$mil$b$apres';
  t.selection = mil.isEmpty ? TextSelection.collapsed(offset: s.start + a.length) : TextSelection(baseOffset: s.start + a.length, extentOffset: s.start + a.length + mil.length);
  f.blocActif.f?.requestFocus();
}

void _mlPuce(_MlEcr f) {
  final t = f.blocActif.t!;
  final p = t.selection.isValid ? t.selection.start : t.text.length;
  final debut = t.text.lastIndexOf('\n', p > 0 ? p - 1 : 0) + 1;
  t.text = '${t.text.substring(0, debut)}• ${t.text.substring(debut)}';
  t.selection = TextSelection.collapsed(offset: p + 2);
  f.blocActif.f?.requestFocus();
}

Future<void> _mlLien(BuildContext context, _MlEcr f) async {
  final t = f.blocActif.t!;
  final s = t.selection;
  final mot = s.isValid && !s.isCollapsed ? t.text.substring(s.start, s.end) : '';
  final c = TextEditingController(text: 'https://');
  final url = await showDialog<String>(
    context: context,
    builder: (c2) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Text('Ajouter un lien', style: titre(19))]),
      content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.url, style: texte(14, w: FontWeight.w600)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c2), child: Text('Annuler', style: texte(14, w: FontWeight.w700))),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), onPressed: () => Navigator.pop(c2, c.text.trim()), child: Text('Ajouter', style: titre(14.5))),
      ],
    ),
  );
  if (url == null || !RegExp(r'^(https?://|mailto:)\S+$').hasMatch(url)) return;
  final txt = '[${mot.isEmpty ? url.replaceFirst(RegExp(r'^https?://'), '') : mot}]($url)';
  if (s.isValid) {
    t.text = t.text.replaceRange(s.start, s.end, txt);
  } else {
    t.text += txt;
  }
}

/// Une photo dans le texte : galerie, appareil photo, ou collée (Ctrl + V, clavier)
Future<void> _mlPhoto(BuildContext context, Ml e, _MlEcr f, {ImageSource? source}) async {
  ImageSource? src = source;
  if (src == null && !kIsWeb && (Platform.isAndroid || Platform.isIOS) && MediaQuery.of(context).size.width < kLarge) {
    src = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Ajouter une photo', style: titre(18)),
            const SizedBox(height: 10),
            _Gk('Prendre une photo', () => Navigator.pop(c, ImageSource.camera), ic: Icons.photo_camera_outlined, haut: 48, large: true),
            const SizedBox(height: 8),
            _Gk('Choisir dans la galerie', () => Navigator.pop(c, ImageSource.gallery), ic: Icons.photo_library_outlined, haut: 48, large: true),
          ]),
        ),
      ),
    );
    if (src == null) return;
  }
  try {
    final x = await ImagePicker().pickImage(source: src ?? ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 82);
    if (x == null) return;
    _mlInsererPhoto(e, f, await x.readAsBytes());
  } catch (_) {
    e.dire('La photo ne s’ajoute pas.', ok: false);
  }
}

void _mlInsererPhoto(Ml e, _MlEcr f, Uint8List b) {
  if (b.length > 6 * 1024 * 1024) return e.dire('Photo trop lourde (6 Mo au plus).', ok: false);
  final actif = f.blocActif;
  final i = f.blocs.indexOf(actif);
  final t = actif.t!;
  final p = t.selection.isValid ? t.selection.start : t.text.length;
  final apres = t.text.substring(p);
  t.text = t.text.substring(0, p).replaceFirst(RegExp(r'\n$'), '');
  f.blocs.insertAll(i + 1, [_MlBloc.photo(b), _MlBloc.texte(apres.replaceFirst(RegExp(r'^\n'), ''))]);
  e.maj();
}

Future<void> _mlAssistant(BuildContext context, Ml e, _MlEcr f) async {
  final m = e.cur;
  await ouvrirAssistant(context,
      controller: f.blocs.first.t!,
      champ: f.nouveau ? 'Nouveau mail' : 'Réponse au mail',
      ecran: 'Mail',
      contexte: [if (f.sujet.text.isNotEmpty) 'Objet : ${f.sujet.text}', if (m != null && !f.nouveau) 'Mail reçu de ${m['from'] ?? ''} :\n${_mlTexteDe(_mlSansCite(m)).substring(0, math.min(3000, _mlTexteDe(_mlSansCite(m)).length))}'].join('\n'));
  e.garderBrouillon();
  e.maj();
}

/// Le texte du message, coupé par les photos collées
class _MlEditeur extends StatelessWidget {
  final Ml e;
  final _MlEcr f;
  final bool tel;
  const _MlEditeur(this.e, this.f, {this.tel = false});
  @override
  Widget build(BuildContext context) {
    final st = texte(14.5, w: FontWeight.w400).copyWith(height: 1.6);
    final collage = ContentInsertionConfiguration(
      allowedMimeTypes: const ['image/png', 'image/jpeg', 'image/gif', 'image/webp'],
      onContentInserted: (c) {
        if (c.data != null) _mlInsererPhoto(e, f, c.data!);
      },
    );
    return Container(
      constraints: BoxConstraints(minHeight: tel ? 0 : 120),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, b) in f.blocs.indexed)
          if (b.t != null)
            TextField(
              controller: b.t,
              focusNode: b.f,
              maxLines: null,
              minLines: i == 0 && f.blocs.length == 1 ? (tel ? 4 : 5) : 1,
              keyboardType: TextInputType.multiline,
              contentInsertionConfiguration: collage,
              onChanged: (_) => e.garderBrouillon(),
              style: st,
              decoration: InputDecoration.collapsed(hintText: i == 0 ? 'Écris ton message…' : '', hintStyle: st.copyWith(color: kG2)),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Stack(children: [
                  Container(
                    width: tel ? 180 : 200,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kBord, width: 1.5)),
                    child: ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.memory(b.img!, fit: BoxFit.cover)),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: InkWell(
                      onTap: () {
                        final k = f.blocs.indexOf(b);
                        f.blocs.removeAt(k);
                        if (k < f.blocs.length && k > 0 && f.blocs[k].t != null && f.blocs[k - 1].t != null) {
                          final suite = f.blocs.removeAt(k);
                          final av = f.blocs[k - 1].t!;
                          av.text = [av.text, suite.t!.text].where((x) => x.isNotEmpty).join('\n');
                        }
                        e.maj();
                      },
                      child: Container(width: 26, height: 26, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 15, color: Colors.white)),
                    ),
                  ),
                ]),
              ),
            ),
      ]),
    );
  }
}

class _MlSignature extends StatelessWidget {
  final Ml e;
  final _MlEcr f;
  final bool tel;
  const _MlSignature(this.e, this.f, {this.tel = false});
  @override
  Widget build(BuildContext context) {
    final s = f.sig == 'aucune' ? null : e.sigDe(f);
    final L = (e.sigs ?? []).where((x) => x['actif'] != false).toList();
    final nom = '${s?['nomAffiche'] ?? s?['nom'] ?? 'Michaël'}', telp = '${s?['tel'] ?? ''}', site = '${s?['site'] ?? 'atelier-mika.fr'}'.replaceFirst(RegExp(r'^https?://(www\.)?'), '');
    return CustomPaint(
      painter: _TraitHaut(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          if (s != null) ...[
            SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Text(tel ? '$nom · $site' : '${[nom, if (telp.isNotEmpty) telp, site].join(' · ')}\nEI Michael Moreno — Atelier Mika', style: texte(12, c: kG, w: FontWeight.w500).copyWith(height: 1.4)),
            ),
          ] else
            Expanded(child: Text('Sans signature', style: texte(12, c: kG, w: FontWeight.w600))),
          if (!tel)
            PopupMenuButton<String>(
              tooltip: 'Choisir la signature',
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBordBouton, width: 1.5)),
              onSelected: (k) {
                f.sig = k;
                e.maj();
              },
              itemBuilder: (_) => [
                for (final x in L) PopupMenuItem(value: '${x['id']}', child: Text('${x['nom'] ?? 'Signature'}', style: texte(14, w: FontWeight.w700))),
                PopupMenuItem(value: 'aucune', child: Text('Sans signature', style: texte(14, w: FontWeight.w700))),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: kBord, width: 1.5)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [Text(s == null ? 'Sans signature' : '${s['nom'] ?? 'Signature atelier'}', style: texte(12, w: FontWeight.w700)), const SizedBox(width: 4), const Icon(Icons.keyboard_arrow_down_rounded, size: 14)]),
              ),
            ),
        ]),
      ),
    );
  }
}

class _TraitHaut extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = kBord
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < s.width; x += 7) {
      c.drawLine(Offset(x, 0), Offset(math.min(x + 4, s.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _MlCite extends StatelessWidget {
  final Ml e;
  final _MlEcr f;
  const _MlCite(this.e, this.f);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () {
            f.citeOuvert = !f.citeOuvert;
            e.maj();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Icon(f.citeOuvert ? Icons.arrow_drop_down_rounded : Icons.arrow_right_rounded, size: 18, color: kG),
              Expanded(child: Text('${f.cite!.$1}${f.citeOuvert ? '' : ' (replié)'}', style: texte(12.5, c: kG, w: FontWeight.w700))),
            ]),
          ),
        ),
        if (f.citeOuvert)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.only(left: 12),
            decoration: const BoxDecoration(border: Border(left: BorderSide(color: kBord, width: 3))),
            child: Text(f.cite!.$2.length > 4000 ? '${f.cite!.$2.substring(0, 4000)}…' : f.cite!.$2, style: texte(13, c: kG, w: FontWeight.w400).copyWith(height: 1.5)),
          ),
      ]);
}

/// Bas du formulaire Chromebook (wbas)
class _MlBasEcr extends StatelessWidget {
  final Ml e;
  final _MlEcr f;
  const _MlBasEcr(this.e, this.f);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.only(top: 12),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: _mlGrisL, width: 1.5))),
        child: LayoutBuilder(builder: (context, c) {
          final joindre = [
            _Gk('Joindre un fichier', () => _mlJoindreFichier(e, f), ic: Icons.attach_file_rounded),
            const SizedBox(width: 8),
            _Gk('Joindre un devis / une facture', () => _mlJoindreDoc(context, e, f), ic: Icons.description_outlined),
          ];
          final fin = [
            if (f.brouillonOk) ...[
              const Icon(Icons.check_rounded, size: 13, color: kVt),
              const SizedBox(width: 4),
              Text('Brouillon enregistré', style: texte(12, c: kVt, w: FontWeight.w600)),
              const SizedBox(width: 8),
            ],
            _Gk('Annuler', () => _mlAnnuler(context, e)),
            const SizedBox(width: 8),
            _BoutonV('Envoyer', f.occupe ? null : () => _mlVerifier(context, e, f), ic: Icons.send_outlined, haut: 42, occupe: f.occupe),
          ];
          if (c.maxWidth >= 760) return Row(children: [...joindre, const Spacer(), ...fin]);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: joindre),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: fin),
          ]);
        }),
      );
}

Future<void> _mlAnnuler(BuildContext context, Ml e) async {
  final f = e.ecr;
  if (f == null) return;
  final rempli = f.texte.length > 40 || f.nbPhotos > 0 || f.pj.isNotEmpty;
  if (rempli && !await _dfConfirmer(context, 'Abandonner le message', 'Le message en cours sera perdu.', oui: 'Abandonner')) return;
  e.abandonner();
}

Future<void> _mlJoindreFichier(Ml e, _MlEcr f) async {
  try {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, withData: true);
    if (r == null) return;
    for (final x in r.files) {
      final b = x.bytes;
      if (b == null) continue;
      if (b.length > 8 * 1024 * 1024) {
        e.dire('${x.name} est trop lourd (8 Mo au plus par fichier).', ok: false);
        continue;
      }
      f.pj.add((x.name, _mlType(x.name), b));
    }
    e.maj();
  } catch (_) {
    e.dire('Le fichier ne s’ajoute pas.', ok: false);
  }
}

String _mlType(String n) => switch (n.split('.').last.toLowerCase()) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'gif' => 'image/gif',
      'doc' => 'application/msword',
      'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls' => 'application/vnd.ms-excel',
      'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'zip' => 'application/zip',
      'txt' => 'text/plain',
      _ => 'application/octet-stream',
    };

/// Joindre un devis ou une facture de la Gestion : ceux du destinataire en premier
Future<void> _mlJoindreDoc(BuildContext context, Ml e, _MlEcr f) async {
  if (!Df.e.pret && !Df.e.charge) Df.e.charger();
  final q = TextEditingController();
  String? choix;
  final dest = {...f.to.map((a) => e.nomCarnet(a).toLowerCase()), f.qui.toLowerCase()}..removeWhere((x) => x.isEmpty);
  List<(String, String, String, String, String, bool)> docs() {
    final L = <(String, String, String, String, String, bool)>[
      for (final d in Df.e.devis) if (d.ref != 'Brouillon') ('Devis', d.ref, d.client, _eurS(d.ttc), d.pdf, dest.contains(d.client.toLowerCase())),
      for (final x in Df.e.factures) if (!x.annulee && x.ref.isNotEmpty) (x.avoir ? 'Avoir' : 'Facture', x.ref, x.client, _eurS(x.avoir ? -x.ttc.abs() : x.ttc), x.pdf, dest.contains(x.client.toLowerCase())),
    ];
    final s = _sans(q.text.trim());
    final r = L.where((d) => s.isEmpty || _sans('${d.$2} ${d.$3}').contains(s)).toList();
    r.sort((a, b) => (b.$6 ? 1 : 0) - (a.$6 ? 1 : 0));
    return r.take(40).toList();
  }

  final ok = await _fenetreDf<bool>(
    context,
    titre_: 'Joindre un devis ou une facture',
    corps: (c, set) {
      final L = docs();
      choix ??= L.where((d) => d.$6).firstOrNull?.$2;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 44,
          child: TextField(
            controller: q,
            onChanged: (_) => set(() {}),
            style: texte(13.5, w: FontWeight.w600),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Chercher un numéro ou un client',
              hintStyle: texte(13.5, c: kG2, w: FontWeight.w600),
              prefixIcon: const Icon(Icons.search_rounded, color: kG2, size: 18),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBord, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text('Ceux du destinataire sont en premier. Le PDF est ajouté au mail en pièce jointe.', style: texte(12.5, c: kG, w: FontWeight.w600)),
        const SizedBox(height: 10),
        if (L.isEmpty) Text(Df.e.pret ? 'Aucun document.' : 'Chargement des documents…', style: texte(13.5, c: kG)),
        for (final d in L)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              decoration: BoxDecoration(color: choix == d.$2 ? kNonLu : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: choix == d.$2 ? kV : kBord, width: choix == d.$2 ? 2 : 1.5), boxShadow: choix == d.$2 ? const [BoxShadow(color: Color(0x6679FF22), spreadRadius: 3)] : null),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => set(() => choix = d.$2),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  child: Row(children: [
                    Container(width: 62, padding: const EdgeInsets.symmetric(vertical: 3), alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(7)), child: Text(d.$1, style: titre(11, c: kV))),
                    const SizedBox(width: 10),
                    Text(d.$2, style: titre(14.5)),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${d.$3}${d.$6 ? ' · destinataire' : ''}', style: texte(13, c: kG, w: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(d.$4, style: titre(14)),
                  ]),
                ),
              ),
            ),
          ),
      ]);
    },
    pied: (c, set) => [
      _BoutonB('Fermer', () => Navigator.pop(c, false), haut: 44),
      _BoutonV(choix == null ? 'Joindre' : 'Joindre $choix', choix == null ? null : () => Navigator.pop(c, true), ic: Icons.attach_file_rounded, haut: 44),
    ],
  );
  if (ok != true || choix == null) return;
  final d = docs().where((x) => x.$2 == choix).firstOrNull;
  if (d == null) return;
  e.dire('Ajout de ${d.$2}…');
  final b = await Api.octets(d.$5);
  if (b == null) return e.dire('Le PDF de ${d.$2} ne se charge pas.', ok: false);
  e.msg = '';
  f.pj.add(('${d.$1} ${d.$2}.pdf', 'application/pdf', b));
  e.maj();
}

/// Dernière étape : vérifier avant d'envoyer
Future<void> _mlVerifier(BuildContext context, Ml e, _MlEcr f) async {
  final err = e.avantEnvoi(f);
  if (err != null) return e.dire(err, ok: false);
  final s = f.sig == 'aucune' ? null : e.sigDe(f);
  final g = f.groupe;
  String nom(String a) => e.nomCarnet(a).isEmpty ? a : '${e.nomCarnet(a)} · $a';
  final lignes = <(String, String)>[
    ('À', g != null && f.to.isEmpty ? 'Atelier Mika (vous-même)' : f.to.map(nom).join(', ')),
    if (f.cc.isNotEmpty) ('Cc', f.cc.map(nom).join(', ')),
    if (g != null || f.cci.isNotEmpty) ('Cci', [if (g != null) '${g.choisis.length} du groupe Pros, associations, administrations', ...f.cci.map(nom)].join(', ')),
    ('Objet', f.sujet.text.trim()),
    if (f.nbPhotos > 0) ('Dans le texte', '${f.nbPhotos} photo${f.nbPhotos > 1 ? 's' : ''} collée${f.nbPhotos > 1 ? 's' : ''}'),
    if (f.pj.isNotEmpty) ('Pièce${f.pj.length > 1 ? 's' : ''} jointe${f.pj.length > 1 ? 's' : ''}', f.pj.map((p) => p.$1).join(', ')),
    ('Signature', s == null ? 'Sans signature' : '${s['nom'] ?? 'Signature atelier'}'),
  ];
  final ok = await _fenetreDf<bool>(
    context,
    titre_: 'Vérifier avant d’envoyer',
    corps: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Eta(1, 'Le message part à', ok: true),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: kBord, width: 1.5)),
        child: Column(children: [
          for (final (i, l) in lignes.indexed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: _mlGrisL))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 110, child: Text(l.$1, style: texte(12.5, c: kG, w: FontWeight.w700))),
                const SizedBox(width: 10),
                Expanded(child: Text(l.$2, style: texte(13, w: FontWeight.w500))),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      const _Info('Le mail part de l’adresse de l’atelier et s’ajoute au Journal des envois.'),
    ]),
    pied: (c, set) => [
      _BoutonB('Revenir au message', () => Navigator.pop(c, false), haut: 44),
      _BoutonV('Envoyer', () => Navigator.pop(c, true), ic: Icons.send_outlined, haut: 44),
    ],
  );
  if (ok != true) return;
  final parti = await e.envoyer(f);
  if (parti && context.mounted && MediaQuery.of(context).size.width < kLarge && Navigator.of(context).canPop()) Navigator.of(context).pop();
}
