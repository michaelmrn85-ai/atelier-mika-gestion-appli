import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'theme.dart';

/// Gestion 2027 › Facturation (maquettes 3.0 v2 écran 3 et 3.1 v2, 28/12/2026).
/// Tiime fait la facture ; ici : commandes encaissées, bon de commande à recopier dans Tiime,
/// dépôt du PDF de la facture Tiime, envoi au client par e-mail et/ou notification dans l'appli.
/// Serveur : facturation-tiime.js (/api/facturation…).
const _kO = Color(0xFFFF8A1F), _kOFond = Color(0xFFFFE9D6), _kOTexte = Color(0xFF8A3B00), _kViolet = Color(0xFFE7DBFF);
const _couleurs = [Color(0xFFC9F7A8), Color(0xFFFFE9D6), Color(0xFFE7DBFF), Color(0xFFD6EEFF), Color(0xFFFFF3B8)];

String eur(num? n) => '${(n ?? 0).toDouble().toStringAsFixed(2).replaceAll('.', ',')} €';
String _pu(num? n) {
  final v = (n ?? 0).toDouble(), s = ((v * 10000).round() / 10000).toString();
  return (!s.contains('.') || s.split('.')[1].length <= 2 ? v.toStringAsFixed(2) : s).replaceAll('.', ',');
}
String _init(String n) => n.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).take(2).map((x) => x[0]).join().toUpperCase();
Color _coul(String s) => _couleurs[s.codeUnits.fold<int>(0, (a, c) => a + c) % _couleurs.length];
const _mois = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
const _moisL = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
String _jour(String? iso) { final d = DateTime.tryParse(iso ?? '')?.toLocal(); return d == null ? '' : '${d.day} ${_mois[d.month - 1]}'; }
String _jourL(String? iso) { final d = DateTime.tryParse(iso ?? '')?.toLocal(); return d == null ? '' : '${d.day} ${_moisL[d.month - 1]} ${d.year} à ${d.hour.toString().padLeft(2, '0')} h ${d.minute.toString().padLeft(2, '0')}'; }
String _moyen(String? m) => const {'carte': 'terminal atelier', 'especes': 'espèces', 'cheque': 'chèque', 'virement': 'virement', 'differe': 'compte différé', 'chorus': 'Chorus Pro', 'SumUp': 'SumUp en ligne', 'Monetico': 'carte en ligne (Crédit Mutuel)', 'Monetico (lien)': 'lien de paiement (Crédit Mutuel)', 'SumUp (atelier)': 'terminal atelier'}[m] ?? (m ?? '');

class Facturation extends StatefulWidget {
  static String? voulu;   // commande à ouvrir, depuis la fiche Production (« Ouvrir Facturation »)
  final bool large;
  const Facturation({super.key, this.large = true});
  @override
  State<Facturation> createState() => _FacturationState();
}

