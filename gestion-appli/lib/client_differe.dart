part of 'prisecommande.dart';

// Maquette 2.2-F (validée le 24/12/2026) : menu « Client différé ».
// Maquette 2.2-H : le menu s'ouvre sur la LISTE des comptes (filtres, recherche, état au bout de la ligne) ; on touche une ligne → le détail.
// La signature se fait dans une fenêtre fixe (plus de page qui défile sous le doigt), ou sur le téléphone (VersTel).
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
  String filtre = 'tous', q = '';
  String? attenteId;   // signature envoyée sur le téléphone, en attente
  Timer? sondage;

  @override
  void initState() {
    super.initState();
    charger();
    VersTel.signal.addListener(_tel);
    if (!Cli.e.pret) Cli.e.charger().then((_) { if (mounted) setState(() {}); });
  }

  @override
  void dispose() {
    VersTel.signal.removeListener(_tel);
    sondage?.cancel();
    super.dispose();
  }

  void _tel() => _verifierTel();

  /// Téléphone : une signature demandée par le Chromebook ? On ouvre le compte et la fenêtre de signature.
  bool _ouverte = false;
  Future<void> _verifierTel() async {
    if (_ouverte) return;
    final L = await VersTel.enAttente(type: 'signature');
    if (!mounted || L.isEmpty) return;
    final d = L.last, x = comptes.where((y) => '${y['numero']}' == '${d['cle']}').firstOrNull;
    if (x == null) return;
    setState(() {
      sel = '${x['numero']}';
      msg = '';
      ok = '';
    });
    if ((x['faites'] as num? ?? 0) == 3) await signerIci(demande: '${d['id']}');
  }

  /// Chromebook : envoie la signature sur le téléphone, puis attend (toutes les 3 s)
  Future<void> signerTelephone() async {
    final x = c;
    if (x == null) return;
    final (id, alerte) = await VersTel.demander(type: 'signature', libelle: '${x['nom']}', corps: 'Charte de ${x['nom']}', menu: 'clientdiffere', cle: '${x['numero']}');
    if (!mounted) return;
    setState(() {
      attenteId = id;
      msg = id == null ? alerte : '';
      ok = id != null && alerte.isNotEmpty ? alerte : '';
    });
    sondage?.cancel();
    if (id == null) return;
    sondage = Timer.periodic(const Duration(seconds: 3), (_) async {
      final r = await Api.get('/api/gestion/vers-telephone/${Uri.encodeComponent(id)}');
      if (!mounted || !r.ok || r.json is! Map) return;
      final e = '${r.json['etat']}';
      if (e == 'attente') return;
      sondage?.cancel();
      setState(() {
        attenteId = null;
        ok = e == 'fait' ? 'Signé sur le téléphone : le compte différé est ouvert.' : '';
        msg = e == 'expire' ? 'La demande a expiré (30 min) : renvoyez-la.' : '';
      });
      await charger();
    });
  }

  Future<void> annulerTelephone() async {
    final id = attenteId;
    sondage?.cancel();
    setState(() => attenteId = null);
    if (id != null) await Api.post('/api/gestion/vers-telephone/${Uri.encodeComponent(id)}/annuler', {});
  }

  Future<void> charger() async {
    final r = await Api.get('/api/clients-v2/admin/differe-suivi');
    if (!mounted) return;
    setState(() {
      charge = false;
      if (r.ok && r.json is Map) {
        comptes = [for (final c in (r.json['comptes'] as List? ?? [])) if (c is Map) c];
        msg = msg.startsWith('Signez') ? '' : msg;
      } else {
        msg = r.erreur;
      }
    });
    _chargerFiche();
    _verifierTel();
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

  /// Fenêtre fixe de signature ; `demande` = id d'une demande venue du Chromebook (marquée faite après)
  Future<void> signerIci({String? demande}) async {
    final x = c, s = x?['signataire'] as Map?;
    if (x == null || s == null) return;
    _ouverte = true;
    final png = await showDialog<String>(context: context, barrierDismissible: false, builder: (_) => _FenetreSignature(nom: '${x['nom']}', sous: 'signée par le client le ${jh((x['etapes'] as Map?)?['signee']).split(' à ').first}'));
    _ouverte = false;
    if (png == null || !mounted) return;
    final oui = await showDialog<bool>(
      context: context,
      builder: (k) => AlertDialog(
        title: Text('Signer la charte de ${x['nom']} ?', style: titre(18)),
        content: Text('Le compte différé s’ouvre et le PDF signé par les deux part au client. On ne peut plus revenir en arrière.', style: texte(14)),
        actions: [TextButton(onPressed: () => Navigator.pop(k, false), child: const Text('Annuler')), FilledButton(onPressed: () => Navigator.pop(k, true), child: const Text('Signer'))],
      ),
    );
    if (oui != true) return;
    await act('Charte signée : le compte différé est ouvert.', () => Api.post('/api/clients-v2/admin/${Uri.encodeComponent('${x['numero']}')}/chartes/${Uri.encodeComponent('${s['id']}')}/atelier', {'image': png, 'nom': 'Atelier Mika'}));
    if (demande != null && msg.isEmpty) await Api.post('/api/gestion/vers-telephone/${Uri.encodeComponent(demande)}/fait', {});
  }

  Future<void> pdf() async {
    final x = c, s = x?['signataire'] as Map?;
    if (x == null) return;
    String? e;
    if (s != null) {
      e = await Api.ouvrirPdf('/api/clients-v2/admin/${Uri.encodeComponent('${x['numero']}')}/chartes/${Uri.encodeComponent('${s['id']}')}/pdf', 'charte-2027-${x['numero']}.pdf');
    } else if (x['ancienne'] is Map) {
      e = await Api.ouvrirPdf('${(x['ancienne'] as Map)['pdf']}', 'charte-2027-${x['numero']}.pdf');
    }
    if (e != null && mounted) setState(() => msg = e!);   // avant : l'erreur passait inaperçue
  }

  // ——— écran
  @override
  Widget build(BuildContext context) {
    final large = widget.large;
    final x = c;
    return Container(
      color: kFond,
      child: charge
          ? const Center(child: CircularProgressIndicator(color: kN))
          : RefreshIndicator(
              onRefresh: charger,
              child: ListView(padding: EdgeInsets.all(large ? 24 : 14), children: [
                if (large) Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [Container(width: 7, height: 26, margin: const EdgeInsets.only(right: 10), transform: Matrix4.skewX(-0.3), color: kV), Text('Client différé', style: titre(26))])),
                if (x != null)
                  Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    _BoutonB('← Tous les comptes', () {
                      setState(() {
                        sel = null;
                        msg = '';
                        ok = '';
                      });
                    }, haut: 42),
                    Text('${x['nom']}', style: titre(20)),
                    Text('n° ${x['numero']}', style: texte(13, c: kG)),
                    _badge(_etat(x)),
                  ]),
                if (x == null && (Cli.e.nDemandes > 0 || Cli.e.rtd.isNotEmpty || Cli.e.plf.isNotEmpty))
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
                  comptes.isEmpty ? _carte(Text('Aucun compte différé pour le moment. Passe un client en « Compte différé » dans sa fiche (Clients › Coordonnées), puis envoie-lui la charte.', style: texte(14, c: kG))) : _liste(large)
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

  // ——— 2.2-H : la liste des comptes
  String _etat(Map x) {
    final f = (x['faites'] as num? ?? 0).toInt();
    return f >= 4 ? 'contrat' : f == 3 ? 'signer' : f >= 1 ? 'attente' : 'envoyer';
  }

  Widget _badge(String e) {
    final (t, fond, bord, coul) = switch (e) {
      'signer' => ('✍️ À signer', const Color(0xFFFFF1E0), _orange, const Color(0xFFB35F00)),
      'contrat' => ('✓ Sous contrat', kV, kN, kN),
      'attente' => ('⏳ En attente du client', Colors.white, kN, kN),
      _ => ('✉️ Charte à envoyer', kFond, const Color(0xFFB7BFB2), kG),
    };
    return Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: fond, border: Border.all(color: bord, width: 2), borderRadius: BorderRadius.circular(10)), child: Text(t, style: titre(13, c: coul)));
  }

  String _sousLigne(Map x) {
    final e = (x['etapes'] as Map?) ?? {};
    String j(Object? iso) => jh(iso).split(' à ').first;
    switch (_etat(x)) {
      case 'contrat':
        return 'ouvert le ${j(e['atelier'] ?? (x['atelier'] as Map?)?['signeLe'])}';
      case 'signer':
        return 'signée par le client le ${j(e['signee'])}';
      case 'attente':
        return e['lue'] != null ? 'charte lue le ${j(e['lue'])}, pas encore signée' : 'charte envoyée le ${j(e['envoyee'])}${e['ouverte'] != null ? ', lien ouvert' : ', pas encore lue'}';
      default:
        return 'charte pas encore envoyée';
    }
  }

  Widget _liste(bool large) {
    String sans(Object? v) => '${v ?? ''}'.toLowerCase();
    final n = <String, int>{'tous': comptes.length};
    for (final x in comptes) {
      n[_etat(x)] = (n[_etat(x)] ?? 0) + 1;
    }
    const ordre = {'signer': 0, 'attente': 1, 'envoyer': 2, 'contrat': 3};
    final L = comptes.where((x) => (filtre == 'tous' || _etat(x) == filtre) && (q.isEmpty || sans(x['nom']).contains(sans(q)) || sans(x['numero']).contains(sans(q)))).toList()
      ..sort((a, b) => (ordre[_etat(a)]! - ordre[_etat(b)]!) != 0 ? ordre[_etat(a)]! - ordre[_etat(b)]! : sans(a['nom']).compareTo(sans(b['nom'])));
    Widget puce(String k, String t) {
      final on = filtre == k;
      return InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: () => setState(() => filtre = k),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(color: on ? kN : Colors.white, border: Border.all(color: on ? kN : kBord, width: 1.5), borderRadius: BorderRadius.circular(99)),
          child: Text('$t · ${n[k] ?? 0}', style: texte(13, c: on ? kV : kN, w: FontWeight.w700)),
        ),
      );
    }

    Widget barres(Map x) {
      final f = (x['faites'] as num? ?? 0).toInt();
      return Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++) Container(width: 22, height: 7, margin: const EdgeInsets.only(right: 4), decoration: BoxDecoration(color: i <= f ? kV : i == f + 1 && f == 3 ? _orange : kBord, borderRadius: BorderRadius.circular(4))),
      ]);
    }

    String plaf(Map x) => _etat(x) == 'envoyer' && x['reglement'] != 'differe' ? '—' : '${_mil(((x['plafond'] as num?) ?? 1000).round())} €';
    Widget ligne(Map x) {
      final e = _etat(x);
      final ini = '${x['nom'] ?? '?'}'.trim().split(RegExp(r'\s+')).where((m) => m.isNotEmpty).take(2).map((m) => m[0].toUpperCase()).join();
      final av = Container(width: 38, height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(11)), child: Text(ini, style: titre(14, c: kV)));
      final nom = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['nom']}', style: titre(15.5), overflow: TextOverflow.ellipsis), Text('${x['numero']} · ${_sousLigne(x)}', style: texte(12.5, c: kG), overflow: TextOverflow.ellipsis)]);
      return InkWell(
        onTap: () {
          setState(() {
            sel = '${x['numero']}';
            onglet = 'plafond';
            msg = '';
            ok = '';
          });
          _chargerFiche();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(color: e == 'signer' ? const Color(0xFFFFFAF2) : Colors.white, border: const Border(top: BorderSide(color: Color(0xFFE6E9E3)))),
          child: large
              ? Row(children: [
                  av,
                  const SizedBox(width: 12),
                  Expanded(flex: 16, child: nom),
                  Expanded(flex: 10, child: Align(alignment: Alignment.centerLeft, child: barres(x))),
                  SizedBox(width: 130, child: Text(plaf(x), style: texte(14))),
                  SizedBox(width: 200, child: Align(alignment: Alignment.centerRight, child: _badge(e))),
                ])
              : Row(children: [
                  av,
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [nom, const SizedBox(height: 6), barres(x)])),
                  const SizedBox(width: 8),
                  _badge(e),
                ]),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        puce('tous', 'Tous'),
        puce('signer', 'À signer par l’atelier'),
        puce('attente', 'En attente du client'),
        puce('contrat', 'Sous contrat'),
        puce('envoyer', 'Charte à envoyer'),
        SizedBox(
          width: large ? 300 : double.infinity,
          child: TextField(
            onChanged: (v) => setState(() => q = v.trim()),
            style: texte(14),
            decoration: InputDecoration(hintText: 'Chercher un compte…', prefixIcon: const Icon(Icons.search, size: 20), isDense: true, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBord))),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (large)
              Container(
                color: kFond,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(children: [
                  const SizedBox(width: 50),
                  Expanded(flex: 16, child: Text('COMPTE', style: texte(11.5, c: kG, w: FontWeight.w700))),
                  Expanded(flex: 10, child: Text('ÉTAPES', style: texte(11.5, c: kG, w: FontWeight.w700))),
                  SizedBox(width: 130, child: Text('PLAFOND', style: texte(11.5, c: kG, w: FontWeight.w700))),
                  SizedBox(width: 200, child: Text('ÉTAT', textAlign: TextAlign.right, style: texte(11.5, c: kG, w: FontWeight.w700))),
                ]),
              ),
            if (L.isEmpty) Padding(padding: const EdgeInsets.all(18), child: Text('Aucun compte ici.', style: texte(14, c: kG))),
            for (final x in L) ligne(x),
          ]),
        ),
      ),
      Padding(padding: const EdgeInsets.only(top: 8), child: Text('Touchez une ligne pour ouvrir le compte.', style: texte(12.5, c: kG))),
    ]);
  }

  String _mil(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ');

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
      LayoutBuilder(builder: (_, bc) {
        Widget choix(String ic, String t, String sous, bool on, VoidCallback? f) => Expanded(
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: on ? kN : kBord, width: on ? 3 : 1.5)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: f,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                    child: Column(children: [Text(ic, style: const TextStyle(fontSize: 32)), const SizedBox(height: 6), Text(t, textAlign: TextAlign.center, style: titre(16)), const SizedBox(height: 3), Text(sous, textAlign: TextAlign.center, style: texte(12.5, c: kG))]),
                  ),
                ),
              ),
            );
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          choix('🖊️', 'Signer ici', 'ouvre une fenêtre fixe, au doigt, au stylet ou à la souris', false, occupe ? null : () => signerIci()),
          if (widget.large) ...[
            const SizedBox(width: 12),
            choix('📱', 'Signer sur mon téléphone', 'notification sur l’appli Gestion, elle s’ouvre directement sur la signature', attenteId != null, occupe || attenteId != null ? null : signerTelephone),
          ],
        ]);
      }),
      if (attenteId != null)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFF1FFE5), border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, boxShadow: [BoxShadow(color: kV.withValues(alpha: .35), spreadRadius: 6)])),
            const SizedBox(width: 18),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Envoyé sur votre téléphone · en attente de la signature', style: titre(15.5)), Text('Touchez la notification « ✍️ Signature à faire ». Cet écran se met à jour tout seul dès que c’est signé.', style: texte(13, c: kG))])),
            const SizedBox(width: 10),
            _BoutonB('Annuler', annulerTelephone, haut: 42),
          ]),
        ),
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

