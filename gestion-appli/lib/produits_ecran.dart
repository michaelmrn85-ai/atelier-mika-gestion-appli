part of 'prisecommande.dart';

class Produits extends StatefulWidget {
  final bool large;
  const Produits({super.key, required this.large});
  @override
  State<Produits> createState() => _ProduitsState();
}

class _ProduitsState extends State<Produits> {
  final p = Prd.e;
  final _prepa = TextEditingController(), _delai = TextEditingController(), _fin = TextEditingController(), _desc = TextEditingController();
  String? _delaisDe;
  Map<String, dynamic>? _pap;

  @override
  void initState() {
    super.initState();
    p.addListener(_maj);
    if (!p.pret && !p.charge) p.charger();
  }

  @override
  void dispose() {
    p.removeListener(_maj);
    for (final c in [_prepa, _delai, _fin, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  void _maj() {
    if (mounted) setState(() {});
  }

  bool get L => widget.large;

  @override
  Widget build(BuildContext context) {
    final d = p.prd;
    if (p.vue == 'nouveau') return L ? _nouveauGrand() : _nouveauTel();
    if (p.vue == 'fiche' && d != null) return L ? _ficheGrand(d) : _ficheTel(d);
    if (!L && p.fam == 'variants') return _variantsTel();
    return L ? _listeGrand() : _listeTel();
  }

  // ——————————————————————————————— pièces communes
  Widget _barre(List<Widget> gauche, String aide, List<Widget> droite) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(children: [
          ...gauche,
          if (gauche.isNotEmpty) const SizedBox(width: 12),
          Expanded(child: Text(aide, textAlign: gauche.isEmpty ? TextAlign.left : TextAlign.center, style: texte(12.5, c: kG, w: FontWeight.w600))),
          for (final w in droite) ...[const SizedBox(width: 10), w],
        ]),
      );

  Widget _basTel(List<Widget> w) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
        child: Row(children: [for (final (k, x) in w.indexed) ...[if (k > 0) const SizedBox(width: 10), k == w.length - 1 ? Expanded(child: x) : x]]),
      );

  Widget _retourTel(VoidCallback onTap) => SizedBox(
        width: 64,
        height: 50,
        child: Material(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kBordBouton, width: 1.5)), child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: const Icon(Icons.chevron_left_rounded, size: 22))),
      );

  Widget _teteTel(String t, {required VoidCallback retour, bool fermer = false, Widget? plus, List<Widget> sous = const []}) {
    final haut = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(14, haut + 6, 14, 10),
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          BoutonRond(fermer ? Icons.close_rounded : Icons.chevron_left_rounded, retour, taille: 36, aide: fermer ? 'Quitter' : 'Retour'),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: titre(19), maxLines: 1, overflow: TextOverflow.ellipsis)),
          plus ?? ValueListenableBuilder<int>(valueListenable: Cloche.nonLues, builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, () => ouvrirClocheTel(context), taille: 36, badge: n, aide: 'Notifications')),
        ]),
        for (final s in sous) ...[const SizedBox(height: 8), s],
      ]),
    );
  }

  Widget _msg() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (p.attente.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(p.attente, style: texte(13.5, w: FontWeight.w700))),
        if (p.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: _PdMsg(p.msg)),
      ]);

  Widget _q(String t, [String? s]) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Flexible(child: Text(t, style: titre(L ? 21 : 19))),
          if (s != null) ...[const SizedBox(width: 10), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)), child: Text(s, style: texte(12, c: kG, w: FontWeight.w700)))],
        ]),
      );

  Widget _dsc(String t) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(t, style: texte(13.5, c: kG)));

  Widget _h4(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
        child: Row(children: [Transform(transform: Matrix4.skewX(-0.3), child: Container(width: 4, height: 14, color: kV)), const SizedBox(width: 8), Text(t, style: titre(14))]),
      );

  Widget _co(String a, String b) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 92, child: Text(a, style: texte(13, c: kG))), Expanded(child: Text(b, style: texte(13, w: FontWeight.w600)))]),
      );

  Widget _vis(List<_PdLn> X, {bool petit = false}) {
    final cr = X.where((l) => l.p != null).toList();
    final a = cr.any((l) => l.appli), s = cr.any((l) => l.site);
    return Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [Text('Appli', style: texte(petit ? 12.5 : 13, c: kG, w: FontWeight.w700)), const SizedBox(width: 7), _PdSw(a, cr.isEmpty ? null : () => p.basculer(cr, 'appli', !a))]),
      Row(mainAxisSize: MainAxisSize.min, children: [Text('Site', style: texte(petit ? 12.5 : 13, c: kG, w: FontWeight.w700)), const SizedBox(width: 7), _PdSw(s, cr.isEmpty ? null : () => p.basculer(cr, 'site', !s))]),
    ]);
  }

  Widget _pill(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: titre(11.5)),
      );

  Widget _syn(bool noir) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: noir ? const Color(0xFF243024) : kPale, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7, decoration: const BoxDecoration(color: kV, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('Synchronisé${L ? ' avec le site et l’appli' : ''}${p.synchro == null ? '' : ' · ${_jjmm(p.synchro!.toIso8601String())} ${_heure(p.synchro!.toIso8601String())}'}', style: texte(12, c: noir ? kV : kVt, w: FontWeight.w700)),
        ]),
      );

  Future<(Uint8List, String)?> _image() async {
    if (MediaQuery.of(context).size.width >= 700) {   // 2.2-H : Chromebook → choisir un fichier ou prendre la photo sur le téléphone
      final v = await showModalBottomSheet<String>(
        context: context,
        builder: (k) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Photo du produit', style: titre(18)),
              const SizedBox(height: 10),
              ListTile(leading: const Icon(Icons.folder_open_outlined), title: Text('Choisir un fichier', style: titre(15)), onTap: () => Navigator.pop(k, 'fichier')),
              ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text('Prendre en photo sur mon téléphone', style: titre(15)), onTap: () => Navigator.pop(k, 'tel')),
            ]),
          ),
        ),
      );
      if (v == null || !mounted) return null;
      if (v == 'tel') {
        final f = await VersTel.fichierDepuisTelephone(context, scan: false, libelle: 'Photo d’un produit');
        if (f == null) return null;
        return (f.$2, f.$1.endsWith('.png') ? 'image/png' : 'image/jpeg');
      }
    }
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 86);
    if (x == null) return null;
    final b = await x.readAsBytes();
    final ext = x.name.toLowerCase();
    return (b, ext.endsWith('.png') ? 'image/png' : ext.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
  }

  void _voirSite() => launchUrl(Uri.parse(base), mode: LaunchMode.externalApplication);

  // ——————————————————————————————— onglets des familles
  Widget _onglets(bool large) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (f, t) in p.familles) ...[
            _Onglet(t, n: large && p.fam != f ? 0 : p.nbFam(f), on: p.rech.isEmpty && p.fam == f, petit: true, onTap: () => p.choisirFam(f)),
            const SizedBox(width: 6),
          ],
          _Onglet('Variants', n: 0, on: p.rech.isEmpty && p.fam == 'variants', petit: true, onTap: () => p.choisirFam('variants')),
        ]),
      );

  // ——————————————————————————————— carte de la famille
  Widget _famille(bool large) {
    final f = p.fam, url = p.photoFam(f), t = p.texteFam(f), n = p.nbFam(f);
    if (!large) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.nomFam(f), style: titre(16, c: kN)),
              Text('$n produit${n > 1 ? 's' : ''}${t.isEmpty ? '' : ' · $t'}', style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              _syn(true),
            ]),
          ),
          IconButton(onPressed: _modifierFamille, icon: const Icon(Icons.edit_outlined, color: Colors.white, size: 19), tooltip: 'Modifier la famille'),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        _PdPhoto(url, 190, 100, onTap: () => _photoFamille(f)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.nomFam(f), style: titre(20)),
            const SizedBox(height: 3),
            Text(t.isEmpty ? 'Aucun texte pour cette famille.' : t, style: texte(13.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _syn(false)),
          ]),
        ),
        const SizedBox(width: 12),
        _BoutonB('Modifier', _modifierFamille, ic: Icons.edit_outlined, haut: 40),
      ]),
    );
  }

  Future<void> _photoFamille(String f) async {
    final i = await _image();
    if (i == null) return;
    final e = await p.envoyerPhoto(i.$1, i.$2, famille: f);
    if (mounted) message(context, e ?? 'Photo de la famille enregistrée.');
  }

  void _modifierFamille() {
    final c = TextEditingController(text: p.texteFam(p.fam));
    _fenetre('Modifier · ${p.nomFam(p.fam)}', (s) => [
          Row(children: [
            _PdPhoto(p.photoFam(p.fam), 150, 90, onTap: () {
              Navigator.pop(s);
              _photoFamille(p.fam);
            }),
            const SizedBox(width: 12),
            Expanded(child: Text('Touche la photo pour la changer. Photo et texte partent tout seuls sur le site et l’appli.', style: texte(13, c: kG))),
          ]),
          const SizedBox(height: 12),
          Text('TEXTE DE LA FAMILLE', style: etiquette(10.5)),
          const SizedBox(height: 6),
          TextField(controller: c, maxLines: 3, maxLength: 300, style: texte(14.5, w: FontWeight.w600), decoration: _deco('Une phrase pour présenter la famille')),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: _BoutonV('Enregistrer', () async {
              Navigator.pop(s);
              final e = await p.sauverTexteFam(p.fam, c.text.trim());
              if (mounted) message(context, e ?? 'Texte enregistré.');
            }, ic: Icons.check_rounded, haut: 44),
          ),
        ]);
  }

  void _nouvelleFamille() {
    final nom = TextEditingController(), code = TextEditingController(), t = TextEditingController();
    String err = '';
    _fenetre('Nouvelle famille', (s) => [
          StatefulBuilder(
            builder: (s2, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Elle s’ajoute après « Cartouches et toners », sur le site et dans l’appli. Ses produits ont leurs propres références (ex. PAP-0001).', style: texte(13, c: kG)),
              const SizedBox(height: 12),
              TextField(controller: nom, style: texte(14.5, w: FontWeight.w600), decoration: _deco('Nom de la famille (ex. Papeterie)')),
              const SizedBox(height: 8),
              TextField(controller: code, maxLength: 4, textCapitalization: TextCapitalization.characters, style: texte(14.5, w: FontWeight.w600), decoration: _deco('Lettres de référence : 2 à 4 (ex. PAP)')),
              TextField(controller: t, maxLines: 2, style: texte(14.5, w: FontWeight.w600), decoration: _deco('Texte de la famille (facultatif)')),
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: texte(13, c: _rouge, w: FontWeight.w700))),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: _BoutonV('Créer la famille', () async {
                  final e = await p.nouvelleFamille(nom.text.trim(), code.text.trim(), t.text.trim());
                  if (e != null) {
                    set(() => err = e);
                  } else if (s.mounted) {
                    Navigator.pop(s);
                  }
                }, ic: Icons.add_rounded, haut: 44),
              ),
            ]),
          ),
        ]);
  }

  InputDecoration _deco(String a) => InputDecoration(
        isDense: true,
        hintText: a,
        hintStyle: texte(14, c: kG2),
        filled: true,
        fillColor: const Color(0xFFF7F8F5),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kV, width: 2)),
      );

  // ——————————————————————————————— liste (Chromebook)
  Widget _listeGrand() {
    if (p.fam == 'variants' && p.rech.isEmpty) return _variantsGrand();
    final X = p.liste();
    if (p.fam != 'cartouches' && (p.prd == null) && X.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (p.prd == null && mounted && p.vue == 'liste') p.choisir(X.first);
      });
    }
    final d = p.prd;
    return Column(children: [
      _bandeOnglets(),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: p.charger,
                child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                  _msg(),
                  if (p.fam == 'cartouches' && p.rech.isEmpty)
                    _cartouches()
                  else ...[
                    if (p.rech.isEmpty) _famille(true),
                    const SizedBox(height: 14),
                    _q(p.rech.isEmpty ? 'Les produits de la famille' : 'Résultats', '${X.length} produit${X.length > 1 ? 's' : ''}'),
                    const SizedBox(height: 8),
                    if (X.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text(p.charge && !p.pret ? 'Chargement des produits…' : 'Aucun produit.', style: texte(14, c: kG))),
                    LayoutBuilder(builder: (_, k) {
                      final w = (k.maxWidth - 12) / 2;
                      return Wrap(spacing: 12, runSpacing: 12, children: [for (final x in X) SizedBox(width: w, child: _tuile(x, d?.id == x.id))]);
                    }),
                  ],
                ]),
              ),
            ),
            if (p.fam != 'cartouches' || p.rech.isNotEmpty) ...[
              const SizedBox(width: 18),
              SizedBox(width: 360, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 30, right: 6), child: d == null ? _Carte(child: Text('Choisis un produit dans la liste.', style: texte(14, c: kG))) : _panneau(d))),
            ],
          ]),
        ),
      ),
      _barre([], 'Touche un produit pour voir ses prix à droite. Photos et prix partent tout seuls sur le site et l’appli.', [
        _BoutonN('Rechercher', Icons.search_rounded, () => p.chercher(p.rech)),
        _BoutonV('Nouveau produit', p.nouveau, ic: Icons.add_rounded),
      ]),
    ]);
  }

  Widget _bandeOnglets() => Container(
        width: double.infinity,
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(children: [Expanded(child: _onglets(true)), const SizedBox(width: 10), _BoutonV('Nouvelle famille', _nouvelleFamille, ic: Icons.add_rounded, haut: 40)]),
      );

  Widget _icone(_PdPrd d, double t) => Container(
        width: t,
        height: t,
        decoration: BoxDecoration(color: d.ton == 'n' ? kN : d.ton == 'v' ? kD : kGrisBtn, borderRadius: BorderRadius.circular(t * .3)),
        child: Icon(d.ic, size: t * .5, color: d.ton == 'n' ? kV : d.ton == 'v' ? kVt : kN),
      );

  Widget _tuile(_PdPrd d, bool on) => Container(
        decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x6679FF22), spreadRadius: 3)]) : null,
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? kV : kBord, width: on ? 2 : 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => p.choisir(d),
            onDoubleTap: () => p.ouvrir(d),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                _icone(d, 46),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d.titre, style: titre(15.5), maxLines: 1, overflow: TextOverflow.ellipsis), Text(d.sous, style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis)])),
                const SizedBox(width: 8),
                _des(d),
                const Icon(Icons.chevron_right_rounded, color: kG),
              ]),
            ),
          ),
        ),
      );

  Widget _des(_PdPrd d) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(d.lignes.length > 1 ? 'dès' : 'TTC', style: texte(11.5, c: kG, w: FontWeight.w600)),
        Text(d.des == null ? '—' : euros(d.des), style: titre(15.5)),
      ]);

  /// Les prix du produit choisi, à droite de la liste
  Widget _panneau(_PdPrd d) {
    final refs = d.impression ? 'IMP-NB-… · IMP-CO-…' : d.crees.isEmpty ? 'références données à la 1re saisie' : d.crees.length == 1 ? d.crees.first.ref : '${d.crees.first.ref} à ${d.crees.last.ref.split('-').last}';
    final l0 = d.crees.isEmpty ? null : d.crees.first.p;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(d.titre, style: titre(22)),
        const SizedBox(height: 4),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 4, children: [Text('$refs ·', style: texte(12.5, c: kG)), _pill(p.nomFam(d.fam))]),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(children: [
            _BoutonV('Ouvrir la fiche', () => p.ouvrir(d), ic: Icons.edit_outlined, haut: 40),
            const SizedBox(width: 8),
            _BoutonB('Voir sur le site', _voirSite, ic: Icons.open_in_new_rounded, haut: 40),
          ]),
        ),
        const SizedBox(height: 12),
        _vis(d.lignes),
        const SizedBox(height: 12),
        if (d.impression)
          _tablePrixPanneau(d)
        else
          Container(
            decoration: BoxDecoration(border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              for (final (i, l) in d.lignes.take(8).indexed)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: kT))),
                  child: Row(children: [
                    Expanded(child: Text(d.support ? '${l.lib} · ${_pdSerieCourte(d, l)}' : l.lib, style: texte(13, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text(l.ttc == null ? '—' : euros(l.ttc), style: titre(14)),
                  ]),
                ),
              if (d.lignes.length > 8) Padding(padding: const EdgeInsets.all(8), child: Text('+ ${d.lignes.length - 8} autres dans la fiche', style: texte(12, c: kG, w: FontWeight.w700))),
              if (d.lignes.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('Aucune variante.', style: texte(13, c: kG))),
            ]),
          ),
        _h4('Délais'),
        _co('Préparation', _v(l0?['prepaH']) ? '${l0!['prepaH']} heure${_nb(l0['prepaH']) > 1 ? 's' : ''}' : '—'),
        _co('Production', _v(l0?['delai']) ? '${l0!['delai']} jour${_nb(l0['delai']) > 1 ? 's' : ''} ouvré${_nb(l0['delai']) > 1 ? 's' : ''}${_v(l0['finH']) ? ', prête à ${l0['finH']} h' : ''}' : 'standard'),
        if (d.impression) ...[
          _h4('Avec ce produit'),
          _co('A3', 'prix A5 / A4 × 2, tout seul'),
          _co('Papiers', 'supplément par feuille (Variants)'),
        ],
        if (d.info.isNotEmpty) ...[const SizedBox(height: 8), Text(d.info, style: texte(12.5, c: kG))],
      ]),
    );
  }

  Widget _tablePrixPanneau(_PdPrd d) {
    final nb = d.G[0].L, co = d.G[1].L;
    Widget r(String a, String b, String c, {bool h = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: h ? kN : null, border: h ? null : const Border(top: BorderSide(color: kT))),
          child: Row(children: [Expanded(child: Text(a, style: texte(13, c: h ? Colors.white : kN, w: h ? FontWeight.w700 : FontWeight.w600))), SizedBox(width: 62, child: Text(b, textAlign: TextAlign.right, style: titre(13.5, c: h ? Colors.white : kN))), SizedBox(width: 72, child: Text(c, textAlign: TextAlign.right, style: titre(13.5, c: h ? Colors.white : kN)))]),
        );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 9, 12, 7), child: Row(children: [Expanded(child: Text('Prix TTC par page', style: titre(14))), Text(d.id == 'cop-a3' ? 'A3' : 'A5 / A4', style: texte(12, c: kG, w: FontWeight.w700))])),
        r('Palier', 'N&B', 'Couleur', h: true),
        for (var i = 0; i < 5; i++) r(_pdPlages[i], nb[i].ttc == null ? '—' : euros(nb[i].ttc), co[i].ttc == null ? '—' : euros(co[i].ttc)),
      ]),
    );
  }

  Widget _cartouches() => _LCartouches(large: MediaQuery.of(context).size.width >= 900);

  // ——————————————————————————————— liste (téléphone)
  Widget _listeTel() {
    final X = p.liste();
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        _teteTel('Produits', retour: () => Nav.aller('accueil'), fermer: true, sous: [_Recherche('Nom ou référence', p.rech, p.chercher, cle: 'prd')]),
        Expanded(
          child: RefreshIndicator(
            onRefresh: p.charger,
            child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
              _onglets(false),
              const SizedBox(height: 10),
              _msg(),
              if (p.fam == 'cartouches' && p.rech.isEmpty)
                _cartouches()
              else ...[
                if (p.rech.isEmpty) _famille(false),
                if (X.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(p.charge && !p.pret ? 'Chargement des produits…' : 'Aucun produit.', style: texte(14, c: kG)))),
                for (final d in X) _rangTel(d),
              ],
            ]),
          ),
        ),
        _basTel([_BoutonV('Nouveau produit', p.nouveau, ic: Icons.add_rounded, plein: true, haut: 50)]),
      ]),
    );
  }

  Widget _rangTel(_PdPrd d) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBord, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => p.ouvrir(d),
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: Row(children: [
                _icone(d, 44),
                const SizedBox(width: 11),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d.titre, style: titre(15)), Text(d.sous, style: texte(12, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis)])),
                const SizedBox(width: 8),
                _des(d),
                const Icon(Icons.chevron_right_rounded, color: kG),
              ]),
            ),
          ),
        ),
      );

  // ——————————————————————————————— fiche
  List<(String, String)> _ongletsFiche(_PdPrd d) => [
        if (d.impression) ...[('NB', 'Noir et blanc'), ('CO', 'Couleur')] else if (d.support) ('prix', 'Prix et lots') else ('prix', 'Prix'),
        ('photo', L ? 'Photo et texte' : 'Photo'),
        ('delais', 'Délais'),
        ('enligne', 'En ligne'),
      ];

  Widget _ongletsF(_PdPrd d) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (k, t) in _ongletsFiche(d)) ...[
            _OngletF(t, on: p.onglet == k, petit: !L, onTap: () => setState(() => p.onglet = k)),
            const SizedBox(width: 6),
          ],
        ]),
      );

  Widget _ficheGrand(_PdPrd d) => Column(children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: _ongletsF(d),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 90), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_msg(), _corpsFiche(d)]))),
              const SizedBox(width: 18),
              SizedBox(width: 286, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 150), child: _resume(d))),
            ]),
          ),
        ),
        _barre([_BoutonB('Produits', p.retour, retour: true)], d.support ? 'Le + ajoute un lot avec les mêmes caractéristiques.' : 'Les prix partent tout de suite sur le site et l’appli.', [
          if (d.support) _BoutonB('Nouvelle série', () => _lot(d, null), ic: Icons.add_rounded),
          _BoutonV('Enregistrer', () => _enregistrer(d), ic: Icons.check_rounded, occupe: p.attente.isNotEmpty),
        ]),
      ]);

  Widget _ficheTel(_PdPrd d) => Scaffold(
        backgroundColor: kFond,
        body: Column(children: [
          _teteTel(
            d.titre,
            retour: p.retour,
            plus: PopupMenuButton<String>(
              tooltip: 'Plus',
              color: Colors.white,
              onSelected: (v) {
                if (v == 'site') _voirSite();
                if (v == 'serie') _lot(d, null);
              },
              itemBuilder: (_) => [const PopupMenuItem(value: 'site', child: Text('Voir sur le site')), if (d.support) const PopupMenuItem(value: 'serie', child: Text('Nouvelle série'))],
              child: Container(width: 36, height: 36, decoration: const BoxDecoration(color: kGrisBtn, shape: BoxShape.circle), child: const Icon(Icons.more_horiz_rounded, size: 19)),
            ),
            sous: [
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [_pill(p.nomFam(d.fam)), Text('· ${d.lignes.length > 1 ? 'dès ' : ''}${d.des == null ? '—' : euros(d.des)}', style: texte(12.5, c: kG, w: FontWeight.w600))]),
              _ongletsF(d),
            ],
          ),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 20), children: [_msg(), _corpsFiche(d)])),
          _basTel([_BoutonV('Enregistrer', () => _enregistrer(d), ic: Icons.check_rounded, plein: true, haut: 50, occupe: p.attente.isNotEmpty)]),
        ]),
      );

  Future<void> _enregistrer(_PdPrd d) async {
    String? e;
    if (p.onglet == 'delais') {
      e = await p.sauverDelais(d, _pdNum(_prepa.text) ?? '', _pdNum(_delai.text) ?? '', _pdNum(_fin.text) ?? '');
    } else if (p.onglet == 'photo' && d.fiche != null) {
      e = await p.sauverChamps(d.fiche!, {'description': _desc.text.trim()});
    }
    if (mounted) message(context, e ?? 'Tout est enregistré · déjà à jour sur le site et l’appli.');
  }

  Widget _corpsFiche(_PdPrd d) {
    switch (p.onglet) {
      case 'photo':
        return _photoTexte(d);
      case 'delais':
        return _delais(d);
      case 'enligne':
        return _enLigne(d);
    }
    if (d.support) return _seriesLots(d);
    final g = d.impression ? d.G.firstWhere((x) => x.cle == p.onglet, orElse: () => d.G.first) : d.G.first;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d.impression) _q('Prix par page · ${g.titre.toLowerCase()}', d.id == 'cop-a3' ? 'A3' : 'A5 / A4') else _q(g.titre, '${g.L.length} variante${g.L.length > 1 ? 's' : ''}'),
      _dsc(g.prix ? 'Les cases au contour vert se modifient. Touche une ligne pour ouvrir le calcul du prix (achat, marge, vente).' : d.info),
      if (!L) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Carte(pad: const EdgeInsets.fromLTRB(12, 10, 12, 10), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Visible', style: titre(15)), Text('${d.lignes.length} variante${d.lignes.length > 1 ? 's' : ''}', style: texte(12, c: kG))])), _vis(d.lignes, petit: true)]))),
      if (L) _table(g, d) else for (final l in g.L) _palTel(l, g, d),
      if (g.L.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('Aucune variante pour le moment.', style: texte(13.5, c: kG))),
      if (d.id == 'cop-a4') const Padding(padding: EdgeInsets.only(top: 12), child: _Info('Le palier A3 se remplit tout seul (× 2) quand tu valides un prix A5 / A4.')),
      if (d.id == 'cop-a3') const Padding(padding: EdgeInsets.only(top: 12), child: _Info('Ces prix suivent l’A5 / A4 × 2 : tu peux quand même les ajuster ici.')),
      if (d.info.isNotEmpty && g.prix) Padding(padding: const EdgeInsets.only(top: 12), child: _Info(d.info, jaune: true)),
    ]);
  }

  static const _colW = [1.3, 1.5, 1.0, .8, 1.1];
  Widget _table(_PdGrp g, _PdPrd d, {bool lot = false}) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Container(
            color: kN,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              for (final (i, t) in [g.col, 'Référence (auto)', 'P. achat HT', 'Marge', 'P. vente TTC'].indexed) Expanded(flex: (_colW[i] * 10).round(), child: Text(t, style: texte(12, c: Colors.white, w: FontWeight.w700))),
              SizedBox(width: 56, child: Text('Appli', style: texte(12, c: Colors.white, w: FontWeight.w700))),
              SizedBox(width: 50, child: Text('Site', style: texte(12, c: Colors.white, w: FontWeight.w700))),
            ]),
          ),
          for (final l in g.L)
            InkWell(
              onTap: g.prix ? () => _prix(l, d) : null,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: kT))),
                child: Row(children: [
                  Expanded(flex: 13, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l.lib, style: titre(14)), if (l.sous.isNotEmpty) Text(l.sous, style: texte(11.5, c: kG))])),
                  Expanded(flex: 15, child: Text(l.p == null ? 'créée à la 1re saisie' : l.ref, style: GoogleFonts.robotoMono(fontSize: 12, fontWeight: FontWeight.w600, color: l.p == null ? kG2 : kG))),
                  Expanded(flex: 10, child: Padding(padding: const EdgeInsets.only(right: 8), child: _PdCase(l.pa == null ? '—' : euros(l.pa), actif: g.prix))),
                  Expanded(flex: 8, child: Padding(padding: const EdgeInsets.only(right: 8), child: _PdCase(_pdPct(l.marge), actif: g.prix))),
                  Expanded(flex: 11, child: Padding(padding: const EdgeInsets.only(right: 8), child: _PdCase(l.ttc == null ? '—' : euros(l.ttc), actif: g.prix, gras: true))),
                  SizedBox(width: 56, child: Align(alignment: Alignment.centerLeft, child: _PdSw(l.appli, l.p == null ? null : () => p.basculer([l], 'appli', !l.appli)))),
                  SizedBox(width: 50, child: Align(alignment: Alignment.centerLeft, child: _PdSw(l.site, l.p == null ? null : () => p.basculer([l], 'site', !l.site)))),
                ]),
              ),
            ),
          if (lot && g.serie != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: kT))),
              child: Align(alignment: Alignment.centerLeft, child: _BoutonB('Ajouter un lot', () => _lot(d, g), ic: Icons.add_rounded, haut: 38)),
            ),
        ]),
      );

  /// Un palier par carte (téléphone)
  Widget _palTel(_PdLn l, _PdGrp g, _PdPrd d) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBord, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: g.prix ? () => _prix(l, d) : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l.lib, style: titre(15)), const SizedBox(height: 3), Text(l.p == null ? 'créée à la 1re saisie' : l.ref, style: GoogleFonts.robotoMono(fontSize: 11.5, fontWeight: FontWeight.w600, color: kG)), if (l.sous.isNotEmpty) Text(l.sous, style: texte(11.5, c: kG))])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Row(mainAxisSize: MainAxisSize.min, children: [if (g.prix) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.edit_outlined, size: 15, color: kG)), Text(l.ttc == null ? '—' : euros(l.ttc), style: titre(17))]), const SizedBox(height: 10), Text('marge ${_pdPct(l.marge)}', style: texte(11.5, c: kG, w: FontWeight.w600))]),
              ]),
            ),
          ),
        ),
      );

  // ——— séries et lots (support de com')
  Widget _seriesLots(_PdPrd d) {
    final nLots = d.lignes.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _q('Prix et lots', '${d.G.length} série${d.G.length > 1 ? 's' : ''} · $nLots lot${nLots > 1 ? 's' : ''}'),
      const SizedBox(height: 8),
      for (final (i, g) in d.G.indexed)
        if (i == p.serieOuverte.clamp(0, d.G.length - 1)) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(color: kD, border: Border.all(color: const Color(0xFF79C043), width: 1.5), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(g.titre, style: titre(15)), Text('${g.L.length} lot${g.L.length > 1 ? 's' : ''} · même impression, même papier, même fournisseur', style: texte(12, c: kG))])),
              const SizedBox(width: 8),
              _BoutonB(L ? 'Modifier la série' : '', () => _serie(d, g), ic: Icons.edit_outlined, haut: 38),
            ]),
          ),
          if (L) _table(g, d, lot: true) else ...[for (final l in g.L) _palTel(l, g, d), _BoutonB('Ajouter un lot', () => _lot(d, g), ic: Icons.add_rounded, haut: 42, plein: true)],
          const SizedBox(height: 12),
        ] else
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Carte(
              pad: const EdgeInsets.fromLTRB(14, 10, 12, 10),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(g.titre, style: titre(14.5)), Text('${g.L.length} lot${g.L.length > 1 ? 's' : ''}${_desG(g)}', style: texte(12, c: kG))])),
                if (L) ...[_vis(g.L, petit: true), const SizedBox(width: 10)],
                _BoutonB('Ouvrir', () => setState(() => p.serieOuverte = i), haut: 36),
              ]),
            ),
          ),
    ]);
  }

  String _desG(_PdGrp g) {
    final v = g.L.map((l) => l.ttc).whereType<double>().toList();
    return v.isEmpty ? '' : ' · dès ${euros(v.reduce(math.min))}';
  }

  void _serie(_PdPrd d, _PdGrp g) {
    final s = g.serie ?? {};
    var imp = '${s['impression'] ?? 'R'}';
    var sup = '${s['support'] ?? ''}';
    final fo = TextEditingController(text: '${s['fournisseur'] ?? ''}');
    String err = '';
    _fenetre('Modifier la série', (c) => [
          StatefulBuilder(
            builder: (_, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Les ${g.L.length} lots de la série changent ensemble. Les références ne changent jamais.', style: texte(13, c: kG)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [for (final (k, t) in [('R', 'Recto'), ('RV', 'Recto/verso')]) _ChoixB(t, on: imp == k, onTap: () => set(() => imp = k))]),
              const SizedBox(height: 10),
              _PapierChoix(sup, (v) => sup = v),
              const SizedBox(height: 10),
              _FournChoix(fo),
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: texte(13, c: _rouge, w: FontWeight.w700))),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: _BoutonV('Enregistrer la série', () async {
                  final e = await p.modifierSerie(g, {'impression': imp, 'support': sup.trim(), 'fournisseur': fo.text.trim()});
                  if (e != null) {
                    set(() => err = e);
                  } else if (c.mounted) {
                    Navigator.pop(c);
                  }
                }, ic: Icons.check_rounded, haut: 44),
              ),
            ]),
          ),
        ]);
  }

  /// Ajouter un lot (série existante) ou une nouvelle série (g == null)
  void _lot(_PdPrd d, _PdGrp? g) {
    final s0 = g?.serie ?? d.G.first.serie ?? {};
    var imp = '${s0['impression'] ?? 'R'}';
    var sup = '';
    final q = TextEditingController(), fo = TextEditingController(text: '${s0['fournisseur'] ?? ''}');
    final pa = TextEditingController(), m = TextEditingController(text: '40'), ttc = TextEditingController();
    String err = '';
    _fenetre(g == null ? 'Nouvelle série · ${d.titre}' : 'Ajouter un lot · ${g.titre}', (c) => [
          StatefulBuilder(builder: (_, set) {
            void calc(String ch) => set(() {
                  final a = _pdNum(pa.text), mm = _pdNum(m.text), t = _pdNum(ttc.text);
                  if (ch == 'ttc') {
                    final mg = _pdMargeDe(a, t);
                    if (mg != null) m.text = _pdSaisie(mg, d: 1);
                  } else {
                    final v = _pdDepuisMarge(a, mm);
                    if (v != null) ttc.text = _pdSaisie(v);
                  }
                });
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (g == null) ...[
                Wrap(spacing: 8, children: [for (final (k, t) in [('R', 'Recto'), ('RV', 'Recto/verso')]) _ChoixB(t, on: imp == k, onTap: () => set(() => imp = k))]),
                const SizedBox(height: 8),
                _PapierChoix('', (v) => sup = v),
                const SizedBox(height: 10),
                _FournChoix(fo),
                const SizedBox(height: 8),
              ],
              TextField(controller: q, keyboardType: TextInputType.number, style: texte(14.5, w: FontWeight.w600), decoration: _deco('Quantité du lot (ex. 250)')),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: pa, onChanged: (_) => calc('pa'), keyboardType: const TextInputType.numberWithOptions(decimal: true), style: texte(14.5, w: FontWeight.w600), decoration: _deco('P. achat HT (€)'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: m, onChanged: (_) => calc('m'), keyboardType: const TextInputType.numberWithOptions(decimal: true), style: texte(14.5, w: FontWeight.w600), decoration: _deco('Marge (%)'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: ttc, onChanged: (_) => calc('ttc'), keyboardType: const TextInputType.numberWithOptions(decimal: true), style: texte(14.5, w: FontWeight.w800), decoration: _deco('P. vente TTC (€)'))),
              ]),
              const SizedBox(height: 6),
              Text('La référence (${d.G.isEmpty ? 'SUP-…' : '${d.lignes.first.ref.replaceAll(RegExp(r'-\d+$'), '')}-…'}) est donnée à l’enregistrement et ne change jamais.', style: texte(12, c: kG)),
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: texte(13, c: _rouge, w: FontWeight.w700))),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: _BoutonV(g == null ? 'Créer la série' : 'Ajouter le lot', () async {
                  final qt = _pdNum(q.text)?.round() ?? 0, t = _pdNum(ttc.text);
                  if (qt < 1 || t == null || t <= 0) return set(() => err = 'Indique la quantité et le prix TTC.');
                  final serie = {'produit': s0['produit'], 'format': s0['format'], 'impression': imp, 'support': g == null ? sup.trim() : s0['support'], 'fournisseur': g == null ? fo.text.trim() : s0['fournisseur']};
                  final e = await p.ajouterLot(serie, qt, _pdNum(pa.text), _pdNum(m.text), t);
                  if (e != null) {
                    set(() => err = e);
                  } else if (c.mounted) {
                    Navigator.pop(c);
                  }
                }, ic: Icons.add_rounded, haut: 44),
              ),
            ]);
          }),
        ]);
  }

  // ——— photo et texte, délais, en ligne
  Widget _photoTexte(_PdPrd d) {
    if (d.fiche != null && _desc.text.isEmpty && _delaisDe != 'd:${d.id}') {
      _desc.text = '${d.fiche!['description'] ?? ''}';
      _delaisDe = 'd:${d.id}';
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _q('Photo et texte', 'site et appli'),
      _dsc('La photo s’affiche sur la page du produit, sur le site et dans l’appli client. Elle part toute seule.'),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _PdPhoto(p.photoPrd(d), L ? 300 : 150, L ? 170 : 110, onTap: () async {
          final i = await _image();
          if (i == null) return;
          final e = await p.envoyerPhoto(i.$1, i.$2, d: d);
          if (mounted) message(context, e ?? 'Photo enregistrée.');
        }),
        const SizedBox(width: 14),
        Expanded(child: Text('Touche la photo pour la changer (JPG, PNG ou WebP).', style: texte(13, c: kG))),
      ]),
      const SizedBox(height: 14),
      if (d.fiche != null) ...[
        Text('DESCRIPTION (SITE ET APPLI)', style: etiquette(10.5)),
        const SizedBox(height: 6),
        TextField(controller: _desc, maxLines: 5, style: texte(14.5, w: FontWeight.w600), decoration: _deco('Quelques lignes pour présenter le produit')),
      ] else
        _Info('Le texte se règle sur la famille « ${p.nomFam(d.fam)} » (bouton Modifier de la famille).', jaune: true),
    ]);
  }

  Widget _delais(_PdPrd d) {
    final l0 = d.crees.isEmpty ? null : d.crees.first.p;
    if (_delaisDe != d.id) {
      _delaisDe = d.id;
      _prepa.text = _v(l0?['prepaH']) ? '${l0!['prepaH']}' : '';
      _delai.text = l0?['delai'] == null ? '' : '${l0!['delai']}';
      _fin.text = _v(l0?['finH']) ? '${l0!['finH']}' : '';
    }
    Widget ch(String t, TextEditingController c, String a) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(t.toUpperCase(), style: etiquette(10.5)), const SizedBox(height: 6), _ChampC(c, a, droite: false)]));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _q('Délais', '${d.crees.length} variante${d.crees.length > 1 ? 's' : ''}'),
      _dsc('Ils s’appliquent à toutes les variantes du produit. Le site et l’appli affichent la date à laquelle la commande sera prête.'),
      if (L)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: ch('Préparation (heures)', _prepa, 'ex. 2')),
          const SizedBox(width: 12),
          Expanded(child: ch('Production (jours ouvrés)', _delai, 'vide = standard')),
          const SizedBox(width: 12),
          Expanded(child: ch('Prête à (8 à 18 h)', _fin, 'ex. 14')),
        ])
      else ...[ch('Préparation (heures)', _prepa, 'ex. 2'), ch('Production (jours ouvrés)', _delai, 'vide = standard'), ch('Prête à (8 à 18 h)', _fin, 'ex. 14')],
      _Info(d.crees.isEmpty ? 'Saisis d’abord un prix : les délais se rangent sur les variantes créées.' : 'Touche « Enregistrer » pour envoyer les délais.', jaune: d.crees.isEmpty),
    ]);
  }

  Widget _enLigne(_PdPrd d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _q('En ligne', 'site et appli client'),
        _dsc('Un interrupteur coupé retire la variante tout de suite du site ou de l’appli. Rien n’est supprimé.'),
        _CadreFort(child: Row(children: [Expanded(child: Text('Tout le produit', style: titre(15))), _vis(d.lignes)])),
        const SizedBox(height: 12),
        for (final l in d.lignes)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _Carte(
              pad: const EdgeInsets.fromLTRB(14, 9, 12, 9),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d.support ? '${l.lib} · ${_pdSerieCourte(d, l)}' : l.lib, style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis), Text(l.p == null ? 'pas encore créée' : l.ref, style: texte(11.5, c: kG))])),
                Text('Appli', style: texte(12, c: kG, w: FontWeight.w700)),
                const SizedBox(width: 6),
                _PdSw(l.appli, l.p == null ? null : () => p.basculer([l], 'appli', !l.appli)),
                const SizedBox(width: 12),
                Text('Site', style: texte(12, c: kG, w: FontWeight.w700)),
                const SizedBox(width: 6),
                _PdSw(l.site, l.p == null ? null : () => p.basculer([l], 'site', !l.site)),
              ]),
            ),
          ),
      ]);

  /// Carte noire à droite de la fiche
  Widget _resume(_PdPrd d) {
    Widget l(IconData i, String t, [String? s, bool vert = false]) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 17, color: kVt),
            const SizedBox(width: 10),
            Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: t, style: texte(12.5, c: kN, w: FontWeight.w700)), if (s != null) TextSpan(text: '\n${vert ? '● ' : ''}$s', style: texte(12.5, c: vert ? kV : kRailTexte, w: FontWeight.w600))]))),
          ]),
        );
    final l0 = d.crees.isEmpty ? null : d.crees.first.p, nAp = d.lignes.where((x) => x.appli || x.site).length;
    String de(List<_PdLn> X) {
      final v = X.map((x) => x.ttc).whereType<double>().toList();
      return v.isEmpty ? 'à saisir' : v.length == 1 ? euros(v.first) : 'de ${euros(v.reduce(math.max))} à ${euros(v.reduce(math.min))}';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(d.titre, style: titre(17, c: kN)),
        const SizedBox(height: 12),
        if (d.impression) ...[
          l(Icons.print_outlined, 'Noir et blanc · 5 paliers', de(d.G[0].L)),
          l(Icons.print_outlined, 'Couleur · 5 paliers', de(d.G[1].L)),
          l(Icons.view_agenda_outlined, d.id == 'cop-a4' ? 'Le palier A3 suit tout seul' : 'Suit l’A5 / A4', 'prix A5 / A4 × 2', true),
        ] else if (d.support) ...[
          l(Icons.sell_outlined, p.nomFam(d.fam), d.crees.isEmpty ? null : '${d.crees.first.ref} à ${d.crees.last.ref.split('-').last}'),
          l(Icons.inventory_2_outlined, '${d.G.length} série${d.G.length > 1 ? 's' : ''} · ${d.lignes.length} lots', de(d.lignes)),
          if (d.G.isNotEmpty) l(Icons.local_shipping_outlined, 'Fournisseur ${d.G.first.serie?['fournisseur'] ?? ''}', _v(l0?['delai']) ? 'prêts le ${l0!['delai']}e jour ouvré${_v(l0['finH']) ? ' à ${l0['finH']} h' : ''}' : null),
        ] else
          l(Icons.euro_rounded, '${d.lignes.length} variante${d.lignes.length > 1 ? 's' : ''}', de(d.lignes)),
        l(Icons.schedule_rounded, _v(l0?['prepaH']) ? 'Préparation ${l0!['prepaH']} h' : 'Délais', _v(l0?['delai']) ? '${l0!['delai']} jour${_nb(l0['delai']) > 1 ? 's' : ''} ouvré${_nb(l0['delai']) > 1 ? 's' : ''}' : 'standard'),
        l(Icons.language_rounded, nAp > 0 ? 'En ligne sur le site et l’appli' : 'Hors ligne', '$nAp variante${nAp > 1 ? 's' : ''} visible${nAp > 1 ? 's' : ''}', nAp > 0),
        const Divider(color: Color(0xFF2E352E), height: 18),
        Row(children: [Text('Dès', style: titre(15, c: kN)), const Spacer(), Text(d.des == null ? '—' : euros(d.des), style: titre(24, c: kN))]),
        Text(d.impression ? 'TTC la page · 1000 ex. et +' : 'TTC', textAlign: TextAlign.right, style: texte(12, c: kG)),
      ]),
    );
  }

  // ——————————————————————————————— calcul du prix
  void _prix(_PdLn l, _PdPrd d) {
    final pa = TextEditingController(text: _pdSaisie(l.pa)), m = TextEditingController(text: _pdSaisie(l.marge, d: 1)), ttc = TextEditingController(text: _pdSaisie(l.ttc));
    final gram = l.creer['famille'] == 'grammage';
    String err = '';
    final grpT = d.G.firstWhere((g) => g.L.contains(l), orElse: () => d.G.first).titre;
    final nom = d.impression ? 'Impression ${grpT.toLowerCase()} ${d.id == 'cop-a3' ? 'A3' : 'A5 / A4'} · ${l.lib}' : '${d.titre} · ${l.lib}';
    Widget corps(BuildContext c, void Function(void Function()) set) {
      final a = _pdNum(pa.text), mm = _pdNum(m.text), t = _pdNum(ttc.text);
      final ht = t == null ? null : _pdR2(t / 1.2);
      Widget ln(String lib, Widget v, {bool fort = false}) => Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: fort ? kV : kT, width: fort ? 2 : 1))),
            child: Row(children: [Expanded(child: Text(lib, style: fort ? titre(16) : texte(14, w: FontWeight.w600))), v]),
          );
      Widget champ(TextEditingController ct, String suf, String ch, {bool g = false}) => SizedBox(
            width: L ? 130 : 110,
            child: TextField(
              controller: ct,
              textAlign: TextAlign.right,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => set(() {
                final a2 = _pdNum(pa.text), m2 = _pdNum(m.text), t2 = _pdNum(ttc.text);
                if (ch == 'ttc') {
                  final mg = _pdMargeDe(a2, t2);
                  if (mg != null) m.text = _pdSaisie(mg, d: 1);
                } else if (ch == 'pa' && m2 != null) {
                  final v = _pdDepuisMarge(a2, m2);
                  if (v != null) ttc.text = _pdSaisie(v);
                } else if (ch == 'm') {
                  final v = _pdDepuisMarge(a2, m2);
                  if (v != null) ttc.text = _pdSaisie(v);
                }
              }),
              style: titre(g ? 16 : 15),
              decoration: InputDecoration(
                isDense: true,
                suffixText: suf,
                suffixStyle: titre(14),
                filled: true,
                fillColor: g ? kV : Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: g ? kN : kV, width: 2)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kV, width: 2)),
              ),
            ),
          );
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(12)),
          child: Text.rich(TextSpan(children: [TextSpan(text: '$nom\n', style: titre(14.5)), TextSpan(text: l.p == null ? 'La référence est donnée à l’enregistrement et ne changera jamais.' : 'Référence ${l.ref} (elle ne change jamais)', style: texte(12.5, c: kG))])),
        ),
        ln('P. achat HT', champ(pa, '€', 'pa')),
        ln('Taux de marge', champ(m, '%', 'm')),
        ln('Coefficient (achat → vente HT)', Text(_pdCoef(mm == null || mm >= 100 ? null : 1 / (1 - mm / 100)), style: titre(15))),
        ln('P. vente HT', Text(ht == null ? '—' : euros(ht), style: titre(15))),
        if (L) ln('Coefficient (HT → TTC)', Text('1,20', style: titre(15))),
        ln('P. vente TTC', champ(ttc, '€', 'ttc', g: true), fort: true),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text('Tu changes l’achat, la marge ou le prix TTC : le reste se calcule, arrondi au centime. Le TTC est la référence.${l.creer['format'] == 'A4A5' && l.creer['famille'] == 'impression' ? ' Le palier A3 suit tout seul (× 2).' : ''}', style: texte(12.5, c: kG))),
        if (a != null && t != null && _pdR2(t / 1.2) < a) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Attention : le prix de vente HT est sous le prix d’achat.', style: texte(12.5, c: _rouge, w: FontWeight.w700))),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: texte(13, c: _rouge, w: FontWeight.w700))),
        const SizedBox(height: 14),
        Row(children: [
          _BoutonB('Annuler', () => Navigator.pop(c), haut: 50),
          const SizedBox(width: 10),
          Expanded(
            child: _BoutonV('Valider le prix', () async {
              final t2 = _pdNum(ttc.text);
              if (t2 == null || (gram ? t2 < 0 : t2 <= 0)) return set(() => err = 'Indique le prix de vente TTC (ou l’achat et la marge).');
              final e = await p.sauverPrix(l, _pdNum(pa.text), _pdNum(m.text), t2);
              if (e != null) {
                set(() => err = e);
              } else if (c.mounted) {
                Navigator.pop(c);
              }
            }, ic: Icons.check_rounded, haut: 50, plein: true),
          ),
        ]),
      ]);
    }

    if (L) {
      showDialog(
        context: context,
        builder: (c) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: kBordBouton, width: 1.5)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
              child: StatefulBuilder(
                builder: (c2, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [const TraitVert(h: 18), const SizedBox(width: 9), Expanded(child: Text(d.impression ? 'Prix du palier' : 'Prix de la variante', style: titre(20))), BoutonRond(Icons.close_rounded, () => Navigator.pop(c), taille: 34)]),
                  const SizedBox(height: 10),
                  corps(c, set),
                ]),
              ),
            ),
          ),
        ),
      );
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
            child: StatefulBuilder(
              builder: (c2, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: kBord, borderRadius: BorderRadius.circular(9)))),
                Text(d.impression ? '${l.lib} · ${grpT.toLowerCase()}' : l.lib, style: titre(18)),
                const SizedBox(height: 8),
                corps(c, set),
              ]),
            ),
          ),
        ),
      );
    }
  }

  // ——————————————————————————————— nouveau produit
  Widget _frise() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(children: [
        for (var i = 0; i < _pdEtapes.length; i++) ...[
          if (i > 0) Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(color: i + 1 <= p.etapeN ? kV : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(3)))),
          _RondN(i + 1, p.etapeN),
          const SizedBox(width: 8),
          Text(_pdEtapes[i], style: texte(13, c: i + 1 == p.etapeN ? kN : kG, w: i + 1 == p.etapeN ? FontWeight.w800 : FontWeight.w600)),
        ],
      ]),
    );
  }

  String get _suivantLib => p.etapeN < 5 ? 'Suivant : ${_pdEtapes[p.etapeN].toLowerCase()} →' : 'Créer le produit';

  Widget _nouveauGrand() => Column(children: [
        _frise(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 90), child: _corpsN())),
              const SizedBox(width: 18),
              SizedBox(width: 286, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 150), child: _resumeN())),
            ]),
          ),
        ),
        _barre([if (p.etapeN > 1) _BoutonB(_pdEtapes[p.etapeN - 2], p.precedentN, retour: true) else _BoutonB('Produits', p.retour, retour: true)], 'Rien n’est en ligne avant la dernière étape.', [_BoutonV(_suivantLib, p.suivantN, occupe: p.attente.isNotEmpty)]),
      ]);

  Widget _nouveauTel() => Scaffold(
        backgroundColor: kFond,
        body: Column(children: [
          _teteTel('Nouveau produit', retour: () => p.etapeN > 1 ? p.precedentN() : p.retour(), plus: const SizedBox.shrink(), sous: [
            Row(children: [
              Expanded(child: Text.rich(TextSpan(children: [const TextSpan(text: 'Étape '), TextSpan(text: '${p.etapeN} sur 5', style: texte(12, w: FontWeight.w800)), TextSpan(text: ' · ${_pdEtapes[p.etapeN - 1]}')]), style: texte(12, c: kG, w: FontWeight.w700))),
              if (p.etapeN < 5) Text('Ensuite : ${_pdEtapes[p.etapeN].toLowerCase()}', style: texte(12, c: kG, w: FontWeight.w700)),
            ]),
            Row(children: [for (var i = 0; i < 5; i++) ...[if (i > 0) const SizedBox(width: 4), Expanded(child: Container(height: 5, decoration: BoxDecoration(color: i + 1 < p.etapeN ? kV : i + 1 == p.etapeN ? kN : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(9))))]]),
          ]),
          Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 20), children: [_corpsN()])),
          _basTel([if (p.etapeN > 1) _retourTel(p.precedentN), _BoutonV(_suivantLib, p.suivantN, plein: true, haut: 50, occupe: p.attente.isNotEmpty)]),
        ]),
      );

  Widget _chN(String k, String lib, String aide, {TextInputType? clavier, int lignes = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(lib, style: texte(12.5, c: kG, w: FontWeight.w700)),
          const SizedBox(height: 5),
          lignes > 1
              ? TextField(controller: TextEditingController(text: '${p.n[k] ?? ''}'), maxLines: lignes, onChanged: (v) => p.n[k] = v, style: texte(14.5, w: FontWeight.w600), decoration: _deco(aide))
              : _Champ(key: ValueKey('n:$k'), valeur: '${p.n[k] ?? ''}', aide: aide, clavier: clavier, change: (v) => p.n[k] = v),
        ]),
      );

  Widget _corpsN() {
    final n = p.n, w = <Widget>[_msg()];
    switch (p.etapeN) {
      case 1:
        w.add(_q('Dans quelle famille ?', 'Étape 1 sur 5'));
        w.add(_dsc('Les impressions, papiers et cartouches ont leurs propres réglages : ici, tu ajoutes un support de com’, un produit de saison ou un produit d’une de tes familles.'));
        final ch = [('support', Icons.sell_outlined, 'Support de com’', 'Flyers, cartes, affiches… en lots'), ('ephemere', Icons.celebration_outlined, 'Produit de saison', 'Noël, Pâques, Été…'), for (final f in p.libres) ('lib:${f['cle']}', Icons.inventory_2_outlined, '${f['nom']}', 'références ${f['code']}-…')];
        w.add(LayoutBuilder(builder: (_, k) {
          final cw = L ? (k.maxWidth - 24) / 3 : (k.maxWidth - 10) / 2;
          return Wrap(spacing: L ? 12 : 10, runSpacing: 10, children: [for (final (id, ic, t, s) in ch) SizedBox(width: cw, child: _CarteChoix(ic, t, s, on: n['fam'] == id, onTap: () => setState(() => n['fam'] = id)))]);
        }));
      case 2:
        w.add(_q('Le produit', p.nomFam(n['fam'] == 'support' ? 'supports' : '${n['fam']}')));
        w.add(const SizedBox(height: 8));
        w.add(_chN('nom', 'Nom du produit', p.nSupport ? 'ex. Carte de visite pelliculée' : 'ex. Calendrier de l’Avent'));
        if (p.nSupport) {
          w.add(_chN('format', 'Format', 'ex. 85 × 55 ou A5'));
          w.add(Text('Impression', style: texte(12.5, c: kG, w: FontWeight.w700)));
          w.add(const SizedBox(height: 5));
          w.add(Wrap(spacing: 8, children: [for (final (k, t) in [('R', 'Recto'), ('RV', 'Recto/verso')]) _ChoixB(t, on: n['impression'] == k, onTap: () => setState(() => n['impression'] = k))]));
          w.add(const SizedBox(height: 12));
          w.add(_PapierChoix('${p.n['support'] ?? ''}', (v) => p.n['support'] = v));
          w.add(const SizedBox(height: 12));
          w.add(_FournChoix(TextEditingController(text: '${p.n['fournisseur'] ?? ''}'), change: (v) => p.n['fournisseur'] = v));
        }
        if (n['fam'] == 'ephemere') {
          w.add(Text('Thème', style: texte(12.5, c: kG, w: FontWeight.w700)));
          w.add(const SizedBox(height: 5));
          w.add(Wrap(spacing: 8, runSpacing: 8, children: [for (final k in ['', ..._pdThemes.keys, ..._m(p.vis['themes']).keys.where((x) => !_pdThemes.containsKey(x))]) _ChoixB(p.nomTheme('$k'), on: n['saison'] == k, onTap: () => setState(() => n['saison'] = k))]));
          w.add(const SizedBox(height: 12));
          w.add(_chN('description', 'Description (site et appli)', 'Quelques lignes', lignes: 3));
        }
        w.add(InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            final i = await _image();
            if (i != null) {
              setState(() {
                p.nPhoto = i.$1;
                p.nType = i.$2;
              });
            }
          },
          child: Container(
            height: 120,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF9AA294), width: 1.5)),
            clipBehavior: Clip.antiAlias,
            child: p.nPhoto != null
                ? Image.memory(p.nPhoto!, fit: BoxFit.cover, width: double.infinity)
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.photo_camera_outlined, color: kG), const SizedBox(height: 6), Text('Ajouter une photo\n(site et appli)', textAlign: TextAlign.center, style: texte(13, c: kG, w: FontWeight.w600))]),
          ),
        ));
      case 3:
        final lots = (n['lots'] as List).cast<Map<String, dynamic>>();
        w.add(_q('Prix', 'Étape 3 sur 5'));
        w.add(_dsc(p.nSupport ? 'Une ligne par lot. Saisis l’achat et la marge, ou directement le prix TTC : le reste se calcule.' : 'Saisis l’achat et la marge, ou directement le prix TTC : le reste se calcule.'));
        if (!p.nSupport && lots.length > 1) lots.removeRange(1, lots.length);
        w.add(Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(14, 9, 8, 9),
          decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            for (final t in [if (p.nSupport) 'Lot', 'P. achat HT', 'Marge', 'P. vente TTC']) ...[Expanded(child: Text(t, style: texte(12, c: Colors.white, w: FontWeight.w700))), const SizedBox(width: 8)],
            const SizedBox(width: 40),
          ]),
        ));
        for (final (i, l) in lots.indexed) {
          w.add(_ligneLot(l, i, lots.length > 1 ? () => setState(() => lots.removeAt(i)) : null));
        }
        if (p.nSupport) w.add(Align(alignment: Alignment.centerLeft, child: _BoutonB('Ajouter un lot', () => setState(() => lots.add({'qte': '', 'pa': '', 'm': '40', 'ttc': ''})), ic: Icons.add_rounded, haut: 40)));
        w.add(const SizedBox(height: 12));
        w.add(_Info('Les références (${p.nSupport ? 'SUP-${_pdNorm(n['nom']).replaceAll(RegExp(r'[^a-z0-9]'), '').toUpperCase().padRight(3, 'X').substring(0, 3)}-…' : 'EPH-…'}) sont données à l’enregistrement et ne changent jamais.'));
      case 4:
        w.add(_q('Délais', 'Étape 4 sur 5'));
        w.add(_dsc('Le site et l’appli affichent au client la date à laquelle sa commande sera prête.'));
        w.add(_chN('prepaH', 'Préparation (heures, facultatif)', 'ex. 2', clavier: TextInputType.number));
        w.add(_chN('delai', 'Production (jours ouvrés)', 'ex. 3', clavier: TextInputType.number));
        w.add(_chN('finH', 'Prête à (8 à 18 h)', 'ex. 14', clavier: TextInputType.number));
      default:
        w.add(_q('Mettre en ligne', 'Étape 5 sur 5'));
        w.add(_dsc('Choisis où le produit apparaît. Tu pourras le changer à tout moment dans l’onglet « En ligne » de la fiche.'));
        for (final (k, t, s) in [('appli', 'Dans l’appli client', 'visible tout de suite après la création'), ('site', 'Sur le site', 'atelier-mika.fr, page de la famille')]) {
          w.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: _Coche(t, s, n[k] == true ? 'En ligne' : 'Hors ligne', on: n[k] == true, onTap: () => setState(() => n[k] = n[k] != true))));
        }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: w);
  }

  Widget _ligneLot(Map<String, dynamic> l, int i, VoidCallback? retirer) {
    Widget f(String k, String a, {bool g = false}) => Expanded(
          child: _Champ(
            key: ValueKey('lot$i:$k:${k == 'm' || k == 'ttc' ? l['v'] ?? 0 : 0}'),
            valeur: '${l[k] ?? ''}',
            aide: a,
            clavier: const TextInputType.numberWithOptions(decimal: true),
            droite: true,
            gras: g,
            change: (v) {
              l[k] = v;
              final a2 = _pdNum(l['pa']), m2 = _pdNum(l['m']), t2 = _pdNum(l['ttc']);
              if (k == 'ttc') {
                final mg = _pdMargeDe(a2, t2);
                if (mg != null) l['m'] = _pdSaisie(mg, d: 1);
              } else if (k == 'pa' || k == 'm') {
                final t = _pdDepuisMarge(a2, m2);
                if (t != null) l['ttc'] = _pdSaisie(t);
              }
            },
            fin: (_) => setState(() => l['v'] = (l['v'] ?? 0) + 1),
          ),
        );
    final q = _pdNum(l['qte']), t = _pdNum(l['ttc']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _Carte(
        pad: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (p.nSupport) ...[f('qte', 'Lot de…'), const SizedBox(width: 8)],
            f('pa', 'Achat HT €'),
            const SizedBox(width: 8),
            f('m', 'Marge %'),
            const SizedBox(width: 8),
            f('ttc', 'TTC €', g: true),
            SizedBox(width: 40, child: retirer == null ? null : IconButton(onPressed: retirer, icon: const Icon(Icons.close_rounded, size: 18, color: _rouge), tooltip: 'Retirer le lot')),
          ]),
          if (p.nSupport && q != null && q > 0 && t != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text('Lot de ${q.round()} · ${euros(_pdR2(t / q))} la pièce', style: texte(12, c: kG, w: FontWeight.w600))),
        ]),
      ),
    );
  }

  Widget _resumeN() {
    final n = p.n, lots = (n['lots'] as List).cast<Map>();
    Widget l(IconData i, String t, [String? s, bool ok = true]) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 17, color: ok ? kV : const Color(0xFF4D564A)),
            const SizedBox(width: 10),
            Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: t, style: texte(12.5, c: ok ? kN : kG, w: FontWeight.w700)), if (s != null && s.isNotEmpty) TextSpan(text: '\n$s', style: texte(12.5, c: ok ? kRailTexte : const Color(0xFF6F786A), w: FontWeight.w600))]))),
          ]),
        );
    final ttc = lots.map((x) => _pdNum(x['ttc'])).whereType<double>().toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('Nouveau produit', style: titre(16, c: kN)),
        const SizedBox(height: 12),
        l(Icons.sell_outlined, p.nomFam(n['fam'] == 'support' ? 'supports' : '${n['fam']}'), 'famille choisie'),
        l(Icons.inventory_2_outlined, _v(n['nom']) ? '${n['nom']}' : 'Produit à décrire', p.nSupport ? [[n['format'], n['impression'] == 'RV' ? 'Recto/verso' : 'Recto'].where(_v).join(' · '), [n['support'], n['fournisseur']].where(_v).join(' · ')].where(_v).join('\n') : null, _v(n['nom'])),
        l(Icons.euro_rounded, ttc.isEmpty ? 'Prix à saisir' : '${lots.length} ${p.nSupport ? 'lot${lots.length > 1 ? 's' : ''}' : 'prix'}', ttc.isEmpty ? null : ttc.length == 1 ? euros(ttc.first) : 'de ${euros(ttc.reduce(math.min))} à ${euros(ttc.reduce(math.max))}', ttc.isNotEmpty),
        l(Icons.schedule_rounded, p.etapeN > 4 || _v(n['delai']) && p.etapeN > 3 ? '${n['delai'] ?? '—'} jours ouvrés' : 'Délais à régler', null, p.etapeN > 4),
        l(Icons.language_rounded, p.etapeN == 5 ? [if (n['appli'] == true) 'Appli', if (n['site'] == true) 'Site'].join(' et ').ifEmpty('Hors ligne') : 'Site et appli à choisir', null, p.etapeN == 5),
      ]),
    );
  }

  // ——————————————————————————————— variants
  Widget _sousV(bool large) => Row(children: [
        for (final (k, t) in [('papiers', 'Papiers'), ('tailles', 'Tailles'), ('enveloppes', 'Enveloppes')]) ...[
          _PdSousOnglet(t, on: p.sousV == k, onTap: () => setState(() => p.sousV = k)),
          const SizedBox(width: 8),
        ],
      ]);

  Widget _variantsGrand() => Column(children: [
        _bandeOnglets(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: p.charger,
                  child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
                    _msg(),
                    Row(children: [_sousV(true), const Spacer(), if (p.sousV == 'papiers') _BoutonV('Ajouter un papier', () => _ouvrirPap(null), ic: Icons.add_rounded, haut: 40)]),
                    const SizedBox(height: 14),
                    ..._corpsV(true),
                  ]),
                ),
              ),
              if (p.sousV == 'papiers') ...[const SizedBox(width: 18), SizedBox(width: 330, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 30, right: 6), child: _panneauPap(null)))],
            ]),
          ),
        ),
        _barre([], 'Un papier ajouté ici apparaît tout de suite au choix du papier, sur le site, l’appli client et en Prise de commande.', [_BoutonV('Enregistrer', () => _enregPap(null), ic: Icons.check_rounded, occupe: p.attente.isNotEmpty)]),
      ]);

  Widget _variantsTel() => Scaffold(
        backgroundColor: kFond,
        body: Column(children: [
          _teteTel('Variants', retour: () => p.choisirFam('impression'), plus: const SizedBox.shrink(), sous: [_sousV(false)]),
          Expanded(child: RefreshIndicator(onRefresh: p.charger, child: ListView(padding: const EdgeInsets.fromLTRB(12, 14, 12, 20), children: [_msg(), ..._corpsV(false)]))),
          if (p.sousV == 'papiers') _basTel([_BoutonV('Ajouter un papier', () => _ouvrirPap(null), ic: Icons.add_rounded, plein: true, haut: 50)]),
        ]),
      );

  List<Widget> _corpsV(bool large) {
    if (p.sousV == 'tailles') return _tailles();
    if (p.sousV == 'enveloppes') return _enveloppes();
    final C = p.papiers, nAj = C.where(p.papierPerso).length;
    if (!large) {
      return [
        _q('Papiers', nAj > 0 ? '$nAj ajouté${nAj > 1 ? 's' : ''}' : '${C.length} papiers'),
        const SizedBox(height: 8),
        for (final c in C)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBord, width: 1.5)),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _ouvrirPap(c),
                child: Padding(
                  padding: const EdgeInsets.all(11),
                  child: Row(children: [
                    _PdPastille(p.couleurPapier(c), 30),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [Flexible(child: Text(p.libPapier(c), style: titre(15))), if (p.papierPerso(c)) ...[const SizedBox(width: 6), const _PdNeuf()]]),
                        Text(_pdUsages.where((u) => p.usagesPapier(c).contains(u.$1)).map((u) => u.$2).join(' · '), style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('A5 / A4', style: texte(11.5, c: kG, w: FontWeight.w600)), Text(euros(_pdNum(p.papierFiche(c, 'A4A5')?['ttc'])), style: titre(15))]),
                  ]),
                ),
              ),
            ),
          ),
      ];
    }
    return [
      _q('Papiers · grammages et couleurs', '${C.length} papiers${nAj > 0 ? ' · $nAj ajouté${nAj > 1 ? 's' : ''}' : ''}'),
      _dsc('Supplément par feuille ajouté au prix de l’impression. Touche un papier pour régler son nom, sa couleur et où il est proposé.'),
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Container(
            color: kN,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              for (final (f, t) in [(15, 'Papier'), (9, 'A5 / A4 TTC'), (9, 'A3 TTC'), (19, 'Proposé pour')]) Expanded(flex: f, child: Text(t, style: texte(12, c: Colors.white, w: FontWeight.w700))),
              SizedBox(width: 54, child: Text('Appli', style: texte(12, c: Colors.white, w: FontWeight.w700))),
              SizedBox(width: 46, child: Text('Site', style: texte(12, c: Colors.white, w: FontWeight.w700))),
            ]),
          ),
          for (final c in C) _rangPap(c),
        ]),
      ),
      const SizedBox(height: 8),
      Text('Un papier en rupture ou coupé n’est plus proposé sur le site et l’appli. Un papier sans prix A3 n’est pas proposé en A3.', style: texte(12.5, c: kG)),
    ];
  }

  Widget _rangPap(String c) {
    final a4 = p.papierFiche(c, 'A4A5'), a3 = p.papierFiche(c, 'A3'), Ls = p.lignesPapier(c), us = p.usagesPapier(c);
    final ap = Ls.any((l) => l.appli), si = Ls.any((l) => l.site);
    final dPap = _PdPrd('pap:$c', p.libPapier(c), '', 'variants', Icons.layers_outlined, '', [_PdGrp('Papier', Ls)]);
    Widget cell(Map? f) {
      final l = Ls.cast<_PdLn?>().firstWhere((x) => x!.p == f, orElse: () => null);
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: f == null ? _PdCase('—', actif: false) : InkWell(onTap: l == null ? null : () => _prix(l, dPap), child: _PdCase(euros(_pdNum(f['ttc'])), actif: true, gras: true)),
      );
    }

    return InkWell(
      onTap: () => _ouvrirPap(c),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: p.papier == c ? kD : null, border: const Border(top: BorderSide(color: kT))),
        child: Row(children: [
          Expanded(flex: 15, child: Row(children: [_PdPastille(p.couleurPapier(c), 18), const SizedBox(width: 8), Flexible(child: Text(p.libPapier(c), style: titre(14), overflow: TextOverflow.ellipsis)), if (p.papierPerso(c)) ...[const SizedBox(width: 6), const _PdNeuf()]])),
          Expanded(flex: 9, child: cell(a4)),
          Expanded(flex: 9, child: cell(a3)),
          Expanded(flex: 19, child: Wrap(spacing: 3, runSpacing: 3, children: [for (final u in _pdUsages) if (us.contains(u.$1)) _PdUsage(u.$2, true)])),
          SizedBox(width: 54, child: Align(alignment: Alignment.centerLeft, child: _PdSw(ap, Ls.isEmpty ? null : () => p.basculer(Ls, 'appli', !ap)))),
          SizedBox(width: 46, child: Align(alignment: Alignment.centerLeft, child: _PdSw(si, Ls.isEmpty ? null : () => p.basculer(Ls, 'site', !si)))),
        ]),
      ),
    );
  }

  void _ouvrirPap(String? c) {
    final m = c == null ? null : p.papierFiche(c, 'A4A5') ?? p.papierFiche(c, 'A3');
    _pap = {
      'code': c,
      'gNum': c == null ? '' : '${m?['gNum'] ?? ''}',
      'nomPapier': '${m?['nomPapier'] ?? ''}',
      'couleur': c == null ? '#FFFFFF' : '${m?['couleurPapier'] ?? '#FFFFFF'}',
      'pour': c == null ? <String>['documents'] : p.usagesPapier(c).toList(),
      'ttcA4': '', 'ttcA3': '', 'rame': '250', 'rameP': '', 'err': '', 'v': DateTime.now().microsecondsSinceEpoch,
    };
    p.papier = c;
    if (L) {
      setState(() {});
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (s) => SafeArea(child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + MediaQuery.of(s).viewInsets.bottom), child: StatefulBuilder(builder: (_, set) => _panneauPap(s, set: set)))),
      );
    }
  }

  Future<void> _enregPap(BuildContext? s, {void Function(void Function())? set}) async {
    final P = _pap;
    if (P == null) {
      message(context, 'Tout est enregistré · déjà à jour sur le site et l’appli.');
      return;
    }
    final code = P['code'] as String?;
    final rp = _pdNum(P['rameP']), rm = _pdNum(P['rame']);
    final corps = <String, dynamic>{
      if (code != null) 'code': code,
      if (code == null || p.papierPerso(code)) 'gNum': _pdNum(P['gNum'])?.round(),
      'nomPapier': '${P['nomPapier']}'.trim(), 'couleurPapier': P['couleur'], 'pour': P['pour'],
      if (code == null) ...{'ttcA4': _pdNum(P['ttcA4']), 'ttcA3': _pdNum(P['ttcA3']), if (rp != null && rm != null && rm > 0) 'paA4': (rp / rm * 10000).round() / 10000},
    };
    final e = await p.sauverPapier(corps);
    if (e != null) {
      (set ?? setState)(() => P['err'] = e);
      return;
    }
    _pap = null;
    if (s != null && s.mounted) Navigator.pop(s);
    if (mounted) setState(() {});
  }

  Widget _panneauPap(BuildContext? s, {void Function(void Function())? set}) {
    final P = _pap ?? {'code': null, 'gNum': '', 'nomPapier': '', 'couleur': '#FFFFFF', 'pour': <String>['documents'], 'ttcA4': '', 'ttcA3': '', 'rame': '250', 'rameP': '', 'err': '', 'v': 0};
    _pap ??= P;
    final up = set ?? setState;
    final code = P['code'] as String?, perso = code == null || p.papierPerso(code);
    Widget lab(String t) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(t, style: texte(11.5, c: kG, w: FontWeight.w700)));
    Widget ch(String k, String a, {TextInputType? cl}) => _Champ(key: ValueKey('pap:${P['v']}:$k'), valeur: '${P[k] ?? ''}', aide: a, clavier: cl, change: (v) => P[k] = v);
    final pour = (P['pour'] as List).cast<String>();
    final contenu = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [const TraitVert(h: 16), const SizedBox(width: 8), Expanded(child: Text(code == null ? 'Ajouter un papier' : 'Régler le papier ${p.libPapier(code)}', style: titre(17)))]),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [lab('Grammage'), if (perso) ch('gNum', '160', cl: TextInputType.number) else Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(12)), child: Text(_pdGr[code] ?? code, style: texte(14.5, w: FontWeight.w600)))])),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [lab('Nom affiché'), ch('nomPapier', 'ivoire')])),
      ]),
      const SizedBox(height: 10),
      lab('Couleur du papier'),
      Wrap(spacing: 7, runSpacing: 7, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final (hex, nom) in _pdCouleurs)
          Tooltip(
            message: nom,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => up(() {
                P['couleur'] = hex;
                if ('${P['nomPapier']}'.trim().isEmpty && hex != '#FFFFFF') {
                  P['nomPapier'] = nom;
                  P['v'] = (P['v'] as int) + 1;
                }
              }),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(shape: BoxShape.circle, color: _pdHex(hex), border: Border.all(color: const Color(0xFFC9CFC4), width: 1.5), boxShadow: '${P['couleur']}'.toUpperCase() == hex ? const [BoxShadow(color: Colors.white, spreadRadius: 2.5), BoxShadow(color: kN, spreadRadius: 4.5)] : null),
              ),
            ),
          ),
        Tooltip(
          message: 'Autre couleur',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _autreCouleur(P, up),
            child: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: _pdCouleurs.any((x) => x.$1 == '${P['couleur']}'.toUpperCase()) ? Colors.white : _pdHex(P['couleur']), border: Border.all(color: const Color(0xFF9AA294), width: 1.5)),
              child: Text('+', style: titre(16)),
            ),
          ),
        ),
      ]),
      if (code == null) ...[
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [lab('Supplément A5 / A4 TTC'), ch('ttcA4', '0,10', cl: const TextInputType.numberWithOptions(decimal: true))])),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [lab('Supplément A3 (vide = pas en A3)'), ch('ttcA3', '—', cl: const TextInputType.numberWithOptions(decimal: true))])),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [lab('Rame (feuilles)'), ch('rame', '250', cl: TextInputType.number)])),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [lab('Prix de la rame HT (ta marge)'), ch('rameP', '12,90 €', cl: const TextInputType.numberWithOptions(decimal: true))])),
        ]),
      ] else ...[
        const SizedBox(height: 10),
        Text('Les suppléments se changent dans le tableau (touche un prix).', style: texte(12.5, c: kG)),
      ],
      const SizedBox(height: 10),
      lab('Proposé pour'),
      Wrap(spacing: 4, runSpacing: 4, children: [
        for (final (k, t) in _pdUsages) InkWell(onTap: () => up(() => pour.contains(k) ? pour.remove(k) : pour.add(k)), child: _PdUsage(t, pour.contains(k))),
      ]),
      if ('${P['err']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${P['err']}', style: texte(13, c: _rouge, w: FontWeight.w700))),
      const SizedBox(height: 12),
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        _BoutonB('Annuler', () {
          _pap = null;
          p.papier = null;
          if (s != null) {
            Navigator.pop(s);
          } else {
            setState(() {});
          }
        }, haut: 42),
        const SizedBox(width: 8),
        _BoutonV(code == null ? 'Ajouter le papier' : 'Enregistrer', () => _enregPap(s, set: set), ic: Icons.check_rounded, haut: 42),
      ])),
    ]);
    if (s != null) return contenu;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
      child: contenu,
    );
  }

  void _autreCouleur(Map P, void Function(void Function()) up) {
    final c = TextEditingController(text: '${P['couleur']}');
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Autre couleur', style: titre(20)),
        content: TextField(controller: c, style: texte(15, w: FontWeight.w700), decoration: _deco('#E8DFF5')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text('Annuler', style: texte(14, w: FontWeight.w700))),
          TextButton(
            onPressed: () {
              final v = c.text.trim().toUpperCase();
              if (RegExp(r'^#?[0-9A-F]{6}$').hasMatch(v)) up(() => P['couleur'] = v.startsWith('#') ? v : '#$v');
              Navigator.pop(d);
            },
            child: Text('Choisir', style: texte(14, w: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  List<Widget> _tailles() {
    final T = [for (final x in _l(p.vr['tailles'])) if (x is Map) x];
    String cm(Object? mm) => ((_pdNum(mm) ?? 0) / 10).toStringAsFixed(1).replaceAll('.', ',').replaceAll(',0', '');
    return [
      _q('Tailles', '${T.length} tailles'),
      _dsc('Les tailles des cartes, marque-pages, invitations, stickers et étiquettes. Le prix suit le nombre de pièces par feuille.'),
      for (final (k, t) in _pdSections.entries.map((e) => (e.key, e.value)))
        if (T.any((x) => x['section'] == k)) ...[
          _h4(t),
          for (final x in T.where((x) => x['section'] == k))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _Carte(
                pad: const EdgeInsets.fromLTRB(14, 9, 14, 9),
                child: Row(children: [
                  Expanded(child: Text('${x['nom'] ?? ''}', style: texte(13.5, w: FontWeight.w700))),
                  Text('${cm(x['largeur'])} × ${cm(x['hauteur'])} cm', style: texte(13, c: kG, w: FontWeight.w600)),
                  const SizedBox(width: 12),
                  _Statut(x['actif'] == false ? 'En rupture' : 'Disponible', x['actif'] == false ? 'ko' : 'ok'), IconButton(tooltip: 'Modifier', icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () => _lVariant(context, p, 'tailles', x)),
                ]),
              ),
            ),
        ],
      const SizedBox(height: 8),
      _BoutonB('Ajouter une taille', () => _lVariant(context, p, 'tailles', const {}), ic: Icons.add_rounded, haut: 42),
    ];
  }

  List<Widget> _enveloppes() {
    final E = [for (final x in _l(p.vr['enveloppes'])) if (x is Map) x];
    String cm(Object? mm) => ((_pdNum(mm) ?? 0) / 10).toStringAsFixed(1).replaceAll('.', ',').replaceAll(',0', '');
    return [
      _q('Enveloppes', '${E.length} modèles'),
      _dsc('Proposées avec les cartes de vœux et les invitations.'),
      for (final x in E)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _Carte(
            pad: const EdgeInsets.fromLTRB(14, 9, 14, 9),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['nom'] ?? ''}', style: texte(13.5, w: FontWeight.w700)), Text('${cm(x['largeur'])} × ${cm(x['hauteur'])} cm · ${x['couleur'] ?? 'Blanche'}', style: texte(12, c: kG))])),
              _Statut(x['actif'] == false ? 'En rupture' : 'Disponible', x['actif'] == false ? 'ko' : 'ok'), IconButton(tooltip: 'Modifier', icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () => _lVariant(context, p, 'enveloppes', x)),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      _BoutonB('Ajouter une enveloppe', () => _lVariant(context, p, 'enveloppes', const {}), ic: Icons.add_rounded, haut: 42),
    ];
  }

  // ——————————————————————————————— fenêtre
  void _fenetre(String t, List<Widget> Function(BuildContext) corps) {
    if (L) {
      showDialog(
        context: context,
        builder: (c) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: kBordBouton, width: 1.5)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [const TraitVert(h: 18), const SizedBox(width: 9), Expanded(child: Text(t, style: titre(20))), BoutonRond(Icons.close_rounded, () => Navigator.pop(c), taille: 34)]),
                const SizedBox(height: 12),
                ...corps(c),
              ]),
            ),
          ),
        ),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (s) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(s).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(t, style: titre(19)), const SizedBox(height: 10), ...corps(s)]),
        ),
      ),
    );
  }
}

