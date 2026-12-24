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
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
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
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kV, width: 2)),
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

// ————————————————————————— Production › À valider (demandes des comptes : « Ma commande à nouveau »…)
class _LAValider extends StatefulWidget {
  const _LAValider();
  @override
  State<_LAValider> createState() => _LAValiderState();
}

class _LAValiderState extends State<_LAValider> {
  List D = [];
  bool charge = true;
  final com = TextEditingController();
  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    final r = await Api.get('/api/commandes-v2/demandes');
    if (mounted) setState(() { charge = false; D = _l(_m(r.json)['demandes']); });
  }

  Future<void> agir(Map d, String a) async {
    if (a != 'valider' && com.text.trim().isEmpty) return message(context, 'Écris un commentaire pour le client.');
    final r = await Api.post('/api/commandes-v2/demandes/${Uri.encodeComponent('${d['id']}')}/$a', {'commentaire': com.text.trim()});
    if (!mounted) return;
    message(context, r.ok ? (a == 'valider' ? 'Validée : la commande part en Production.' : a == 'refuser' ? 'Demande refusée.' : 'Correction demandée au client.') : r.erreur);
    if (r.ok) { com.clear(); charger(); }
  }

  @override
  Widget build(BuildContext context) {
    if (charge) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: kN)));
    const lib = {'a_valider': 'À valider', 'valide': 'Validée', 'refuse': 'Refusée', 'correction': 'Correction demandée'};
    final L = [...D.where((d) => _m(d)['etat'] == 'a_valider'), ...D.where((d) => _m(d)['etat'] != 'a_valider')];
    return _LCarte('Commandes à valider', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (L.isEmpty) _lCap('Aucune demande pour le moment.'),
      for (final d in L.map(_m))
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: d['etat'] == 'a_valider' ? kPale : Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('${d['client'] ?? ''} · ${d['origineRef'] ?? ''}', style: titre(14.5))),
              _lPill(lib['${d['etat']}'] ?? '${d['etat']}', vert: d['etat'] == 'a_valider'),
            ]),
            Text('${d['compte'] == 'pro' ? 'Compte pro' : 'Compte client'}${_v(d['passePar']) ? ' · par ${d['passePar']}' : ''} · le ${_jjmm(d['envoyeLe'])}${d['total'] != null ? ' · ${euros(d['total'] as num?)}' : ''}', style: texte(12.5, c: kG)),
            if (_v(d['commentaireClient'])) Padding(padding: const EdgeInsets.only(top: 6), child: Text('« ${d['commentaireClient']} »', style: texte(13, w: FontWeight.w600))),
            if (d['etat'] == 'a_valider') ...[
              const SizedBox(height: 8),
              TextField(controller: com, minLines: 1, maxLines: 3, style: texte(13.5), decoration: InputDecoration(isDense: true, hintText: 'Commentaire pour le client (obligatoire pour refuser ou corriger)', hintStyle: texte(13, c: kG2), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _BoutonB('Refuser', () => agir(d, 'refuser'), haut: 40),
                _BoutonB('Demander une correction', () => agir(d, 'correction'), haut: 40),
                _BoutonV('Valider · part en Production', () => agir(d, 'valider'), ic: Icons.check_rounded, haut: 40),
              ]),
            ],
          ]),
        ),
    ]));
  }
}

// ————————————————————————— Prise de commande › En live
class _LLive extends StatefulWidget {
  final bool large;
  const _LLive({required this.large});
  @override
  State<_LLive> createState() => _LLiveState();
}

