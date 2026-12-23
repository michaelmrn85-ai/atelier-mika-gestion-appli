part of 'prisecommande.dart';

/// Maquette 2.0-L validée le 23/12/2026 : tout ce qui s'ouvrait encore dans la Gestion web se fait ici.
/// Ce fichier : la carte commune aux écrans 2.0-L et Produits › Cartouches et toners.

/// Carte 2.0-L : bord noir, ombre verte, titre avec la barre verte penchée
class _LCarte extends StatelessWidget {
  final String t;
  final Widget child;
  const _LCarte(this.t, this.child);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: kV, offset: Offset(5, 5))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const TraitVert(h: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(t, style: titre(16.5))),
          ]),
          const SizedBox(height: 12),
          child,
        ]),
      );
}

Widget _lCap(String t) => Text(t, style: texte(12.5, c: kG, w: FontWeight.w500).copyWith(height: 1.4));

Widget _lPill(String t, {bool vert = true}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: vert ? kPale : const Color(0xFFF1F3EE), borderRadius: BorderRadius.circular(99)),
      child: Text(t, style: texte(12, c: vert ? kVt : kG, w: FontWeight.w800)),
    );

// ————————————————————————————————————————— 1. Produits › Cartouches et toners
class _LCartouches extends StatefulWidget {
  final bool large;
  const _LCartouches({required this.large});
  @override
  State<_LCartouches> createState() => _LCartouchesState();
}

class _LCartouchesState extends State<_LCartouches> {
  Map actuel = {};
  List tranches = [];
  List gammes = [];
  final Map<String, List<TextEditingController>> co = {};
  final texteFam = TextEditingController();
  String texteInit = '';
  Map? apercu;
  String nomFic = '';
  bool charge = true, occupe = false;
  String msg = '', err = '';

  @override
  void initState() {
    super.initState();
    charger();
  }

  @override
  void dispose() {
    for (final l in co.values) {
      for (final c in l) {
        c.dispose();
      }
    }
    texteFam.dispose();
    super.dispose();
  }

  String _n(Object? x) {
    final v = x is num ? x.toDouble() : double.tryParse('$x') ?? 0;
    return (v == v.roundToDouble() ? v.toStringAsFixed(1) : v.toStringAsFixed(v * 100 == (v * 100).roundToDouble() ? 2 : 3)).replaceAll('.', ',');
  }

  Future<void> charger() async {
    final r = await Future.wait([Api.get('/caisse/api/tarif-cartouches'), Api.get('/caisse/api/tarif-cartouches/coefs'), Api.get('/api/cartouches/v2/resume')]);
    if (!mounted) return;
    setState(() {
      charge = false;
      actuel = _m(_m(r[0].json)['actuel']);
      final c = _m(r[1].json);
      tranches = _l(c['tranches']);
      gammes = _l(c['gammes']);
      for (final g in gammes) {
        final k = '${_m(g)['k']}';
        co[k] = [for (final x in _l(_m(g)['t'])) TextEditingController(text: _n(x))];
      }
      texteInit = '${_m(r[2].json)['texte'] ?? ''}';
      texteFam.text = texteInit;
      if (!r[1].ok) err = 'Coefficients : ${r[1].erreur}';
    });
  }

  bool get coefsModifies => gammes.any((g) {
        final k = '${_m(g)['k']}', t = _l(_m(g)['t']);
        return [for (var i = 0; i < t.length; i++) co[k]![i].text.trim() != _n(t[i])].contains(true);
      });

