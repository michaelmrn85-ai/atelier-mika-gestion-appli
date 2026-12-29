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
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kN, width: 2)),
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
/// Maquette 3.5 (28/12/2026) : « En live ». Chromebook : demandes à gauche, devis au centre, conversation à droite toujours visible.
/// Téléphone : la demande choisie s'ouvre avec deux onglets, Conversation et Devis.
/// Lignes : produit du catalogue (réf, prix TTC et PA HT remplis tout seuls) ou ligne libre (réf LIB0001…), PA HT à l'unité ou pour le lot.
class _LLive extends StatefulWidget {
  final bool large;
  const _LLive({required this.large});
  @override
  State<_LLive> createState() => _LLiveState();
}

class _LLiveState extends State<_LLive> {
  List D = [], V = [];   // V : 3.6 demandes « à vérifier » (robots probables)
  Map robots = {};
  Map? sel;
  List<Map<String, dynamic>> lignes = [];
  List<Map> prods = [];
  bool charge = true, occupe = false, voirListe = true;
  int onglet = 0;   // téléphone : 0 conversation, 1 devis
  String pq = '';
  Timer? tic, attente;
  final rep = TextEditingController(), mot = TextEditingController(), cherche = TextEditingController();
  final defil = ScrollController();

  @override
  void initState() {
    super.initState();
    charger();
    Api.get('/api/produits-v2/admin').then((r) {
      if (!mounted) return;
      setState(() => prods = [for (final p in _l(_m(r.json)['produits']).map(_m)) if (p['actif'] != false && p['retire'] != true && ((p['ttc'] as num?) ?? 0) > 0) p]);
    });
    tic = Timer.periodic(const Duration(seconds: 4), (_) => charger());
  }

  @override
  void dispose() {
    tic?.cancel();
    attente?.cancel();
    super.dispose();
  }

  Future<void> charger() async {
    final r = await Api.get('/api/live-atelier');
    if (!mounted || !r.ok) return;
    setState(() {
      charge = false;
      D = _l(_m(r.json)['demandes']);
      V = _l(_m(r.json)['averifier']);
      robots = _m(_m(r.json)['robots']);
      if (sel != null) sel = [...D, ...V].map(_m).where((x) => x['id'] == sel!['id']).firstOrNull ?? sel;
      if (sel == null && widget.large && D.isNotEmpty) _choisir(_m(D.firstWhere((d) => ['nouvelle', 'prepare', 'modif'].contains(_m(d)['statut']), orElse: () => D.first)));
    });
  }

  void _choisir(Map d) {
    sel = d;
    voirListe = false;
    lignes = [for (final l in _l(d['lignesAtelier']).map(_m)) Map<String, dynamic>.from(l)];
    mot.text = '${d['mot'] ?? ''}';
    pq = '';
    cherche.clear();
    if (d['statut'] != 'averifier') Api.post('/api/live-atelier/${d['id']}/ouvrir', {});
  }

  Future<void> verifie(bool vrai) async {
    final d = sel;
    if (d == null || occupe) return;
    if (!vrai && !await jConfirmer(context, 'Bloquer comme robot ?', 'La demande de « ${d['prenom']} » est supprimée avec ses fichiers, et cet expéditeur ne peut plus rien envoyer.', oui: 'Bloquer')) return;
    setState(() => occupe = true);
    final r = await Api.post('/api/live-atelier/${d['id']}/${vrai ? 'vrai' : 'robot'}', {});
    if (!mounted) return;
    setState(() => occupe = false);
    message(context, r.ok ? (vrai ? 'Demande remise dans la liste : le client est prévenu.' : 'Robot bloqué.') : r.erreur);
    if (r.ok) {
      final x = _m(_m(r.json)['demande']);
      setState(() {
        V = [for (final y in V) if (_m(y)['id'] != d['id']) y];
        if (vrai && x.isNotEmpty) {
          D = [x, ...D];
          _choisir(x);
        } else {
          sel = null;
          voirListe = true;
        }
      });
      charger();
    }
  }