class _FacturationState extends State<Facturation> {
  Map? d, dn;
  String? ko;
  String onglet = 'deposer';
  Map? sel;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/api/facturation'), rd = await Api.get('/api/facturation/dons');
    if (!mounted) return;
    setState(() { if (r.ok) { d = r.json as Map; ko = null; } else { ko = r.erreur; } dn = rd.ok && rd.json is Map ? rd.json as Map : {'dons': []}; });
    final v = Facturation.voulu;
    if (v != null && d != null) {
      Facturation.voulu = null;
      final x = _aDeposer.cast<Map>().where((k) => '${k['id']}' == v).firstOrNull, f = _factures.cast<Map>().where((k) => '${k['commandeId']}' == v).firstOrNull;
      final m = x ?? f;
      if (m != null) {
        setState(() => onglet = x != null ? 'deposer' : (f!['envoi'] != null ? 'envoyees' : 'mois'));
        WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _choisir(m); });
      }
    }
  }

  List get _aDeposer => (d?['aDeposer'] as List?) ?? const [];
  List get _factures => (d?['factures'] as List?) ?? const [];

  List get _dons => (dn?['dons'] as List?) ?? const [];

  List _liste() {
    if (onglet == 'dons') return _dons;
    if (onglet == 'deposer') return _aDeposer;
    final mois = DateTime.now().toIso8601String().substring(0, 7);
    return _factures.where((f) => onglet == 'mois' ? '${f['date']}'.startsWith(mois) : f['envoi'] != null).toList();
  }

  // Dons (maquette 3.2) : un don n'est pas une vente, pas de facture Tiime ; bon de don, reçu fiscal, registre CSV
  Future<void> _apresDon(String ref, String m) async {
    await _charger();
    if (!mounted) return;
    if (widget.large) setState(() => sel = _dons.cast<Map?>().firstWhere((x) => x!['ref'] == ref, orElse: () => null));
    if (m.isNotEmpty) message(context, m);
  }

  void _choisirDon(Map x) {
    if (widget.large) return setState(() => sel = x);
    Navigator.of(context).push(MaterialPageRoute(builder: (ctx) => Scaffold(
          backgroundColor: kFond,
          appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, foregroundColor: kN, title: Text('${x['ref']}', style: titre(19))),
          body: SingleChildScrollView(padding: const EdgeInsets.all(14), child: _DetailDon(x, apres: (m) async { await _charger(); if (ctx.mounted) Navigator.of(ctx).pop(); if (mounted) message(context, m); })),
        )));
  }

  Future<void> _registre() async {
    final b = await Api.octets('/api/facturation/dons.csv');
    if (!mounted) return;
    if (b == null) return message(context, 'Registre introuvable.');
    final e = await Api.ouvrirOctets(b, 'registre-dons.csv');
    if (e != null && mounted) message(context, e);
  }

  Widget _ligneDon(Map x) {
    final on = sel != null && sel!['ref'] == x['ref'];
    final pill = x['recu'] != null ? _pill('Reçu joint', fond: kV) : x['sansRecu'] == true ? _pill('Sans reçu', bord: const Color(0xFFB8C0B3), c: kG) : _pill('Reçu à joindre', fond: _kOFond, bord: _kO, c: _kOTexte);
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? kN : kT, width: on ? 2 : 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _choisirDon(x),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: kV, offset: Offset(3, 3))]) : null,
            child: Row(children: [
              Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: _kViolet, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.volunteer_activism_outlined, size: 22, color: kN)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x['ref']} · ${x['beneficiaire']}', style: titre(15, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${'${x['produits'] ?? ''}'.isEmpty ? 'Don' : x['produits']} · valeur ${eur(x['valeur'])} · ${_jour(x['date'])}', style: texte(13, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
              ])),
              const SizedBox(width: 8),
              pill,
            ]),
          ),
        ),
      ),
    );
  }

  Widget _anneeDons() {
    final a = dn?['annee'];
    if (a is! Map) return const SizedBox.shrink();
    Widget l(String k, String v, {bool gr = false}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT, width: 1.5))),
          child: Row(children: [SizedBox(width: 130, child: Text(k, style: texte(14, c: kG))), Expanded(child: Text(v, style: gr ? titre(14.5, w: FontWeight.w700) : texte(14)))]),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Année ${a['annee']}', style: titre(16)),
        l('Dons', '${a['nombre']}'),
        l('Valeur de vente', '${eur(a['valeur'])} TTC'),
        l('Prix de revient', '${eur(a['revientHT'])} HT', gr: true),
        l('Avec reçu fiscal', '${a['avecRecu']} · ${eur(a['revientRecus'])} HT (réduction d’impôt possible : 60 %)'),
      ])),
    );
  }

  void _choisir(Map x) {
    if (onglet == 'dons') return _choisirDon(x);
    if (widget.large) return setState(() => sel = x);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(
          backgroundColor: kFond,
          appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, foregroundColor: kN, title: Text(x['numero'] != null ? '${x['numero']}' : '${x['id']}', style: titre(19))),
          body: SingleChildScrollView(padding: const EdgeInsets.all(14), child: _Detail(x, apres: (m) async { await _charger(); if (mounted) message(context, m); }, fermer: () => Navigator.of(context).pop())),
        )));
  }

  Widget _chip(String k, String t) => Padding(
        padding: const EdgeInsets.only(right: 6, bottom: 6),
        child: GestureDetector(
          onTap: () => setState(() { onglet = k; sel = null; }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: BoxDecoration(color: onglet == k ? kN : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 2)),
            child: Text(t, style: titre(13, c: onglet == k ? kV : kN, w: FontWeight.w700)),
          ),
        ),
      );

  Widget _pill(String t, {Color fond = Colors.white, Color bord = kN, Color c = kN}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(7), border: Border.all(color: bord, width: 1.5)),
        child: Text(t, style: titre(11.5, c: c)),
      );

  Widget _ligne(Map x) {
    final fac = x['numero'] != null, on = sel != null && sel!['id'] == x['id'];
    final nom = '${x['client'] ?? 'Client'}';
    final Widget pill = fac
        ? (x['ouverteLe'] != null && '${x['ouverteLe']}'.isNotEmpty ? _pill('Ouverte', fond: kV) : x['envoi'] != null ? _pill('Envoyée', bord: const Color(0xFFB8C0B3), c: kG) : _pill('À envoyer', fond: _kOFond, bord: _kO, c: _kOTexte))
        : x['differe'] == true ? _pill('Facture du mois', fond: _kOFond, bord: _kO, c: _kOTexte) : (x['payee'] == true ? _pill('À déposer', fond: _kOFond, bord: _kO, c: _kOTexte) : _pill(x['aRegler'] == true ? 'À régler' : 'Non payée', bord: const Color(0xFFB8C0B3), c: kG));
    final envoi = x['envoi'] is Map ? [if (x['envoi']['mail'] == true) 'mail', if (x['envoi']['appli'] == true) 'notif'].join(' + ') : '';
    final sous = fac
        ? '${eur(x['ttc'])} · ${_jour(x['date'])}${envoi.isEmpty ? '' : ' · $envoi'}'
        : x['differe'] == true ? 'Compte différé · ${eur(x['ttc'])} · ${x['nb']} commande${(x['nb'] ?? 1) > 1 ? 's' : ''}, remise déduite' : '${x['payee'] == true ? 'Payée' : x['aRegler'] == true ? 'À régler' : 'Non payée'} ${eur(x['ttc'])}${'${x['moyen'] ?? ''}'.isEmpty ? '' : ' · ${_moyen(x['moyen'])}'} · ${_jour(x['date'])}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? kN : kT, width: on ? 2 : 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _choisir(x),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: on ? BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: kV, offset: Offset(3, 3))]) : null,
            child: Row(children: [
              Container(
                width: 42, height: 42, alignment: Alignment.center,
                decoration: BoxDecoration(color: fac ? kV : _coul(nom), borderRadius: BorderRadius.circular(12), border: fac ? Border.all(color: kN, width: 2) : null),
                child: Text(fac ? 'PDF' : _init(nom), style: titre(13)),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(fac ? '${x['numero']} · $nom' : x['differe'] == true ? '$nom · ${x['nomMois']}' : '${x['id']} · $nom', style: titre(15, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(sous, style: texte(13, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
              ])),
              const SizedBox(width: 8),
              pill,
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (d == null) return Center(child: ko == null ? const ChargementM() : Text('❌ $ko', style: texte(15)));
    final L = _liste(), nDep = _aDeposer.where((c) => c['payee'] == true || c['differe'] == true).length, nMois = (d!['mois'] as Map?)?['nombre'] ?? 0;
    final liste = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (L.isEmpty)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kT, width: 1.5)),
          child: Text(onglet == 'dons' ? 'Aucun don pour le moment. Un don s’enregistre dans la Prise de commande (paiement « Don »).' : onglet == 'deposer' ? 'Toutes les commandes encaissées ont leur facture. 🎉' : onglet == 'mois' ? 'Aucune facture déposée ce mois-ci.' : 'Aucune facture envoyée pour le moment.', textAlign: TextAlign.center, style: texte(14, c: kG)),
        )
      else
        for (final x in L) onglet == 'dons' ? _ligneDon(x as Map) : _ligne(x as Map),
      if (onglet == 'dons') _anneeDons(),
    ]);
    final haut = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d!['actif'] != true) Padding(padding: const EdgeInsets.only(bottom: 12), child: _Chk('Jusqu’au 31 décembre, la Gestion fait encore les factures toute seule. Tiime prend le relais le 1er janvier 2027.', alerte: true)),
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [_chip('deposer', 'À déposer $nDep'), _chip('mois', 'Factures du mois $nMois'), _chip('envoyees', 'Envoyées'), _chip('dons', 'Dons ${_dons.length}')]),
      const SizedBox(height: 8),
    ]);
    if (!widget.large) {
      return RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
          haut, liste,
          const SizedBox(height: 10),
          onglet == 'dons' ? BoutonM('Registre des dons (CSV)', _registre, ic: Icons.download_rounded) : BoutonM('Déposer une facture sans commande', () => _choisir({'id': '', 'client': '', 'email': '', 'ttc': 0, 'payee': true, 'libre': true}), ic: Icons.upload_rounded),
        ]),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 18, 84, 90),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: haut),
          onglet == 'dons' ? BoutonM('Registre des dons (CSV)', _registre, ic: Icons.download_rounded) : BoutonM('Déposer une facture', () => setState(() => sel = {'id': '', 'client': '', 'email': '', 'ttc': 0, 'payee': true, 'libre': true}), ic: Icons.upload_rounded),
        ]),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 9, child: liste),
          const SizedBox(width: 14),
          Expanded(
            flex: 11,
            child: onglet == 'dons'
                ? (sel == null || sel!['ref'] == null
                    ? _Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Dons', style: titre(18)), const SizedBox(height: 6), Text('Un don n’est pas une vente : pas de facture Tiime. Choisis un don pour envoyer le bon au bénéficiaire et joindre le reçu fiscal de l’association. Le registre (CSV) est pour ton comptable.', style: texte(13.5, c: kG))]))
                    : _DetailDon(sel!, key: ValueKey('${sel!['ref']}${sel!['recu'] != null}${sel!['sansRecu']}${sel!['envoi'] != null}'), apres: (m) => _apresDon('${sel!['ref']}', m)))
                : sel == null
                ? _Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Facturation', style: titre(18)), const SizedBox(height: 6), Text('1. Choisis une commande · 2. Ouvre son bon de commande et fais la facture dans Tiime · 3. Dépose ici le PDF · 4. Envoie-la au client.', style: texte(13.5, c: kG))]))
                : _Detail(sel!, key: ValueKey('${sel!['id']}${sel!['numero'] ?? ''}'), apres: (m) async {
                    final id = sel!['numero'] != null ? sel!['id'] : null;
                    await _charger();
                    if (!mounted) return;
                    setState(() => sel = id == null ? null : _factures.cast<Map?>().firstWhere((f) => f!['id'] == id, orElse: () => null));
                    message(context, m);
                  }),
          ),
        ]),
      ]),
    );
  }
}