class _LLiveState extends State<_LLive> {
  List D = [];
  Map? sel;
  List lignes = [];
  bool charge = true;
  final rep = TextEditingController(), nom = TextEditingController(), qte = TextEditingController(text: '1'), prix = TextEditingController(), mot = TextEditingController();
  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    final r = await Api.get('/api/live-atelier');
    if (!mounted) return;
    setState(() {
      charge = false;
      D = _l(_m(r.json)['demandes']);
      if (sel != null) sel = D.map(_m).where((x) => x['id'] == sel!['id']).firstOrNull;
    });
  }

  Future<void> ouvrir(Map d) async {
    setState(() { sel = d; lignes = [..._l(d['lignesAtelier'])]; mot.text = '${d['mot'] ?? ''}'; });
    await Api.post('/api/live-atelier/${d['id']}/ouvrir', {});
  }

  Future<void> post(String a, Map<String, dynamic> c, String ok) async {
    final r = await Api.post('/api/live-atelier/${sel!['id']}/$a', c);
    if (!mounted) return;
    message(context, r.ok ? ok : r.erreur);
    if (r.ok) { final d = _m(_m(r.json)['demande']); setState(() { if (d.isNotEmpty) sel = d; }); charger(); }
  }

  Widget _detail(Map d) => _LCarte('${d['prenom'] ?? 'Client'} · demande en live', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_v(d['message'])) Text('« ${d['message']} »', style: texte(14, w: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in _l(d['fichiers']).map(_m)) _BoutonB('${f['nom']}', () => Api.ouvrirPdf('/api/live-atelier/${d['id']}/fichier/${f['id']}', '${f['nom']}'), ic: Icons.insert_drive_file_outlined, haut: 36),
        ]),
        const SizedBox(height: 10),
        for (final m in _l(d['messages']).map(_m)) Text('${m['de'] == 'atelier' ? 'Toi' : d['prenom'] ?? 'Client'} : ${m['texte']}', style: texte(13, c: m['de'] == 'atelier' ? kVt : kN)),
        Row(children: [
          Expanded(child: TextField(controller: rep, style: texte(13.5), decoration: const InputDecoration(isDense: true, hintText: 'Répondre au client'))),
          IconButton(icon: const Icon(Icons.send_rounded), onPressed: () async { if (rep.text.trim().isEmpty) return; await post('message', {'texte': rep.text.trim()}, 'Message envoyé.'); rep.clear(); }),
        ]),
        const SizedBox(height: 14),
        Text('PRODUITS DU DEVIS', style: etiquette(10.5)),
        for (final (i, l) in lignes.indexed)
          Row(children: [
            Expanded(child: Text('${_m(l)['nom']} × ${_m(l)['qte']}', style: texte(13.5))),
            Text(euros(((_m(l)['prix'] as num?) ?? 0) * ((_m(l)['qte'] as num?) ?? 1)), style: titre(13.5)),
            IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () { setState(() => lignes.removeAt(i)); post('lignes', {'lignes': lignes}, 'Ligne retirée.'); }),
          ]),
        Row(children: [
          Expanded(flex: 4, child: TextField(controller: nom, style: texte(13.5), decoration: const InputDecoration(isDense: true, hintText: 'Produit'))),
          const SizedBox(width: 6),
          SizedBox(width: 50, child: TextField(controller: qte, style: texte(13.5), decoration: const InputDecoration(isDense: true, hintText: 'Qté'))),
          const SizedBox(width: 6),
          SizedBox(width: 80, child: TextField(controller: prix, style: texte(13.5), decoration: const InputDecoration(isDense: true, hintText: 'Prix TTC'))),
          IconButton(icon: const Icon(Icons.add_rounded), onPressed: () {
            if (nom.text.trim().isEmpty) return;
            setState(() => lignes.add({'nom': nom.text.trim(), 'qte': int.tryParse(qte.text.trim()) ?? 1, 'prix': double.tryParse(prix.text.trim().replaceAll(',', '.')) ?? 0}));
            nom.clear(); prix.clear(); qte.text = '1';
            post('lignes', {'lignes': lignes}, 'Ligne ajoutée : le client la voit en direct.');
          }),
        ]),
        const SizedBox(height: 8),
        TextField(controller: mot, style: texte(13.5), decoration: const InputDecoration(isDense: true, hintText: 'Petit mot pour le client (facultatif)')),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _BoutonB('Devis seulement', () => post('devis-seul', {'lignes': lignes, 'mot': mot.text.trim()}, 'Devis enregistré.'), haut: 42),
          _BoutonV('Envoyer devis + BAT au client', () => post('envoyer', {'lignes': lignes, 'mot': mot.text.trim()}, 'Devis et BAT envoyés au client.'), ic: Icons.send_rounded, haut: 42),
          _BoutonB('Archiver', () => post('archiver', {}, 'Demande archivée.'), haut: 42),
        ]),
      ]));

  @override
  Widget build(BuildContext context) {
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    final liste = _LCarte('Demandes en live', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (D.isEmpty) _lCap('Aucune demande en live.'),
      for (final d in D.map(_m))
        ListTile(
          contentPadding: EdgeInsets.zero,
          selected: sel?['id'] == d['id'],
          title: Text('${d['prenom'] ?? 'Client'}${d['clientEnLigne'] == true ? ' · en ligne' : ''}', style: titre(14.5)),
          subtitle: Text('${d['statut']} · ${_jjmm(d['creeLe'])}', style: texte(12, c: kG)),
          trailing: d['statut'] == 'nouvelle' ? _lPill('Nouvelle') : null,
          onTap: () => ouvrir(d),
        ),
    ]));
    final s = sel;
    return RefreshIndicator(
      onRefresh: charger,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.large && s != null)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 320, child: liste), const SizedBox(width: 18), Expanded(child: _detail(s))])
        else ...[liste, if (s != null) ...[const SizedBox(height: 16), _detail(s)]],
      ]),
    );
  }
}

