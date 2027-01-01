import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide showDialog, showModalBottomSheet;
import 'api.dart';
import 'j_commun.dart';
import 'theme.dart';

/// Module « Rachat de cartouches » (maquette I validée le 02/01/2027), à part de la Production.
/// Onglets : À contrôler · Étiquettes à envoyer · Carton Valor'ink · Envois passés · Tarif.
/// Serveur : rachat.js (/api/rachat/admin…). Le client est payé uniquement en bon d'achat, après le contrôle de l'atelier.
class RachatEcran extends StatefulWidget {
  final bool large;
  const RachatEcran({super.key, required this.large});
  @override
  State<RachatEcran> createState() => _RachatEcranState();
}

Map _m(Object? x) => x is Map ? x : const {};
List<Map> _l(Object? x) => x is List ? x.whereType<Map>().toList() : const [];
num _n(Object? x) => x is num ? x : num.tryParse('$x') ?? 0;

class _RachatEcranState extends State<RachatEcran> {
  int onglet = 0;
  bool charge = true, occupe = false;
  Map d = {};
  String q = '', msg = '', err = '';
  List<Map> tarifL = [];

  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    final r = await Api.get('/api/rachat/admin');
    if (!mounted) return;
    setState(() {
      charge = false;
      d = _m(r.json);
    });
    if (onglet == 4) chercherTarif();
  }

  Future<void> chercherTarif() async {
    final r = await Api.get('/api/rachat/admin/tarif?q=${Uri.encodeComponent(q)}');
    if (mounted) setState(() => tarifL = _l(_m(r.json)['items']));
  }

  List<Map> get aControler => _l(d['aControler']);
  List<Map> get etiquettes => _l(d['etiquettes']);
  Map get carton => _m(d['carton']);
  List<Map> get lots => _l(d['lots']);

  String _comment(Map x) => switch ('${x['statut']}') {
        'etiquette_envoyee' => 'Étiquette envoyée · colis attendu',
        'etiquette' => 'Étiquette de retour à envoyer',
        _ => x['origine'] == 'atelier' ? 'Rachat à l’atelier' : 'Rapporte à l’atelier',
      };
  String _vides(List<Map> L) => L.map((l) => '${l['qte']} × ${l['marque']} ${l['modele']}${l['type'] == 'compatible' ? ' (compatible)' : ''}').join(' · ');

  // ---------- onglets ----------
  String _origine(Map x) {
    final c = x['commandes'] is List ? (x['commandes'] as List) : const [];
    final o = x['origine'] == 'appli' ? 'appli' : x['origine'] == 'atelier' ? 'atelier' : 'site';
    return c.isEmpty ? 'Rachat seul · $o' : 'Commande ${c.join(', ')} · $o';
  }

  Widget _liste(List<Map> L, {bool etiq = false}) {
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    final large = widget.large;
    Widget cel(String t, int f, {bool fort = false, TextAlign a = TextAlign.left, Color c = kN}) => Expanded(flex: f, child: Text(t, textAlign: a, maxLines: 2, overflow: TextOverflow.ellipsis, style: texte(13.5, c: c, w: fort ? FontWeight.w700 : FontWeight.w500)));
    final table = Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kTrait)),
      clipBehavior: Clip.antiAlias,
      child: ListView(children: [
        if (large)
          Container(
            decoration: const BoxDecoration(color: Color(0xFFFAFBF9), border: Border(bottom: BorderSide(color: kTrait2))),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(children: [
              for (final (t, f, a) in [('CLIENT', 3, TextAlign.left), ('VIDES DÉCLARÉES', 4, TextAlign.left), ('COMMENT', 3, TextAlign.left), ('ORIGINE', 4, TextAlign.left), (etiq ? '' : 'BON PRÉVU', 2, TextAlign.right)]) Expanded(flex: f, child: Text(t, textAlign: a, style: texte(11, c: kG).copyWith(letterSpacing: .3))),
              SizedBox(width: etiq ? 170 : 120),
            ]),
          ),
        if (L.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text(etiq ? 'Aucune étiquette de retour à envoyer.' : 'Rien à contrôler pour le moment.', style: texte(13.5, c: kG))),
        for (final x in L)
          InkWell(
            onTap: etiq ? null : () => controler(x),
            child: Container(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: large
                  ? Row(children: [
                      cel('${_m(x['client'])['nom'] ?? 'Client'}', 3, fort: true),
                      cel(_vides(_l(x['lignes'])), 4),
                      cel(_comment(x), 3),
                      cel(_origine(x), 4),
                      cel(etiq ? '' : euros(_n(_m(x['totaux'])['bon'])), 2, fort: true, a: TextAlign.right),
                      SizedBox(width: etiq ? 170 : 120, child: Align(alignment: Alignment.centerRight, child: etiq ? JBouton('Étiquette envoyée', occupe ? null : () => etiquetteEnvoyee(x), haut: 30) : JBouton('Contrôler ›', () => controler(x), haut: 30))),
                    ])
                  : Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${_m(x['client'])['nom'] ?? 'Client'}', style: texte(14, w: FontWeight.w700)),
                        Text(_vides(_l(x['lignes'])), style: texte(12.5)),
                        Text('${_comment(x)} · ${_origine(x)}', style: texte(12, c: kG)),
                      ])),
                      const SizedBox(width: 8),
                      etiq ? JBouton('Envoyée', occupe ? null : () => etiquetteEnvoyee(x), haut: 30) : Text(euros(_n(_m(x['totaux'])['bon'])), style: texte(14, w: FontWeight.w700)),
                    ]),
            ),
          ),
      ]),
    );
    const cote = Column(children: [
      _Parcours(),
      SizedBox(height: 14),
      NoteVerte('La Production ne change pas : sur une commande avec des vides, elle affiche seulement « ♻ 1 vide déclarée » avec un lien vers ce module.'),
    ]);
    return RefreshIndicator(
      color: kN,
      onRefresh: charger,
      child: large ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: table), const SizedBox(width: 24), const SizedBox(width: 360, child: cote)]) : table,
    );
  }

  Widget _carton() {
    final L = _l(carton['lignes']), T = _m(carton['totaux']);
    return ListView(children: [
      JKpis([
        JKpi(nombre(_n(T['vides'])), 'vides dans le carton'),
        JKpi(euros(_n(T['valorink'])), 'Valor’ink doit te payer'),
        if (widget.large) JKpi(euros(_n(T['bon'])), 'bons d’achat donnés'),
        if (widget.large) JKpi(euros(_n(T['valorink']) - _n(T['bon'])), 'ton bénéfice'),
      ]),
      const SizedBox(height: 12),
      JTitre('Carton pour Valor’ink', taille: 16, droite: Wrap(spacing: 8, children: [
        JBouton('Listing PDF', L.isEmpty ? null : () => pdf(), haut: 30, ic: Icons.picture_as_pdf_outlined),
        JBouton('Fichier Excel', L.isEmpty ? null : () => excel(), haut: 30, ic: Icons.table_chart_outlined),
        JBouton('Marquer comme envoyé', L.isEmpty || occupe ? null : envoyer, haut: 30, style: JStyle.vert),
      ])),
      const SizedBox(height: 8),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: NoteVerte(msg)),
      if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(err, style: texte(13, c: Colors.red.shade800))),
      if (L.isEmpty) Text('Le carton est vide : les vides contrôlées arrivent ici.', style: texte(13.5, c: kG)) else _tableCarton(L),
      const SizedBox(height: 12),
      const NoteVerte('1. Télécharge le listing PDF et le fichier Excel. 2. Compte les vides dans le carton et coche le listing. 3. Importe le fichier Excel sur le site de Valor’ink. 4. « Marquer comme envoyé ».'),
    ]);
  }

  Widget _tableCarton(List<Map> L) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kTrait)),
        child: Column(children: [
          _entete(const ['RÉFÉRENCE', 'NOM', 'PRIX', 'QTÉ', 'TOTAL']),
          for (final l in L) _ligneT(['${l['ref']}', '${l['nom']}', euros(_n(l['prix'])), '${l['qte']}', euros(_n(l['prix']) * _n(l['qte']))]),
        ]),
      );
  Widget _entete(List<String> t) => Container(
        color: const Color(0xFFFAFBF9),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [for (var i = 0; i < t.length; i++) Expanded(flex: i == 1 ? 5 : 2, child: Text(t[i], textAlign: i >= 2 ? TextAlign.right : TextAlign.left, style: texte(11, c: kG)))]),
      );
  Widget _ligneT(List<String> t) => Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: kTrait2))),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(children: [for (var i = 0; i < t.length; i++) Expanded(flex: i == 1 ? 5 : 2, child: Text(t[i], textAlign: i >= 2 ? TextAlign.right : TextAlign.left, style: texte(13, w: i == 3 ? FontWeight.w700 : FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis))]),
      );

  Widget _lots() => ListView(children: [
        if (lots.isEmpty) Text('Aucun envoi pour le moment.', style: texte(13.5, c: kG)),
        for (final l in lots)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: JC(
              child: Row(children: [
                const JIcone(Icons.inventory_2_outlined, doux: true),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Lot ${l['numero']} · envoyé le ${jDate('${l['le']}')}', style: titre(14.5, w: FontWeight.w700)),
                  Text('${nombre(_n(_m(l['totaux'])['vides']))} vides · ${euros(_n(_m(l['totaux'])['valorink']))} attendus de Valor’ink', style: texte(12.5, c: kG)),
                ])),
                JBouton('PDF', () => pdf(lot: '${l['id']}'), haut: 30),
                const SizedBox(width: 6),
                JBouton('Excel', () => excel(lot: '${l['id']}'), haut: 30),
              ]),
            ),
          ),
      ]);

  Widget _tarif() {
    final t = _m(d['tarif']);
    return ListView(children: [
      JTitre('Tarif de rachat', taille: 16, droite: JBouton('Importer le tableau Valor’ink', occupe ? null : importer, haut: 30, ic: Icons.upload_file_outlined)),
      const SizedBox(height: 4),
      Text(t.isEmpty ? 'Aucun tableau importé : importe le fichier Excel de Valor’ink.' : '${t['fichier']} · importé le ${jDate('${t['maj']}')} · ${t['modeles']} modèles rachetés', style: texte(12.5, c: kG)),
      const SizedBox(height: 10),
      if (msg.isNotEmpty && onglet == 4) Padding(padding: const EdgeInsets.only(bottom: 8), child: NoteVerte(msg)),
      if (err.isNotEmpty && onglet == 4) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(err, style: texte(13, c: Colors.red.shade800))),
      SizedBox(
        height: 34,
        child: TextField(
          onChanged: (v) {
            q = v;
            chercherTarif();
          },
          style: texte(13.5),
          decoration: const InputDecoration(hintText: 'Numéro écrit sur la cartouche : 540, 305, 302…', prefixIcon: Icon(Icons.search, size: 18), isDense: true),
        ),
      ),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kTrait)),
        child: Column(children: [
          _entete(const ['MODÈLE', 'ÉCRIT SUR LA CARTOUCHE', 'MARQUE : TU PAIES', 'VALOR’INK', 'COMPATIBLE']),
          for (var i = 0; i < tarifL.length; i++) ...[
            if (i == 0 || tarifL[i]['marque'] != tarifL[i - 1]['marque'])
              Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(12, 12, 12, 4), decoration: const BoxDecoration(border: Border(top: BorderSide(color: kTrait2))), child: Text('${tarifL[i]['marque']}'.toUpperCase(), style: titre(12, c: const Color(0xFF3B423A), w: FontWeight.w600))),
            _ligneT([
              '${tarifL[i]['modele']}',
              '${tarifL[i]['libelle']}',
              _n(tarifL[i]['marqueMontant']) > 0 ? euros(_n(tarifL[i]['marqueMontant'])) : '—',
              _n(tarifL[i]['marquePrix']) > 0 ? euros(_n(tarifL[i]['marquePrix'])) : '—',
              _n(tarifL[i]['compatMontant']) > 0 ? euros(_n(tarifL[i]['compatMontant'])) : '—',
            ]),
          ],
        ]),
      ),
      const SizedBox(height: 10),
      const NoteVerte('Tu gardes 0,50 € par vide (40 % sur les petits prix), et jamais plus de 2,50 € par cartouche vide. Moins de 0,50 € chez Valor’ink : pas repris.'),
    ]);
  }

  // ---------- actions ----------
  Future<void> etiquetteEnvoyee(Map x) async {
    setState(() => occupe = true);
    final r = await Api.post('/api/rachat/admin/${x['id']}/etiquette', {});
    if (!mounted) return;
    setState(() => occupe = false);
    if (!r.ok) return message(context, r.erreur);
    charger();
  }

  Future<void> pdf({String lot = ''}) async {
    final e = await Api.ouvrirPdf('/api/rachat/admin/listing.pdf${lot.isEmpty ? '' : '?lot=$lot'}', 'listing-valorink${lot.isEmpty ? '' : '-$lot'}');
    if (e != null && mounted) message(context, e);
  }

  Future<void> excel({String lot = ''}) async {
    final b = await Api.octets('/api/rachat/admin/export.xlsx${lot.isEmpty ? '' : '?lot=$lot'}');
    if (!mounted) return;
    if (b == null) return message(context, 'Le fichier Excel n’a pas pu être préparé.');
    final nom = 'valorink-${lot.isEmpty ? jIso(DateTime.now()) : lot}.xlsx';
    try {
      final r = await FilePicker.platform.saveFile(dialogTitle: 'Télécharger', fileName: nom, bytes: b);
      if (mounted && r != null) message(context, 'Fichier Excel rangé dans Téléchargements : importe-le sur le site de Valor’ink.');
    } catch (_) {
      await Api.ouvrirOctets(b, nom);
    }
  }

  Future<void> envoyer() async {
    if (!await jConfirmer(context, 'Carton envoyé à Valor’ink ?', 'Les vides du carton passent dans « Envois passés ». Tu retrouves le PDF et le fichier Excel de cet envoi.', oui: 'Marquer comme envoyé')) return;
    setState(() { occupe = true; msg = ''; err = ''; });
    final r = await Api.post('/api/rachat/admin/envoyer', {});
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok) {
        msg = 'Lot ${_m(_m(r.json)['lot'])['numero']} envoyé.';
      } else {
        err = r.erreur;
      }
    });
    charger();
  }

  Future<void> importer() async {
    final f = (await FilePicker.platform.pickFiles(withData: true, type: FileType.custom, allowedExtensions: ['xlsx']))?.files.firstOrNull;
    if (f == null || f.bytes == null) return;
    setState(() { occupe = true; msg = ''; err = ''; });
    final r = await Api.envoyerBrut('/api/rachat/admin/tarif?nom=${Uri.encodeComponent(f.name)}', f.bytes!, 'application/octet-stream');
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok) {
        final j = _m(r.json);
        msg = 'Tableau importé : ${j['total']} cartouches, ${j['repris']} rachetées (${j['modeles']} modèles).';
      } else {
        err = r.erreur;
      }
    });
    charger();
  }

  Future<void> controler(Map x) async {
    final ok = await ouvrirPage<bool>(context, (_) => _Controle(dossier: x, large: widget.large));
    if (ok == true) charger();
  }

  Future<void> rachatSeul() async {
    final cli = await ouvrirPage<Map>(context, (_) => const _ChoixClient());
    if (cli == null || !mounted) return;
    final r = await Api.post('/api/rachat/admin/seul', {'client': cli['numero']});
    if (!mounted) return;
    if (!r.ok) return message(context, r.erreur);
    await controler(_m(_m(r.json)['dossier']));
    charger();
  }

  @override
  Widget build(BuildContext context) {
    final n1 = aControler.length, n2 = etiquettes.length, n3 = _n(_m(carton['totaux'])['vides']).toInt();
    return JPage(
      large: widget.large,
      onglets: Row(children: [
        Expanded(
          child: JOnglets([('À contrôler', n1), ('Étiquettes à envoyer', n2), ('Carton Valor’ink', n3), ('Envois passés', 0), ('Tarif', 0)], onglet, (i) {
            setState(() { onglet = i; msg = ''; err = ''; });
            if (i == 4) chercherTarif();
          }, large: widget.large),
        ),
        JBouton('+ Rachat seul', rachatSeul, haut: 30, style: JStyle.vert),
      ]),
      aide: 'Payé en bon d’achat, seulement après ton contrôle.',
      corps: switch (onglet) { 0 => _liste(aControler), 1 => _liste(etiquettes, etiq: true), 2 => _carton(), 3 => _lots(), _ => _tarif() },
    );
  }
}