String _pdSerieCourte(_PdPrd d, _PdLn l) => d.G.firstWhere((g) => g.L.contains(l), orElse: () => d.G.first).titre;

/// En-tête du Chromebook (dans la barre blanche du haut)
class EnTetePrd extends StatelessWidget {
  const EnTetePrd({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Prd.e,
        builder: (context, _) {
          final p = Prd.e, d = p.prd;
          Widget titreB(String t, {VoidCallback? retour, Widget? pill}) => Row(children: [
                if (retour != null) ...[BoutonRond(Icons.chevron_left_rounded, retour, aide: 'Retour'), const SizedBox(width: 12)],
                const TraitVert(h: 22),
                const SizedBox(width: 10),
                Flexible(child: Text(t, style: titre(23), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (pill != null) ...[const SizedBox(width: 12), pill],
              ]);
          if (p.vue == 'nouveau') return Row(children: [Expanded(child: titreB('Nouveau produit', retour: p.etapeN > 1 ? p.precedentN : p.retour)), const SizedBox(width: 12)]);
          if (p.vue == 'fiche' && d != null) {
            return Row(children: [
              Expanded(child: titreB(d.titre, retour: p.retour, pill: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(99)), child: Text(p.nomFam(d.fam), style: titre(11.5))))),
              _BoutonB('Voir sur le site', () => launchUrl(Uri.parse(base), mode: LaunchMode.externalApplication), ic: Icons.open_in_new_rounded, haut: 42),
              const SizedBox(width: 12),
            ]);
          }
          return Row(children: [
            Expanded(child: titreB('Produits')),
            SizedBox(width: 300, height: 42, child: _Recherche('Nom ou référence (IMP-…, SUP-…)', p.rech, p.chercher, cle: 'prd')),
            const SizedBox(width: 12),
          ]);
        },
      );
}

// ——————————————————————————————— pièces
class _PdSw extends StatelessWidget {
  final bool on;
  final VoidCallback? onTap;
  const _PdSw(this.on, this.onTap);
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? .4 : 1,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 40,
            height: 24,
            padding: const EdgeInsets.all(3),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(color: on ? kV : const Color(0xFFCFD6C8), border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(99)),
            child: Container(width: 15, height: 15, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle)),
          ),
        ),
      );
}

