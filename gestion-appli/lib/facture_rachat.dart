import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide showDialog;
import 'api.dart';
import 'formulaire.dart';
import 'j_commun.dart';
import 'theme.dart';

/// Facturation du rachat des vides (maquettes J, K, L validées le 01/01/2027).
/// J : le bon d'achat devient une ligne de remise sur la facture Tiime.
/// K : bon plus grand que la commande : facture à 0,00 € + avoir (gardé sur le compte ou remboursé).
/// L : après le dépôt des PDF Tiime, contrôle des montants puis envoi au client.
/// Serveur : facturation-tiime.js (/api/facturation/bon/:id, /depot, /commande/:id/documents).
class FactureRachat extends StatefulWidget {
  final String commande, client;
  const FactureRachat(this.commande, this.client, {super.key});
  @override
  State<FactureRachat> createState() => _FactureRachatState();
}

const _vert = Color(0xFF2F7A0C), _rouge = Color(0xFFB3261E), _or = Color(0xFF7A5B00), _orFond = Color(0xFFFFF6D6), _vertFond = Color(0xFFEAFBDD);

class _Doc {
  Uint8List? pdf;
  String nom = '';
  final numero = TextEditingController();
}

class _FactureRachatState extends State<FactureRachat> {
  Map? bon, docs;
  num caMois = 0;
  String? ko;
  bool occupe = false, parMail = true;
  String suite = 'garder', err = '';
  final fac = _Doc(), av = _Doc(), dv = _Doc();

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final id = Uri.encodeComponent(widget.commande);
    final r = await Api.get('/api/facturation/bon/$id'), d = await Api.get('/api/facturation/commande/$id/documents'), l = await Api.get('/api/facturation');
    if (!mounted) return;
    setState(() {
      if (r.ok) { bon = r.json as Map; } else { ko = r.erreur; }
      docs = d.ok ? d.json as Map : {'documents': []};
      caMois = l.ok ? ((l.json['mois'] as Map?)?['ttc'] as num? ?? 0) : 0;
    });
  }

  Map get rv => (bon?['rachat'] as Map?) ?? const {};
  List<Map> get documents => ((docs?['documents'] as List?) ?? const []).cast<Map>();
  Map? doc(String t) => documents.where((x) => x['type'] == t).firstOrNull;
  num n(dynamic v) => (v as num?) ?? 0;
  bool get avecAvoir => n(rv['avoir']) > 0.004;

  Future<void> _choisir(_Doc d, String prefixe) async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
    final f = r?.files.single;
    if (f == null || f.bytes == null) return;
    setState(() {
      d.pdf = f.bytes;
      d.nom = f.name;
      final m = RegExp('($prefixe[-_ ]?\\d{4}[-_ ]?\\d{2,6})', caseSensitive: false).firstMatch(f.name);
      if (m != null && d.numero.text.isEmpty) d.numero.text = m[1]!.replaceAll('_', '-').toUpperCase();
    });
  }

  Future<String?> _deposer(_Doc d, String type, num ttc) async {
    if (d.pdf == null) return null;
    if (d.numero.text.trim().isEmpty) return 'Indique le numéro ${type == 'avoir' ? 'de l’avoir' : type == 'devis' ? 'du devis' : 'de la facture'} Tiime.';
    final r = await Api.postLong('/api/facturation/depot', {'commandeId': widget.commande, 'type': type, 'numero': d.numero.text.trim(), 'ttc': ttc, 'suite': suite, 'nom': widget.client, 'pdf': base64Encode(d.pdf!)});
    return r.ok ? null : r.erreur;
  }

  Future<void> _toutDeposer() async {
    if (occupe) return;
    if (doc('facture') == null && fac.pdf == null) return setState(() => err = 'Glisse le PDF de la facture Tiime.');
    if (avecAvoir && doc('avoir') == null && av.pdf == null) return setState(() => err = 'Glisse aussi le PDF de l’avoir Tiime.');
    setState(() { occupe = true; err = ''; });
    String? e;
    if (dv.pdf != null && doc('devis') == null) e = await _deposer(dv, 'devis', n(rv['facture']));
    if (e == null && doc('facture') == null) e = await _deposer(fac, 'facture', n(rv['facture']));
    if (e == null && avecAvoir && doc('avoir') == null) e = await _deposer(av, 'avoir', n(rv['avoir']));
    if (!mounted) return;
    if (e != null) return setState(() { occupe = false; err = e!; });
    await _charger();
    if (mounted) setState(() => occupe = false);
  }

  Future<void> _envoyer() async {
    if (occupe) return;
    if (!parMail) return Navigator.pop(context, true);
    setState(() { occupe = true; err = ''; });
    for (final d in documents.where((x) => x['type'] != 'devis')) {
      final r = await Api.post('/api/facturation/${Uri.encodeComponent('${d['id']}')}/envoyer', {'mail': true, 'appli': true});
      if (!r.ok && mounted) { setState(() { occupe = false; err = r.erreur; }); return; }
    }
    if (mounted) Navigator.pop(context, true);
  }

  // ——— éléments de la maquette
  Widget _tag(String t, {bool orange = false, bool rouge = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: rouge ? const Color(0xFFFDECEA) : orange ? _orFond : _vertFond, borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: texte(11.5, c: rouge ? _rouge : orange ? _or : _vert, w: FontWeight.w600)),
      );

  Widget _num(String t, {bool ok = false}) => Container(
        width: 22, height: 22, alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? kV : Colors.white, border: Border.all(color: kN, width: 1.5)),
        child: ok ? const Icon(Icons.check_rounded, size: 13, color: kN) : Text(t, style: titre(12, w: FontWeight.w700)),
      );

  Widget _entete(List<(String, int, bool)> cols) => Container(
        color: const Color(0xFFFAFBF9),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(children: [for (final (t, f, d) in cols) Expanded(flex: f, child: Text(t, textAlign: d ? TextAlign.right : TextAlign.left, style: texte(11, c: const Color(0xFF8A9187), w: FontWeight.w500).copyWith(letterSpacing: .3)))]),
      );

  Widget _lignes() {
    final L = ((bon?['lignes'] as List?) ?? const []).cast<Map>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait))), child: _entete([('DÉSIGNATION', 8, false), ('QTÉ', 1, true), ('TOTAL TTC', 2, true)])),
      for (final l in L)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))),
          child: Row(children: [
            Expanded(flex: 8, child: Text('${l['nom']}', style: texte(13.5, c: n(l['ttc']) < 0 ? _vert : kN, w: n(l['ttc']) < 0 ? FontWeight.w600 : FontWeight.w400))),
            Expanded(flex: 1, child: Text(l['unite'] == 'forfait' ? '1' : '${l['qte']}', textAlign: TextAlign.right, style: texte(13.5))),
            Expanded(flex: 2, child: Text(n(l['ttc']) < 0 ? '−${euros(-n(l['ttc']))}' : euros(l['ttc']), textAlign: TextAlign.right, style: texte(13.5, c: n(l['ttc']) < 0 ? _vert : kN, w: n(l['ttc']) < 0 ? FontWeight.w600 : FontWeight.w400))),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Row(children: [Expanded(child: Text('Total à facturer', style: texte(13.5, w: FontWeight.w700))), Text(euros(rv['facture']), style: titre(17, w: FontWeight.w700))]),
      ),
    ]);
  }

  Widget _tiime(List<Widget> etapes) => CustomPaint(
        foregroundPainter: _Tirets(),
        child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          for (final (i, e) in etapes.indexed) Container(decoration: i == etapes.length - 1 ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))), child: e),
        ]),
      ));

  Widget _etape(Widget rond, Widget corps, {Widget? tag, VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [rond, const SizedBox(width: 12), Expanded(child: corps), if (tag != null) ...[const SizedBox(width: 10), tag]]),
        ),
      );

  Widget _zone(_Doc d, String quoi, String prefixe, String ex) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => _choisir(d, prefixe),
          borderRadius: BorderRadius.circular(7),
          child: Container(
            height: 64, alignment: Alignment.center,
            decoration: BoxDecoration(color: d.pdf != null ? const Color(0xFFF3FBEC) : Colors.white, borderRadius: BorderRadius.circular(7), border: Border.all(color: d.pdf != null ? const Color(0xFFBFE3A0) : const Color(0xFFD3D8CF))),
            child: Text(d.pdf != null ? '${d.nom} · ${(d.pdf!.length / 1024).round()} Ko · changer' : 'Glisse ici le PDF $quoi', style: texte(13.5, c: d.pdf != null ? _vert : kG)),
          ),
        ),
        if (d.pdf != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Text('N° Tiime', style: texte(13, c: kG)),
              const SizedBox(width: 10),
              SizedBox(width: 170, height: 34, child: TextField(controller: d.numero, style: texte(13.5, w: FontWeight.w600), decoration: InputDecoration(isDense: true, hintText: ex, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(7), borderSide: const BorderSide(color: Color(0xFFD3D8CF))), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(7), borderSide: const BorderSide(color: kN))))),
            ]),
          ),
      ]);

  Widget _choix(String v, String t, String s, String Function() courant, void Function(String) fixer) => InkWell(
        onTap: () => setState(() => fixer(v)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 15, height: 15, margin: const EdgeInsets.only(top: 2), decoration: BoxDecoration(shape: BoxShape.circle, border: courant() == v ? Border.all(color: kN, width: 5) : Border.all(color: const Color(0xFF9AA197)))),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: texte(13.5, w: FontWeight.w600)), if (s.isNotEmpty) Text(s, style: texte(12, c: const Color(0xFF9AA197)))])),
          ]),
        ),
      );

  Widget _liste(List<Widget> l) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kTrait)),
        child: Column(children: [for (final (i, e) in l.indexed) Container(decoration: i == l.length - 1 ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))), child: e)]),
      );

  LigneR _lr(String a, num v, {bool moins = false}) => LigneR(a, moins ? '−${euros(v)}' : euros(v));

  Widget _lrc(String a, String v, Color c) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        child: Row(children: [Expanded(child: Text(a, style: texte(13, c: kGris2))), Text(v, style: texte(13, c: c, w: FontWeight.w600))]),
      );

  // ——— J et K : avant le dépôt
  Widget _avant() {
    final dev = doc('devis'), f0 = doc('facture'), a0 = doc('avoir');
    final reste = n(rv['avoir']);
    final etapesJ = <Widget>[
      dev != null
          ? _etape(_num('1', ok: true), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text.rich(TextSpan(children: [TextSpan(text: 'Devis ${dev['numero']}', style: texte(13.5, w: FontWeight.w700)), TextSpan(text: ' déposé et validé par ${widget.client}', style: texte(13.5))])), Text('La remise de ${euros(rv['utilise'])} était déjà prévue sur le devis', style: texte(12, c: const Color(0xFF9AA197)))]), tag: _tag('${euros(rv['avantRemise'])} − ${euros(rv['utilise'])}'))
          : _etape(_num('1', ok: dv.pdf != null), Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text.rich(TextSpan(children: [TextSpan(text: 'Devis', style: texte(13.5, w: FontWeight.w700)), TextSpan(text: ' : si tu en as fait un dans Tiime, dépose-le aussi', style: texte(13.5))])), const SizedBox(height: 8), _zone(dv, 'du devis Tiime', 'D', 'D-2027-018')]), tag: _tag('facultatif', orange: true)),
      _etape(_num('2', ok: f0 != null), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(style: texte(13.5), children: [
          TextSpan(text: 'Facture', style: texte(13.5, w: FontWeight.w700)),
          const TextSpan(text: ' : ajoute la ligne '),
          TextSpan(text: '« Remise · bon d’achat rachat de vides »', style: texte(13.5, w: FontWeight.w700)),
          const TextSpan(text: ' de '),
          TextSpan(text: '−${euros(rv['utilise'])}', style: texte(13.5, w: FontWeight.w700)),
        ])),
        Text('Total attendu de la facture Tiime : ${euros(rv['facture'])} TTC', style: texte(12, c: const Color(0xFF9AA197))),
      ]), tag: _tag(f0 != null ? 'déposée' : 'à déposer', orange: f0 == null)),
      if (f0 == null) _etape(_num('3'), _zone(fac, 'de la facture Tiime', 'F', 'F-2027-033')),
    ];
    final etapesK = <Widget>[
      _etape(_num('1', ok: f0 != null), Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text.rich(TextSpan(style: texte(13.5), children: [TextSpan(text: 'Facture', style: texte(13.5, w: FontWeight.w700)), TextSpan(text: ' de ${euros(rv['avantRemise'])} avec la remise de −${euros(rv['utilise'])} → '), TextSpan(text: euros(rv['facture']), style: texte(13.5, w: FontWeight.w700))])),
        if (f0 == null) ...[const SizedBox(height: 8), _zone(fac, 'de la facture Tiime', 'F', 'F-2027-033')],
      ]), tag: _tag(f0 != null ? 'déposée' : 'à déposer', orange: f0 == null)),
      _etape(_num('2', ok: a0 != null), Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text.rich(TextSpan(style: texte(13.5), children: [TextSpan(text: 'Avoir', style: texte(13.5, w: FontWeight.w700)), const TextSpan(text: ' de '), TextSpan(text: euros(reste), style: texte(13.5, w: FontWeight.w700)), TextSpan(text: ' « Reste du bon d’achat rachat de vides (${(rv['dossiers'] as List? ?? []).join(', ')}) »')])),
        if (a0 == null) ...[const SizedBox(height: 8), _zone(av, 'de l’avoir Tiime', 'A', 'A-2027-004')],
      ]), tag: _tag(a0 != null ? 'déposé' : 'à déposer', orange: a0 == null)),
    ];
    return PageF(
      fil: 'Facturation',
      titre: Text('Commande ${widget.commande} · ${widget.client}'),
      boutons: [
        JBouton('Annuler', () => Navigator.pop(context), haut: 32),
        JBouton(avecAvoir ? 'Déposer la facture et l’avoir' : 'Déposer la facture', occupe ? null : _toutDeposer, haut: 32, style: JStyle.vert, occupe: occupe),
      ],
      resume: Column(children: [
        avecAvoir
            ? CadreResume('Calcul', [_lr('Bon d’achat (${(rv['dossiers'] as List? ?? []).join(', ')})', n(rv['bon'])), _lr('Commande', n(rv['avantRemise'])), _lrc('Remise sur la facture', '−${euros(rv['utilise'])}', _vert), _lr('Facture Tiime attendue', n(rv['facture'])), _lr('Avoir Tiime attendu', reste), const SizedBox(height: 6)])
            : CadreResume('Bon d’achat du client', [_lr('Bon d’achat (${(rv['dossiers'] as List? ?? []).join(', ')})', n(rv['bon'])), _lrc('Utilisé sur cette commande', '−${euros(rv['utilise'])}', _vert), _lr('Reste sur son compte', n(rv['bon']) - n(rv['utilise']) < 0 ? 0 : n(rv['bon']) - n(rv['utilise'])), _lr('Commande avant remise', n(rv['avantRemise'])), _lr('Facture Tiime attendue', n(rv['facture'])), const SizedBox(height: 6)]),
        const SizedBox(height: 14),
        NoteVerte(avecAvoir
            ? 'Une facture ne peut pas être négative : la remise s’arrête à 0,00 € et le reste devient un avoir. Tu choisis dans la liste s’il reste sur le compte du client ou s’il est remboursé.'
            : 'Le bon d’achat du client est appliqué tout seul sur sa commande suivante. Tu n’as qu’à recopier la ligne de remise dans Tiime, puis déposer la facture ici.'),
      ]),
      corps: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TitreSection('Commande ${widget.commande} · ${widget.client}${'${(bon?['commande'] as Map?)?['origine'] ?? ''}'.isEmpty ? '' : ' · ${(bon!['commande'] as Map)['origine']}'}'),
        _lignes(),
        const SizedBox(height: 18),
        if (avecAvoir) ...[
          TitreSection('Il reste ${euros(reste)} au client : que fait-on ?'),
          _liste([
            _choix('garder', 'Garder sur son compte', 'Les ${euros(reste)} restent dans sa cagnotte d’impression et sont déduits de sa prochaine commande. Avoir Tiime de ${euros(reste)}.', () => suite, (v) => suite = v),
            _choix('rembourser', 'Rembourser le client', 'Virement ou espèces à l’atelier. Avoir Tiime de ${euros(reste)} marqué « remboursé ».', () => suite, (v) => suite = v),
          ]),
          const SizedBox(height: 16),
        ],
        const TitreSection('À faire dans Tiime'),
        _tiime(avecAvoir ? etapesK : etapesJ),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err, style: texte(13, c: _rouge, w: FontWeight.w600))),
      ]),
    );
  }

  // ——— L : après le dépôt
  Widget _apres() {
    final D = documents, f = doc('facture'), a = doc('avoir');
    final cag = n(docs?['cagnotte']), utilise = n(rv['utilise']), avoir = a == null ? 0 : n(a['ttc']), remb = a == null ? 0 : n(a['rembourse']);
    final toutBon = D.every((x) => x['ok'] != false);
    Widget cellule(String t, int fl, {bool d = false, Widget? w}) => Expanded(flex: fl, child: w ?? Text(t, textAlign: d ? TextAlign.right : TextAlign.left, style: texte(13.5)));
    String nomT(String t) => t == 'avoir' ? 'Avoir' : t == 'devis' ? 'Devis' : 'Facture';
    String ctrl(Map x) {
      if (x['ok'] == false) return '${nomT('${x['type']}')} ${euros(x['ttc'])} au lieu de ${euros(x['attendu'])}${x['type'] == 'facture' ? ' : la remise manque' : ''}';
      if (x['type'] == 'devis') return '✓ validé par le client';
      if (x['type'] == 'avoir') return x['suite'] == 'rembourser' ? '✓ remboursé' : '✓ gardé sur son compte';
      return utilise > 0 ? '✓ remise trouvée' : '✓ montant juste';
    }
    return PageF(
      fil: 'Facturation',
      titre: Text('Documents · ${widget.client}'),
      boutons: [JBouton('Envoyer au client', occupe || !toutBon ? null : _envoyer, haut: 32, style: JStyle.vert, occupe: occupe)],
      resume: Column(children: [
        CadreResume('Compte du client', [
          _lr('Cagnotte d’impression avant', cag + utilise + remb),
          if (f != null) _lrc('Utilisé sur la facture ${f['numero']}', '−${euros(utilise)}', _vert),
          if (a != null) _lr('Avoir ${a['numero']}${remb > 0 ? ' (remboursé)' : ''}', avoir),
          _lr('Cagnotte d’impression après', cag),
          const SizedBox(height: 6),
        ]),
        const SizedBox(height: 14),
        CadreResume('Chiffre d’affaires', [
          if (f != null) LigneR('Facture ${f['numero']}', '+${euros(f['ttc'])}'),
          if (a != null) _lrc('Avoir ${a['numero']}', '−${euros(avoir)}', _rouge),
          _lr('CA du mois après dépôt', caMois),
          const SizedBox(height: 6),
        ]),
        const SizedBox(height: 14),
        const NoteVerte('La cagnotte d’impression du client et ses documents dans « Mon compte » sont mis à jour seulement quand les documents déposés sont bons. Même règle pour le chiffre d’affaires : la facture l’augmente, l’avoir le diminue.'),
      ]),
      corps: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TitreSection('Documents Tiime déposés pour la commande ${widget.commande}'),
        Container(decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait))), child: _entete([('DOCUMENT', 3, false), ('NUMÉRO', 3, false), ('MONTANT LU DANS LE PDF', 4, true), ('ATTENDU', 3, true), ('', 1, false), ('CONTRÔLE', 5, false)])),
        for (final x in D)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: x['ok'] == false ? _orFond : null, border: const Border(bottom: BorderSide(color: kTrait2))),
            child: Row(children: [
              cellule(nomT('${x['type']}'), 3),
              cellule('${x['numero']}', 3),
              cellule(x['lu'] == null ? '${euros(x['ttc'])} (saisi)' : euros(x['lu']), 4, d: true),
              cellule(x['attendu'] == null ? '—' : euros(x['attendu']), 3, d: true),
              const Spacer(flex: 1),
              cellule('', 5, w: Align(alignment: Alignment.centerLeft, child: _tag(ctrl(x), orange: x['ok'] == false))),
            ]),
          ),
        const SizedBox(height: 16),
        const NoteVerte('Si un montant lu dans le PDF ne correspond pas, la ligne passe en orange avec l’écart (ex. « Facture 5,90 € au lieu de 0,00 € : la remise manque »). Rien n’est envoyé au client tant que c’est orange.'),
        const SizedBox(height: 16),
        const TitreSection('Envoyé au client'),
        _liste([
          _choix('mail', 'Par mail et notification', '${[if (f != null) 'Facture', if (a != null) 'avoir'].join(' + ')} en PDF${cag > 0 ? ' · « Il vous reste ${euros(cag)} sur votre compte »' : ''}', () => parMail ? 'mail' : 'atelier', (v) => parMail = v == 'mail'),
          _choix('atelier', 'Je le remets à l’atelier', '', () => parMail ? 'mail' : 'atelier', (v) => parMail = v == 'mail'),
        ]),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err, style: texte(13, c: _rouge, w: FontWeight.w600))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (bon == null) return Material(color: kFond, child: Center(child: ko == null ? const ChargementM() : Text('❌ $ko', style: texte(15))));
    final fini = doc('facture') != null && (!avecAvoir || doc('avoir') != null);
    return Material(color: const Color(0xFFF7F8F5), child: fini ? _apres() : _avant());
  }
}

