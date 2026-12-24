part of 'prisecommande.dart';

// Maquette 2.2-F (validée le 24/12/2026) : menu « Client différé ».
// On choisit le client, les étapes s'affichent : charte envoyée · lue · signée par le client · signée par l'atelier (signature dessinée) · PDF envoyé.
// Une fois l'atelier signé, on ne revient plus en arrière : la fiche « Compte différé » (Plafond, Membres, Factures, Devis, Coordonnées) s'ouvre.
// Serveur : charte-suivi.js (GET /api/clients-v2/admin/differe-suivi, POST …/chartes/:id/atelier, POST …/chartes/:id/renvoyer-pdf),
// differe-client.js (GET …/:numero/differe-mois, POST …/:numero/plafond).

const _orange = Color(0xFFFF8A00);

class ClientDiffere extends StatefulWidget {
  final bool large;
  const ClientDiffere({super.key, this.large = true});
  @override
  State<ClientDiffere> createState() => _ClientDiffereState();
}

class _ClientDiffereState extends State<ClientDiffere> {
  List<Map> comptes = [];
  String? sel;
  bool charge = true, occupe = false;
  String msg = '', ok = '';
  String onglet = 'plafond';
  Map? mois;
  List<Map>? docs;
  final traits = <List<Offset>>[];
  final cleSig = GlobalKey();

  @override
  void initState() {
    super.initState();
    charger();
    if (!Cli.e.pret) Cli.e.charger().then((_) { if (mounted) setState(() {}); });
  }

  Future<void> charger() async {
    final r = await Api.get('/api/clients-v2/admin/differe-suivi');
    if (!mounted) return;
    setState(() {
      charge = false;
      if (r.ok && r.json is Map) {
        comptes = [for (final c in (r.json['comptes'] as List? ?? [])) if (c is Map) c];
        msg = '';
        sel ??= (comptes.where((c) => c['faites'] == 3).firstOrNull ?? comptes.firstOrNull)?['numero']?.toString();
      } else {
        msg = r.erreur;
      }
    });
    _chargerFiche();
  }

  Map? get c => comptes.where((x) => '${x['numero']}' == sel).firstOrNull;
  int get faites => (c?['faites'] as num?)?.toInt() ?? 0;

  Future<void> _chargerFiche() async {
    final x = c;
    mois = null;
    docs = null;
    if (x == null || (x['faites'] as num? ?? 0) < 4) return;
    final n = Uri.encodeComponent('${x['numero']}');
    final r = await Api.get('/api/clients-v2/admin/$n/differe-mois');
    final f = await Api.get('/api/documents-v2?type=facture');
    final d = await Api.get('/api/documents-v2?type=devis');
    if (!mounted || '${c?['numero']}' != '${x['numero']}') return;
    List<Map> de(Rep r) => [for (final y in (r.json is Map ? r.json['documents'] as List? ?? [] : [])) if (y is Map && '${(y['client'] as Map?)?['numero']}' == '${x['numero']}') y];
    setState(() {
      mois = r.ok && r.json is Map ? r.json as Map : null;
      docs = [...de(f), ...de(d)];
    });
  }

  String jh(Object? iso) {
    final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
    if (d == null) return '';
    String z(int n) => n.toString().padLeft(2, '0');
    return '${z(d.day)}/${z(d.month)} à ${z(d.hour)}h${z(d.minute)}';
  }