/// Case de prix (contour vert : elle se modifie)
class _PdCase extends StatelessWidget {
  final String t;
  final bool actif, gras;
  const _PdCase(this.t, {this.actif = true, this.gras = false});
  @override
  Widget build(BuildContext context) => Container(
        height: 38,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: actif && gras ? const Color(0xFFF7FFF0) : Colors.white, border: Border.all(color: actif ? kV : kBord, width: 2), borderRadius: BorderRadius.circular(10)),
        // Case modifiable : un petit crayon le montre
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [if (actif && t != '—') ...[const Icon(Icons.edit_outlined, size: 12, color: kG), const SizedBox(width: 4)], Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, style: titre(gras ? 14.5 : 14, c: actif ? kN : kG), maxLines: 1)))]),
      );
}

class _PdPhoto extends StatelessWidget {
  final String url;
  final double w, h;
  final VoidCallback onTap;
  const _PdPhoto(this.url, this.w, this.h, {required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: w,
          height: h,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(16), border: url.isEmpty ? Border.all(color: const Color(0xFF9AA294), width: 1.5) : null),
          child: Stack(fit: StackFit.expand, children: [
            if (url.isNotEmpty) Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kMenuBord, width: 1.5)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.photo_camera_outlined, size: 13), const SizedBox(width: 4), Text(url.isEmpty ? 'Ajouter' : 'Photo', style: texte(11.5, w: FontWeight.w700))]),
              ),
            ),
          ]),
        ),
      );
}

