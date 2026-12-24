part of 'prisecommande.dart';

/// Facture (maquette 2.0-G validée) : À encaisser · Factures et avoirs · Factures différées
class FactureEcran extends StatefulWidget {
  final bool large;
  const FactureEcran({super.key, required this.large});
  @override
  State<FactureEcran> createState() => _FactureEcranState();
}

class _FactureEcranState extends State<FactureEcran> {
  final e = Df.e;
  @override
  void initState() {
    super.initState();
    e.addListener(_maj);
    e.charger();
  }

  @override
  void dispose() {
    e.removeListener(_maj);
    super.dispose();
  }

  void _maj() {
    if (mounted) setState(() {});
  }

  bool get L => widget.large;
  void _onglet(String k) {
    e.onglet = k;
    e.maj();
  }

  static const _pils = [('toutes', 'Toutes'), ('enc', 'À encaisser'), ('payees', 'Payées'), ('avoirs', 'Avoirs'), ('mois', 'Ce mois-ci')];

  @override
  Widget build(BuildContext context) => L ? _grand() : _tel();

  // ======================================================= Chromebook
  Widget _grand() {
    final o = e.onglet;
    return Column(children: [
      _OngDf([('enc', 'À encaisser', e.nbAEnc, true), ('fa', 'Factures et avoirs', null, false), ('dif', 'Factures différées', null, false)], o, _onglet),
      Expanded(child: o == 'enc' ? _encGrand() : o == 'fa' ? _faGrand() : _difGrand()),
      if (o == 'enc')
        _actDf(context, 'Tout encaissement part sur Render : la commande, la facture et l’espace client se mettent à jour tout seuls.', _BoutonV('Encaisser une vente', () => Nav.aller('prisecommande'), ic: Icons.add_rounded, haut: 46))
      else if (o == 'fa')
        _actDf(context, 'Une facture payée ne se supprime pas : on fait un avoir.', _BoutonB('Faire un avoir', () => _avoir(e.factureSel), ic: Icons.undo_rounded, haut: 46))
      else
        _actDf(context, 'Le 1er du mois, chaque brouillon devient la facture définitive, toute seule.'),
    ]);
  }

  // ——————————————— À encaisser
  Widget _encGrand() {
    final A = e.acomptesAttendus, R = e.restes, F = e.aEncaisser;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
      child: RefreshIndicator(
        onRefresh: e.charger,
        child: ListView(children: [
          _dfMsg(e),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Sec('Acomptes attendus', n: A.length, aide: 'pointé = part en Production'),
                const SizedBox(height: 8),
                if (A.isEmpty) _vide('Aucun acompte en attente.'),
                for (final d in A) _carteAc(d),
                const SizedBox(height: 6),
                _Sec('Reste à payer', n: R.length, aide: 'quand la production est terminée'),
                const SizedBox(height: 8),
                if (R.isEmpty) _vide('Rien à envoyer pour le moment.'),
                for (final d in R) _carteReste(d),
              ]),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Sec('Factures à encaisser', n: F.length, aide: 'en rouge après 5 jours'),
                const SizedBox(height: 8),
                if (F.isEmpty) _vide(e.pret ? 'Aucune facture à encaisser.' : 'Chargement…'),
                for (final d in F) d['chorus'] is Map ? _carteChorus(d) : _carteEnc(d),
                _repli('faites', 'Dernières factures encaissées', 'L’état de production suit la vraie commande · actions dans le menu', [for (final d in e.encaissees) _rangFaite(d)], 'Aucune facture encaissée.'),
                const SizedBox(height: 8),
                _repli('dons', 'Derniers dons', 'Produits offerts : rien d’encaissé, hors chiffre d’affaires', [for (final x in e.dons.take(8)) _rangDon(x)], e.donsKo ? 'Liste des dons indisponible pour le moment.' : 'Aucun don enregistré.'),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  Widget _vide(String t) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t, style: texte(13.5, c: kG)));