// ————————————————————————— Produits › Variants : modifier ou ajouter une taille / une enveloppe (PUT /api/variants-v2/admin)
Future<void> _lVariant(BuildContext context, dynamic p, String liste, Map x) async {
  String mm(Object? v) => v == null ? '' : '$v'.replaceAll('.', ',');
  final nom = TextEditingController(text: '${x['nom'] ?? ''}'), l = TextEditingController(text: mm(x['largeur'])), h = TextEditingController(text: mm(x['hauteur'])), pa = TextEditingController(text: mm(x['pa'])), coul = TextEditingController(text: '${x['couleur'] ?? ''}');
  var actif = x['actif'] != false, section = '${x['section'] ?? 'voeux'}', suppr = false;
  final env = liste == 'enveloppes';
  final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, set) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(x.isEmpty ? (env ? 'Nouvelle enveloppe' : 'Nouvelle taille') : '${x['nom']}', style: titre(20)),
        content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(controller: nom, decoration: const InputDecoration(labelText: 'Nom')),
          if (!env) DropdownButton<String>(value: _pdSections.containsKey(section) ? section : _pdSections.keys.first, isExpanded: true, items: [for (final e in _pdSections.entries) DropdownMenuItem(value: e.key, child: Text(e.value))], onChanged: (v) => set(() => section = v!)),
          Row(children: [
            Expanded(child: TextField(controller: l, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Largeur (mm)'))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: h, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Hauteur (mm)'))),
          ]),
          TextField(controller: pa, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Prix d’achat HT (€)')),
          if (env) TextField(controller: coul, decoration: const InputDecoration(labelText: 'Couleur')),
          SwitchListTile(contentPadding: EdgeInsets.zero, activeTrackColor: kV, title: Text('Disponible', style: texte(14, w: FontWeight.w700)), value: actif, onChanged: (v) => set(() => actif = v)),
          if (x.isNotEmpty) TextButton.icon(onPressed: () { suppr = true; Navigator.pop(d, true); }, icon: const Icon(Icons.delete_outline, color: _rouge), label: Text('Supprimer', style: texte(14, c: _rouge, w: FontWeight.w700))),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), onPressed: () => Navigator.pop(d, true), child: Text('Enregistrer', style: titre(14)))],
      )));
  if (ok != true) return;
  num? n(TextEditingController c) => num.tryParse(c.text.trim().replaceAll(',', '.'));
  final nv = {...x, 'nom': nom.text.trim(), 'largeur': n(l), 'hauteur': n(h), 'pa': n(pa), 'actif': actif, if (!env) 'section': section, if (env) 'couleur': coul.text.trim()};
  final L = [for (final y in _l(p.vr[liste])) if (!identical(y, x)) y else if (!suppr) nv, if (x.isEmpty) nv];
  final corps = <String, dynamic>{...Map<String, dynamic>.from(p.vr as Map), liste: L};
  final r = await Api.put('/api/variants-v2/admin', corps);
  if (r.ok) {
    p.vr = r.json is Map && (r.json as Map).containsKey(liste) ? r.json as Map : {...p.vr as Map, liste: L};
    p.maj();
  }
  if (context.mounted) message(context, r.ok ? 'Enregistré : le site et l’appli suivent.' : r.erreur);
}