class _PdMsg extends StatelessWidget {
  final String t;
  const _PdMsg(this.t);
  @override
  Widget build(BuildContext context) {
    final ok = RegExp(r'enregistr|ajout|créé|visible|retiré|suit tout seul', caseSensitive: false).hasMatch(t);
    return ok ? _Info(t) : Text(t, style: texte(14, c: _rouge, w: FontWeight.w700));
  }
}

class _PdPastille extends StatelessWidget {
  final Color c;
  final double t;
  const _PdPastille(this.c, this.t);
  @override
  Widget build(BuildContext context) => Container(width: t, height: t, decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: const Color(0xFFC9CFC4), width: 1.5)));
}

class _PdNeuf extends StatelessWidget {
  const _PdNeuf();
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('2027', style: texte(9.5, w: FontWeight.w800)));
}

class _PdUsage extends StatelessWidget {
  final String t;
  final bool on;
  const _PdUsage(this.t, this.on);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(color: on ? kD : Colors.white, border: Border.all(color: on ? const Color(0xFF79C043) : const Color(0xFFD8DDD3), width: 1.3), borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: texte(10.5, c: on ? kN : const Color(0xFFA3AA9E), w: FontWeight.w700).copyWith(decoration: on ? null : TextDecoration.lineThrough)),
      );
}