class _Parcours extends StatelessWidget {
  const _Parcours();
  @override
  Widget build(BuildContext context) => const CadreResume('Le parcours d’une vide', [
        LigneR('1. Déclarée', 'site, appli ou rachat seul'),
        LigneR('2. Reçue', 'atelier ou colis avec étiquette'),
        LigneR('3. Contrôlée', 'bon d’achat créé'),
        LigneR('4. Carton Valor’ink', 'listing PDF + fichier Excel'),
        LigneR('5. Envoyée', 'Envois passés'),
      ]);
}

/// Contrôle d'un rachat (pleine page) : vides reçues et bonnes, vides en plus, puis Valider (bon d'achat) ou Refuser
class _Controle extends StatefulWidget {
  final Map dossier;
  final bool large;
  const _Controle({required this.dossier, required this.large});
  @override
  State<_Controle> createState() => _ControleState();
}

class _ControleState extends State<_Controle> {
  late final List<Map> L;
  final qtes = <String, TextEditingController>{};
  List<Map> res = [];
  bool occupe = false;
  String err = '';
  Map? client;

  @override
  void initState() {
    super.initState();
    L = [for (final l in _l(widget.dossier['lignes'])) {...l, 'declare': l['qte']}];
    for (final l in L) {
      qtes['${l['ref']}'] = TextEditingController(text: '${l['qte']}');
    }
  }