class _Carte extends StatelessWidget {
  final Widget child;
  const _Carte({required this.child});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kT, width: 1.5)),
        child: child,
      );
}

class _Chk extends StatelessWidget {
  final String t;
  final bool alerte;
  const _Chk(this.t, {this.alerte = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: alerte ? const Color(0xFFFFF4E8) : kD, borderRadius: BorderRadius.circular(14), border: Border.all(color: alerte ? _kO : kN, width: 2)),
        child: Row(children: [
          Container(width: 30, height: 30, alignment: Alignment.center, decoration: BoxDecoration(color: alerte ? _kO : kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2)), child: Text(alerte ? '!' : '✓', style: titre(14))),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: texte(14))),
        ]),
      );
}

/// Détail : commande à facturer (dépôt) ou facture déposée (envoi)
class _DetailDon extends StatefulWidget {
  final Map x;
  final Future<void> Function(String) apres;
  const _DetailDon(this.x, {super.key, required this.apres});
  @override
  State<_DetailDon> createState() => _DetailDonState();
}

class _DetailDonState extends State<_DetailDon> {
  late final mail = TextEditingController(text: '${widget.x['email'] ?? ''}');
  bool occupe = false;
  Map get x => widget.x;
  String get ref => Uri.encodeComponent('${x['ref']}');