class _PdSousOnglet extends StatelessWidget {
  final String t;
  final bool on;
  final VoidCallback onTap;
  const _PdSousOnglet(this.t, {required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: on ? kV : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: const BorderSide(color: kBordBouton, width: 1.5)),
        child: InkWell(borderRadius: BorderRadius.circular(99), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7), child: Text(t, style: titre(13)))),
      );
}

// ——— Maquette 2.2-D (24/12/2026) : le papier d'une série de Supports com' se choisit au lieu de s'écrire
// papier · finition · grammage · pelliculage · options ; le nom vu par le client se compose tout seul (ex. « Couché mat 350 g »)
class _PapierChoix extends StatefulWidget {
  final String depart;
  final ValueChanged<String> change;
  const _PapierChoix(this.depart, this.change);
  @override
  State<_PapierChoix> createState() => _PapierChoixEtat();
}

class _PapierChoixEtat extends State<_PapierChoix> {
  static const _types = {'Couché': 'Couché', 'Offset (non couché)': 'Offset', 'Recyclé': 'Recyclé', 'Création / texturé': 'Création'};
  static const _fins = ['Mat', 'Demi-mat', 'Brillant', 'Satiné'];
  static const _grs = ['90 g', '115 g', '135 g', '170 g', '250 g', '300 g', '350 g', '400 g'];
  static const _pells = ['Aucun', 'Mat', 'Brillant', 'Soft touch'];
  static const _opts = ['Coins arrondis', 'Vernis sélectif'];
  String type = '', fin = '', gr = '', pell = 'Aucun';
  final opts = <String>{};
  bool typeAutre = false, grAutre = false, optAutre = false;
  final tA = TextEditingController(), gA = TextEditingController(), oA = TextEditingController(), prec = TextEditingController();