  Future<void> act(String libelle, Future<Rep> Function() f) async {
    setState(() {
      occupe = true;
      msg = '';
      ok = '';
    });
    final r = await f();
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok) {
        final e = r.json is Map ? '${r.json['erreur'] ?? ''}' : '';
        ok = e.isNotEmpty ? '' : libelle;
        if (e.isNotEmpty) msg = e;
      } else {
        msg = r.erreur;
      }
    });
    await charger();
  }

  // ——— signature dessinée → PNG
  Future<String?> _png() async {
    if (traits.where((t) => t.length > 1).isEmpty) return null;
    final box = cleSig.currentContext?.findRenderObject() as RenderBox?;
    final s = box?.size ?? const Size(600, 180);
    final rec = ui.PictureRecorder();
    final cv = Canvas(rec);
    const k = 2.0;
    cv.scale(k);
    _Trait.dessiner(cv, traits);
    final img = await rec.endRecording().toImage((s.width * k).round(), (s.height * k).round());
    final b = await img.toByteData(format: ui.ImageByteFormat.png);
    if (b == null) return null;
    return 'data:image/png;base64,${base64Encode(b.buffer.asUint8List())}';
  }

  Future<void> signer() async {
    final x = c, s = x?['signataire'] as Map?;
    if (x == null || s == null) return;
    final png = await _png();
    if (png == null) {
      setState(() => msg = 'Signez dans le cadre avant de valider.');
      return;
    }
    if (!mounted) return;
    final oui = await showDialog<bool>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text('Signer la charte de ${x['nom']} ?', style: titre(18)),
        content: Text('Le compte différé s’ouvre et le PDF signé par les deux part au client. On ne peut plus revenir en arrière.', style: texte(14)),
        actions: [TextButton(onPressed: () => Navigator.pop(k, false), child: const Text('Annuler')), FilledButton(onPressed: () => Navigator.pop(k, true), child: const Text('Signer'))],
      ),
    );
    if (oui != true) return;
    await act('Charte signée : le compte différé est ouvert.', () => Api.post('/api/clients-v2/admin/${Uri.encodeComponent('${x['numero']}')}/chartes/${Uri.encodeComponent('${s['id']}')}/atelier', {'image': png, 'nom': 'Michaël Moreno · Atelier Mika'}));
    traits.clear();
  }

  void pdf() {
    final x = c, s = x?['signataire'] as Map?;
    if (x == null) return;
    if (s != null) {
      Api.ouvrirPdf('/api/clients-v2/admin/${Uri.encodeComponent('${x['numero']}')}/chartes/${Uri.encodeComponent('${s['id']}')}/pdf', 'charte-2027-${x['numero']}.pdf');
    } else if (x['ancienne'] is Map) {
      Api.ouvrirPdf('${(x['ancienne'] as Map)['pdf']}', 'charte-2027-${x['numero']}.pdf');
    }
  }

  // ——— écran
  @override
  Widget build(BuildContext context) {
    final large = widget.large;
    final ouverts = comptes.where((x) => (x['faites'] as num? ?? 0) >= 4).length, aSigner = comptes.where((x) => x['faites'] == 3).length, attente = comptes.where((x) => (x['faites'] as num? ?? 0) < 3).length;
    final x = c;
    return Container(
      color: kFond,
      child: charge
          ? const Center(child: CircularProgressIndicator(color: kN))
          : RefreshIndicator(
              onRefresh: charger,
              child: ListView(padding: EdgeInsets.all(large ? 24 : 14), children: [
                if (large) Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [Container(width: 7, height: 26, margin: const EdgeInsets.only(right: 10), transform: Matrix4.skewX(-0.3), color: kV), Text('Client différé', style: titre(26))])),
                Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _choix(context),
                  _pas('$ouverts compte${ouverts > 1 ? 's' : ''} ouvert${ouverts > 1 ? 's' : ''}', kPale, kVt),
                  _pas('$aSigner charte${aSigner > 1 ? 's' : ''} à signer par l’atelier', const Color(0xFFFFF1E0), const Color(0xFFB35F00)),
                  _pas('$attente en attente du client', Colors.white, kN),
                ]),
                if (Cli.e.nDemandes > 0 || Cli.e.rtd.isNotEmpty || Cli.e.plf.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: InkWell(
                      onTap: () {
                        Cli.e.vue = 'differes';
                        Nav.aller('clientsv2');
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: const Color(0xFFFFF7D6), border: Border.all(color: const Color(0xFFE5C33A), width: 1.5), borderRadius: BorderRadius.circular(12)),
                        child: Text('À traiter : ${[if (_l(Cli.e.dem['demandes']).isNotEmpty) '${_l(Cli.e.dem['demandes']).length} demande${_l(Cli.e.dem['demandes']).length > 1 ? 's' : ''} de membres', if (Cli.e.plf.isNotEmpty) '${Cli.e.plf.length} plafond${Cli.e.plf.length > 1 ? 's' : ''} dépassé${Cli.e.plf.length > 1 ? 's' : ''}', if (Cli.e.rtd.isNotEmpty) '${Cli.e.rtd.length} facture${Cli.e.rtd.length > 1 ? 's' : ''} en retard'].join(' · ')}  ›', style: texte(13.5, w: FontWeight.w700)),
                      ),
                    ),
                  ),
                if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(msg, style: texte(14, c: _rouge, w: FontWeight.w700))),
                if (ok.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('✓ $ok', style: texte(14, c: kVt, w: FontWeight.w700))),
                const SizedBox(height: 16),
                if (x == null)
                  _carte(Text(comptes.isEmpty ? 'Aucun compte différé pour le moment. Passe un client en « Compte différé » dans sa fiche (Clients › Coordonnées), puis envoie-lui la charte.' : 'Choisis un client.', style: texte(14, c: kG)))
                else if (faites >= 4)
                  _fiche(x, large)
                else if (large)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _etapes(x)), const SizedBox(width: 16), Expanded(child: _droite(x))])
                else ...[
                  _etapes(x),
                  const SizedBox(height: 14),
                  _droite(x),
                ],
              ]),
            ),
    );
  }

  Widget _pas(String t, Color f, Color c) => Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: f, border: Border.all(color: c.withValues(alpha: .5), width: 1.5), borderRadius: BorderRadius.circular(99)), child: Text(t, style: texte(13, c: c, w: FontWeight.w700)));

  Widget _carte(Widget w, {Color? bord}) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: bord ?? kBord, width: 1.5), borderRadius: BorderRadius.circular(18)),
        child: w,
      );

  Widget _choix(BuildContext context) {
    final x = c;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        final v = await showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          builder: (k) => _ChoixCompte(comptes),
        );
        if (v == null) return;
        setState(() {
          sel = v;
          onglet = 'plafond';
          traits.clear();
          msg = '';
          ok = '';
        });
        _chargerFiche();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Client', style: texte(12, c: kG)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(x == null ? 'Choisir un client' : '${x['nom']}', style: titre(17)),
            const SizedBox(width: 10),
            Text(x == null ? '' : 'n° ${x['numero']} · changer', style: texte(12.5, c: kG).copyWith(decoration: TextDecoration.underline)),
          ]),
        ]),
      ),
    );
  }

  Widget _etape(int n, String t, String s, {String? lien, VoidCallback? surLien}) {
    final fait = n <= faites, ici = n == faites + 1;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: ici ? BoxDecoration(color: const Color(0xFFFFF4E6), border: Border.all(color: _orange, width: 2), borderRadius: BorderRadius.circular(14)) : null,
      child: Row(children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: fait ? kV : ici ? _orange : const Color(0xFFE3E8DF), shape: BoxShape.circle),
          alignment: Alignment.center,
          child: fait ? const Icon(Icons.check_rounded, size: 19, color: kN) : Text('$n', style: titre(14, c: ici ? Colors.white : kG)),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: titre(15)), Text(s, style: texte(12.5, c: kG))])),
        if (lien != null) InkWell(onTap: surLien, child: Text(lien, style: titre(13).copyWith(decoration: TextDecoration.underline))),
      ]),
    );
  }

  Widget _etapes(Map x) {
    final e = (x['etapes'] as Map?) ?? {}, s = x['signataire'] as Map?;
    final n = Uri.encodeComponent('${x['numero']}');
    return _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Les étapes', style: titre(17)),
      const SizedBox(height: 12),
      _etape(1, 'Charte envoyée', e['envoyee'] != null ? 'au mail de la fiche${'${x['envoiA']}'.isNotEmpty ? ' (${x['envoiA']})' : ''} · ${jh(e['envoyee'])}' : 'pas encore envoyée',
          lien: faites < 3 ? (e['envoyee'] != null ? 'Renvoyer' : 'Envoyer') : null, surLien: occupe ? null : () => act('Charte envoyée.', () => Api.post('/api/clients-v2/admin/$n/charte-envoi', {}))),
      _etape(2, 'Lue', e['lue'] != null ? '${e['ouverte'] != null ? 'lien ouvert le ${jh(e['ouverte'])} · ' : ''}« J’ai lu » coché${faites >= 3 ? '' : ' le ${jh(e['lue'])}'}' : e['ouverte'] != null ? 'lien ouvert le ${jh(e['ouverte'])}, pas encore lue' : 'pas encore ouverte'),
      _etape(3, 'Signée par le client', e['signee'] != null ? '${s?['nom'] ?? (x['ancienne'] as Map?)?['signataire'] ?? ''}${s != null ? ', ${'${s['roleLib']}'.toLowerCase()}' : ''} · ${jh(e['signee'])}' : 'en attente',
          lien: e['signee'] != null ? 'Voir la signature' : null, surLien: pdf),
      _etape(4, 'Signature de l’atelier', e['atelier'] != null ? 'le ${jh(e['atelier'])}' : faites == 3 ? 'à faire' : 'après la signature du client'),
      _etape(5, 'PDF envoyé au client', e['pdf'] != null ? 'le ${jh(e['pdf'])}' : 'se fait tout seul après la signature de l’atelier'),
    ]));
  }

  Widget _droite(Map x) {
    if (faites < 3) {
      final e = (x['etapes'] as Map?) ?? {};
      return _carte(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('En attente du client', style: titre(17)),
        const SizedBox(height: 8),
        Text(e['envoyee'] == null ? 'Envoie la charte au mail de la fiche : le client remplit ses coordonnées, lit la charte et signe.' : 'La charte est partie. Le client remplit ses coordonnées, lit la charte et signe : tu seras prévenu, puis tu signeras à ton tour ici.', style: texte(14, c: kG)),
        if (x['signataire'] == null && x['ancienne'] is Map) ...[
          const SizedBox(height: 10),
          Text('Charte signée avec l’ancien lien le ${jh((x['ancienne'] as Map)['signeLe'])} : PDF de l’époque disponible.', style: texte(13.5, w: FontWeight.w700)),
          const SizedBox(height: 8),
          _BoutonB('PDF charte signée', pdf, ic: Icons.picture_as_pdf_outlined, haut: 44),
        ],
      ]));
    }
    final s = (x['signataire'] as Map?) ?? {};
    return _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Signature de l’atelier', style: titre(17)),
      const SizedBox(height: 6),
      Text('La charte a été signée par ${s['nom'] ?? 'le client'} le ${jh((x['etapes'] as Map?)?['signee'])}. Signez à votre tour : le PDF signé par les deux part au client et reste dans la fiche.', style: texte(13.5, c: kG)),
      const SizedBox(height: 12),
      Container(
        key: cleSig,
        height: 190,
        decoration: BoxDecoration(color: kFond, border: Border.all(color: const Color(0xFFB7BFB2), width: 1.5), borderRadius: BorderRadius.circular(14)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: GestureDetector(
            onPanStart: (d) => setState(() => traits.add([d.localPosition])),
            onPanUpdate: (d) => setState(() => traits.last.add(d.localPosition)),
            child: CustomPaint(
              painter: _Trait(traits),
              child: Align(alignment: Alignment.bottomLeft, child: Padding(padding: const EdgeInsets.all(12), child: Text(traits.isEmpty ? 'Signez ici avec le doigt ou le stylet' : '', style: texte(12, c: kG2)))),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(alignment: WrapAlignment.end, spacing: 10, runSpacing: 10, children: [
        _BoutonB('Effacer', () => setState(traits.clear), haut: 46),
        Material(
          color: kV,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kN, width: 2)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: occupe ? null : signer,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12), child: Text(occupe ? 'Signature…' : 'Signer et ouvrir le compte différé', style: titre(15.5))),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF4E6), border: Border.all(color: _orange, width: 1.5), borderRadius: BorderRadius.circular(12)),
        child: Text('⚠ Une fois signé, on ne peut plus revenir en arrière : le compte différé est ouvert et sa fiche est créée.', style: texte(13, c: const Color(0xFF8A4A00), w: FontWeight.w700)),
      ),
    ]));
  }

  // ——— fiche Compte différé (étapes terminées)
  Widget _fiche(Map x, bool large) {
    final n = Uri.encodeComponent('${x['numero']}'), s = (x['signataire'] as Map?) ?? {};
    final pdfPas = (x['etapes'] as Map?)?['pdf'] == null;
    const ong = [('plafond', 'Plafond'), ('membres', 'Membres'), ('factures', 'Factures'), ('devis', 'Devis'), ('coord', 'Coordonnées')];
    Widget corps;
    switch (onglet) {
      case 'membres':
        corps = _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Membres', style: titre(17)),
          const SizedBox(height: 8),
          for (final p in (x['personnes'] as List? ?? []).whereType<Map>())
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${p['nom']}', style: titre(15)),
                Text('${p['roleLib']}${p['charte'] == 'validee' ? ' · charte signée ✓' : p['charte'] == 'signee' ? ' · charte signée, à valider' : ''}${'${p['email']}'.isNotEmpty ? ' · ${p['email']}' : ''}', style: texte(12.5, c: kG)),
              ]),
            ),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: _BoutonB('Ajouter ou changer un membre (fiche client)', () => Nav.aller('clientsv2'), ic: Icons.add_rounded, haut: 44)),
        ]));
      case 'factures':
      case 'devis':
        final L = (docs ?? []).where((d) => d['type'] == (onglet == 'factures' ? 'facture' : 'devis')).toList();
        corps = _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(onglet == 'factures' ? 'Factures' : 'Devis', style: titre(17)),
          const SizedBox(height: 8),
          if (docs == null) const Padding(padding: EdgeInsets.all(10), child: Center(child: CircularProgressIndicator(color: kN)))
          else if (L.isEmpty) Text(onglet == 'factures' ? 'Pas encore de facture pour ce compte.' : 'Pas encore de devis pour ce compte.', style: texte(14, c: kG)),
          for (final d in L.take(40))
            InkWell(
              onTap: () => Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/pdf', '${d['ref'] ?? 'document'}.pdf'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT))),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d['ref'] ?? 'Brouillon'}${(d['differe'] as Map?)?['mois'] != null ? ' · ${(d['differe'] as Map)['mois']}' : ''}', style: titre(14.5)),
                    Text('${jh(d['date']).split(' à ').first} · ${'${d['statut'] ?? ''}'.replaceAll('_', ' ')}', style: texte(12.5, c: kG)),
                  ])),
                  if (d['ttc'] != null || (d['totaux'] as Map?)?['ttc'] != null) Text(euros(num.tryParse('${d['ttc'] ?? (d['totaux'] as Map)['ttc']}')), style: titre(15)),
                  const SizedBox(width: 8),
                  const Icon(Icons.picture_as_pdf_outlined, size: 20),
                ]),
              ),
            ),
        ]));
      case 'coord':
        corps = _carte(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Coordonnées', style: titre(17)),
          const SizedBox(height: 8),
          Text('Mail de la fiche : ${'${x['email']}'.isEmpty ? '—' : x['email']}', style: texte(14)),
          Text('Mail de la comptabilité (factures) : ${'${x['emailCompta']}'.isEmpty ? '—' : x['emailCompta']}', style: texte(14)),
          const SizedBox(height: 4),
          Text('Adresse de facturation, SIRET, mail de la comptabilité : remplis par le client à la signature.', style: texte(12.5, c: kG)),
          const SizedBox(height: 12),
          _BoutonB('Modifier (fiche client)', () => Nav.aller('clientsv2'), ic: Icons.edit_outlined, haut: 44),
        ]));
      default:
        final m = mois ?? {}, tot = (num.tryParse('${m['total']}') ?? 0).toDouble(), pl = (num.tryParse('${m['plafond']}') ?? 1000).toDouble();
        corps = _carte(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Plafond', style: titre(17)),
          const SizedBox(height: 8),
          Text.rich(TextSpan(children: [TextSpan(text: mois == null ? '— €' : euros(tot), style: titre(28)), TextSpan(text: '  commandé en ${m['moisLib'] ?? 'ce mois'} sur ${euros(pl)}', style: texte(14, c: kG))])),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(value: pl > 0 ? (tot / pl).clamp(0, 1).toDouble() : 0, minHeight: 10, backgroundColor: const Color(0xFFE3E8DF), color: tot > pl ? _rouge : kV)),
          const SizedBox(height: 8),
          Text('Montant maximum par mois (TTC). Au-delà, tu valides la commande toi-même. Modifiable à tout moment.${m['suspendu'] == true ? '\nCompte suspendu : une facture est impayée.' : ''}', style: texte(13, c: kG)),
          const SizedBox(height: 12),
          _BoutonB('Modifier le plafond', () => _plafond(x, pl), ic: Icons.tune_rounded, haut: 44),
        ]));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('${x['nom']}', style: titre(large ? 24 : 20)),
        _pas('Compte différé ouvert', kV, kN),
        _BoutonB('PDF charte signée', pdf, ic: Icons.picture_as_pdf_outlined, haut: 42),
        if (pdfPas) _BoutonB('Renvoyer le PDF au client', occupe ? () {} : () => act('PDF envoyé au client.', () => Api.post('/api/clients-v2/admin/$n/chartes/${Uri.encodeComponent('${s['id']}')}/renvoyer-pdf', {})), ic: Icons.send_outlined, haut: 42),
      ]),
      if (pdfPas && '${x['pdfErreur']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('PDF pas encore envoyé : ${x['pdfErreur']}', style: texte(13, c: _rouge, w: FontWeight.w700))),
      if (!pdfPas) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Charte signée par ${s['nom'] ?? 'le client'} et par l’atelier · PDF envoyé le ${jh((x['etapes'] as Map?)?['pdf'])}${(x['pdfA'] as List? ?? []).isNotEmpty ? ' à ${(x['pdfA'] as List).join(', ')}' : ''}', style: texte(13, c: kG))),
      const SizedBox(height: 14),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final o in ong)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => setState(() => onglet = o.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(color: onglet == o.$1 ? kN : Colors.white, border: Border.all(color: onglet == o.$1 ? kN : kBord, width: 1.5), borderRadius: BorderRadius.circular(99)),
                  child: Text(o.$2, style: titre(14.5, c: onglet == o.$1 ? Colors.white : kN)),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 14),
      corps,
    ]);
  }

  Future<void> _plafond(Map x, double pl) async {
    var v = pl.toStringAsFixed(0);
    final r = await showDialog<String>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text('Plafond de ${x['nom']}', style: titre(18)),
        content: TextField(
          autofocus: true,
          controller: TextEditingController(text: v),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: '€ TTC par mois'),
          onChanged: (s) => v = s,
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(k), child: const Text('Annuler')), FilledButton(onPressed: () => Navigator.pop(k, v), child: const Text('Enregistrer'))],
      ),
    );
    if (r == null) return;
    await act('Plafond enregistré.', () => Api.post('/api/clients-v2/admin/${Uri.encodeComponent('${x['numero']}')}/plafond', {'plafond': r.replaceAll(',', '.').replaceAll(RegExp(r'[^\d.]'), '')}));
    _chargerFiche();
  }
}