  Widget _ca2(List<Widget> enfants, {bool rg = false}) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: rg ? const Color(0xFFFFF1EF) : Colors.white, border: Border.all(color: rg ? _dfRouge : kBord, width: 1.5), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final (i, w) in enfants.indexed) ...[if (i > 0) const SizedBox(height: 8), w]]),
      );

  Widget _l1(String rf, List<Widget> milieu, String lib, double mt) => Row(children: [
        Text(rf, style: titre(15)),
        const SizedBox(width: 9),
        Expanded(child: Wrap(spacing: 9, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: milieu)),
        const SizedBox(width: 9),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(lib, style: texte(11.5, c: kG, w: FontWeight.w600)), Text(euros(mt), style: titre(17))]),
      ]);

  Widget _nom(Map d) => Text('${(d['client'] as Map?)?['nom'] ?? 'Client'}', style: texte(13, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis);
  Widget _pdfIc(Map d) => SizedBox(width: 38, child: Tooltip(message: 'PDF', child: _Gk('', () => Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/pdf', '${d['ref'] ?? 'document'}'), ic: Icons.description_outlined, ton: 'g', haut: 34)));
  Widget _bb(List<Widget> g, [Widget? droite]) => Row(children: [Expanded(child: Wrap(spacing: 7, runSpacing: 7, children: g)), if (droite != null) ...[const SizedBox(width: 7), droite]]);

  Widget _carteAc(Map d) {
    final t = (d['totaux'] as Map?) ?? {}, val = d['commandeId'] != null;
    return _ca2([
      _l1('${d['ref']}', [_nom(d), _St2(val ? 'Validé · acompte attendu' : 'Envoyé · attend le client', ton: val ? 'w' : '')], 'Acompte', _dfN(t['acompte'])),
      _bb([
        _Gk('Virement reçu', () => _acompteRecu(d, 'virement_instantane'), ic: Icons.account_balance_outlined, ton: 'v', haut: 34),
        _Gk('CB à l’atelier', () => _acompteRecu(d, 'carte'), ic: Icons.credit_card_rounded, haut: 34),
        _Gk('Espèces', () => _acompteRecu(d, 'especes'), ic: Icons.payments_outlined, haut: 34),
      ], _pdfIc(d)),
    ]);
  }

  Widget _tuiles(Map d, {bool tel = false}) {
    final id = '${d['id']}', ch = e.choixR[id] ?? '${(d['resteDemande'] as Map?)?['choix'] ?? 'cb'}';
    Widget t(String k, String a, String b) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              e.choixR[id] = k;
              e.maj();
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
              decoration: BoxDecoration(color: ch == k ? kD : Colors.white, border: Border.all(color: kN, width: ch == k ? 2 : 1.5), borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: titre(13)), if (!tel) Text(b, style: texte(11, c: const Color(0xFF4A4F4A)))]),
            ),
          ),
        );
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        t('cb', 'CB en ligne', 'lien de paiement par mail + appli'),
        const SizedBox(width: 7),
        t('virement', 'Virement', 'RIB et référence envoyés'),
        const SizedBox(width: 7),
        t('atelier', 'À l’atelier', 'payé au retrait'),
      ]),
    );
  }

  Widget _carteReste(Map d) {
    final t = (d['totaux'] as Map?) ?? {}, rd = d['resteDemande'] as Map?;
    return _ca2([
      _l1('${d['ref']}', [Text.rich(TextSpan(style: texte(13, w: FontWeight.w600), children: [TextSpan(text: '${(d['client'] as Map?)?['nom'] ?? ''} · '), TextSpan(text: 'en production ou terminée', style: texte(13, w: FontWeight.w800))]))], 'Reste à payer', _dfN(t['resteApresAcompte'])),
      _tuiles(d),
      Row(children: [
        Expanded(child: _Gk(rd != null ? 'Renvoyer la demande' : 'Envoyer la demande', () => _envoyerReste(d), ic: Icons.send_outlined, ton: 'v', haut: 34, large: true)),
        const SizedBox(width: 7),
        _Gk('Reste reçu', () => _resteRecu(d), ic: Icons.check_rounded, haut: 34),
      ]),
      if (rd != null) Text('Demande envoyée le ${_dfJ(rd['date'])} (${const {'cb': 'CB en ligne', 'virement': 'virement', 'atelier': 'à l’atelier'}[rd['choix']] ?? ''})', style: texte(12, c: kVt, w: FontWeight.w700)),
    ]);
  }

  bool _supprimable(Map d) => (d['ref'] == null || RegExp(r'^F-9\d{5}$').hasMatch('${d['ref']}')) && ((d['paiements'] as List?) ?? []).isEmpty && d['differe'] == null && d['chorus'] == null;

  Widget _carteEnc(Map d) {
    final rg = Df.rouge(d), t = (d['totaux'] as Map?) ?? {};
    return _ca2(rg: rg, [
      _l1('${d['ref'] ?? 'Brouillon'}', [_nom(d), Text('${_dfJ(d['date'])}${rg ? ' · délai dépassé, mail parti' : ''}', style: texte(12, c: kG))], 'Reste', _dfN(t['reste'])),
      _bb([
        _Gk('Encaisser', () => _encaisser(e.faDe(d)), ic: Icons.euro_rounded, ton: 'v', haut: 34),
        _Gk('Virement reçu', () => _virementRecu(d), ic: Icons.account_balance_outlined, haut: 34),
        if (_supprimable(d)) _Gk('Supprimer le brouillon', () => _supprimerBrouillon(d), ic: Icons.delete_outline_rounded, ton: 'r', haut: 34),
      ], _pdfIc(d)),
    ]);
  }

  static const _libCh = {'DEPOSEE': 'déposée', 'EN_COURS_ACHEMINEMENT': 'en cours d’acheminement', 'MISE_A_DISPOSITION': 'mise à disposition', 'A_RECYCLER': 'à recycler', 'COMPLETEE': 'complétée', 'SUSPENDUE': 'suspendue', 'MANDATEE': 'mandatée', 'MISE_EN_PAIEMENT': 'mise en paiement', 'COMPTABILISEE': 'comptabilisée', 'REJETEE': 'rejetée', 'REFUSEE': 'refusée'};

  Widget _carteChorus(Map d) {
    final c = d['chorus'] as Map, dep = c['depotLe'] != null, fl = c['flux'] != null, rej = c['rejetee'] == true, etat = '${c['etat'] ?? ''}';
    final lib = rej ? 'rejetée' : fl ? (etat.isNotEmpty && etat != 'deposee' ? (_libCh[etat] ?? etat.toLowerCase().replaceAll('_', ' ')) : 'déposée, en cours de traitement') : dep ? 'déposée le ${_dfJ(c['depotLe'])}' : 'à déposer';
    final pay = RegExp('PAIEMENT|MANDAT|COMPTA').hasMatch(etat);
    final (fond, bord, coul) = rej ? (const Color(0xFFFFE3E0), _dfRouge, _dfRouge) : pay ? (kD, const Color(0xFF5ED10F), kVt) : fl || dep ? (Colors.white, kN, kN) : (const Color(0xFFFFF8E6), const Color(0xFFC9A227), const Color(0xFF7A5B00));
    final t = (d['totaux'] as Map?) ?? {};
    return _ca2(rg: Df.rouge(d) && !pay, [
      _l1('${d['ref']}', [_nom(d), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: fond, border: Border.all(color: bord, width: 1.5), borderRadius: BorderRadius.circular(99)), child: Text('Chorus Pro · $lib', style: texte(11, c: coul, w: FontWeight.w800)))], 'Reste', _dfN(t['reste'])),
      _bb([
        if ((!fl && !dep) || rej) _Gk(rej ? 'Déposer de nouveau' : 'Déposer sur Chorus Pro', () => _chorusDeposer(d), ic: Icons.upload_rounded, ton: 'n', haut: 34) else if (fl) _Gk('Actualiser l’état', () => e.act('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/chorus-etat', {}), ic: Icons.refresh_rounded, haut: 34),
        if (rej && c['motif'] != null) _Gk('Voir le motif', () => _dfConfirmer(context, 'Motif du rejet', '${c['motif']}', oui: 'Fermer'), haut: 34),
        if (!fl && !dep) _Gk('Déposée à la main', () => e.act('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/chorus-depose', {}), haut: 34),
        _Gk('Virement reçu via Chorus', () => _chorusVirement(d), ic: Icons.account_balance_outlined, ton: 'v', haut: 34),
      ], _pdfIc(d)),
    ]);
  }

  Widget _repli(String cle, String t, String s, List<Widget> rangs, String vide) {
    final o = e.ouverts.contains(cle);
    return Container(
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            o ? e.ouverts.remove(cle) : e.ouverts.add(cle);
            e.maj();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: titre(15)), Text(s, style: texte(11.5, c: kG))])),
              const SizedBox(width: 10),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(99)), child: Text('${rangs.length}', style: texte(11.5, w: FontWeight.w800))),
              const SizedBox(width: 10),
              Container(width: 32, height: 32, decoration: BoxDecoration(border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(10)), child: Icon(o ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18)),
            ]),
          ),
        ),
        if (o) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rangs.isEmpty ? [Text(vide, style: texte(13, c: kG))] : rangs)),
      ]),
    );
  }

  Widget _rangFaite(Map d) {
    final dl = d['devis'] != null ? e.docs.where((x) => x['type'] == 'devis' && x['ref'] == d['devis']).firstOrNull : null;
    final cid = d['commandeId'] ?? dl?['commandeId'], aValider = cid == null && dl != null && dl['statut'] != 'refuse';
    final etat = cid != null ? 'Commande liée' : aValider ? 'Devis à valider' : 'Facture directe';
    final f = e.faDe(d);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Text('${d['ref']}', style: titre(13.5)),
        const SizedBox(width: 8),
        Expanded(child: Text('${(d['client'] as Map?)?['nom'] ?? ''} · ${_dfJ(d['date'])}', style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis)),
        Text(euros(_dfN((d['totaux'] as Map?)?['ttc'])), style: titre(14)),
        const SizedBox(width: 8),
        _St2(etat, ton: aValider ? 'ok' : ''),
        PopupMenuButton<String>(
          tooltip: 'Actions',
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBordBouton, width: 1.5)),
          onSelected: (k) {
            if (k == 'pdf') Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/pdf', '${d['ref']}');
            if (k == 'bc') e.bonCommande('${d['id']}');
            if (k == 'val' && dl != null) _validerDevisDe(dl);
            if (k.startsWith('av:') && f != null) _avoir(f, sortie: k.substring(3));
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'pdf', child: Text('Voir le PDF', style: texte(14, w: FontWeight.w700))),
            PopupMenuItem(value: 'bc', child: Text('Bon de commande', style: texte(14, w: FontWeight.w700))),
            if (aValider) PopupMenuItem(value: 'val', child: Text('Valider le devis', style: texte(14, w: FontWeight.w700))),
            const PopupMenuDivider(),
            PopupMenuItem(enabled: false, child: Text('Faire un avoir, rembourser en…', style: texte(12.5, c: kG, w: FontWeight.w700))),
            for (final s in _sorties(f)) PopupMenuItem(value: 'av:${s.$1}', child: Padding(padding: const EdgeInsets.only(left: 10), child: Text(s.$3, style: texte(13.5, w: FontWeight.w600)))),
          ],
          child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.more_vert_rounded, size: 20)),
        ),
      ]),
    );
  }

  Widget _rangDon(Map x) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
        decoration: BoxDecoration(border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Text('${x['ref']}', style: titre(13.5)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${x['beneficiaire'] ?? ''}', style: texte(13, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('${_dfJ(x['date'])} · ${[for (final l in (x['lignes'] as List? ?? []).whereType<Map>()) '${l['qte']} × ${l['nom']}'].join(', ')}${x['motif'] != null && '${x['motif']}'.isNotEmpty ? ' · ${x['motif']}' : ''}', style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          Text(euros(_dfN(x['valeur'])), style: titre(14)),
          const SizedBox(width: 6),
          SizedBox(width: 38, child: _Gk('', () => Api.ouvrirPdf('/api/documents-v2/dons/${Uri.encodeComponent('${x['ref']}')}/pdf', '${x['ref']}'), ic: Icons.description_outlined, ton: 'g', haut: 34)),
        ]),
      );

  // ——————————————— Factures et avoirs
  Widget _pilsF() => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final p in _pils)
          Material(
            color: e.fF == p.$1 ? kV : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: const BorderSide(color: kBordBouton, width: 1.5)),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () {
                e.fF = p.$1;
                e.selF = null;
                e.maj();
              },
              child: Container(height: 36, padding: const EdgeInsets.symmetric(horizontal: 14), child: Center(widthFactor: 1, child: Text(p.$2, style: titre(13, c: kN)))),
            ),
          ),
      ]);

  Widget _faGrand() {
    final X = e.facturesFiltrees(), f = e.factureSel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _dfMsg(e),
            _pilsF(),
            const SizedBox(height: 9),
            _rangF(null, false),
            const SizedBox(height: 9),
            Expanded(
              child: RefreshIndicator(
                onRefresh: e.charger,
                child: ListView(children: [
                  if (X.isEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(e.pret ? 'Aucune facture ici.' : 'Chargement des factures…', style: texte(14, c: kG))),
                  for (final x in X) Padding(padding: const EdgeInsets.only(bottom: 9), child: _rangF(x, x.cle == f?.cle)),
                  const SizedBox(height: 12),
                ]),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 18),
        SizedBox(width: 390, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 16, right: 6), child: f == null ? const SizedBox() : _panneauF(f))),
      ]),
    );
  }

  Widget _rangF(_Fa? f, bool on) {
    final th = f == null, rg = f != null && f.echue && f.enCours;
    final st = texte(12, c: Colors.white, w: FontWeight.w700);
    Widget py(_Fa f) => f.avoir
        ? Text(f.mode == 'credit' ? 'rendu en cagnotte' : 'remboursé', style: texte(11.5, c: kG, w: FontWeight.w600), textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis)
        : Text.rich(TextSpan(style: texte(11.5, c: kG, w: FontWeight.w600), children: [TextSpan(text: '${euros(f.paye)} / '), TextSpan(text: euros(f.reste), style: f.reste > 0 ? texte(11.5, w: FontWeight.w800) : null)]), textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis);
    final cells = <Widget>[
      SizedBox(width: 74, child: th ? Text('N°', style: st) : Text(f.ref, style: titre(14), maxLines: 1, overflow: TextOverflow.ellipsis)),
      const SizedBox(width: 8),
      Expanded(
        child: th
            ? Text('Client', style: st)
            : Text.rich(TextSpan(children: [TextSpan(text: f.client, style: texte(12.5, w: FontWeight.w700)), if (f.devisRef.isNotEmpty) TextSpan(text: '  devis ${f.devisRef}', style: texte(11, c: kG, w: FontWeight.w600))]), maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      const SizedBox(width: 8),
      SizedBox(width: 42, child: th ? Text('Date', style: st) : Text(_dfJ(f.date), style: texte(12.5))),
      const SizedBox(width: 8),
      SizedBox(width: 82, child: th ? Text('Total TTC', style: st, textAlign: TextAlign.right) : Text(_eurS(f.ttc), style: titre(14), textAlign: TextAlign.right, maxLines: 1)),
      const SizedBox(width: 8),
      SizedBox(width: 116, child: th ? Text('Payé / reste', style: st, textAlign: TextAlign.right) : py(f)),
      const SizedBox(width: 8),
      SizedBox(width: 116, child: Align(alignment: Alignment.centerRight, child: th ? Text('Statut', style: st) : _St2(f.statut))),
    ];
    return Container(
      decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: kV, spreadRadius: 3)]) : null,
      child: Material(
      color: th ? kN : rg ? const Color(0xFFFFF1EF) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: th || on ? kN : rg ? const Color(0xFFF0B8B0) : kBord, width: on ? 2 : 1.5)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: th
            ? null
            : () {
                e.selF = f.cle;
                e.maj();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(children: cells),
        ),
      ),
    ));
  }

  List<(String, String, String)> _etapesF(_Fa f) {
    if (f.avoir) {
      return [
        ('ok', 'Avoir de ${euros(f.ttc.abs())}', f.factureRef.isNotEmpty ? 'sur la facture ${f.factureRef}' : ''),
        ('ok', f.mode == 'credit' ? 'Rendu en cagnotte d’impression' : 'Remboursé', f.sortie == 'origine' ? 'par l’encaissement d’origine' : _libMoy[f.sortie] ?? ''),
      ];
    }
    final P = f.v2 ? ((f.doc?['paiements'] as List?) ?? []).whereType<Map>().toList() : f.acomptes.whereType<Map>().toList();
    final E = <(String, String, String)>[
      for (final (i, p) in P.indexed) ('ok', '${i == P.length - 1 && f.payee ? 'Payé' : 'Acompte'} ${euros(_dfN(p['montant']))}', '${(_libMoy['${p['moyen']}'] ?? '${p['moyen'] ?? ''}').replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase())}${_dfHm(p['date'] ?? p['le']).isEmpty ? '' : ' · ${_dfHm(p['date'] ?? p['le'])}'}'),
    ];
    if (f.payee && P.isEmpty) E.add(('ok', 'Payée ${euros(f.ttc)}', _libMoy[f.moyen] ?? ''));
    if (!f.payee && !f.annulee) {
      E.add(('on', 'Reste ${euros(f.reste)}', 'À encaisser (CB, espèces, chèque ou virement)'));
      E.add(('', 'Facture confirmée', 'dès que le reste est payé · la date de la facture ne change pas'));
    }
    if (f.annulee) E.add(('ko', 'Annulée par un avoir', ''));
    return E;
  }

  Widget _panneauF(_Fa f) => Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _corpsF(f)),
      );

  List<Widget> _corpsF(_Fa f) => [
        Align(alignment: Alignment.centerLeft, child: _St2(f.statut)),
        const SizedBox(height: 8),
        Text('${f.ref} · ${f.client.isEmpty ? 'Client' : f.client}', style: titre(21)),
        const SizedBox(height: 3),
        Text('Du ${_dfJ(f.date)}${f.devisRef.isNotEmpty ? ' · depuis le devis ${f.devisRef}' : ''} · ${euros(f.ttc.abs())} TTC', style: texte(12.5, c: kG, w: FontWeight.w600)),
        const SizedBox(height: 10),
        _Sv(_etapesF(f)),
        const SizedBox(height: 10),
        Wrap(spacing: 7, runSpacing: 7, children: [
          _Gk('Voir le PDF', () => Api.ouvrirPdf(f.pdf, f.ref), ic: Icons.description_outlined),
          if (f.v2 && !f.avoir) _Gk('Bon de commande', () => e.bonCommande(f.id), ic: Icons.assignment_outlined),
          if (f.enCours) _Gk('Encaisser à l’atelier', () => _encaisser(f), ic: Icons.euro_rounded, ton: 'v'),
          if (!f.avoir && !f.annulee && (!f.v2 || f.payee)) _Gk('Faire un avoir', () => _avoir(f), ic: Icons.undo_rounded),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14)),
          child: Text.rich(TextSpan(style: texte(12, c: const Color(0xFF33402E)), children: [
            TextSpan(text: 'Le client voit tout : ', style: texte(12, c: const Color(0xFF33402E), w: FontWeight.w800)),
            TextSpan(text: f.avoir ? 'son avoir, dans son espace client (site et appli).' : 'sa facture, ce qu’il a payé et le reste, dans son espace client (site et appli).'),
          ])),
        ),
      ];

  // ——————————————— Factures différées
  Widget _difGrand() {
    final o = e.diffOuverts.where((d) => e._cherche([(d['client'] as Map?)?['nom']])).toList(), f = e.diffFaites.where((d) => e._cherche([(d['client'] as Map?)?['nom'], d['ref']])).toList();
    final m = e.moisOuvert, dern = e.diffDernier, x = e.diffSel;
    final avant2027 = DateTime.now().isBefore(DateTime(2027));
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: e.charger,
            child: ListView(children: [
              _dfMsg(e),
              _Sec('Brouillons du mois · ${_nomMois(m)}', aide: 'chaque commande s’ajoute au brouillon du client'),
              const SizedBox(height: 8),
              _rangDif(null, false),
              const SizedBox(height: 8),
              if (o.isEmpty) _vide(avant2027 ? 'Les comptes différés démarrent à la signature de la charte 2027 (au plus tard le 1er janvier 2027).' : 'Aucun brouillon ce mois-ci.'),
              for (final d in o) _rangDif(d, d['id'] == x?['id']),
              if (dern.isNotEmpty) ...[
                const SizedBox(height: 8),
                _Sec('Factures du 1er ${_seulMois(_moisApres(dern))} · ${_nomMois(dern)}', aide: 'à payer au plus tard le 3 ${_seulMois(_moisApres(dern))}'),
                const SizedBox(height: 8),
                _rangDif(null, false),
                const SizedBox(height: 8),
                for (final d in f) _rangDif(d, d['id'] == x?['id']),
              ],
              const SizedBox(height: 16),
            ]),
          ),
        ),
        const SizedBox(width: 18),
        SizedBox(width: 390, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 16, right: 6), child: x == null ? _vide('Choisis un compte en différé pour voir son détail.') : _panneauDif(x))),
      ]),
    );
  }

  String _sousDif(Map d) {
    final f = d['differe'] as Map, n = (f['sources'] as List? ?? []).length, et = Df.etatDiff(d).$1;
    if (f['cloture'] == null) return '$n commande${n > 1 ? 's' : ''}';
    final P = (d['paiements'] as List? ?? []).whereType<Map>().toList();
    return '${d['ref']}${d['statut'] == 'confirmee' ? ' · payée le ${_dfJ(P.isEmpty ? null : P.last['date'])}' : et == 'En retard' ? ' · échéance dépassée' : ' · au plus tard le ${_dfJ('${f['echeance']}T12:00:00Z')}'}';
  }

  Widget _rangDif(Map? d, bool on) {
    final th = d == null, st = texte(12, c: kN, w: FontWeight.w700), t = (d?['totaux'] as Map?) ?? {};
    final cells = <Widget>[
      Expanded(child: th ? Text('Client', style: st) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${(d['client'] as Map?)?['nom'] ?? ''}', style: titre(13.5), maxLines: 1, overflow: TextOverflow.ellipsis), Text(_sousDif(d), style: texte(11.5, c: kG), maxLines: 2)])),
      const SizedBox(width: 10),
      SizedBox(width: 84, child: Text(th ? 'TTC' : euros(_dfN(t['brut'])), style: th ? st : texte(12.5), textAlign: TextAlign.right)),
      const SizedBox(width: 10),
      SizedBox(width: 92, child: Text(th ? 'Remise 10 %' : '– ${euros(_dfN(t['remise']))}', style: th ? st : texte(12.5, c: kVt), textAlign: TextAlign.right)),
      const SizedBox(width: 10),
      SizedBox(width: 96, child: Text(th ? 'Net à payer' : euros(_dfN(t['ttc'])), style: th ? st : titre(13.5), textAlign: TextAlign.right)),
      const SizedBox(width: 10),
      SizedBox(width: 128, child: Align(alignment: Alignment.centerRight, child: th ? Text('État', style: st) : _St2(Df.etatDiff(d).$1, ton: Df.etatDiff(d).$2))),
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: th ? 0 : 8),
      child: Container(
        decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: kV, spreadRadius: 3)]) : null,
        child: Material(
        color: th ? kV : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: th || on ? kV : kBord, width: on ? 2 : 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: th
              ? null
              : () {
                  e.selDif = '${d['id']}';
                  e.maj();
                },
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), child: Row(children: cells)),
        ),
      ),
    ));
  }

  List<Widget> _corpsDif(Map d) {
    final f = d['differe'] as Map, t = (d['totaux'] as Map?) ?? {}, ouvert = f['cloture'] == null, suivant = _seulMois(_moisApres('${f['mois']}'));
    final et = Df.etatDiff(d), brut = e.brutMois(d), pas = ouvert ? 1 : d['statut'] == 'confirmee' ? 2 : et.$1 == 'En retard' ? 4 : 3;
    Widget tot(String a, String b, [Color c = kN]) => Padding(padding: const EdgeInsets.only(top: 6), child: Row(children: [Expanded(child: Text(a, style: texte(12.5, c: c))), Text(b, style: texte(12.5, c: c))]));
    Widget li(int n, InlineSpan s) => Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 20, height: 20, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: n == pas ? kV : const Color(0xFFEEF1EA)), child: Text('$n', style: titre(10.5))),
            const SizedBox(width: 9),
            Expanded(child: Text.rich(TextSpan(style: texte(11.5, c: const Color(0xFF33402E)), children: [s]))),
          ]),
        );
    final b = texte(11.5, c: const Color(0xFF33402E), w: FontWeight.w800);
    return [
      Align(alignment: Alignment.centerLeft, child: _St2('${et.$1} · ${_nomMois('${f['mois']}').split(' ').first}', ton: et.$2)),
      const SizedBox(height: 8),
      Text('${(d['client'] as Map?)?['nom'] ?? ''}', style: titre(21)),
      Text('Compte en différé · facture le 1er du mois', style: texte(12.5, c: kG, w: FontWeight.w600)),
      const SizedBox(height: 8),
      for (final l in (d['lignes'] as List? ?? []).whereType<Map>())
        Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EA)))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${l['nom']}${_dfN(l['qte']) > 1 ? ' · ${'${l['qte']}'.replaceAll('.', ',')} ex.' : ''}', style: texte(13, w: FontWeight.w700)),
                Text('${_dfJ(l['le'] ?? d['date'])}${RegExp(r'^[A-Z]{2,}').hasMatch('${l['source'] ?? ''}') ? ' · ${l['source']}' : ''}', style: texte(11.5, c: kG)),
              ]),
            ),
            Text(euros(l['montant'] != null ? _dfN(l['montant']) : _dfN(l['prix']) * _dfN(l['qte'])), style: texte(12.5)),
          ]),
        ),
      tot('Total TTC', euros(_dfN(t['brut']))),
      tot(f['autres'] != null ? 'Remise' : 'Remise différée 10 %', '– ${euros(_dfN(t['remise']))}', kVt),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
        child: Row(children: [
          Expanded(child: Text(ouvert ? 'Facture du 1er $suivant' : d['statut'] == 'confirmee' ? 'Payée' : 'À payer au plus tard le 3 $suivant', style: titre(14, c: kN))),
          Text(euros(_dfN(t['ttc'])), style: titre(22, c: kN)),
        ]),
      ),
      const SizedBox(height: 10),
      Text('Plafond du mois : ${euros(brut)} sur ${euros(_plafondDiff)}', style: texte(12, c: kG, w: FontWeight.w700)),
      const SizedBox(height: 6),
      ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: (brut / _plafondDiff).clamp(0, 1).toDouble(), minHeight: 8, backgroundColor: const Color(0xFFEEF1EA), color: brut > _plafondDiff ? _dfRouge : kV)),
      const SizedBox(height: 10),
      li(1, const TextSpan(text: 'Pendant le mois : brouillon, rien à payer.')),
      li(2, TextSpan(children: [TextSpan(text: 'Le 1er', style: b), const TextSpan(text: ' : facture définitive numérotée, envoyée par e-mail et visible dans l’espace client.')])),
      li(3, TextSpan(children: [const TextSpan(text: 'À payer '), TextSpan(text: 'au plus tard le 3', style: b), const TextSpan(text: '.')])),
      li(4, const TextSpan(text: 'Ensuite : en retard, pénalités, compte suspendu.')),
      const SizedBox(height: 8),
      Align(alignment: Alignment.centerLeft, child: _Gk(ouvert ? 'Voir le brouillon (PDF)' : 'Voir la facture (PDF)', () => Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/pdf', '${d['ref'] ?? 'brouillon'}'), ic: Icons.description_outlined)),
    ];
  }

  Widget _panneauDif(Map d) => Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _corpsDif(d)),
      );

  // ======================================================= actions (mêmes chemins que la Gestion web)
  Future<void> _acompteRecu(Map d, String moyen) async {
    final t = (d['totaux'] as Map?) ?? {};
    final lib = const {'virement_instantane': 'par virement', 'carte': 'en CB à l’atelier', 'especes': 'en espèces'}[moyen] ?? '';
    if (!await _dfConfirmer(context, 'Acompte reçu', 'Acompte de ${euros(_dfN(t['acompte']))} reçu $lib pour ${d['ref']} (${(d['client'] as Map?)?['nom'] ?? ''}) ?${d['commandeId'] != null ? '\nLa commande part en Production.' : ''}', oui: 'Acompte reçu')) return;
    await e.act('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/acompte-recu', {'moyen': moyen}, ok: 'Acompte de ${d['ref']} pointé${d['commandeId'] != null ? ' : la commande part en Production.' : '.'}');
  }

  Future<void> _envoyerReste(Map d) async {
    final id = '${d['id']}', ch = e.choixR[id] ?? '${(d['resteDemande'] as Map?)?['choix'] ?? 'cb'}';
    final r = await e.act('/api/documents-v2/${Uri.encodeComponent(id)}/reste', {'choix': ch});
    final env = r?.json is Map ? (r!.json as Map)['envoi'] as Map? : null;
    if (r != null) e.dire('Demande envoyée : ${env?['mail'] == true ? 'mail' : 'pas de mail'}${env?['appli'] != null && env?['appli'] != 0 && env?['appli'] != false ? ' + appli' : ''}.');
  }

  Future<void> _resteRecu(Map d) async {
    final t = (d['totaux'] as Map?) ?? {};
    if (!await _dfConfirmer(context, 'Reste reçu', 'Reste de ${euros(_dfN(t['resteApresAcompte']))} reçu pour ${d['ref']} ?', oui: 'Reste reçu')) return;
    await e.act('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/acompte-recu', {'moyen': 'virement', 'nature': 'reste'}, ok: 'Reste de ${d['ref']} pointé.');
  }

  Future<void> _virementRecu(Map d) async {
    final t = (d['totaux'] as Map?) ?? {};
    if (!await _dfConfirmer(context, 'Virement reçu', 'Virement reçu pour ${d['ref']} (${(d['client'] as Map?)?['nom'] ?? ''}) : ${euros(_dfN(t['reste']))} ?\nLa facture est encaissée en virement.', oui: 'Virement reçu')) return;
    await e.act('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/encaisser', {'moyen': 'virement', 'montant': ''}, ok: 'Facture ${d['ref']} encaissée en virement.');
  }

  Future<void> _supprimerBrouillon(Map d) async {
    if (!await _dfConfirmer(context, 'Supprimer le brouillon', 'Supprimer ce brouillon de facture ? Il n’a pas de numéro et aucun paiement : rien n’est perdu côté comptabilité. Impossible à annuler.', oui: 'Supprimer')) return;
    await e.act('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/supprimer', {}, ok: 'Brouillon supprimé.');
  }

  Future<void> _chorusDeposer(Map d) async {
    final c = d['chorus'] as Map;
    if (!await _dfConfirmer(context, 'Déposer sur Chorus Pro', '${d['ref']} · ${(d['client'] as Map?)?['nom'] ?? ''} · ${euros(_dfN((d['totaux'] as Map?)?['ttc']))}\nCode service : ${c['service'] ?? '—'} · Engagement : ${c['engagement'] ?? '—'}\nUne fois déposée, la facture ne peut plus être modifiée.', oui: 'Déposer')) return;
    await e.act('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/chorus-deposer', {}, ok: 'Facture ${d['ref']} déposée sur Chorus Pro.');
  }

  Future<void> _chorusVirement(Map d) async {
    if (!await _dfConfirmer(context, 'Virement reçu via Chorus Pro', 'Virement reçu via Chorus Pro pour ${d['ref']} : ${euros(_dfN((d['totaux'] as Map?)?['reste']))} ?\nLa facture est encaissée en virement.', oui: 'Virement reçu')) return;
    await e.act('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/encaisser', {'moyen': 'virement', 'via': 'chorus'}, ok: 'Facture ${d['ref']} encaissée (virement Chorus Pro).');
  }

  Future<void> _validerDevisDe(Map dl) async {
    if (!await _dfConfirmer(context, 'Valider le devis', 'Valider ce devis ? Il part en production.', oui: 'Valider')) return;
    await e.act('/api/documents-v2/${Uri.encodeComponent('${dl['id']}')}/valider', {}, ok: 'Devis validé : la commande est dans Production.');
  }

  /// Fenêtre « Encaisser » : 2 choix (totalité ou acompte, puis moyen), puis le bouton
  Future<void> _encaisser(_Fa? f) async {
    if (f == null) return;
    var acompte = false, moyen = 'cb', err = '', occupe = false;
    final mt = TextEditingController();
    final reste = f.reste > 0 ? f.reste : f.ttc;
    await _fenetreDf<void>(
      context,
      titre_: '${f.paye > 0 ? 'Encaisser le solde' : 'Encaisser'} · ${f.ref}',
      corps: (c, set) {
        final large = MediaQuery.of(c).size.width >= kLarge;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _rs(large ? '${f.client} · total ${euros(f.ttc)} · déjà payé ${euros(f.paye)}' : f.client, 'Reste ${euros(reste)}'),
          const SizedBox(height: 12),
          const _Eta(1, 'Ce que le client paie', ok: true),
          const SizedBox(height: 8),
          _grille(2, [
            _Gc(on: !acompte, ic: large ? Icons.check_rounded : null, t: f.paye > 0 ? 'Le solde' : 'La totalité', s: large ? '${euros(reste)} · la facture passe en « Payée »' : euros(reste), onTap: () => set(() => acompte = false)),
            _Gc(on: acompte, ic: large ? Icons.account_balance_wallet_outlined : null, t: 'Un acompte', s: large ? 'le reste sera à encaisser' : 'montant à saisir', onTap: () => set(() => acompte = true)),
          ]),
          if (acompte) ...[
            const SizedBox(height: 8),
            TextField(
              controller: mt,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: texte(15, w: FontWeight.w700),
              decoration: InputDecoration(
                hintText: 'Montant de l’acompte (€)',
                suffixText: '€',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBordBouton, width: 1.5)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kV, width: 2)),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const _Eta(2, 'Moyen de paiement'),
          const SizedBox(height: 8),
          _grille(large ? 4 : 2, [
            for (final x in const [('cb', Icons.credit_card_rounded, 'Carte'), ('especes', Icons.payments_outlined, 'Espèces'), ('cheque', Icons.request_quote_outlined, 'Chèque'), ('virement', Icons.account_balance_outlined, 'Virement')])
              _Gc(on: moyen == x.$1, ic: x.$2, t: x.$3, centre: large, onTap: () => set(() => moyen = x.$1)),
          ]),
          if (large) ...[const SizedBox(height: 12), const _Info('La date de la facture ne change pas. Le client reçoit sa facture confirmée dans son espace.')],
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err, style: texte(13, c: _dfRouge, w: FontWeight.w700))),
        ]);
      },
      pied: (c, set) => [
        if (MediaQuery.of(c).size.width >= kLarge) _BoutonB('Annuler', () => Navigator.pop(c)),
        _BoutonV(acompte ? 'Enregistrer l’acompte' : 'Encaisser ${euros(reste)}', () async {
          set(() {
            occupe = true;
            err = '';
          });
          final r = await e.encaisser(f, moyen: moyen, acompte: acompte, montant: mt.text);
          if (r == null) {
            if (c.mounted) Navigator.pop(c);
            return;
          }
          set(() {
            occupe = false;
            err = r;
          });
        }, ic: Icons.euro_rounded, occupe: occupe, plein: MediaQuery.of(c).size.width < kLarge),
      ],
    );
    mt.dispose();
  }

  /// Les sorties d'un avoir (fenêtre « Faire un avoir ») : l'encaissement d'origine s'il est connu, puis les 4 autres
  List<(String, IconData, String, String)> _sorties(_Fa? f) {
    final o = f != null && _libMoy[f.moyen] != null ? f.moyen : '';
    return [
      if (o.isNotEmpty) ('origine', Icons.undo_rounded, 'Encaissement d’origine', 'Payé à l’origine par ${_libMoy[o]} : le client est remboursé de la même façon.'),
      ('credit', Icons.account_balance_wallet_outlined, 'Cagnotte d’impression', 'Le montant s’ajoute à sa cagnotte, utilisable sur sa prochaine commande'),
      ('especes', Icons.payments_outlined, 'Espèces', 'Remboursé en espèces à l’atelier'),
      ('carte', Icons.credit_card_rounded, 'Carte bancaire', 'Remboursé sur sa carte bancaire'),
      ('virement', Icons.account_balance_outlined, 'Virement', 'Remboursé par virement'),
    ];
  }

  /// Fenêtre « Faire un avoir » : la facture, le montant, la sortie
  Future<void> _avoir(_Fa? choisie, {String? sortie}) async {
    // côté serveur, l'avoir se fait sur une facture confirmée (payée)
    final base = e.factures.where((x) => !x.avoir && !x.annulee && (!x.v2 || x.payee)).toList();
    if (base.isEmpty) return e.dire('Aucune facture sur laquelle faire un avoir.', ok: false);
    var f = choisie != null && base.any((x) => x.cle == choisie.cle) ? base.firstWhere((x) => x.cle == choisie.cle) : base.first;
    double max(_Fa x) => r2(x.ttc - x.avoirTtc);
    final mt = TextEditingController(text: max(f).toStringAsFixed(2).replaceAll('.', ','));
    var s = sortie ?? _sorties(f).first.$1, err = '', occupe = false;
    await _fenetreDf<void>(
      context,
      titre_: 'Faire un avoir',
      corps: (c, set) {
        final large = MediaQuery.of(c).size.width >= kLarge, S = _sorties(f);
        if (!S.any((x) => x.$1 == s)) s = S.first.$1;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Eta(1, 'La facture', ok: true),
          const SizedBox(height: 8),
          PopupMenuButton<String>(
            tooltip: 'Choisir la facture',
            color: Colors.white,
            constraints: const BoxConstraints(maxHeight: 360, minWidth: 300),
            onSelected: (k) => set(() {
              f = base.firstWhere((x) => x.cle == k);
              mt.text = max(f).toStringAsFixed(2).replaceAll('.', ',');
            }),
            itemBuilder: (_) => [for (final x in base.take(80)) PopupMenuItem(value: x.cle, child: Text('${x.ref} · ${x.client} · ${euros(max(x))}', style: texte(13.5, w: FontWeight.w600)))],
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(child: Text('${f.ref} · ${f.client}', style: texte(15, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(f.payee ? euros(max(f)) : 'reste ${euros(f.reste)}', style: texte(12.5, c: kG)),
                const SizedBox(width: 4),
                const Icon(Icons.expand_more_rounded, size: 18, color: kG),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          const _Eta(2, 'Montant de l’avoir (TTC)', ok: true),
          const SizedBox(height: 8),
          TextField(
            controller: mt,
            readOnly: f.v2,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: texte(15, w: FontWeight.w700),
            decoration: InputDecoration(
              suffixText: f.v2 ? 'totalité' : '€',
              suffixStyle: texte(12.5, c: kG),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBordBouton, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kV, width: 2)),
            ),
          ),
          const SizedBox(height: 12),
          const _Eta(3, 'Sortie de l’avoir'),
          const SizedBox(height: 8),
          _grille(large ? 2 : 1, [for (final x in S) _Gc(on: s == x.$1, ic: x.$2, t: x.$3, s: x.$4, onTap: () => set(() => s = x.$1))]),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err, style: texte(13, c: _dfRouge, w: FontWeight.w700))),
        ]);
      },
      pied: (c, set) => [
        if (MediaQuery.of(c).size.width >= kLarge) _BoutonB('Annuler', () => Navigator.pop(c)),
        _BoutonV('Créer l’avoir · ${euros(_num(mt.text))}', () async {
          set(() {
            occupe = true;
            err = '';
          });
          final r = await e.faireAvoir(f, s, _num(mt.text));
          if (r == null) {
            if (c.mounted) Navigator.pop(c);
            return;
          }
          set(() {
            occupe = false;
            err = r;
          });
        }, ic: Icons.undo_rounded, occupe: occupe, plein: MediaQuery.of(c).size.width < kLarge),
      ],
    );
    mt.dispose();
  }

  // ======================================================= téléphone
  Widget _tel() {
    final o = e.onglet, haut = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(14, haut + 6, 14, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              BoutonRond(Icons.close_rounded, () => Nav.aller('accueil'), taille: 36, aide: 'Quitter'),
              const SizedBox(width: 10),
              Expanded(child: Text('Facture', style: titre(19))),
              ValueListenableBuilder<int>(valueListenable: Cloche.nonLues, builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, () => ouvrirClocheTel(context), taille: 36, badge: n, aide: 'Notifications')),
            ]),
            const SizedBox(height: 8),
            _OngTel([('enc', 'À encaisser', e.nbAEnc > 0 ? e.nbAEnc : null), ('fa', 'Factures et avoirs', null), ('dif', 'Différées', null)], o, _onglet, seg: true),
            if (o == 'fa') ...[
              const SizedBox(height: 8),
              _OngTel([for (final p in _pils) (p.$1, p.$2, null)], e.fF, (k) {
                e.fF = k;
                e.maj();
              }),
            ],
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: e.charger,
            child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [_dfMsg(e), ...(o == 'enc' ? _encTel() : o == 'fa' ? _faTel() : _difTel())]),
          ),
        ),
        if (o == 'enc') _basTelDf(context, [_BoutonV('Encaisser une vente', () => Nav.aller('prisecommande'), ic: Icons.add_rounded, plein: true, haut: 50)]),
        if (o == 'fa') _basTelDf(context, [_BoutonV('Faire un avoir', () => _avoir(e.factureSel), ic: Icons.undo_rounded, plein: true, haut: 50)]),
      ]),
    );
  }

  String _nomC(Map d) => '${(d['client'] as Map?)?['nom'] ?? ''}';

  List<Widget> _encTel() {
    final A = e.acomptesAttendus, R = e.restes, F = e.aEncaisser;
    return [
      _Sec('Acomptes attendus', n: A.length, taille: 16),
      const SizedBox(height: 8),
      if (A.isEmpty) _vide('Aucun acompte en attente.'),
      for (final d in A)
        _Dcard(rf: '${d['ref']}', nom: _nomC(d), mt: euros(_dfN((d['totaux'] as Map?)?['acompte'])), bas: d['commandeId'] != null ? 'Validé · acompte attendu' : 'Envoyé · attend le client', plus: [
          Row(children: [
            Expanded(child: _Gk('Virement reçu', () => _acompteRecu(d, 'virement_instantane'), ic: Icons.account_balance_outlined, ton: 'v', large: true)),
            const SizedBox(width: 8),
            Expanded(child: _Gk('Autre moyen', () => _autreMoyen(d), ic: Icons.more_horiz_rounded, large: true)),
          ]),
        ]),
      const SizedBox(height: 4),
      _Sec('Reste à payer', n: R.length, taille: 16),
      const SizedBox(height: 8),
      if (R.isEmpty) _vide('Rien à envoyer pour le moment.'),
      for (final d in R)
        _Dcard(rf: '${d['ref']}', nom: _nomC(d), mt: euros(_dfN((d['totaux'] as Map?)?['resteApresAcompte'])), bas: 'En production ou terminée', plus: [
          _tuiles(d, tel: true),
          Row(children: [
            Expanded(child: _Gk((d['resteDemande'] != null) ? 'Renvoyer la demande' : 'Envoyer la demande', () => _envoyerReste(d), ic: Icons.send_outlined, ton: 'v', large: true)),
            const SizedBox(width: 8),
            _Gk('Reçu', () => _resteRecu(d), ic: Icons.check_rounded),
          ]),
        ]),
      const SizedBox(height: 4),
      _Sec('Factures à encaisser', n: F.length, taille: 16),
      const SizedBox(height: 8),
      if (F.isEmpty) _vide(e.pret ? 'Aucune facture à encaisser.' : 'Chargement…'),
      for (final d in F)
        _Dcard(
          rf: '${d['ref'] ?? 'Brouillon'}',
          nom: _nomC(d),
          mt: euros(_dfN((d['totaux'] as Map?)?['reste'])),
          bas: '${_dfJ(d['date'])} · ${d['chorus'] is Map ? 'Chorus Pro' : Df.rouge(d) ? 'délai dépassé, mail parti' : 'reste à payer'}',
          rg: Df.rouge(d),
          on: false,
          onTap: () => d['chorus'] is Map ? _feuilleChorus(d) : _encaisser(e.faDe(d)),
        ),
      const SizedBox(height: 4),
      _repli('faites', 'Dernières factures encaissées', 'Actions dans le menu', [for (final d in e.encaissees) _rangFaite(d)], 'Aucune facture encaissée.'),
      const SizedBox(height: 8),
      _repli('dons', 'Derniers dons', 'Hors chiffre d’affaires', [for (final x in e.dons.take(8)) _rangDon(x)], e.donsKo ? 'Liste des dons indisponible pour le moment.' : 'Aucun don enregistré.'),
    ];
  }

  Future<void> _autreMoyen(Map d) => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Acompte ${d['ref']} reçu…', style: titre(18)),
              const SizedBox(height: 12),
              _Gk('Payé en CB à l’atelier', () {
                Navigator.pop(c);
                _acompteRecu(d, 'carte');
              }, ic: Icons.credit_card_rounded, haut: 46, large: true),
              const SizedBox(height: 8),
              _Gk('Payé en espèces', () {
                Navigator.pop(c);
                _acompteRecu(d, 'especes');
              }, ic: Icons.payments_outlined, haut: 46, large: true),
              const SizedBox(height: 8),
              _Gk('Voir le PDF', () => Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/pdf', '${d['ref']}'), ic: Icons.description_outlined, ton: 'g', haut: 46, large: true),
            ]),
          ),
        ),
      );

  Future<void> _feuilleChorus(Map d) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: kFond,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        builder: (c) => SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: ListenableBuilder(listenable: e, builder: (_, __) => _carteChorus(e.docs.where((x) => x['id'] == d['id']).firstOrNull ?? d)))),
      );

  List<Widget> _faTel() {
    final X = e.facturesFiltrees();
    return [
      if (X.isEmpty) _vide(e.pret ? 'Aucune facture ici.' : 'Chargement des factures…'),
      for (final f in X)
        _Dcard(
          rf: f.ref,
          nom: f.client,
          mt: _eurS(f.ttc),
          bas: '${_dfJ(f.date)} · ${f.avoir ? (f.mode == 'credit' ? 'rendu en cagnotte' : 'remboursé') : '${euros(f.paye)} / ${euros(f.reste)}'}',
          statut: f.statut,
          rg: f.echue && f.enCours,
          on: f.cle == e.selF,
          onTap: () {
            e.selF = f.cle;
            e.maj();
            _feuilleF(f);
          },
        ),
    ];
  }

  Future<void> _feuilleF(_Fa f) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: const Color(0xFFD3D9CE), borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 12),
              ..._corpsF(f),
            ]),
          ),
        ),
      );

  List<Widget> _difTel() {
    final o = e.diffOuverts, f = e.diffFaites, m = e.moisOuvert, dern = e.diffDernier;
    Widget carte(Map d) {
      final t = (d['totaux'] as Map?) ?? {}, et = Df.etatDiff(d);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBord, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.white,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
              builder: (c) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: _corpsDif(d)))),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [Expanded(child: Text('${(d['client'] as Map?)?['nom'] ?? ''}', style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis)), Text(euros(_dfN(t['ttc'])), style: titre(17))]),
                const SizedBox(height: 4),
                Row(children: [Expanded(child: Text('${_sousDif(d)} · remise – ${euros(_dfN(t['remise']))}', style: texte(12.5, c: kG), maxLines: 2)), const SizedBox(width: 8), _St2(et.$1, ton: et.$2)]),
              ]),
            ),
          ),
        ),
      );
    }

    return [
      _Sec('Brouillons · ${_nomMois(m)}', n: o.length, taille: 16),
      const SizedBox(height: 8),
      if (o.isEmpty) _vide(DateTime.now().isBefore(DateTime(2027)) ? 'Les comptes différés démarrent à la signature de la charte 2027 (au plus tard le 1er janvier 2027).' : 'Aucun brouillon ce mois-ci.'),
      for (final d in o) carte(d),
      if (dern.isNotEmpty) ...[
        const SizedBox(height: 4),
        _Sec('Factures du 1er ${_seulMois(_moisApres(dern))}', n: f.length, taille: 16),
        const SizedBox(height: 8),
        for (final d in f) carte(d),
      ],
      const SizedBox(height: 6),
      Text('Le 1er du mois, chaque brouillon devient la facture définitive, toute seule.', style: texte(12.5, c: kG, w: FontWeight.w600)),
    ];
  }
}