  @override
  void initState() {
    super.initState();
    final s = widget.depart.trim(), b = s.toLowerCase();
    if (s.isEmpty) {
      type = 'Couché';
    } else if (b.contains('couch') && !b.contains('non couch')) {
      type = 'Couché';
    } else if (b.contains('offset') || b.contains('non couch')) {
      type = 'Offset (non couché)';
    } else if (b.contains('recycl')) {
      type = 'Recyclé';
    } else if (b.contains('création') || b.contains('textur')) {
      type = 'Création / texturé';
    }
    if (type.isEmpty) {
      prec.text = s; // nom inconnu : gardé tel quel dans « Précision »
    } else if (s.isNotEmpty) {
      final sp = b.split('pellicul');
      final avant = sp.first;
      fin = avant.contains('demi-mat') || avant.contains('demi mat') ? 'Demi-mat' : avant.contains('satin') ? 'Satiné' : avant.contains('brillant') ? 'Brillant' : RegExp(r'\bmat\b').hasMatch(avant) ? 'Mat' : '';
      final g = RegExp(r'(\d{2,3})\s*g').firstMatch(b);
      if (g != null) {
        final v = '${g.group(1)} g';
        if (_grs.contains(v)) {
          gr = v;
        } else {
          grAutre = true;
          gA.text = g.group(1)!;
        }
      }
      if (sp.length > 1) pell = sp[1].contains('soft') ? 'Soft touch' : sp[1].contains('brillant') ? 'Brillant' : 'Mat';
      if (b.contains('coins arrondis')) opts.add('Coins arrondis');
      if (b.contains('vernis sélectif')) opts.add('Vernis sélectif');
    }
    widget.change(nom);
  }