// ————————————————————————— Production › Suivi de livraison : le parcours du colis en temps réel (sans aller sur Sendcloud)
class _LSuiviColis extends StatefulWidget {
  final String cle;
  final Map colis;
  final VoidCallback? apresLivre;
  const _LSuiviColis(this.cle, this.colis, {this.apresLivre});
  @override
  State<_LSuiviColis> createState() => _LSuiviColisState();
}

class _LSuiviColisState extends State<_LSuiviColis> {
  late Map co = widget.colis;
  bool encours = false;
  Timer? t;
  @override
  void initState() {
    super.initState();
    actualiser();
    // Tant que l'écran est ouvert : nouvelle vérification toutes les 2 minutes
    t = Timer.periodic(const Duration(minutes: 2), (_) => actualiser());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> actualiser() async {
    if (encours) return;
    setState(() => encours = true);
    final r = await Api.post('/caisse/api/production-suivi/${Uri.encodeComponent(widget.cle)}/suivre', {});
    if (!mounted) return;
    setState(() {
      encours = false;
      if (r.ok && _m(r.json)['colis'] is Map) co = _m(_m(r.json)['colis']);
    });
    if (r.ok && _m(r.json)['livre'] == true) widget.apresLivre?.call();
  }

  @override
  Widget build(BuildContext context) {
    final ev = [for (final e in _l(co['evenements'])) _m(e)];
    final hi = [for (final e in _l(co['historique'])) _m(e)];
    final etapes = ev.isNotEmpty
        ? [for (final e in ev.reversed) (e['lib'], [e['date'], e['heure']].where(_v).join(' à '), '${e['lieu'] ?? ''}')]
        : [for (final e in hi.reversed) (e['statut'], '${_jjmm(e['le'])} à ${'${e['le']}'.length >= 16 ? DateTime.tryParse('${e['le']}')?.toLocal().toString().substring(11, 16) ?? '' : ''}', '')];
    final verif = DateTime.tryParse('${co['verifieLe'] ?? ''}')?.toLocal();
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const TraitVert(h: 18),
          const SizedBox(width: 8),
          Expanded(child: Text('Où en est le colis', style: titre(16))),
          if (encours) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kN)) else _lPill('En direct'),
        ]),
        const SizedBox(height: 4),
        _lCap(verif == null ? 'Vérification chez le transporteur…' : 'Vérifié à ${verif.hour.toString().padLeft(2, '0')}:${verif.minute.toString().padLeft(2, '0')} · mis à jour toutes les 2 minutes tant que cet écran est ouvert'),
        const SizedBox(height: 10),
        if (etapes.isEmpty) _lCap(_v(co['statutTransporteur']) ? '${co['statutTransporteur']}' : 'Pas encore d’étape chez le transporteur.'),
        for (final (i, e) in etapes.indexed)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: 22,
                child: Column(children: [
                  Container(width: 14, height: 14, margin: const EdgeInsets.only(top: 3), decoration: BoxDecoration(color: i == 0 ? kV : Colors.white, shape: BoxShape.circle, border: Border.all(color: kMenuBord, width: 1.5))),
                  if (i < etapes.length - 1) Expanded(child: Container(width: 2, color: kBord)),
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e.$1}', style: titre(i == 0 ? 14.5 : 13.5, c: i == 0 ? kN : kG)),
                    Text([e.$2, e.$3].where((x) => x.trim().isNotEmpty).join(' · '), style: texte(12, c: kG, w: FontWeight.w600)),
                  ]),
                ),
              ),
            ]),
          ),
        Align(alignment: Alignment.centerLeft, child: _BoutonB(encours ? 'Vérification…' : 'Actualiser maintenant', () { if (!encours) actualiser(); }, ic: Icons.refresh_rounded, haut: 38)),
      ]),
    );
  }
}