  Widget _verifier(Map d) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('reçue à ${_h(d['creeLe'])} · ${d['canal'] == 'appli' ? 'appli' : 'site'} · ${_v(d['compteId']) ? 'compte client' : 'pas de compte'} · contact : ${d['contact'] ?? '—'}', style: texte(12.5, c: kG)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in _l(d['raisons']))
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFFFF1DC), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0xFFFF8A1F), width: 1.5)), child: Text('$r', style: texte(12, c: const Color(0xFF9A5B00), w: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        Container(padding: const EdgeInsets.fromLTRB(14, 12, 14, 12), decoration: BoxDecoration(color: const Color(0xFFF7F9F4), borderRadius: BorderRadius.circular(12)), child: Text(_v(d['message']) ? '${d['message']}' : '(pas de message)', style: texte(14).copyWith(height: 1.5))),
        for (final f in _l(d['fichiers']).map(_m))
          Padding(padding: const EdgeInsets.only(top: 8), child: Align(alignment: Alignment.centerLeft, child: _BoutonB('${f['nom']}', () => Api.ouvrirPdf('/api/live-atelier/${d['id']}/fichier/${f['id']}', '${f['nom']}'), ic: Icons.insert_drive_file_outlined, haut: 36))),
        const SizedBox(height: 10),
        const _Info('Pas de sonnerie ni de notification pour cette demande. Rien n’a été envoyé au contact.', jaune: true),
        const SizedBox(height: 14),
        Wrap(spacing: 12, runSpacing: 10, children: [
          BoutonM('C’est un vrai client', () => verifie(true), ic: Icons.check_rounded, haut: 46, occupe: occupe),
          BoutonM('Robot : bloquer', () => verifie(false), ic: Icons.shield_outlined, rouge: true, haut: 46),
        ]),
        const SizedBox(height: 8),
        _lCap('« C’est un vrai client » : la demande passe dans la liste normale, le client reçoit le mail « Votre demande est bien arrivée ». « Robot : bloquer » : supprimée avec ses fichiers, l’expéditeur ne peut plus rien envoyer.'),
      ]);

  num _n(Object? v) => v is num ? v : num.tryParse('$v'.replaceAll(RegExp(r'[^\d,.-]'), '').replaceAll(',', '.')) ?? 0;
  double get total => lignes.fold(0.0, (s, l) => s + _n(l['prix']) * _n(l['qte']));
  double get paTot => lignes.fold(0.0, (s, l) => s + _n(l['paTtc']) * _n(l['qte']));
  String paAff(Map l) => _n(l['paTtc']) > 0 ? (l['paLot'] == true ? _n(l['paTtc']) * _n(l['qte']) : _n(l['paTtc'])).toStringAsFixed(2).replaceAll('.', ',') : '';

  // Les lignes partent 600 ms après la dernière frappe : le client les voit en direct
  void sauver() {
    attente?.cancel();
    final id = sel?['id'];
    attente = Timer(const Duration(milliseconds: 600), () {
      if (id == null) return;
      Api.post('/api/live-atelier/$id/lignes', {'lignes': [for (final l in lignes) if ('${l['nom'] ?? ''}'.trim().isNotEmpty) l], 'mot': mot.text.trim()});
    });
  }

  void ajouterProduit(Map p) {
    final promo = _m(p['promo']), pr = _n(promo['ttc']) > 0 && _n(promo['ttc']) < _n(p['ttc']) ? _n(promo['ttc']) : _n(p['ttc']);
    setState(() {
      lignes.add({'id': 'l${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', 'ref': '${p['ref'] ?? ''}', 'nom': '${p['produit'] ?? p['nom'] ?? ''}${_v(p['format']) ? ' · ${p['format']}' : ''}', 'detail': '', 'type': p['famille'] == 'support' || p['famille'] == 'ephemere' ? 'support' : p['famille'] == 'creation' ? 'creation' : 'impression', 'qte': 1, 'prix': pr, 'paTtc': _n(p['pa']), 'paLot': false});
      pq = '';
      cherche.clear();
    });
    sauver();
  }

  void ligneLibre() {
    final n = lignes.fold<int>(0, (m, x) { final k = RegExp(r'^LIB(\d+)$').firstMatch('${x['ref'] ?? ''}'); return k == null ? m : math.max(m, int.parse(k.group(1)!)); }) + 1;
    setState(() {
      lignes.add({'id': 'l${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', 'ref': 'LIB${'$n'.padLeft(4, '0')}', 'nom': pq.trim(), 'detail': '', 'type': 'impression', 'qte': 1, 'prix': 0, 'paTtc': 0, 'paLot': false, 'libre': true});
      pq = '';
      cherche.clear();
    });
    sauver();
    if (!widget.large) _editer(lignes.length - 1);
  }

  void changer(int i, String k, String v) {
    final l = lignes[i];
    if (k == 'pa') {
      final x = _n(v);
      l['paTtc'] = ((l['paLot'] == true ? x / math.max(1, _n(l['qte'])) : x) * 10000).round() / 10000;
    } else if (k == 'qte') {
      final q = math.max(1, _n(v).round());
      if (l['paLot'] == true) l['paTtc'] = (_n(l['paTtc']) * _n(l['qte']) / q * 10000).round() / 10000;
      l['qte'] = q;
    } else if (k == 'prix') {
      l['prix'] = (_n(v) * 100).round() / 100;
    } else if (k == 'ref') {
      l['ref'] = v.toUpperCase();
    } else {
      l['nom'] = v;
      l['detail'] = '';
    }
    setState(() {});
    sauver();
  }

  void lot(int i, bool v) {
    final l = lignes[i];
    if ((l['paLot'] == true) == v) return;
    setState(() {
      l['paLot'] = v;
      l['paTtc'] = 0;
    });
    sauver();
  }

  Future<void> action(String a, String ok, {String? question}) async {
    final d = sel;
    if (d == null || occupe) return;
    if (question != null && !await jConfirmer(context, a == 'envoyer' ? 'Envoyer au client ?' : 'Devis seulement ?', question, oui: a == 'envoyer' ? 'Envoyer' : 'Enregistrer')) return;
    attente?.cancel();
    setState(() => occupe = true);
    final r = await Api.post('/api/live-atelier/${d['id']}/$a', a == 'archiver' ? {} : {'lignes': [for (final l in lignes) if ('${l['nom'] ?? ''}'.trim().isNotEmpty) l], 'mot': mot.text.trim()});
    if (!mounted) return;
    setState(() => occupe = false);
    message(context, r.ok ? ok : r.erreur);
    if (r.ok) {
      final x = _m(_m(r.json)['demande']);
      setState(() {
        if (a == 'archiver') {
          sel = null;
          voirListe = true;
        } else if (x.isNotEmpty) {
          sel = x;
        }
      });
      charger();
    }
  }

  Future<void> ecrire() async {
    final t = rep.text.trim(), d = sel;
    if (t.isEmpty || d == null) return;
    rep.clear();
    final r = await Api.post('/api/live-atelier/${d['id']}/message', {'texte': t});
    if (!mounted) return;
    if (!r.ok) message(context, r.erreur);
    final x = _m(_m(r.json)['demande']);
    if (x.isNotEmpty) setState(() => sel = x);
  }

  // ——— statut d'une demande
  (String, Color, Color) _st(Map d) => switch ('${d['statut']}') {
        'valide' => ('Validé', const Color(0xFFEEF1EA), kG),
        'devis' => ('Devis envoyé', kV, kN),
        'modif' => ('Modification', const Color(0xFFFFF1DC), const Color(0xFF9A5B00)),
        'archivee' => ('Archivée', const Color(0xFFEEF1EA), kG),
        'nouvelle' => ('Nouvelle', const Color(0xFFFFF1DC), const Color(0xFF9A5B00)),
        _ => ('À chiffrer', const Color(0xFFFFF1DC), const Color(0xFF9A5B00)),
      };
  Widget _pill(Map d) {
    final s = _st(d);
    return Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: s.$2, borderRadius: BorderRadius.circular(99), border: Border.all(color: s.$3 == kG ? kBord : s.$3, width: 1.5)), child: Text(s.$1, style: texte(11, c: s.$3, w: FontWeight.w800)));
  }

  Widget _carte(String t, Widget child, {EdgeInsets pad = const EdgeInsets.fromLTRB(16, 14, 16, 16)}) => Container(
        padding: pad,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [const TraitVert(h: 17), const SizedBox(width: 8), Expanded(child: Text(t, style: titre(16), maxLines: 1, overflow: TextOverflow.ellipsis))]),
          const SizedBox(height: 12),
          child,
        ]),
      );

  Widget _liste() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (D.isEmpty) _lCap('Aucune demande pour l’instant. Elles arrivent ici, avec une sonnerie, dès qu’un client envoie sa demande depuis le site ou l’appli.'),
        for (final d in D.map(_m))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _choisir(d)),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: sel?['id'] == d['id'] ? kN : kBord, width: sel?['id'] == d['id'] ? 2 : 1.5), boxShadow: sel?['id'] == d['id'] ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Expanded(child: Text('${d['prenom'] ?? 'Client'}', style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)), _pill(d)]),
                  const SizedBox(height: 2),
                  Text('${_v(d['message']) ? '« ${'${d['message']}'.length > 40 ? '${'${d['message']}'.substring(0, 40)}…' : d['message']} » · ' : ''}${_jjmm(d['creeLe'])}${d['clientEnLigne'] == true ? ' · en ligne' : ''}', style: texte(12.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (_l(d['fichiers']).isNotEmpty) Text('${_l(d['fichiers']).length} fichier${_l(d['fichiers']).length > 1 ? 's' : ''}', style: texte(12.5, c: kG)),
                ]),
              ),
            ),
          ),
        if (V.isNotEmpty) ...[
          Padding(padding: const EdgeInsets.fromLTRB(0, 10, 0, 8), child: Text('À VÉRIFIER · ${V.length}', style: etiquette(10.5))),
          for (final d in V.map(_m))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _choisir(d)),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(color: const Color(0xFFFFFAF2), borderRadius: BorderRadius.circular(14), border: Border.all(color: sel?['id'] == d['id'] ? kN : const Color(0xFFFF8A1F), width: 2), boxShadow: sel?['id'] == d['id'] ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text('${d['prenom'] ?? '?'}', style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFFFF1DC), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0xFF9A5B00), width: 1.5)), child: Text('À vérifier', style: texte(11, c: const Color(0xFF9A5B00), w: FontWeight.w800)))]),
                    const SizedBox(height: 2),
                    Text('${_l(d['raisons']).take(2).join(' · ')} · ${_h(d['creeLe'])}', style: texte(12.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ]),
                ),
              ),
            ),
        ],
        if (((robots['semaine'] as num?) ?? 0) > 0)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF7BC94A), width: 1.5)),
            child: Text('🛡 Robots arrêtés cette semaine : ${robots['semaine']}\n(champ piège ${robots['champ'] ?? 0} · trop rapides ${robots['rapide'] ?? 0} · trop de demandes ${robots['trop'] ?? 0})', style: texte(12.5, c: const Color(0xFF1D5A00))),
          ),
      ]);

  // ——— conversation : message de départ et fichiers du client, puis les échanges
  Widget _bulle(String texte_, bool moi, String bas, {List<Widget> extra = const []}) => Align(
        alignment: moi ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 320),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
          decoration: BoxDecoration(
            color: moi ? kV : Colors.white,
            border: Border.all(color: moi ? kN : kBord, width: 1.5),
            borderRadius: BorderRadius.only(topLeft: const Radius.circular(14), topRight: const Radius.circular(14), bottomLeft: Radius.circular(moi ? 14 : 4), bottomRight: Radius.circular(moi ? 4 : 14)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (texte_.isNotEmpty) Text(texte_, style: texte(13.5).copyWith(height: 1.4)),
            ...extra,
            const SizedBox(height: 3),
            Text(bas, style: texte(11, c: moi ? kN : kG)),
          ]),
        ),
      );

  String _h(Object? iso) {
    final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
    return d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  Widget _conversation(Map d, {required bool plein}) {
    final fics = _l(d['fichiers']).map(_m).where((f) => f['bat'] != true).toList();
    final fil = ListView(controller: defil, reverse: true, padding: const EdgeInsets.all(12), children: [
      for (final m in _l(d['messages']).map(_m).toList().reversed) _bulle('${m['texte'] ?? ''}', m['de'] == 'atelier', '${m['de'] == 'atelier' ? 'Toi' : d['prenom'] ?? 'Client'} · ${_h(m['le'])}'),
      if (_v(d['message']) || fics.isNotEmpty)
        _bulle('${d['message'] ?? ''}', false, '${d['prenom'] ?? 'Client'} · ${_h(d['creeLe'])}', extra: [
          for (final f in fics)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: InkWell(
                onTap: () => Api.ouvrirPdf('/api/live-atelier/${d['id']}/fichier/${f['id']}', '${f['nom']}'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kN, width: 1.5)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.insert_drive_file_outlined, size: 16), const SizedBox(width: 6), Flexible(child: Text('${f['nom']}', style: texte(12.5, w: FontWeight.w700), overflow: TextOverflow.ellipsis))]),
                ),
              ),
            ),
        ]),
    ]);
    final saisie = Row(children: [
      Expanded(child: TextField(controller: rep, style: texte(14), textInputAction: TextInputAction.send, onSubmitted: (_) => ecrire(), decoration: const InputDecoration(isDense: true, hintText: 'Répondre au client…'))),
      const SizedBox(width: 8),
      BoutonM(widget.large ? 'Envoyer' : '', ecrire, vert: true, haut: 44, ic: widget.large ? null : Icons.send_rounded),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: Container(decoration: BoxDecoration(color: const Color(0xFFF7F9F4), borderRadius: BorderRadius.circular(12)), child: fil)),
      const SizedBox(height: 10),
      saisie,
    ]);
  }

  // ——— devis
  Widget _champ(String cle, String v, ValueChanged<String> f, {bool auto = false, bool droite = false, TextInputType? clavier, String aide = ''}) => TextFormField(
        key: ValueKey(cle),
        initialValue: v,
        onChanged: f,
        keyboardType: clavier,
        textAlign: droite ? TextAlign.right : TextAlign.left,
        style: auto ? GoogleFonts.robotoMono(fontSize: 12.5, fontWeight: FontWeight.w700) : texte(13.5, w: FontWeight.w600),
        decoration: InputDecoration(isDense: true, hintText: aide, filled: true, fillColor: auto ? const Color(0xFFF1FFE6) : Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10)),
      );

  Widget _bascule(int i) {
    final lt = lignes[i]['paLot'] == true;
    Widget b(String t, bool on, bool v) => InkWell(onTap: () => lot(i, v), child: Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9), color: on ? kV : Colors.white, child: Text(t, style: titre(11.5))));
    return Container(
      decoration: BoxDecoration(border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(10)),
      clipBehavior: Clip.antiAlias,
      child: Row(mainAxisSize: MainAxisSize.min, children: [b('unité', !lt, false), b('lot', lt, true)]),
    );
  }

  Widget _ligneGrande(int i, bool fige) {
    final l = lignes[i], id = '${l['id']}${sel?['id']}';
    final nomV = '${l['nom'] ?? ''}${_v(l['detail']) ? ' · ${l['detail']}' : ''}';
    if (fige) {
      return Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [SizedBox(width: 142, child: Text('${l['ref'] ?? ''}', style: GoogleFonts.robotoMono(fontSize: 12))), Expanded(child: Text(nomV, style: texte(13.5, w: FontWeight.w600))), Text('× ${l['qte']}', style: texte(13.5)), const SizedBox(width: 16), Text(euros(_n(l['prix']) * _n(l['qte'])), style: titre(14))]));
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 142, child: _champ('r$id', '${l['ref'] ?? ''}', (v) => changer(i, 'ref', v), auto: true, aide: 'Réf')),
        const SizedBox(width: 8),
        Expanded(child: _champ('n$id', nomV, (v) => changer(i, 'nom', v), aide: 'Désignation')),
        const SizedBox(width: 8),
        SizedBox(width: 56, child: _champ('q$id', '${l['qte']}', (v) => changer(i, 'qte', v), droite: true, clavier: TextInputType.number)),
        const SizedBox(width: 8),
        SizedBox(width: 88, child: _champ('a$id${l['paLot']}', paAff(l), (v) => changer(i, 'pa', v), droite: true, clavier: const TextInputType.numberWithOptions(decimal: true), aide: '—')),
        const SizedBox(width: 6),
        _bascule(i),
        const SizedBox(width: 8),
        SizedBox(width: 90, child: _champ('p$id', _n(l['prix']).toStringAsFixed(2).replaceAll('.', ','), (v) => changer(i, 'prix', v), droite: true, clavier: const TextInputType.numberWithOptions(decimal: true))),
        SizedBox(width: 92, child: Text(euros(_n(l['prix']) * _n(l['qte'])), textAlign: TextAlign.right, style: titre(14))),
        IconButton(visualDensity: VisualDensity.compact, onPressed: () { setState(() => lignes.removeAt(i)); sauver(); }, icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFFB3261E))),
      ]),
    );
  }

  // Téléphone : une carte par ligne, un appui l'ouvre pour la modifier
  Widget _lignePetite(int i, bool fige) {
    final l = lignes[i];
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: fige ? null : () => _editer(i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBord, width: 1.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${l['nom'] ?? ''}'.isEmpty ? 'Ligne libre · à compléter' : '${l['nom']}${_v(l['detail']) ? ' · ${l['detail']}' : ''}', style: titre(14)),
          Text('${l['ref'] ?? ''} · × ${l['qte']}${paAff(l).isNotEmpty ? ' · PA HT ${paAff(l)} € (${l['paLot'] == true ? 'lot' : 'unité'})' : ''}', style: texte(12, c: kG)),
          Text(euros(_n(l['prix']) * _n(l['qte'])), textAlign: TextAlign.right, style: titre(15)),
        ]),
      ),
    );
  }

  Future<void> _editer(int i) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final l = lignes[i], id = '${l['id']}e';
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [const TraitVert(h: 17), const SizedBox(width: 8), Expanded(child: Text('Ligne du devis', style: titre(17)))]),
            const SizedBox(height: 12),
            ChampM('Réf', _champ('r$id', '${l['ref'] ?? ''}', (v) => changer(i, 'ref', v), auto: true)),
            ChampM('Désignation', _champ('n$id', '${l['nom'] ?? ''}', (v) => changer(i, 'nom', v))),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              SizedBox(width: 70, child: ChampM('Qté', _champ('q$id', '${l['qte']}', (v) { changer(i, 'qte', v); set(() {}); }, droite: true, clavier: TextInputType.number))),
              const SizedBox(width: 8),
              Expanded(child: ChampM('PA HT', _champ('a$id${l['paLot']}', paAff(l), (v) => changer(i, 'pa', v), droite: true, clavier: const TextInputType.numberWithOptions(decimal: true)))),
              const SizedBox(width: 6),
              Padding(padding: const EdgeInsets.only(bottom: 12), child: StatefulBuilder(builder: (_, s2) => GestureDetector(onTap: () {}, child: _bascule2(i, () => set(() {}))))),
            ]),
            ChampM('Prix TTC (à l’unité)', _champ('p$id', _n(l['prix']).toStringAsFixed(2).replaceAll('.', ','), (v) => changer(i, 'prix', v), droite: true, clavier: const TextInputType.numberWithOptions(decimal: true))),
            const SizedBox(height: 6),
            Row(children: [
              BoutonM('Retirer', () { Navigator.pop(c); setState(() => lignes.removeAt(i)); sauver(); }, rouge: true, haut: 46),
              const Spacer(),
              BoutonM('OK', () => Navigator.pop(c), vert: true, haut: 46),
            ]),
          ]),
        );
      }),
    );
    if (mounted) setState(() {});
  }

  Widget _bascule2(int i, VoidCallback apres) {
    final lt = lignes[i]['paLot'] == true;
    Widget b(String t, bool on, bool v) => InkWell(onTap: () { lot(i, v); apres(); }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 11), color: on ? kV : Colors.white, child: Text(t, style: titre(12))));
    return Container(decoration: BoxDecoration(border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(10)), clipBehavior: Clip.antiAlias, child: Row(mainAxisSize: MainAxisSize.min, children: [b('unité', !lt, false), b('lot', lt, true)]));
  }

  Widget _resultats() {
    final m = pq.toLowerCase().trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (m.isEmpty) return const SizedBox.shrink();
    final T = prods.where((p) { final t = '${p['ref']} ${p['produit'] ?? ''} ${p['nom'] ?? ''} ${p['format'] ?? ''}'.toLowerCase(); return m.every(t.contains); }).take(6).toList();
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: kN, offset: Offset(4, 4))]),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final p in T)
          InkWell(
            onTap: () => ajouterProduit(p),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: widget.large
                  ? Row(children: [
                      SizedBox(width: 150, child: Text('${p['ref']}', style: GoogleFonts.robotoMono(fontSize: 12, fontWeight: FontWeight.w700, color: kG))),
                      Expanded(child: Text('${p['produit'] ?? p['nom']}${_v(p['format']) ? ' · ${p['format']}' : ''}', style: titre(13.5))),
                      if (_n(p['pa']) > 0) Text('PA HT ${euros(_n(p['pa']))}   ', style: texte(12.5, c: kG)),
                      Text('${euros(_n(p['ttc']))} TTC', style: titre(13.5)),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${p['produit'] ?? p['nom']}${_v(p['format']) ? ' · ${p['format']}' : ''}', style: titre(13.5)),
                      Text('${p['ref']}${_n(p['pa']) > 0 ? ' · PA HT ${euros(_n(p['pa']))}' : ''} · ${euros(_n(p['ttc']))} TTC', style: texte(12, c: kG)),
                    ]),
            ),
          ),
        InkWell(onTap: ligneLibre, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: Text('+ Ligne libre « ${pq.trim()} »', style: texte(13.5, c: kVt, w: FontWeight.w800)))),
      ]),
    );
  }

  Widget _devis(Map d) {
    final fige = d['statut'] == 'valide', t = total, pa = paTot;
    final lot_ = lignes.where((l) => l['paLot'] == true && _n(l['paTtc']) > 0).firstOrNull;
    final dv = _m(d['devis']);
    final bandeau = switch ('${d['statut']}') {
      'valide' => '✓ ${d['prenom']} a validé le devis ${dv['ref'] ?? ''} et le BAT : la commande est en Production.',
      'devis' => 'Devis ${dv['ref'] ?? ''} de ${euros(_n(dv['total']))} envoyé : en attente de la validation du client. Tu peux encore modifier et renvoyer.',
      'modif' => 'Le client demande une modification (voir la conversation) : corrige puis renvoie le devis + BAT.',
      _ => '',
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('${_v(d['message']) ? 'Demande : « ${d['message']} » · ' : ''}${d['pro'] == true ? 'pro' : 'particulier'}${_v(d['contact']) ? ' · ${d['contact']}' : ''}', style: texte(12.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
      if (bandeau.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: _Info(bandeau, jaune: d['statut'] == 'modif')),
      if (!fige) ...[
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: TextField(controller: cherche, onChanged: (v) => setState(() => pq = v), style: texte(14), decoration: const InputDecoration(isDense: true, hintText: 'Chercher un produit ou une réf…', prefixIcon: Icon(Icons.search_rounded, size: 20)))),
          if (widget.large) ...[const SizedBox(width: 10), BoutonM('+ Ligne libre', ligneLibre, haut: 46)],
        ]),
        _resultats(),
      ],
      const SizedBox(height: 10),
      if (widget.large && lignes.isNotEmpty && !fige)
        Row(children: [
          for (final (w, t2) in const [(142.0, 'RÉF'), (0.0, 'DÉSIGNATION'), (56.0, 'QTÉ'), (182.0, 'PA HT'), (90.0, 'PRIX TTC'), (92.0, 'TOTAL'), (40.0, '')])
            if (w == 0) Expanded(child: Padding(padding: const EdgeInsets.only(left: 8), child: Text(t2, style: etiquette(10.5)))) else SizedBox(width: w, child: Padding(padding: const EdgeInsets.only(left: 8), child: Text(t2, textAlign: t2 == 'TOTAL' || t2 == 'QTÉ' || t2 == 'PRIX TTC' ? TextAlign.right : TextAlign.left, style: etiquette(10.5)))),
        ]),
      if (lignes.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: _lCap('Aucun produit : cherche-le dans le catalogue, ou ajoute une ligne libre.')),
      for (var i = 0; i < lignes.length; i++) widget.large ? _ligneGrande(i, fige) : _lignePetite(i, fige),
      if (!widget.large && !fige) _BoutonB('+ Ligne libre', ligneLibre, haut: 44, plein: true),
      if (lignes.isNotEmpty) ...[
        const SizedBox(height: 10),
        Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.end, spacing: 16, runSpacing: 4, children: [
          Text('PA HT ${euros(pa)}${pa > 0 ? ' · marge ${euros(t / 1.2 - pa)} HT' : ''}', style: texte(13, c: kG)),
          Text('Total TTC', style: texte(13, c: kG)),
          Text(euros(t), style: titre(22)),
        ]),
      ],
      if (lot_ != null) Padding(padding: const EdgeInsets.only(top: 10), child: _Info('PA HT « lot » : ${euros(_n(lot_['paTtc']) * _n(lot_['qte']))} pour les ${lot_['qte']} (${euros(_n(lot_['paTtc']))} l’unité). La réf des lignes libres se met toute seule (LIB0001, LIB0002…) ; tu peux la changer.')),
      if (!fige) ...[
        const SizedBox(height: 12),
        TextField(controller: mot, onChanged: (_) => sauver(), style: texte(14), decoration: const InputDecoration(isDense: true, hintText: 'Petit mot pour le client (facultatif)')),
        const SizedBox(height: 14),
        Wrap(spacing: 12, runSpacing: 10, children: [
          if (widget.large) _BoutonB('Devis seulement', () => action('devis-seul', 'Devis enregistré.', question: 'Enregistrer le devis de ${euros(t)} sans l’envoyer au client ?'), haut: 46),
          _BoutonV(d['statut'] == 'devis' || d['statut'] == 'modif' ? 'Renvoyer devis + BAT' : widget.large ? 'Envoyer devis + BAT au client' : 'Envoyer devis + BAT', lignes.isEmpty || occupe ? null : () => action('envoyer', 'Devis et BAT envoyés au client.', question: 'Envoyer le devis de ${euros(t)} et le BAT à ${d['prenom']} ?\nIl les valide d’un seul geste ; la commande part alors en Production.'), ic: Icons.send_rounded, haut: 46, plein: !widget.large, occupe: occupe),
          if (widget.large) _BoutonB('Archiver', () => action('archiver', 'Demande archivée.'), haut: 46),
        ]),
        if (!widget.large) Row(children: [
          TextButton(onPressed: () => action('devis-seul', 'Devis enregistré.', question: 'Enregistrer le devis de ${euros(t)} sans l’envoyer au client ?'), child: Text('Devis seulement', style: texte(13, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline))),
          const Spacer(),
          TextButton(onPressed: () => action('archiver', 'Demande archivée.'), child: Text('Archiver', style: texte(13, c: kG, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline))),
        ]),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    final s = sel;
    if (widget.large) {
      return LayoutBuilder(builder: (c, bx) {
        final h = math.max(520.0, bx.maxHeight - 36);
        return Padding(
          padding: const EdgeInsets.all(18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 250, child: SingleChildScrollView(child: _carte('Demandes en live', _liste()))),
            const SizedBox(width: 18),
            if (s != null && s['statut'] == 'averifier')
              Expanded(child: SingleChildScrollView(child: _carte('${s['prenom'] ?? '?'} · à vérifier', _verifier(s))))
            else ...[
              Expanded(child: s == null ? _carte('Devis', _lCap('Choisis une demande à gauche.')) : SingleChildScrollView(child: _carte('Devis pour ${s['prenom'] ?? 'le client'}', _devis(s)))),
              const SizedBox(width: 18),
              SizedBox(width: 390, height: h, child: s == null ? const SizedBox() : _carte('Conversation · ${s['prenom'] ?? 'Client'}', SizedBox(height: h - 70, child: _conversation(s, plein: true)))),
            ],
          ]),
        );
      });
    }
    // Téléphone
    final seg = const Padding(padding: EdgeInsets.fromLTRB(12, 10, 12, 6), child: SegLieu(petit: true));
    if (s == null || voirListe) {
      return ListView(padding: const EdgeInsets.only(bottom: 24), children: [seg, Padding(padding: const EdgeInsets.all(12), child: _carte('Demandes en live', _liste()))]);
    }
    if (s['statut'] == 'averifier') {
      return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        seg,
        Row(children: [IconButton(onPressed: () => setState(() => voirListe = true), icon: const Icon(Icons.chevron_left_rounded)), Expanded(child: Text('Retour aux demandes', style: titre(14)))]),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _carte('${s['prenom'] ?? '?'} · à vérifier', _verifier(s))),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      seg,
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 12, 0),
        child: Row(children: [
          IconButton(onPressed: () => setState(() => voirListe = true), icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(child: Text('${s['prenom'] ?? 'Client'}', style: titre(16), overflow: TextOverflow.ellipsis)),
          _pill(_m(s)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        child: Row(children: [
          Expanded(child: BoutonM('Conversation', () => setState(() => onglet = 0), vert: onglet == 0, haut: 40, plein: true)),
          const SizedBox(width: 8),
          Expanded(child: BoutonM('Devis · ${lignes.length}', () => setState(() => onglet = 1), vert: onglet == 1, haut: 40, plein: true)),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: onglet == 0 ? _conversation(s, plein: true) : SingleChildScrollView(child: _devis(s)),
        ),
      ),
    ]);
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
          ChampM('Nom', TextField(controller: nom)),
          if (!env) DropdownButton<String>(value: _pdSections.containsKey(section) ? section : _pdSections.keys.first, isExpanded: true, items: [for (final e in _pdSections.entries) DropdownMenuItem(value: e.key, child: Text(e.value))], onChanged: (v) => set(() => section = v!)),
          Row(children: [
            Expanded(child: ChampM('Largeur (mm)', TextField(controller: l, keyboardType: TextInputType.number))),
            const SizedBox(width: 10),
            Expanded(child: ChampM('Hauteur (mm)', TextField(controller: h, keyboardType: TextInputType.number))),
          ]),
          ChampM('Prix d’achat HT (€)', TextField(controller: pa, keyboardType: TextInputType.number)),
          if (env) ChampM('Couleur', TextField(controller: coul)),
          SwitchListTile(contentPadding: EdgeInsets.zero, activeTrackColor: kV, title: Text('Disponible', style: texte(14, w: FontWeight.w700)), value: actif, onChanged: (v) => set(() => actif = v)),
          if (x.isNotEmpty) TextButton.icon(onPressed: () { suppr = true; Navigator.pop(d, true); }, icon: const Icon(Icons.delete_outline, color: _rouge), label: Text('Supprimer', style: texte(14, c: _rouge, w: FontWeight.w700))),
        ])),
        actions: [BoutonM('Annuler', () => Navigator.pop(d, false)), FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), onPressed: () => Navigator.pop(d, true), child: Text('Enregistrer', style: titre(14)))],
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