  num get totalBon => L.fold<num>(0, (s, l) => s + _n(l['montant']) * (int.tryParse(qtes['${l['ref']}']?.text ?? '') ?? 0));
  num get totalVi => L.fold<num>(0, (s, l) => s + _n(l['prix']) * (int.tryParse(qtes['${l['ref']}']?.text ?? '') ?? 0));
  int get nb => L.fold<int>(0, (s, l) => s + (int.tryParse(qtes['${l['ref']}']?.text ?? '') ?? 0));

  Future<void> chercher(String q) async {
    if (q.trim().length < 2) return setState(() => res = []);
    final r = await Api.get('/api/rachat/admin/lignes?q=${Uri.encodeComponent(q)}');
    if (mounted) setState(() => res = _l(_m(r.json)['items']));
  }

  void ajouter(Map x) {
    final k = '${x['ref']}';
    if (qtes.containsKey(k)) {
      qtes[k]!.text = '${(int.tryParse(qtes[k]!.text) ?? 0) + 1}';
    } else {
      L.add({...x, 'declare': 0});
      qtes[k] = TextEditingController(text: '1');
    }
    setState(() => res = []);
  }

  Future<void> valider() async {
    setState(() { occupe = true; err = ''; });
    final r = await Api.post('/api/rachat/admin/${widget.dossier['id']}/valider', {
      'lignes': [for (final l in L) {'ref': l['ref'], 'qte': int.tryParse(qtes['${l['ref']}']?.text ?? '') ?? 0}],
      if (client != null) 'client': client!['numero'],
    });
    if (!mounted) return;
    if (r.ok) return Navigator.pop(context, true);
    setState(() { occupe = false; err = r.erreur; });
  }