/// 2.2-H : fenêtre fixe de signature. Le tracé se lit avec un Listener (événements bruts) : rien ne défile sous le doigt ou la souris.
class _FenetreSignature extends StatefulWidget {
  final String nom, sous;
  const _FenetreSignature({required this.nom, required this.sous});
  @override
  State<_FenetreSignature> createState() => _FenetreSignatureState();
}

class _FenetreSignatureState extends State<_FenetreSignature> {
  final traits = <List<Offset>>[];
  final cle = GlobalKey();
  String err = '';

  Future<String?> _png() async {
    if (traits.where((t) => t.length > 1).isEmpty) return null;
    final box = cle.currentContext?.findRenderObject() as RenderBox?;
    final s = box?.size ?? const Size(600, 220);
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

  @override
  Widget build(BuildContext context) {
    final tel = MediaQuery.of(context).size.width < 700;
    final corps = Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Signer la charte', style: titre(21))),
          InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.pop(context), child: Container(width: 38, height: 38, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kBord, width: 1.5)), child: const Icon(Icons.close_rounded, size: 20))),
        ]),
        const SizedBox(height: 4),
        Text('${widget.nom} · ${widget.sous}', style: texte(13, c: kG)),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            key: cle,
            decoration: BoxDecoration(color: const Color(0xFFF7F8F5), border: Border.all(color: const Color(0xFFB7BFB2), width: 2), borderRadius: BorderRadius.circular(16)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => setState(() {
                  err = '';
                  traits.add([e.localPosition]);
                }),
                onPointerMove: (e) => setState(() {
                  if (traits.isEmpty) traits.add([]);
                  traits.last.add(e.localPosition);
                }),
                child: CustomPaint(
                  painter: _Trait(traits),
                  child: Stack(children: [
                    Positioned(left: 18, right: 18, bottom: 40, child: Container(height: 1.5, color: const Color(0xFFCFD6CA))),
                    Positioned(left: 14, bottom: 12, child: Text(traits.isEmpty ? 'Signez ici · la page ne bouge pas' : '', style: texte(12.5, c: kG2))),
                  ]),
                ),
              ),
            ),
          ),
        ),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: texte(13.5, c: _rouge, w: FontWeight.w700))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _BoutonB('Effacer', () => setState(traits.clear), haut: 50)),
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              color: kV,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kN, width: 2)),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final p = await _png();
                  if (!mounted) return;
                  if (p == null) return setState(() => err = 'Signez dans le cadre avant de valider.');
                  Navigator.pop(context, p);
                },
                child: SizedBox(height: 50, child: Center(child: Text('Signer', style: titre(17)))),
              ),
            ),
          ),
        ]),
      ]),
    );
    if (tel) return Dialog.fullscreen(backgroundColor: Colors.white, child: SafeArea(child: corps));
    return Dialog(backgroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), child: SizedBox(width: 760, height: 520, child: corps));
  }
}