class _ChoixCompte extends StatefulWidget {
  final List<Map> comptes;
  const _ChoixCompte(this.comptes);
  @override
  State<_ChoixCompte> createState() => _ChoixCompteState();
}

class _ChoixCompteState extends State<_ChoixCompte> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    String sans(Object? s) => '${s ?? ''}'.toLowerCase();
    final L = widget.comptes.where((c) => q.isEmpty || sans(c['nom']).contains(sans(q)) || sans(c['numero']).contains(sans(q))).toList();
    const lib = ['Charte à envoyer', 'Charte envoyée', 'Lue', 'À signer par l’atelier', 'Compte ouvert', 'Compte ouvert'];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * .7,
          child: Column(children: [
            TextField(autofocus: false, decoration: const InputDecoration(hintText: 'Rechercher un client', prefixIcon: Icon(Icons.search)), onChanged: (v) => setState(() => q = v.trim())),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(children: [
                for (final c in L)
                  ListTile(
                    title: Text('${c['nom']}', style: titre(15)),
                    subtitle: Text('n° ${c['numero']} · ${lib[((c['faites'] as num?) ?? 0).toInt().clamp(0, 5)]}', style: texte(12.5, c: c['faites'] == 3 ? const Color(0xFFB35F00) : kG)),
                    onTap: () => Navigator.pop(context, '${c['numero']}'),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Trait extends CustomPainter {
  final List<List<Offset>> traits;
  _Trait(this.traits);
  static void dessiner(Canvas c, List<List<Offset>> traits) {
    final p = Paint()
      ..color = kN
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final t in traits) {
      if (t.length < 2) continue;
      final ch = Path()..moveTo(t.first.dx, t.first.dy);
      for (final o in t.skip(1)) {
        ch.lineTo(o.dx, o.dy);
      }
      c.drawPath(ch, p);
    }
  }

  @override
  void paint(Canvas c, Size s) => dessiner(c, traits);
  @override
  bool shouldRepaint(_Trait o) => true;
}