  Future<void> refuser() async {
    if (!await jConfirmer(context, 'Refuser ce rachat ?', 'Aucun bon d’achat ne sera créé.', oui: 'Refuser')) return;
    final r = await Api.post('/api/rachat/admin/${widget.dossier['id']}/refuser', {});
    if (!mounted) return;
    if (r.ok) return Navigator.pop(context, true);
    setState(() => err = r.erreur);
  }

  @override
  Widget build(BuildContext context) {
    final cli = _m(widget.dossier['client']);
    final sansFiche = '${cli['numero'] ?? ''}'.isEmpty;
    return PageF(
      fil: 'Rachat de cartouches',
      titre: Text('Vérifier les vides · ${cli['nom'] ?? ''}', style: titre(19, w: FontWeight.w600)),
      boutons: [
        JBouton('Annuler', () => Navigator.pop(context), haut: 32),
        JBouton('Refuser le rachat', occupe ? null : refuser, haut: 32),
        JBouton('Valider et créer le bon', occupe || nb == 0 ? null : valider, haut: 32, style: JStyle.vert),
      ],
      resume: Column(children: [
        CadreResume('Bon d’achat', [
          LigneR('Vides validées', '$nb'),
          LigneR('Bon d’achat', euros(totalBon)),
          const LigneR('Utilisable', 'prochaine commande'),
          LigneR('Valor’ink te paiera', euros(totalVi)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
            child: Row(children: [Expanded(child: Text('Ton bénéfice', style: texte(13.5, c: kG))), Text(euros(totalVi - totalBon), style: texte(13.5, c: kVt, w: FontWeight.w700))]),
          ),
          const SizedBox(height: 8),
        ]),
        const SizedBox(height: 14),
        NoteVerte('Le client reçoit un mail et une notification : « Ta vide est validée, ton bon d’achat de ${euros(totalBon)} t’attend sur ta prochaine commande. »'),
      ]),
      corps: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (sansFiche) ...[
          const TitreSection('Client'),
          Row(children: [
            Expanded(child: Text(client == null ? '${cli['nom'] ?? 'Client'} · ${cli['email'] ?? ''} · la fiche client sera retrouvée par son adresse e-mail' : 'Fiche ${client!['numero']} · ${client!['nom'] ?? ''}', style: texte(13, c: kG))),
            JBouton('Choisir la fiche', () async {
              final c = await ouvrirPage<Map>(context, (_) => const _ChoixClient());
              if (c != null) setState(() => client = c);
            }, haut: 30),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1, color: kTrait2)),
        ],
        TitreSection(widget.dossier['origine'] == 'atelier' ? 'Vides apportées à l’atelier' : 'Vides déclarées par le client'),
        Container(
          decoration: BoxDecoration(border: Border.all(color: kTrait), borderRadius: BorderRadius.circular(8)),
          child: Column(children: [
            Container(
              color: const Color(0xFFFAFBF9),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                Expanded(flex: 5, child: Text('CARTOUCHE', style: texte(11, c: kG))),
                Expanded(flex: 2, child: Text('TYPE', style: texte(11, c: kG))),
                Expanded(flex: 2, child: Text('DÉCLARÉES', textAlign: TextAlign.right, style: texte(11, c: kG))),
                Expanded(flex: 3, child: Text('REÇUES ET BONNES', textAlign: TextAlign.right, style: texte(11, c: kG))),
                Expanded(flex: 2, child: Text('PRIX', textAlign: TextAlign.right, style: texte(11, c: kG))),
                Expanded(flex: 2, child: Text('TOTAL', textAlign: TextAlign.right, style: texte(11, c: kG))),
              ]),
            ),
            for (final l in L)
              Container(
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: kTrait2))),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                child: Row(children: [
                  Expanded(flex: 5, child: Text('${l['marque']} ${l['modele']}', style: texte(13), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Expanded(flex: 2, child: Text(l['type'] == 'compatible' ? 'Compatible / rema' : 'De marque', style: texte(12.5, c: kG))),
                  Expanded(flex: 2, child: Text('${l['declare'] ?? 0}', textAlign: TextAlign.right, style: texte(13))),
                  Expanded(
                    flex: 3,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: 64,
                        height: 30,
                        child: TextField(controller: qtes['${l['ref']}'], keyboardType: TextInputType.number, textAlign: TextAlign.right, style: texte(13.5, w: FontWeight.w700), onChanged: (_) => setState(() {}), decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6))),
                      ),
                    ),
                  ),
                  Expanded(flex: 2, child: Text(euros(_n(l['montant'])), textAlign: TextAlign.right, style: texte(13))),
                  Expanded(flex: 2, child: Text(euros(_n(l['montant']) * (int.tryParse(qtes['${l['ref']}']?.text ?? '') ?? 0)), textAlign: TextAlign.right, style: texte(13, w: FontWeight.w700))),
                ]),
              ),
          ]),
        ),
        const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: Divider(height: 1, color: kTrait2)),
        const TitreSection('Vides en plus apportées aujourd’hui'),
        SizedBox(
          height: 34,
          child: TextField(onChanged: chercher, style: texte(13.5), decoration: const InputDecoration(hintText: 'Numéro de la cartouche (540, 305…)', prefixIcon: Icon(Icons.search, size: 18), isDense: true)),
        ),
        for (final x in res)
          InkWell(
            onTap: () => ajouter(x),
            child: Container(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(children: [
                Expanded(child: Text('${x['nom']}', style: texte(13), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(euros(_n(x['montant'])), style: texte(13, w: FontWeight.w700)),
                const SizedBox(width: 8),
                const Icon(Icons.add, size: 18),
              ]),
            ),
          ),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err, style: texte(13, c: Colors.red.shade800))),
      ]),
    );
  }
}