  String get nom {
    final t = typeAutre ? tA.text.trim() : (_types[type] ?? '');
    final g = grAutre ? (gA.text.trim().isEmpty ? '' : '${gA.text.trim().replaceAll(RegExp(r'\s*g$'), '')} g') : gr;
    final base = [t, fin.toLowerCase(), g].where((x) => x.isNotEmpty).join(' ');
    return [
      base,
      if (pell != 'Aucun') 'pelliculage ${pell.toLowerCase()}',
      for (final o in _opts) if (opts.contains(o)) o.toLowerCase(),
      if (optAutre && oA.text.trim().isNotEmpty) oA.text.trim(),
      if (prec.text.trim().isNotEmpty) prec.text.trim(),
    ].where((x) => x.isNotEmpty).join(' · ');
  }

  void _maj(VoidCallback f) {
    setState(f);
    widget.change(nom);
  }

  Widget _pil(String t, bool on, VoidCallback tap, {bool plus = false}) => GestureDetector(
        onTap: tap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(color: on ? kV : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? kN : const Color(0xFFDFE4DB), width: 1.5)),
          child: Text(t, style: texte(13.5, c: on ? Colors.white : (plus ? kG : kN), w: FontWeight.w600)),
        ),
      );

  Widget _q(String t) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 7), child: Text(t, style: texte(12.5, c: kG, w: FontWeight.w700)));

  InputDecoration _d(String a) => InputDecoration(isDense: true, hintText: a, hintStyle: texte(14, c: kG), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)));

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _q('Papier'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in _types.keys) _pil(t, !typeAutre && type == t, () => _maj(() { typeAutre = false; type = t; })),
          _pil('+ autre', typeAutre, () => _maj(() => typeAutre = true), plus: true),
        ]),
        if (typeAutre) Padding(padding: const EdgeInsets.only(top: 6), child: TextField(controller: tA, onChanged: (_) => _maj(() {}), style: texte(14.5, w: FontWeight.w600), decoration: _d('Papier (ex. Kraft)'))),
        _q('Finition du papier'),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final f in _fins) _pil(f, fin == f, () => _maj(() => fin = fin == f ? '' : f))]),
        _q('Grammage'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final g in _grs) _pil(g, !grAutre && gr == g, () => _maj(() { grAutre = false; gr = gr == g ? '' : g; })),
          _pil('+ autre', grAutre, () => _maj(() => grAutre = true), plus: true),
        ]),
        if (grAutre) Padding(padding: const EdgeInsets.only(top: 6), child: TextField(controller: gA, keyboardType: TextInputType.number, onChanged: (_) => _maj(() {}), style: texte(14.5, w: FontWeight.w600), decoration: _d('Grammage en g (ex. 210)'))),
        _q('Pelliculage'),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final x in _pells) _pil(x, pell == x, () => _maj(() => pell = x))]),
        _q('Autres options'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final o in _opts) _pil(o, opts.contains(o), () => _maj(() => opts.contains(o) ? opts.remove(o) : opts.add(o))),
          _pil('+ ajouter', optAutre, () => _maj(() => optAutre = !optAutre), plus: true),
        ]),
        if (optAutre) Padding(padding: const EdgeInsets.only(top: 6), child: TextField(controller: oA, onChanged: (_) => _maj(() {}), style: texte(14.5, w: FontWeight.w600), decoration: _d('Autre option (ex. dorure or)'))),
        const SizedBox(height: 10),
        TextField(controller: prec, onChanged: (_) => _maj(() {}), style: texte(14.5, w: FontWeight.w600), decoration: _d('Précision (facultatif, ex. FSC)')),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(color: const Color(0xFFF4F6F2), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF79C043), width: 1.5)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ce que voit le client sur le site et l’appli :', style: texte(12.5, c: kG)),
            Text(nom.isEmpty ? '—' : nom, style: titre(15)),
          ]),
        ),
      ]);
}