  Future<void> _post(String chemin, Map<String, dynamic> corps, String ok) async {
    if (occupe) return;
    setState(() => occupe = true);
    final r = await Api.post(chemin, corps);
    if (!mounted) return;
    setState(() => occupe = false);
    if (!r.ok) return message(context, r.erreur);
    await widget.apres(ok);
  }

  Future<void> _recu() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
    final f = r?.files.single;
    if (f == null || f.bytes == null) return;
    await _post('/api/facturation/dons/$ref/recu', {'pdf': base64Encode(f.bytes!)}, 'Reçu fiscal joint.');
  }

  Future<void> _ouvrir(String chemin, String nom) async {
    final e = await Api.ouvrirPdf(chemin, nom);
    if (e != null && mounted) message(context, e);
  }

  Widget _l(String t, Widget v) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT, width: 1.5))),
        child: Row(children: [SizedBox(width: 120, child: Text(t, style: texte(14.5, c: kG))), Expanded(child: v)]),
      );

  @override
  Widget build(BuildContext context) {
    final recu = x['recu'] is Map, sans = x['sansRecu'] == true;
    return _Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${x['ref']} · ${x['beneficiaire']}', style: titre(18)),
      Text('Offert le ${_jourL(x['date'])}${'${x['motif'] ?? ''}'.isEmpty ? '' : ' · ${x['motif']}'}${'${x['commandeId'] ?? ''}'.isEmpty ? '' : ' · commande ${x['commandeId']}'}', style: texte(13.5, c: kG)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        BoutonM('Bon de don', () => _ouvrir('/api/documents-v2/dons/$ref/pdf', 'Bon de don ${x['ref']}'), ic: Icons.picture_as_pdf_outlined),
        BoutonM(x['envoi'] != null ? 'Renvoyer au bénéficiaire' : 'Envoyer au bénéficiaire', () => _post('/api/facturation/dons/$ref/envoyer', {'email': mail.text.trim()}, 'Bon de don envoyé par e-mail.'), ic: Icons.mail_outline_rounded),
      ]),
      const SizedBox(height: 6),
      _l('Produit offert', Text('${'${x['produits'] ?? ''}'.isEmpty ? '—' : x['produits']}', style: texte(14.5))),
      _l('Valeur de vente', Text('${eur(x['valeur'])} TTC', style: texte(14.5))),
      _l('Prix de revient', Text('${eur(x['revientHT'])} HT · ce qu’il t’a coûté', style: titre(14.5, w: FontWeight.w700))),
      _l('E-mail', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(controller: mail, keyboardType: TextInputType.emailAddress, style: texte(14), decoration: InputDecoration(isDense: true, hintText: 'adresse du bénéficiaire', contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: kT, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: kV, width: 2)))),
        if (x['envoi'] is Map) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Envoyé le ${_jour(x['envoi']['le'])}', style: texte(12.5, c: kG))),
      ])),
      const SizedBox(height: 14),
      Text('Reçu fiscal de l’association', style: titre(14.5, w: FontWeight.w700)),
      const SizedBox(height: 6),
      if (recu) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [BoutonM('Voir le reçu', () => _ouvrir('/api/facturation/dons/$ref/recu', 'Reçu ${x['ref']}'), ic: Icons.description_outlined), const SizedBox(width: 10), Expanded(child: Text('joint le ${_jour(x['recu']['le'])}', style: texte(13, c: kG)))])),
      GestureDetector(
        onTap: occupe ? null : _recu,
        child: CustomPaint(
          painter: _Pointilles(),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 2)), child: Text('PDF', style: titre(13))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(occupe ? 'Envoi…' : recu ? 'Remplacer le reçu' : 'Joindre le reçu (Cerfa 16216)', style: titre(14.5, w: FontWeight.w700)),
                Text('Si l’association est d’intérêt général, elle te le donne : réduction d’impôt de 60 % du prix de revient', style: texte(12.5, c: kG)),
              ])),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: occupe ? null : () => _post('/api/facturation/dons/$ref/recu', {'sans': !sans}, sans ? 'Un reçu est attendu.' : 'Noté : pas de reçu pour ce don.'),
          child: Text(sans ? 'Finalement, un reçu est attendu' : 'Pas de reçu pour ce don', style: texte(13.5, c: kN).copyWith(decoration: TextDecoration.underline)),
        ),
      ),
    ]));
  }
}