/// Cadre en tirets « À faire dans Tiime »
class _Tirets extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = const Color(0xFFBFC6BA)..strokeWidth = 1.5..style = PaintingStyle.stroke;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(10)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 7) { canvas.drawPath(m.extractPath(d, d + 4), p); }
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

/// Fiche client › Documents (maquette M) : devis, factures et avoirs déposés depuis Tiime, et chiffre d'affaires du client.
class DocumentsClient extends StatefulWidget {
  final String numero;
  final bool large;
  const DocumentsClient(this.numero, {super.key, this.large = true});
  @override
  State<DocumentsClient> createState() => _DocumentsClientState();
}

class _DocumentsClientState extends State<DocumentsClient> {
  Map? d;
  @override
  void initState() {
    super.initState();
    Api.get('/api/facturation/client?numero=${Uri.encodeComponent(widget.numero)}').then((r) { if (mounted) setState(() => d = r.ok ? r.json as Map : {'documents': [], 'ca': {}}); });
  }

  String _date(dynamic iso) { final x = DateTime.tryParse('${iso ?? ''}')?.toLocal(); return x == null ? '' : '${x.day.toString().padLeft(2, '0')}/${x.month.toString().padLeft(2, '0')}/${x.year}'; }

  Widget _tag(String t, {bool orange = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: orange ? _orFond : _vertFond, borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: texte(11.5, c: orange ? _or : _vert, w: FontWeight.w600)),
      );