  Future<void> enregCoefs() async {
    setState(() { occupe = true; err = ''; msg = ''; });
    final r = await Api.put('/caisse/api/tarif-cartouches/coefs', {
      'coefs': {for (final g in gammes) '${_m(g)['k']}': [for (final c in co['${_m(g)['k']}']!) c.text.trim()]},
    });
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok) {
        gammes = _l(_m(r.json)['gammes']);
        for (final g in gammes) {
          final t = _l(_m(g)['t']);
          for (var i = 0; i < t.length; i++) {
            co['${_m(g)['k']}']![i].text = _n(t[i]);
          }
        }
        msg = 'Coefficients enregistrés : les prix du site et de l’appli sont recalculés.';
      } else {
        err = r.erreur;
      }
    });
  }

  Future<void> choisirFichier() async {
    final f = (await FilePicker.platform.pickFiles(withData: true, type: FileType.custom, allowedExtensions: ['xlsx', 'xls']))?.files.firstOrNull;
    if (f == null || f.bytes == null) return;
    setState(() { occupe = true; err = ''; msg = ''; apercu = null; nomFic = f.name; });
    final r = await Api.envoyerBrut('/caisse/api/tarif-cartouches/apercu?nom=${Uri.encodeComponent(f.name)}', f.bytes!, 'application/octet-stream');
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok) {
        apercu = _m(r.json);
      } else {
        err = r.erreur;
      }
    });
  }

  Future<void> appliquer() async {
    setState(() { occupe = true; err = ''; });
    final r = await Api.post('/caisse/api/tarif-cartouches/appliquer', {});
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok) {
        apercu = null;
        msg = 'Nouveau tarif appliqué : les prix partent sur le site et l’appli.';
      } else {
        err = r.erreur;
      }
    });
    if (r.ok) charger();
  }

  Future<void> enregTexte() async {
    setState(() { occupe = true; err = ''; msg = ''; });
    final r = await Api.put('/api/produits-v2/admin/visuels', {'type': 'famille', 'cle': 'cartouches', 'texte': texteFam.text.trim()});
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok) {
        texteInit = texteFam.text.trim();
        msg = 'Texte de la famille enregistré.';
      } else {
        err = r.erreur;
      }
    });
  }

  // ——— Tarif en service
  Widget _tarif() {
    final large = widget.large;
    final maj = '${actuel['maj'] ?? ''}', fic = '${actuel['fichier'] ?? ''}';
    Widget champ(TextEditingController c) => SizedBox(
          width: large ? 62 : 56,
          child: TextField(
            controller: c,
            onChanged: (_) => setState(() {}),
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: titre(14),
            decoration: InputDecoration(
              isDense: true,
              prefixText: '×',
              prefixStyle: texte(12, c: kG, w: FontWeight.w700),
              contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kN, width: 2)),
            ),
          ),
        );
    return _LCarte(
      'Tarif ProLaser en service',
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Info(actuel.isEmpty
            ? 'Aucun tarif importé pour le moment.'
            : 'Tarif appliqué : ${fic.isEmpty ? 'fichier ProLaser importé' : fic}${maj.isEmpty ? '' : ' le ${_jjmm(maj)}'} · ${actuel['total'] ?? 0} références · l’ancien est gardé par le serveur'),
        const SizedBox(height: 12),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              color: kN,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(children: [
                Expanded(child: Text('Gamme', style: texte(12, c: Colors.white, w: FontWeight.w800))),
                if (large)
                  for (final t in tranches) SizedBox(width: 70, child: Text('$t', textAlign: TextAlign.center, style: texte(10.5, c: Colors.white, w: FontWeight.w700)))
                else
                  Text('Coefficients', style: texte(12, c: Colors.white, w: FontWeight.w800)),
                if (large) SizedBox(width: 104, child: Text('En vente', textAlign: TextAlign.right, style: texte(12, c: Colors.white, w: FontWeight.w800))),
              ]),
            ),
            for (final (i, g) in gammes.indexed)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(color: i == 0 ? kPale : null, border: i == 0 ? null : const Border(top: BorderSide(color: kT))),
                child: large
                    ? Row(children: [
                        Expanded(child: Text('${_m(g)['nom']}', style: titre(14))),
                        for (final c in co['${_m(g)['k']}'] ?? <TextEditingController>[]) SizedBox(width: 70, child: Center(child: champ(c))),
                        SizedBox(width: 104, child: Align(alignment: Alignment.centerRight, child: _lPill('site + appli'))),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_m(g)['nom']}', style: titre(14)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final (j, c) in (co['${_m(g)['k']}'] ?? <TextEditingController>[]).indexed)
                            Column(mainAxisSize: MainAxisSize.min, children: [champ(c), Text(j < tranches.length ? '${tranches[j]}' : '', style: texte(9.5, c: kG, w: FontWeight.w600))]),
                        ]),
                      ]),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        _lCap('Coefficient sur le prix d’achat HT (éco-participation comprise), selon la tranche du prix d’achat, puis TVA et arrondi au prochain prix en ,90 €. Remise pro et garde-fou origine comme aujourd’hui.'),
        if (coefsModifies) ...[
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: _BoutonV('Enregistrer les coefficients', occupe ? null : enregCoefs, ic: Icons.check_rounded, haut: 44, occupe: occupe)),
        ],
      ]),
    );
  }

  // ——— Nouveau tarif
  Widget _nouveau() {
    final a = apercu;
    final nv = _m(a?['nouveau']), av = _m(a?['actuel']);
    final ecart = _l(a?['ecartees']).length;
    return _LCarte(
      'Nouveau tarif ProLaser',
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CadrePointille(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: occupe ? null : choisirFichier,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(children: [
                const Icon(Icons.upload_rounded, size: 26, color: kN),
                const SizedBox(height: 6),
                Text(nomFic.isEmpty ? 'Importer le nouveau tarif (.xlsx)' : nomFic, textAlign: TextAlign.center, style: titre(15)),
                const SizedBox(height: 4),
                _lCap('Choisis le fichier Excel envoyé par ProLaser. Rien ne change avant « Appliquer ».'),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFF4F6F1), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Aperçu avant d’appliquer', style: titre(14)),
            const SizedBox(height: 4),
            if (a == null)
              _lCap('produits ajoutés, retirés, prix qui montent ou baissent, par gamme')
            else ...[
              _lCap('${nv['total'] ?? 0} références dans le nouveau fichier${av.isEmpty ? '' : ' (aujourd’hui : ${av['total'] ?? 0})'}${ecart > 0 ? ' · $ecart ligne${ecart > 1 ? 's' : ''} écartée${ecart > 1 ? 's' : ''}' : ''}.'),
              const SizedBox(height: 8),
              for (final x in _l(a['exemples']).take(6))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    Expanded(child: Text('${_m(x)['gamme'] ?? ''} · ${_m(x)['marque'] ?? ''} · ${_m(x)['ref'] ?? ''}', style: texte(12.5, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Text('achat ${euros(_m(x)['paHT'])} HT → ', style: texte(12, c: kG)),
                    Text(euros(_m(x)['prix']), style: titre(13)),
                  ]),
                ),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        Align(alignment: Alignment.centerLeft, child: _BoutonV('Appliquer ce tarif', a == null || occupe ? null : appliquer, ic: Icons.check_rounded, haut: 44, occupe: occupe)),
      ]),
    );
  }

  Widget _texte() => _LCarte(
        'Texte de la famille (site)',
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: texteFam,
            onChanged: (_) => setState(() {}),
            minLines: 2,
            maxLines: 5,
            style: texte(14),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Cartouches et toners compatibles, remanufacturés et d’origine…',
              hintStyle: texte(13.5, c: kG2),
              filled: true,
              fillColor: const Color(0xFFF4F6F1),
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          if (texteFam.text.trim() != texteInit) ...[
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: _BoutonV('Enregistrer le texte', occupe ? null : enregTexte, ic: Icons.check_rounded, haut: 42, occupe: occupe)),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (charge) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: kN)));
    final bandeau = [
      if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(err, style: texte(13.5, c: _rouge, w: FontWeight.w700))),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: _Info(msg)),
    ];
    if (!widget.large) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...bandeau, _tarif(), const SizedBox(height: 16), _nouveau(), const SizedBox(height: 16), _texte()]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ...bandeau,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 6, child: _tarif()),
        const SizedBox(width: 18),
        Expanded(flex: 4, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_nouveau(), const SizedBox(height: 18), _texte()])),
      ]),
      const SizedBox(height: 12),
      _lCap('Les prix partent tout seuls sur le site et l’appli dès que le tarif est appliqué.'),
    ]);
  }
}