class _Detail extends StatefulWidget {
  final Map x;
  final Future<void> Function(String) apres;
  final VoidCallback? fermer;
  const _Detail(this.x, {super.key, required this.apres, this.fermer});
  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  late final num_ = TextEditingController(), ttc = TextEditingController(text: '${widget.x['ttc'] ?? ''}'.replaceAll('.', ',')), mail = TextEditingController(text: '${widget.x['email'] ?? ''}');
  bool envMail = true, envAppli = true, occupe = false;
  String? nomFichier;
  Uint8List? pdf;

  Map get x => widget.x;
  bool get facture => x['numero'] != null;

  Future<void> _choisirPdf() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
    final f = r?.files.single;
    if (f == null || f.bytes == null) return;
    setState(() {
      pdf = f.bytes;
      nomFichier = f.name;
      final m = RegExp(r'(F[-_ ]?\d{4}[-_ ]?\d{2,6}|\d{4}-\d{2,6})', caseSensitive: false).firstMatch(f.name);
      if (m != null && num_.text.isEmpty) num_.text = m[1]!.replaceAll('_', '-');
    });
  }

  Future<void> _deposer() async {
    if (pdf == null || occupe) return;
    if (num_.text.trim().isEmpty) return message(context, 'Indique le numéro de la facture Tiime.');
    setState(() => occupe = true);
    final r = await Api.postLong('/api/facturation/depot', {'commandeId': x['libre'] == true ? '' : x['id'], 'numero': num_.text.trim(), 'ttc': ttc.text, 'email': mail.text.trim(), 'nom': x['client'], 'payee': x['payee'], 'pdf': base64Encode(pdf!)});
    if (!r.ok) { setState(() => occupe = false); if (mounted) message(context, r.erreur); return; }
    var m = 'Facture ${num_.text.trim()} déposée.';
    if (envMail || envAppli) {
      final e = await Api.post('/api/facturation/${Uri.encodeComponent('${r.json['facture']['id']}')}/envoyer', {'mail': envMail, 'appli': envAppli, 'email': mail.text.trim()});
      m += e.ok ? ' Envoyée${e.json['envoi']['mail'] == true ? ' par e-mail' : ''}${e.json['envoi']['appli'] == true ? '${e.json['envoi']['mail'] == true ? ' et' : ''} dans l’appli' : ''}.' : ' Pas envoyée : ${e.erreur}';
    }
    if (!mounted) return;
    setState(() => occupe = false);
    widget.fermer?.call();
    await widget.apres(m);
  }

  Future<void> _envoyer() async {
    if (occupe) return;
    if (!envMail && !envAppli) return message(context, 'Choisis e-mail et/ou notification.');
    setState(() => occupe = true);
    final e = await Api.post('/api/facturation/${Uri.encodeComponent('${x['id']}')}/envoyer', {'mail': envMail, 'appli': envAppli, 'email': mail.text.trim()});
    if (!mounted) return;
    setState(() => occupe = false);
    if (!e.ok) return message(context, e.erreur);
    widget.fermer?.call();
    await widget.apres('Facture envoyée${e.json['envoi']['mail'] == true ? ' par e-mail' : ''}${e.json['envoi']['appli'] == true ? '${e.json['envoi']['mail'] == true ? ' et' : ''} dans l’appli' : ''}.');
  }

  Future<void> _retirer() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
          title: Text('Retirer ce dépôt ?', style: titre(18)),
          content: Text('La facture ${x['numero']} est retirée. La commande revient dans « À déposer ».', style: texte(14)),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Retirer'))],
        ));
    if (ok != true) return;
    final r = await Api.supprimer('/api/facturation/${Uri.encodeComponent('${x['id']}')}');
    if (!mounted) return;
    if (!r.ok) return message(context, r.erreur);
    widget.fermer?.call();
    await widget.apres('Dépôt retiré.');
  }

  void _bon(String id) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BonCommande(id)));

  Widget _ligne(String t, Widget v) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT, width: 1.5))),
        child: Row(children: [SizedBox(width: 120, child: Text(t, style: texte(14.5, c: kG))), Expanded(child: v)]),
      );

  Widget _champ(TextEditingController c, String h, {bool gras = false, double? l, ValueChanged<String>? onChanged, TextInputType? clavier}) => SizedBox(
        width: l,
        child: TextField(
          controller: c, onChanged: onChanged, keyboardType: clavier,
          style: gras ? titre(14.5, w: FontWeight.w700) : texte(14),
          decoration: InputDecoration(isDense: true, hintText: h, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: kT, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: kV, width: 2))),
        ),
      );

  Widget _ck(bool on, IconData ic, String t, String s, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: on ? kD : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? kN : kT, width: on ? 2 : 1.5), boxShadow: on ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(ic, size: 22, color: kN), const SizedBox(height: 4), Text(t, style: titre(14.5, w: FontWeight.w700)), Text(s, style: texte(12.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis)]),
          ),
        ),
      );

  Widget _envoi() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 12),
        Text('Envoyer au client par', style: titre(14.5, w: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _ck(envMail, Icons.mail_outline_rounded, 'E-mail', '${mail.text.isEmpty ? 'adresse à saisir' : mail.text} · PDF joint', () => setState(() => envMail = !envMail)),
          const SizedBox(width: 10),
          _ck(envAppli, Icons.notifications_none_rounded, 'Notification appli', 'Arrive dans « Mes factures »', () => setState(() => envAppli = !envAppli)),
        ]),
      ]);

  @override
  Widget build(BuildContext context) {
    if (facture) {
      final e = x['envoi'] is Map ? x['envoi'] as Map : null;
      return _Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${x['numero']} · ${x['client'] ?? ''}', style: titre(18)),
        Text('${eur(x['ttc'])} TTC · déposée le ${_jourL(x['date'])}${'${x['commandeId'] ?? ''}'.isEmpty ? '' : ' · commande ${x['commandeId']}'}', style: texte(13.5, c: kG)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          BoutonM('Voir le PDF', () async { final er = await Api.ouvrirPdf('/api/facturation/${Uri.encodeComponent('${x['id']}')}/pdf', '${x['numero']}'); if (er != null && mounted) message(context, er); }, ic: Icons.picture_as_pdf_outlined, haut: 38),
          if ('${x['commandeId'] ?? ''}'.isNotEmpty) BoutonM('Bon de commande', () => _bon('${x['commandeId']}'), haut: 38),
        ]),
        const SizedBox(height: 6),
        if (e != null) _ligne('Envoyée', Text('${_jourL(e['le'])} · ${[if (e['mail'] == true) 'e-mail', if (e['appli'] == true) 'notification'].join(' + ')}${'${x['ouverteLe'] ?? ''}'.isNotEmpty ? ' · ouverte le ${_jour(x['ouverteLe'])}' : ''}', style: texte(14.5))),
        _ligne('E-mail', _champ(mail, 'adresse du client', onChanged: (_) => setState(() {}), clavier: TextInputType.emailAddress)),
        _envoi(),
        const SizedBox(height: 14),
        Row(children: [
          TextButton(onPressed: _retirer, child: Text('Retirer ce dépôt', style: texte(13.5, c: kG, w: FontWeight.w600).copyWith(decoration: TextDecoration.underline))),
          const Spacer(),
          BoutonM(e != null ? 'Renvoyer la facture' : 'Envoyer la facture', _envoyer, vert: true, occupe: occupe),
        ]),
      ]));
    }
    final v = double.tryParse(ttc.text.replaceAll(',', '.')), egal = v != null && ((v - ((x['ttc'] as num?) ?? 0)).abs() < 0.015);
    return _Carte(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(x['libre'] == true ? 'Facture sans commande' : x['differe'] == true ? '${x['client']} · ${x['nomMois']}' : '${x['id']} · ${x['client']}', style: titre(18)),
      if (x['differe'] == true) Text('Compte différé · ${eur(x['ttc'])} TTC remise déduite · à payer au plus tard le 3', style: texte(13.5, c: kG))
      else if (x['libre'] != true) Text('${x['payee'] == true ? 'Payée ' : 'Non payée · '}${eur(x['ttc'])} TTC${'${x['moyen'] ?? ''}'.isEmpty ? '' : ' · ${_moyen(x['moyen'])}'}', style: texte(13.5, c: kG)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (x['libre'] != true) BoutonM(x['differe'] == true ? 'Bon de facturation' : 'Bon de commande', () => _bon('${x['id']}'), ic: Icons.description_outlined, haut: 38),
        BoutonM('Ouvrir Tiime', () => launchUrl(Uri.parse('https://apps.tiime.fr'), mode: LaunchMode.externalApplication), ic: Icons.open_in_new_rounded, haut: 38),
      ]),
      const SizedBox(height: 12),
      GestureDetector(
        onTap: _choisirPdf,
        child: CustomPaint(
          painter: _Pointilles(),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: pdf != null ? const Color(0xFFE3FFCC) : kD, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 2)), child: Text('PDF', style: titre(13))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nomFichier ?? 'Choisis le PDF de la facture Tiime', style: titre(15, w: FontWeight.w700)),
                Text(pdf != null ? '${(pdf!.length / 1024).round()} Ko' : 'Touche ici pour le choisir', style: texte(12.5, c: kG)),
              ])),
              if (pdf != null) Text('Changer', style: texte(13.5, c: kG, w: FontWeight.w600).copyWith(decoration: TextDecoration.underline)),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 4),
      _ligne('N° de facture', _champ(num_, 'ex. F-2027-0012', gras: true)),
      _ligne('Montant TTC', Row(children: [_champ(ttc, '0,00', gras: true, l: 110, onChanged: (_) => setState(() {}), clavier: const TextInputType.numberWithOptions(decimal: true)), Text(' €  ', style: texte(14)), if (x['libre'] != true) Flexible(child: Text(egal ? '✓ = encaissé' : '≠ encaissé (${eur(x['ttc'])})', style: texte(14, c: egal ? kVt : kRouge2, w: FontWeight.w700)))])),
      _ligne('E-mail', _champ(mail, 'adresse du client', onChanged: (_) => setState(() {}), clavier: TextInputType.emailAddress)),
      _envoi(),
      const SizedBox(height: 14),
      Align(alignment: Alignment.centerRight, child: BoutonM('Déposer et envoyer', pdf == null ? null : _deposer, vert: true, occupe: occupe)),
    ]));
  }
}