/// 24/12/2026 : le fournisseur se choisit parmi ceux enregistrés (Fournisseurs), en boutons verts ; « + autre » pour en taper un nouveau
class _FournChoix extends StatefulWidget {
  final TextEditingController c;
  final ValueChanged<String>? change;
  const _FournChoix(this.c, {this.change});
  @override
  State<_FournChoix> createState() => _FournChoixEtat();
}

class _FournChoixEtat extends State<_FournChoix> {
  static List<String>? _cache;
  List<String> noms = _cache ?? [];
  bool autre = false;

  @override
  void initState() {
    super.initState();
    Api.get('/api/fournisseurs/admin').then((r) {
      final L = <String>[for (final f in (r.json is Map ? (r.json['fournisseurs'] as List? ?? []) : [])) if (f is Map && '${f['nom'] ?? ''}'.trim().isNotEmpty) '${f['nom']}'.trim()]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      _cache = L;
      if (mounted) setState(() { noms = L; autre = widget.c.text.trim().isNotEmpty && !L.any((n) => n.toLowerCase() == widget.c.text.trim().toLowerCase()); });
    });
  }

  void choisir(String v) {
    setState(() { widget.c.text = v; autre = false; });
    widget.change?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.c.text.trim().toLowerCase();
    Widget bouton(String t, bool on, VoidCallback f) => InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: on ? kV : Colors.white, border: Border.all(color: on ? kV : kBord, width: on ? 2 : 1.5), borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [if (on) ...[const Icon(Icons.check_rounded, size: 16, color: kN), const SizedBox(width: 5)], Text(t, style: titre(14))]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Fournisseur', style: texte(12.5, c: kG, w: FontWeight.w700)),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in noms) bouton(n, !autre && n.toLowerCase() == v, () => choisir(n)),
        bouton('+ autre', autre, () => setState(() { autre = true; widget.c.text = ''; widget.change?.call(''); })),
      ]),
      if (noms.isEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Aucun fournisseur enregistré pour l’instant (Administration › Fournisseurs).', style: texte(12, c: kG))),
      if (autre || noms.isEmpty) ...[
        const SizedBox(height: 8),
        TextField(controller: widget.c, autofocus: autre, onChanged: widget.change, style: texte(14.5, w: FontWeight.w600), decoration: InputDecoration(hintText: 'Nom du fournisseur', isDense: true, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
      ],
    ]);
  }
}