/// Choix de la fiche client (rachat seul, ou rachat d'un client sans fiche)
class _ChoixClient extends StatefulWidget {
  const _ChoixClient();
  @override
  State<_ChoixClient> createState() => _ChoixClientState();
}

class _ChoixClientState extends State<_ChoixClient> {
  List<Map> tous = [];
  String q = '';
  @override
  void initState() {
    super.initState();
    Api.get('/api/clients-v2/admin').then((r) {
      if (mounted) setState(() => tous = _l(_m(r.json)['clients']));
    });
  }

  String _nom(Map c) => [c['nom'], c['prenom']].where((x) => x != null && '$x'.isNotEmpty).join(' ');

  @override
  Widget build(BuildContext context) {
    final n = q.toLowerCase();
    final L = tous.where((c) => n.isEmpty || '${_nom(c)} ${c['numero']} ${c['email']}'.toLowerCase().contains(n)).take(40).toList();
    return PageF(
      fil: 'Rachat de cartouches ›',
      titre: Text('Choisir le client', style: titre(19, w: FontWeight.w600)),
      boutons: [JBouton('Annuler', () => Navigator.pop(context), haut: 32)],
      corps: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 34, child: TextField(autofocus: true, onChanged: (v) => setState(() => q = v), style: texte(13.5), decoration: const InputDecoration(hintText: 'Nom, numéro CLI ou e-mail', prefixIcon: Icon(Icons.search, size: 18), isDense: true))),
        const SizedBox(height: 8),
        for (final c in L)
          InkWell(
            onTap: () => Navigator.pop(context, {'numero': c['numero'], 'nom': _nom(c)}),
            child: Container(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Row(children: [
                SizedBox(width: 80, child: Text('${c['numero']}', style: texte(12.5, c: kG))),
                Expanded(child: Text(_nom(c), style: texte(13.5, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text('${c['email'] ?? ''}', style: texte(12.5, c: kG)),
              ]),
            ),
          ),
      ]),
    );
  }
}