class _Pointilles extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = kN..strokeWidth = 2..style = PaintingStyle.stroke;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) { canvas.drawPath(m.extractPath(d, d + 5), p); }
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

/// Bon de commande (maquette 3.1 v2) : tout ce qu'il faut pour faire la facture Tiime sans rien recalculer
class BonCommande extends StatefulWidget {
  final String id;
  const BonCommande(this.id, {super.key});
  @override
  State<BonCommande> createState() => _BonCommandeState();
}

class _BonCommandeState extends State<BonCommande> {
  Map? b;
  String? ko;

  @override
  void initState() {
    super.initState();
    Api.get('/api/facturation/bon/${Uri.encodeComponent(widget.id)}').then((r) { if (mounted) setState(() { if (r.ok) { b = r.json as Map; } else { ko = r.erreur; } }); });
  }

  Widget _box(String t, List<Widget> l) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: kT, width: 1.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t.toUpperCase(), style: etiquette(12.5)), const SizedBox(height: 6), ...l]),
      );

  Widget _tot(String a, String v, {bool gr = false}) => Container(
        padding: EdgeInsets.only(top: gr ? 8 : 5, bottom: 5),
        decoration: gr ? const BoxDecoration(border: Border(top: BorderSide(color: kN, width: 2))) : null,
        child: Row(children: [Text(a, style: gr ? titre(20) : texte(14)), const Spacer(), Text(v, style: gr ? titre(20) : texte(14, w: FontWeight.w700))]),
      );

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.of(context).size.width >= kLarge;
    return Scaffold(
      backgroundColor: kFond,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white, foregroundColor: kN, title: Text(widget.id.startsWith('DIF~') ? 'Bon de facturation' : 'Bon de commande', style: titre(19))),
      body: b == null
          ? Center(child: ko == null ? const ChargementM() : Text('❌ $ko', style: texte(15)))
          : SingleChildScrollView(
              padding: EdgeInsets.all(large ? 24 : 12),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: large ? 30 : 14, vertical: large ? 28 : 18),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kV, offset: Offset(5, 5))]),
                    child: _papier(large),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _papier(bool large) {
    final c = b!['commande'] as Map, t = b!['totaux'] as Map, ctl = b!['controle'] as Map, L = (b!['lignes'] as List).cast<Map>();
    final client = _box('Client', [Text('${c['client'] ?? 'Client'}', style: texte(13.5, w: FontWeight.w700)), for (final k in ['contact', 'adresse', 'email', 'tel']) if ('${c[k] ?? ''}'.isNotEmpty) Text('${c[k]}', style: texte(13.5))]);
    final dif = b!['differe'] is Map ? b!['differe'] as Map : null;
    final enc = _box(dif != null ? 'Compte différé' : 'Encaissement', [
      Text('${dif != null ? 'À facturer' : c['payee'] == true ? 'Payée' : 'Non payée'} · ${eur(t['encaisse'])} TTC', style: texte(13.5, w: FontWeight.w700)),
      if (dif != null) Text('${(dif['commandes'] as List).length} commande(s) : ${(dif['commandes'] as List).join(', ')}\nRemise ${dif['pct']} % : − ${eur(dif['remise'])}', style: texte(13.5)),
      if ('${c['moyen'] ?? ''}'.isNotEmpty) Text(_moyen(c['moyen']), style: texte(13.5)),
      if ('${c['payeLe'] ?? ''}'.isNotEmpty) Text(_jourL(c['payeLe']), style: texte(13.5)),
      const SizedBox(height: 10), Text('OPÉRATION', style: etiquette(12.5)), const SizedBox(height: 4), Text('${b!['nature']}', style: texte(13.5)),
    ]);
    TextStyle th = etiquette(11);
    Widget cell(Widget w, {double? wd, bool droite = false, bool ti = false}) => Container(width: wd, color: ti ? const Color(0xFFF6F8F3) : null, padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9), alignment: droite ? Alignment.topRight : Alignment.topLeft, child: w);
    final table = Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      columnWidths: const {1: FlexColumnWidth(1)},
      border: const TableBorder(horizontalInside: BorderSide(color: kT, width: 1.5)),
      children: [
        TableRow(decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kN, width: 2))), children: [
          cell(Text('CODE TIIME', style: th)), cell(Text('ARTICLE', style: th)), cell(Text('TYPE', style: th)), cell(Text('QTÉ', style: th), droite: true), cell(Text('UNITÉ', style: th)), cell(Text('PU HT', style: th), droite: true), cell(Text('TOTAL HT', style: th), droite: true), cell(Text('TTC', style: th), droite: true), cell(Text('À SAISIR DANS TIIME', style: th), droite: true, ti: true),
        ]),
        for (final l in L)
          TableRow(children: [
            cell(Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(6), border: Border.all(color: kN, width: 1.5)), child: Text('${l['code']}', style: titre(12, w: FontWeight.w700)))),
            cell(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${l['nom']}', style: texte(13, w: FontWeight.w700)), if ('${l['ref'] ?? ''}'.isNotEmpty) Text('Réf. ${l['ref']}', style: texte(11.5, c: kG))])),
            cell(Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: '${l['type']}'.contains('service') ? _kViolet : kV, borderRadius: BorderRadius.circular(6), border: Border.all(color: '${l['type']}'.contains('service') ? const Color(0xFF6B4FBF) : kN, width: 1.5)), child: Text('${l['type']}'.contains('service') ? 'Service' : 'Bien', style: titre(10.5, c: '${l['type']}'.contains('service') ? const Color(0xFF3B2A7A) : kN)))),
            cell(Text('${l['qte']}', style: texte(13)), droite: true),
            cell(Text('${l['unite']}', style: texte(13))),
            cell(Text(_pu(l['puHt']), style: texte(13)), droite: true),
            cell(Text(_pu(l['ht']), style: texte(13, w: FontWeight.w800)), droite: true),
            cell(Text(_pu(l['ttc']), style: texte(13)), droite: true),
            cell(Text('${l['tiime']}', style: texte(13, w: FontWeight.w700)), droite: true, ti: true),
          ]),
      ],
    );
    final copie = L.map((l) => ['${l['code']}', '${l['nom']}${l['qte'] != 1 ? ' (${l['qte']} ${l['unite']})' : ''}', '1', ((l['ht'] as num?) ?? 0).toDouble().toStringAsFixed(2).replaceAll('.', ',')].join('\t')).join('\n');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.only(bottom: 16),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kN, width: 2))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: large ? 34 : 24), const SizedBox(height: 6), Text('Atelier Mika · Chauché (85) · 02 59 15 42 75', style: texte(12.5, c: kG))])),
          dif != null
              ? Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('Bon de facturation', style: texte(12.5, c: kG)), Text('${dif['nomMois']}'.replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase()), style: titre(24)), Text('${c['origine'] ?? ''}', style: texte(12.5, c: kG)), Text('À payer au plus tard le ${dif['echeance']}', style: texte(12.5, c: kG))])
              : Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('Bon de commande', style: texte(12.5, c: kG)), Text('${c['id']}', style: titre(24)), Text('Commandée le ${_jourL(c['date'])}', style: texte(12.5, c: kG)), Text('${c['origine'] ?? ''}', style: texte(12.5, c: kG))]),
        ]),
      ),
      const SizedBox(height: 16),
      if (large) IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: client), const SizedBox(width: 14), Expanded(child: enc)])) else ...[client, const SizedBox(height: 10), enc],
      const SizedBox(height: 16),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: ConstrainedBox(constraints: BoxConstraints(minWidth: large ? 936 : 0), child: table)),
      Align(alignment: Alignment.centerRight, child: SizedBox(width: 340, child: Column(children: [const SizedBox(height: 14), _tot('Total HT', eur(t['ht'])), _tot('TVA 20 %', eur(t['tva'])), _tot('Total TTC', eur(t['ttc']), gr: true)]))),
      const SizedBox(height: 14),
      ctl['ok'] == true
          ? _Chk('Contrôle Tiime : ${eur(t['ht'])} HT + ${eur(t['tva'])} de TVA = ${eur(t['ttc'])} TTC, soit exactement ${dif != null ? 'le total du mois, remise déduite' : 'le montant encaissé'}.${dif != null && (num.tryParse('${dif['acomptes']}') ?? 0) > 0 ? ' Acompte déjà payé : − ${eur(dif['acomptes'])}, reste à payer ${eur(dif['reste'])}.' : ''}')
          : _Chk('Écart de ${eur(((ctl['ecart'] as num?) ?? 0).abs())}. Tiime donnera ${eur(t['ttc'])} pour ${eur(t['encaisse'])} encaissés (1 total sur 6 ne peut pas sortir d’un HT × 1,2). Ton comptable le passe en écart de règlement.', alerte: true),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.spaceBetween, children: [
        BoutonM('Copier pour Tiime', () async { await Clipboard.setData(ClipboardData(text: copie)); if (mounted) message(context, 'Lignes copiées : colle-les dans Tiime.'); }, ic: Icons.copy_rounded, haut: 40),
        BoutonM('Déposer dans Facturation', () => Navigator.of(context).pop(), ic: Icons.upload_rounded, vert: true, haut: 40),
      ]),
    ]);
  }
}