  String _etat(Map x) {
    if (x['type'] == 'devis') return 'validé';
    if (x['type'] == 'avoir') return x['suite'] == 'rembourser' ? 'remboursé' : 'gardé sur son compte';
    if (x['payee'] == true) return (x['ttc'] as num? ?? 0) == 0 ? 'payée (bon d’achat)' : 'payée';
    return 'à encaisser';
  }

  @override
  Widget build(BuildContext context) {
    if (d == null) return const Padding(padding: EdgeInsets.all(20), child: ChargementM());
    final D = ((d!['documents'] as List?) ?? const []).cast<Map>(), ca = (d!['ca'] as Map?) ?? const {};
    Widget th(String t, int f, {bool r = false}) => Expanded(flex: f, child: Text(t, textAlign: r ? TextAlign.right : TextAlign.left, style: texte(11, c: const Color(0xFF8A9187), w: FontWeight.w500).copyWith(letterSpacing: .3)));
    Widget td(String t, int f, {bool r = false, Color c = kN, FontWeight w = FontWeight.w400}) => Expanded(flex: f, child: Text(t, textAlign: r ? TextAlign.right : TextAlign.left, style: texte(13.5, c: c, w: w), maxLines: 1, overflow: TextOverflow.ellipsis));
    final table = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const TitreSection('Devis, factures et avoirs déposés depuis Tiime'),
      Container(
        color: const Color(0xFFFAFBF9),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: null,
        child: Row(children: [th('DATE', 3), th('DOCUMENT', 3), th('NUMÉRO', 3), th('COMMANDE', 3), th('MONTANT TTC', 3, r: true), const SizedBox(width: 24), th('ÉTAT', 4)]),
      ),
      if (D.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text('Aucun document déposé pour ce client.', style: texte(13.5, c: kG))),
      for (final x in D)
        InkWell(
          onTap: () async { final e = await Api.ouvrirPdf('/api/facturation/${Uri.encodeComponent('${x['id']}')}/pdf', '${x['numero']}'); if (e != null && context.mounted) message(context, e); },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: kTrait2))),
            child: Row(children: [
              td(_date(x['date']), 3), td(x['type'] == 'avoir' ? 'Avoir' : x['type'] == 'devis' ? 'Devis' : 'Facture', 3), td('${x['numero']}', 3), td('${x['commandeId'] ?? ''}', 3),
              x['type'] == 'avoir' ? td('−${euros(x['ttc'])}', 3, r: true, c: _rouge, w: FontWeight.w600) : td(euros(x['ttc']), 3, r: true),
              const SizedBox(width: 24),
              Expanded(flex: 4, child: Align(alignment: Alignment.centerLeft, child: _tag(_etat(x), orange: _etat(x) == 'à encaisser'))),
            ]),
          ),
        ),
      const SizedBox(height: 14),
      const NoteVerte('Chaque PDF déposé dans la Facturation arrive tout seul sur la fiche du client. Un clic sur une ligne ouvre le PDF (Imprimer, Télécharger).'),
    ]);
    final droite = Column(children: [
      CadreResume('Chiffre d’affaires du client', [
        LigneR('Factures', euros(ca['factures'])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7), child: Row(children: [Expanded(child: Text('Avoirs', style: texte(13, c: kGris2))), Text('−${euros(ca['avoirs'])}', style: texte(13, c: _rouge, w: FontWeight.w600))])),
        Container(
          margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.fromLTRB(18, 10, 18, 7),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: kTrait2))),
          child: Row(children: [Expanded(child: Text('CA net', style: texte(13, c: kGris2))), Text(euros(ca['net']), style: titre(16, w: FontWeight.w700))]),
        ),
        LigneR('Cagnotte d’impression', euros(d!['cagnotte'] as num?)),
        const SizedBox(height: 6),
      ]),
      const SizedBox(height: 14),
      const NoteVerte('Le CA de l’atelier (Accueil, Comptabilité) et celui du client sont calculés avec les documents déposés : une facture ajoute son montant, un avoir le retire. Un bon d’achat seul ne change pas le CA : il compte quand il passe en remise sur une facture.'),
    ]);
    if (!widget.large || MediaQuery.sizeOf(context).width < 1100) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [droite, const SizedBox(height: 16), table]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: table), const SizedBox(width: 24), SizedBox(width: 360, child: droite)]);
  }
}
