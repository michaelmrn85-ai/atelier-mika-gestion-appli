// Maquette 2.0-L : Fournisseurs (commandes et fiches), Site et appli, Thèmes et Père Noël, Notifications,
// sans passer par la Gestion web. Mêmes adresses que la Gestion web : tout part sur Render.
import 'dart:async';
import 'dart:math';
import 'package:app_settings/app_settings.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/material.dart' hide showDialog;
import 'push.dart';
import 'saisie.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'theme.dart';
import 'prisecommande.dart' show ApercuPdf;

Map _m(Object? o) => o is Map ? o : const {};
List _l(Object? o) => o is List ? o : const [];

class LCarte extends StatelessWidget {
  final String t;
  final Widget child;
  const LCarte(this.t, this.child, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [const TraitVert(h: 18), const SizedBox(width: 8), Expanded(child: Text(t, style: titre(16.5)))]),
          const SizedBox(height: 12),
          child,
        ]),
      );
}

Widget _champ(TextEditingController c, String lib, {int lignes = 1}) => ChampM(lib, TextField(controller: c, minLines: lignes, maxLines: lignes, style: texte(14.5)));   // 2.2-Z5 : titre au-dessus

Widget _bouton(String t, VoidCallback? f, {bool vert = true, IconData? ic}) => BoutonM(t, f, vert: vert, ic: ic ?? Icons.check_rounded);   // 2.2-Z5

void _dire(BuildContext c, String t) => message(c, t);

/// Petit écran qui charge une adresse puis se redessine
abstract class _LEtat<T extends StatefulWidget> extends State<T> {
  bool charge = true;
  String err = '';
  Future<void> charger();
  @override
  void initState() {
    super.initState();
    charger().whenComplete(() { if (mounted) setState(() => charge = false); });
  }
  Future<bool> envoyer(Future<Rep> r, String ok) async {
    final x = await r;
    if (!mounted) return false;
    _dire(context, x.ok ? ok : x.erreur);
    return x.ok;
  }
}

// ————————————————————————— Fournisseurs › Fiches
class LFournisseurs extends StatefulWidget {
  const LFournisseurs({super.key});
  @override
  State<LFournisseurs> createState() => _LFournisseursState();
}

class _LFournisseursState extends _LEtat<LFournisseurs> {
  List F = [];
  @override
  Future<void> charger() async { final r = await Api.get('/api/fournisseurs/admin'); if (mounted) setState(() => F = _l(_m(r.json)['fournisseurs'])); }

  // Fiche fournisseur (maquette 2.1-A, 23/12/2026) : annuaire en boutons verts, Identité, Adresse, Coordonnées, Commandes
  Future<void> fiche(Map f) async {
    const champs = {'nom': 'Nom affiché', 'raisonSociale': 'Raison sociale', 'siret': 'SIRET', 'tva': 'N° de TVA', 'formeJuridique': 'Forme juridique', 'nafLib': 'Activité', 'contact': 'Contact', 'telephone': 'Téléphone', 'email': 'Mail', 'emailCommandes': 'Mail des commandes', 'numClient': 'Mon n° de client', 'delaiLivraison': 'Délai de livraison', 'franco': 'Franco (€ HT)', 'fraisPort': 'Frais de port (€ HT)', 'notes': 'Notes'};
    final c = {for (final k in champs.keys) k: TextEditingController(text: '${f[k] ?? ''}'.replaceAll('null', ''))};
    final a0 = couperAdresse('${f['adresse'] ?? ''}');
    final rue = TextEditingController(text: a0.rue), cp = TextEditingController(text: a0.cp), ville = TextEditingController(text: a0.ville);
    var mode = '${f['modeEnvoi'] ?? 'mail'}';
    final rech = TextEditingController();
    final extra = <String, Object?>{'siren': f['siren'], 'naf': f['naf']};
    bool? tvaOk = f['tvaValide'] is bool ? f['tvaValide'] as bool : null;
    var res = <Map>[], choix = -1, cherche = false, rempli = false, msg = '', cleAdr = 0, err = '', occupe = false;
    final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, set) {
          Future<void> chercher() async {
            final q = rech.text.trim();
            if (q.length < 3) return set(() => msg = 'Tape au moins 3 caractères : SIRET, SIREN, n° de TVA ou nom.');
            set(() { cherche = true; msg = ''; });
            final r = await Api.get('/api/fournisseurs/admin/recherche?q=${Uri.encodeComponent(q)}');
            final L = <Map>[];
            for (final x in _l(_m(r.json)['resultats']).map(_m)) {
              L.add({...x, '_etab': 'Siège'});
              for (final e in _l(x['etablissements']).map(_m)) {
                L.add({...x, 'siret': e['siret'], 'adresse': [e['adresse'], [e['cp'], e['ville']].where((v) => '${v ?? ''}'.isNotEmpty).join(' ')].where((v) => '${v ?? ''}'.isNotEmpty).join(', '), '_etab': e['actif'] == false ? 'Établissement fermé' : 'Établissement', 'tvaValide': null});
              }
            }
            set(() { cherche = false; res = L.take(8).toList(); choix = -1; msg = L.isEmpty ? (r.ok ? 'Aucune entreprise trouvée : remplis la fiche à la main.' : r.erreur) : ''; });
          }

          void prendre(int i) {
            final x = res[i];
            set(() {
              choix = i;
              for (final k in ['raisonSociale', 'siret', 'tva', 'formeJuridique', 'nafLib']) {
                if ('${x[k] ?? ''}'.isNotEmpty) c[k]!.text = '${x[k]}';
              }
              if (c['nom']!.text.trim().isEmpty) c['nom']!.text = '${x['nom'] ?? x['raisonSociale'] ?? ''}';
              extra['siren'] = x['siren'];
              extra['naf'] = x['naf'];
              tvaOk = x['tvaValide'] is bool ? x['tvaValide'] as bool : null;
              final a = couperAdresse('${x['adresse'] ?? ''}');
              rue.text = a.rue;
              cp.text = a.cp;
              ville.text = a.ville;
              cleAdr++;
              rempli = true;
            });
          }

          String sir(Object? v) {
            final t = '${v ?? ''}'.replaceAll(RegExp(r'\D'), '');
            return t.length == 14 ? '${t.substring(0, 3)} ${t.substring(3, 6)} ${t.substring(6, 9)} ${t.substring(9)}' : t;
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            title: Text.rich(TextSpan(children: [
              if ('${f['numero'] ?? ''}'.isNotEmpty) WidgetSpan(alignment: PlaceholderAlignment.middle, child: Container(margin: const EdgeInsets.only(right: 10), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(7)), child: Text('${f['numero']}', style: titre(13, c: kV)))),
              TextSpan(text: f.isEmpty ? 'Nouveau fournisseur' : '${f['nom']}', style: titre(22)),
            ])),
            content: SizedBox(width: 600, child: LayoutBuilder(builder: (_, k) {
              final deux = k.maxWidth >= 440;
              Widget r2(String a, String b) => deux ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _champ(c[a]!, champs[a]!)), const SizedBox(width: 10), Expanded(child: _champ(c[b]!, champs[b]!))]) : Column(children: [_champ(c[a]!, champs[a]!), _champ(c[b]!, champs[b]!)]);
              return SingleChildScrollView(
                padding: const EdgeInsets.only(top: 8),   // la légende de la première case n'est plus coupée
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _sec('Annuaire des entreprises'),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: rech, style: texte(14), onSubmitted: (_) => chercher(), decoration: InputDecoration(isDense: true, hintText: 'Chercher par SIRET, SIREN, n° de TVA ou nom', labelStyle: texte(13, c: kG), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))))),
                    const SizedBox(width: 8),
                    _bouton(cherche ? 'Recherche…' : 'Chercher', cherche ? null : chercher, ic: Icons.search_rounded),
                  ]),
                  if (res.isNotEmpty) PucesVertes(ic: Icons.apartment_rounded, [for (final x in res) (t: '${x['raisonSociale'] ?? x['nom']} · ${x['_etab']}', s: ['SIRET ${sir(x['siret'])}', couperAdresse('${x['adresse'] ?? ''}').cp + ' ' + couperAdresse('${x['adresse'] ?? ''}').ville].where((v) => v.trim().isNotEmpty).join(' · '))], choisi: choix, onTap: prendre),
                  if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(msg, style: texte(12.5, c: kG))),
                  if (rempli) BandeauOk(tvaOk == true ? 'Fiche remplie depuis l’annuaire officiel · n° de TVA vérifié auprès de la Commission européenne' : 'Fiche remplie depuis l’annuaire officiel'),
                  _sec('Identité'),
                  r2('nom', 'raisonSociale'),
                  deux
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: _champ(c['siret']!, 'SIRET')), const SizedBox(width: 10), Expanded(child: _tva(c['tva']!, tvaOk))])
                      : Column(children: [_champ(c['siret']!, 'SIRET'), _tva(c['tva']!, tvaOk)]),
                  r2('formeJuridique', 'nafLib'),
                  _sec('Adresse'),
                  AdresseRecherche(key: ValueKey(cleAdr), rue: rue, cp: cp, ville: ville, large: deux, champ: (t, lib, {change, clavier}) => ChampM(lib, TextField(controller: t, onChanged: change, keyboardType: clavier, style: texte(14.5)))),
                  _sec('Coordonnées'),
                  r2('contact', 'telephone'),
                  r2('email', 'emailCommandes'),
                  _sec('Commandes'),
                  r2('numClient', 'delaiLivraison'),
                  r2('franco', 'fraisPort'),
                  _champ(c['notes']!, 'Notes', lignes: 2),
                  Text('Envoi des commandes', style: texte(13, c: kG, w: FontWeight.w700)),
                  const SizedBox(height: 6),
                  CartesChoix(const [(v: 'mail', t: 'Par mail', s: 'Le bon part tout seul', ic: Icons.mail_outline_rounded, off: false), (v: 'edi', t: 'EDI', s: 'Bientôt', ic: Icons.sync_alt_rounded, off: true), (v: 'manuel', t: 'Manuel', s: 'Je le passe moi-même', ic: Icons.edit_outlined, off: false)], mode, (v) => set(() => mode = v)),   // 2.2-Z5
                ]),
              );
            })),
            actions: [
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(right: 8), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: Text(err, style: texte(12.5, c: const Color(0xFFC62828), w: FontWeight.w700)))),
              BoutonM('Annuler', () => Navigator.pop(d, false)),
              _bouton(occupe ? 'Enregistrement…' : 'Enregistrer', occupe
                  ? null
                  : () async {
                      // 23/12 : on enregistre fenêtre ouverte ; en cas de refus, l'erreur s'affiche ici et rien n'est perdu
                      if (mode == 'mail' && c['emailCommandes']!.text.trim().isEmpty && c['email']!.text.trim().isNotEmpty) c['emailCommandes']!.text = c['email']!.text.trim();
                      final corps = <String, Object?>{for (final k in champs.keys) k: c[k]!.text.trim(), 'adresse': joindreAdresse(rue.text, cp.text, ville.text), 'modeEnvoi': mode, if ('${extra['siren'] ?? ''}'.isNotEmpty) 'siren': '${extra['siren']}', if ('${extra['naf'] ?? ''}'.isNotEmpty) 'naf': '${extra['naf']}', if (tvaOk != null) 'tvaValide': tvaOk};
                      set(() { occupe = true; err = ''; });
                      final r = await (f.isEmpty ? Api.post('/api/fournisseurs/admin', corps) : Api.put('/api/fournisseurs/admin/${f['id']}', corps));
                      if (!d.mounted) return;
                      if (!r.ok) return set(() { occupe = false; err = r.erreur; });
                      Navigator.pop(d, true);
                    }),
            ],
          );
        }));
    if (ok != true || !mounted) return;
    _dire(context, 'Fournisseur enregistré.');
    charger();
  }

  // 2.2-Z5 : titre de section de la charte (trait vert penché + titre)
  Widget _sec(String t) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 10),
        child: Row(children: [const TraitVert(h: 16), const SizedBox(width: 8), Text(t, style: titre(16))]),
      );

  Widget _tva(TextEditingController t, bool? ok) => ChampM('N° de TVA',   // 2.2-Z5
        TextField(controller: t, style: texte(14.5), decoration: InputDecoration(suffixIcon: ok == true ? Padding(padding: const EdgeInsets.only(right: 8), child: Center(widthFactor: 1, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFE8FFD9), borderRadius: BorderRadius.circular(99)), child: Text('✓ vérifié', style: texte(11, c: const Color(0xFF2F7A0C), w: FontWeight.w700))))) : null)),
      );

  @override
  Widget build(BuildContext context) => charge
      ? const Center(child: CircularProgressIndicator(color: kN))
      : LCarte('Fournisseurs', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final f in F.map(_m))
            Material(color: Colors.transparent, child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text.rich(TextSpan(children: [
                if ('${f['numero'] ?? ''}'.isNotEmpty) WidgetSpan(alignment: PlaceholderAlignment.middle, child: Container(margin: const EdgeInsets.only(right: 8), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(6)), child: Text('${f['numero']}', style: titre(11.5, c: kV)))),
                TextSpan(text: '${f['nom']}', style: titre(15)),
              ])),
              subtitle: Text([f['siret'], f['email'] ?? f['emailCommandes'], '${f['produits'] ?? 0} produit(s)'].where((x) => '${x ?? ''}'.isNotEmpty).join(' · '), style: texte(12.5, c: kG)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Switch(value: f['actif'] != false, activeTrackColor: kV, onChanged: f['fixe'] == true ? null : (v) async { if (await envoyer(Api.put('/api/fournisseurs/admin/${f['id']}', {'actif': v}), v ? 'Fournisseur actif.' : 'Fournisseur inactif.')) charger(); }),
                const Icon(Icons.edit_outlined, size: 18),
              ]),
              onTap: () => fiche(f),
            )),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: _bouton('Nouveau fournisseur', () => fiche(const {}), ic: Icons.add_rounded)),
        ]));
}

// ————————————————————————— Paramétrage › Site et appli
class LSiteAppli extends StatefulWidget {
  const LSiteAppli({super.key});
  @override
  State<LSiteAppli> createState() => _LSiteAppliState();
}

class _LSiteAppliState extends _LEtat<LSiteAppli> {
  List ban = [], ann = [], evt = [];
  Map hiv = {};
  @override
  Future<void> charger() async {
    final r = await Future.wait([Api.get('/api/site/admin/bannieres'), Api.get('/api/appli/admin/annonces'), Api.get('/api/appli/admin/evenements'), Api.get('/api/hivernage')]);
    if (!mounted) return;
    setState(() { ban = [..._l(_m(r[0].json)['bannieres'])]; ann = [..._l(_m(r[1].json)['annonces'])]; evt = [..._l(_m(r[2].json)['evenements'])]; hiv = _m(r[3].json); });
  }

  Future<void> nouvelleBanniere() async {
    final r = await FilePicker.platform.pickFiles(withData: true, type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp']);
    final f = r?.files.firstOrNull;
    if (f?.bytes == null || !mounted) return;
    final t = TextEditingController(), lien = TextEditingController(), du = TextEditingController(), au = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text('Nouvelle bannière', style: titre(20)),
          content: SizedBox(width: 460, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(f!.bytes!, height: 120, fit: BoxFit.cover)),
            const SizedBox(height: 10),
            _champ(t, 'Titre (pour toi)'),
            _champ(lien, 'Lien au clic (page du site, facultatif)'),
            _champ(du, 'Du (AAAA-MM-JJ, facultatif)'),
            _champ(au, 'Au (AAAA-MM-JJ, facultatif)'),
            Text('Image JPEG, PNG ou WebP, 3 Mo maximum.', style: texte(12, c: kG)),
          ])),
          actions: [BoutonM('Annuler', () => Navigator.pop(d, false)), _bouton('Mettre en ligne', () => Navigator.pop(d, true))],
        ));
    if (ok != true) return;
    final cle = 'banniere-${List.generate(32, (_) => Random().nextInt(16).toRadixString(16)).join()}';
    final ext = (f!.extension ?? 'jpg').toLowerCase();
    final up = await Api.envoyerBrut('/api/accueil-photos-bin/$cle', f.bytes!, ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg');
    if (!up.ok) { if (mounted) _dire(context, up.erreur); return; }
    if (await envoyer(Api.put('/api/site/admin/bannieres', {'bannieres': [...ban, {'cle': cle, 'titre': t.text.trim(), 'lien': lien.text.trim(), 'du': du.text.trim(), 'au': au.text.trim(), 'actif': true}]}), 'Bannière en ligne sur le site et l’appli.')) charger();
  }

  Future<void> annonce([Map a = const {}]) async {
    final t = TextEditingController(text: '${a['texte'] ?? ''}'), du = TextEditingController(text: '${a['du'] ?? ''}'), au = TextEditingController(text: '${a['au'] ?? ''}'), lien = TextEditingController(text: '${a['lien'] ?? ''}');
    var coul = '${a['coul'] ?? 'vert'}';
    final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, set) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text('Annonce de l’appli', style: titre(20)),
          content: SizedBox(width: 460, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ChampM('Texte (60 caractères)', TextField(controller: t, maxLength: 60)),
            _champ(du, 'Du (AAAA-MM-JJTHH:MM)'),
            _champ(au, 'Au (AAAA-MM-JJTHH:MM)'),
            _champ(lien, 'Lien (page du site, ex. famille.html?f=saison)'),
            CartesChoix(const [(v: 'vert', t: 'Vert', s: null, ic: null, off: false), (v: 'noir', t: 'Noir', s: null, ic: null, off: false), (v: 'blanc', t: 'Blanc', s: null, ic: null, off: false)], coul, (v) => set(() => coul = v), min: 90),
          ])),
          actions: [BoutonM('Annuler', () => Navigator.pop(d, false)), _bouton('Enregistrer', () => Navigator.pop(d, true))],
        )));
    if (ok != true) return;
    final n = {...a, 'texte': t.text.trim(), 'du': du.text.trim(), 'au': au.text.trim(), 'lien': lien.text.trim(), 'coul': coul};
    final L = [for (final x in ann) if (!identical(x, a)) x, if (n['texte'] != '') n];
    if (await envoyer(Api.put('/api/appli/admin/annonces', {'annonces': L}), 'Annonce enregistrée : elle est en ligne.')) charger();
  }

  @override
  Widget build(BuildContext context) {
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 23/12/2026 : bannières, annonce de l'appli et thèmes de saison retirés de la Gestion (le site et l'appli passent par Claude)
      LCarte('Mode hivernage', Row(children: [
        Icon(hiv['actif'] == true ? Icons.ac_unit_rounded : Icons.wb_sunny_outlined, color: kN),
        const SizedBox(width: 10),
        Expanded(child: Text(hiv['actif'] == true ? 'Actif : le site et l’appli sont en mode hivernage (${hiv['du'] ?? ''} → ${hiv['au'] ?? ''}).' : 'Inactif.', style: texte(14, w: FontWeight.w600))),
      ])),
      LCarte('Pop-up événement', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (evt.isEmpty) Text('Aucun événement.', style: texte(13.5, c: kG)),
        for (final e in evt.map(_m))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: kV,
            title: Text('${e['titre'] ?? 'Événement'}', style: titre(14)),
            subtitle: Text('${e['ligne'] ?? ''}', style: texte(12, c: kG)),
            value: e['actif'] == true,
            onChanged: (v) async { if (await envoyer(Api.put('/api/appli/admin/evenements', {'evenements': [for (final x in evt) identical(x, e) ? {...e, 'actif': v} : x]}), 'Événement enregistré.')) charger(); },
          ),
      ])),
    ]);
  }
}

// ————————————————————————— Paramétrage › Thèmes et Père Noël
class LThemes extends StatefulWidget {
  const LThemes({super.key});
  @override
  State<LThemes> createState() => _LThemesState();
}

class _LThemesState extends _LEtat<LThemes> {
  List th = [], pn = [];
  String enCours = '';
  @override
  Future<void> charger() async {
    final r = await Future.wait([Api.get('/api/site/admin/themes'), Api.get('/api/pere-noel')]);
    if (!mounted) return;
    setState(() { th = [..._l(_m(r[0].json)['themes'])]; enCours = '${_m(r[0].json)['enCours'] ?? ''}'; pn = _l(_m(r[1].json)['listes']); });
  }

  @override
  Widget build(BuildContext context) {
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LCarte('Lettres au Père Noël', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (pn.isEmpty) Text('Aucune lettre.', style: texte(13.5, c: kG)),
        for (final x in pn.map(_m))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${x['prenom'] ?? x['nom'] ?? 'Lettre'}', style: titre(14)),
            subtitle: Text('${x['le'] ?? x['date'] ?? ''}', style: texte(12, c: kG)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Ouvrir / imprimer', icon: const Icon(Icons.print_outlined), onPressed: () => Api.ouvrirPdf('/api/pere-noel/${x['id']}/fichier', 'lettre-pere-noel')),
              IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline), onPressed: () async { if (await envoyer(Api.supprimer('/api/pere-noel/${x['id']}'), 'Lettre supprimée.')) charger(); }),
            ]),
          ),
      ])),
    ]);
  }
}

// ————————————————————————— Paramétrage › Notifications
class LNotifs extends StatefulWidget {
  const LNotifs({super.key});
  @override
  State<LNotifs> createState() => _LNotifsState();
}

class _LNotifsState extends _LEtat<LNotifs> {
  String? tk;
  Map<String, bool> pr = {};
  static const noms = {
    'commande': 'Nouvelles commandes', 'paiement': 'Paiements', 'devis': 'Devis acceptés ou refusés', 'rdv': 'Rendez-vous', 'message': 'Messages des clients', 'chat': 'Chat du site et de l’appli',
    'mail': 'Mails reçus', 'avis': 'Avis clients', 'fichiers': 'Fichiers envoyés', 'perenoel': 'Lettres au Père Noël', 'question': 'Questions et formulaires', 'mailing': 'Mailing (ouverture, clic)',
    'site': 'Visiteurs sur le site', 'appli': 'Visiteurs sur l’appli', 'panier': 'Paniers abandonnés', 'client': 'Nouveaux clients', 'alerte': 'Alertes du serveur',
  };
  // 2.2-J : l'essai dit enfin la vérité (connu du serveur, autorisation Android / ChromeOS, essai reçu ici)
  Map<String, Object?>? diag;
  bool enTest = false;

  Future<void> _essai() async {
    setState(() {
      enTest = true;
      diag = null;
    });
    final aut = await Push.autorisees();
    final avant = Push.dernierEssai.value;
    Push.bulleEssai.value = null;
    final r = await Api.post('/caisse/api/push/test', {'token': tk});
    final j = _m(r.json);
    final connu = r.ok ? j['inconnu'] != true : null;
    if (connu == false) await Push.enregistrer();
    final envoye = r.ok && connu == true && ((j['envoyes'] as num?) ?? 0) > 0;
    DateTime? recu;
    if (envoye) {
      for (var i = 0; i < 12 && recu == null; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (Push.dernierEssai.value != avant) recu = Push.dernierEssai.value;
      }
      if (recu != null) {
        for (var i = 0; i < 4 && Push.bulleEssai.value == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
    }
    if (mounted) setState(() {
      enTest = false;
      diag = {'connu': connu, 'autorise': aut, 'envoye': envoye, 'recu': recu, 'bulle': Push.bulleEssai.value};
    });
  }

  Widget _diagnostic() {
    final d = diag!;
    final connu = d['connu'] as bool?, aut = d['autorise'] as bool?, envoye = d['envoye'] == true, recu = d['recu'] as DateTime?, bulle = d['bulle'] as String?;
    String hh(DateTime t) => '${t.hour} h ${t.minute.toString().padLeft(2, '0')}';
    Widget ligne(String t, bool ok, String v) => Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EB)))),
          child: Row(children: [
            Expanded(child: Text(t, style: texte(14, w: FontWeight.w500))),
            Text('${ok ? '✅' : '❌'} $v', style: texte(14, c: ok ? kN : const Color(0xFFD64545), w: FontWeight.w700)),
          ]),
        );
    String? titreA, texteA;
    if (connu == null) {
      titreA = 'Pas de réponse du serveur';
      texteA = 'Vérifie la connexion internet de cet appareil, puis refais l’essai.';
    } else if (connu == false) {
      titreA = 'Inconnu du serveur';
      texteA = 'Cet appareil vient d’être réenregistré : refais l’essai.';
    } else if (!envoye) {
      titreA = 'Échec d’envoi';
      texteA = 'Firebase refuse cet appareil : déconnecte-toi puis reconnecte-toi à la Gestion.';
    } else if (aut == false) {
      titreA = 'Le Chromebook cache les notifications de la Gestion';
      texteA = 'Elles arrivent, mais ChromeOS ne les montre pas. Touche « Autoriser » puis vérifie que « Ne pas déranger » est coupé.';
    } else if (recu == null) {
      titreA = 'L’essai n’est pas arrivé ici';
      texteA = 'Vérifie la connexion internet de cet appareil, puis refais l’essai.';
    } else if (bulle != null && bulle != 'ok') {
      titreA = bulle == 'absente' ? 'ChromeOS a masqué la bulle en bas à droite' : 'La bulle n’a pas pu s’afficher';
      texteA = bulle == 'absente'
          ? 'L’appli la reçoit mais le Chromebook la cache. Touche « Réglages du Chromebook » et active les notifications de la Gestion. Vérifie aussi en bas à droite (heure) que « Ne pas déranger » est coupé.'
          : 'Erreur d’affichage : ${bulle.length > 120 ? bulle.substring(0, 120) : bulle}';
    }
    Widget bouton(String t, bool vert, VoidCallback f) => Expanded(child: BoutonM(t, f, vert: vert, plein: true));   // 2.2-Z5
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBord, width: 1.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Diagnostic de cet appareil', style: titre(16)),
        const SizedBox(height: 4),
        ligne('Connu du serveur', connu == true, connu == true ? 'Oui' : connu == false ? 'Non · réenregistré' : 'Pas de réponse'),
        ligne('Autorisation Android / ChromeOS', aut != false, aut == false ? 'Bloquées' : 'Autorisées'),
        ligne('Firebase a livré l’essai', recu != null, recu != null ? 'Oui · reçu dans l’appli à ${hh(recu)}' : envoye ? 'Pas reçu ici' : 'Non'),
        if (recu != null) ligne('Bulle en bas à droite', bulle == null || bulle == 'ok', bulle == 'ok' ? 'Affichée' : bulle == null ? 'Envoyée' : bulle == 'absente' ? 'Masquée par ChromeOS' : 'Erreur'),
        if (titreA == null) ...[
          const SizedBox(height: 10),
          Text('Reçue ici ✔ Tout est bon sur cet appareil.', style: texte(14, w: FontWeight.w700)),
        ] else ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(color: const Color(0xFFFFFBEB), border: Border.all(color: const Color(0xFFE8A33A), width: 2), borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titreA, style: titre(14.5)),
              const SizedBox(height: 2),
              Text(texteA!, style: texte(13.5, c: const Color(0xFF5A3A00), w: FontWeight.w500).copyWith(height: 1.45)),
            ]),
          ),
          if (aut == false || (bulle != null && bulle != 'ok')) ...[
            const SizedBox(height: 12),
            Row(children: [
              bouton('Autoriser les notifications', true, () async {
                await Push.demanderAutorisation();
                final a = await Push.autorisees();
                if (mounted) setState(() => diag = {...diag!, 'autorise': a});
              }),
              const SizedBox(width: 10),
              bouton('Réglages du Chromebook', false, () => AppSettings.openAppSettings(type: AppSettingsType.notification)),
            ]),
          ],
        ],
      ]),
    );
  }

  @override
  Future<void> charger() async {
    tk = await Push.jeton();
    if (tk == null) return;
    final r = await Api.get('/caisse/api/push/fcm/prefs?token=${Uri.encodeComponent(tk!)}');
    final m = _m(_m(r.json)['prefs']);
    if (mounted) setState(() => pr = {for (final k in noms.keys) k: m[k] != false});
  }

  @override
  Widget build(BuildContext context) {
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    return LCarte('Notifications sur cet appareil', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Choisis ce qui arrive sur cet appareil. Chaque téléphone ou Chromebook a ses propres réglages ; la cloche garde tout l’historique.', style: texte(13.5, w: FontWeight.w500)),
      const SizedBox(height: 10),
      if (tk == null)
        Text('Les notifications ne sont pas activées sur cet appareil (autorisation refusée ou pas encore connectée).', style: texte(13.5, c: kG))
      else ...[
        for (final k in noms.keys)
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            activeTrackColor: kV,
            title: Text(noms[k]!, style: texte(14, w: FontWeight.w700)),
            value: pr[k] ?? true,
            onChanged: (v) async {
              setState(() => pr[k] = v);
              await envoyer(Api.post('/caisse/api/push/fcm/trafic', {'token': tk, 'prefs': pr}), v ? '${noms[k]} : activé' : '${noms[k]} : coupé');
            },
          ),
        const SizedBox(height: 8),
        Align(alignment: Alignment.centerLeft, child: _bouton(enTest ? 'Essai en cours…' : 'Envoyer une notification d’essai', enTest ? () {} : _essai, ic: Icons.notifications_active_outlined)),
        if (diag != null) ...[const SizedBox(height: 14), _diagnostic()],
      ],
    ]));
  }
}

// ————————————————————————— Fournisseurs › Commandes : nouvelle commande
Future<void> nouvelleCommandeF(BuildContext context, VoidCallback apres) async {
  final rf = await Api.get('/api/fournisseurs/admin');
  final F = [for (final f in _l(_m(rf.json)['fournisseurs'])) if (_m(f)['actif'] != false) _m(f)];
  if (!context.mounted) return;
  if (F.isEmpty) return _dire(context, 'Aucun fournisseur actif : ajoute-le dans Fournisseurs › Fiches.');
  Map four = F.first;
  final lignes = <Map<String, dynamic>>[];
  List trouves = [];
  var rechMsg = '', tour = 0;
  Timer? attente;
  final q = TextEditingController(), ref = TextEditingController(), des = TextEditingController(), qte = TextEditingController(text: '1'), pu = TextEditingController(), note = TextEditingController();
  DateTime? livraison;
  num n(String t) => num.tryParse(t.trim().replaceAll(',', '.')) ?? 0;
  // Produits du fournisseur avec leur réf. (23/12) : la liste s'affiche dès l'ouverture, la recherche (réf. ou désignation) se lance en tapant
  Future<void> chercher(StateSetter set) async {
    final k = ++tour;
    final r = await Api.get('/api/commandes-fournisseurs/admin/produits/${Uri.encodeComponent('${four['id']}')}?q=${Uri.encodeComponent(q.text.trim())}');
    if (k != tour) return;
    final L = _l(_m(r.json)['produits']);
    set(() {
      trouves = L;
      rechMsg = !r.ok ? r.erreur : L.isNotEmpty ? '' : q.text.trim().isEmpty ? (_m(r.json)['recherche'] == true ? 'Tape une réf. ou un modèle pour chercher dans le catalogue.' : 'Pas de produit enregistré chez ce fournisseur : ajoute une ligne avec sa réf. ci-dessous.') : 'Aucun produit ne correspond : ajoute une ligne avec sa réf. ci-dessous.';
    });
  }

  var premier = true;
  final ok = await showDialog<bool>(context: context, builder: (d) => StatefulBuilder(builder: (d, set) {
        if (premier) {
          premier = false;
          Future.microtask(() => chercher(set));
        }
        final tot = lignes.fold<num>(0, (s, l) => s + (l['qte'] as num) * (l['pu'] as num));
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Nouvelle commande'),
          content: FormAvecResume(
            note: four['modeEnvoi'] == 'manuel' ? 'Commande manuelle : tu la passes toi-même (téléphone, site), puis tu la notes comme passée.' : 'Envoi par mail : le bon de commande en PDF part chez ${four['nom'] ?? 'le fournisseur'}, toi en copie, après l’aperçu.',
            apercu: () => [
              ('Fournisseur', '${four['nom'] ?? ''}'),
              if (livraison != null) ('Livraison souhaitée', '${livraison!.day.toString().padLeft(2, '0')}/${livraison!.month.toString().padLeft(2, '0')}/${livraison!.year}'),
              for (final l in lignes) ('${l['qte']} ×', '${l['designation']}${'${l['ref'] ?? ''}'.isEmpty ? '' : ' (réf. ${l['ref']})'} · ${euros((l['qte'] as num) * (l['pu'] as num))} HT'),
              ('Total HT', euros(tot)),
              ('Note', note.text),
            ],
            resume: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 4),
              LigneR('Fournisseur', '${four['nom'] ?? ''}'),
              if ('${four['numClient'] ?? ''}'.isNotEmpty) LigneR('N° client', '${four['numClient']}'),
              LigneR('Articles', '${lignes.length} · ${lignes.fold<num>(0, (s, l) => s + (l['qte'] as num))} unités'),
              Container(height: 1, color: kTrait2, margin: const EdgeInsets.only(top: 6)),
              Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 0), child: Text('Total HT', style: texte(13, c: kGris2))),
              Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 2), child: Text(euros(tot), style: titre(24, w: FontWeight.w600))),
              Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 6), child: Text('Port et TVA selon la fiche du fournisseur', style: texte(12, c: kGris2))),
            ]),
            form: LayoutBuilder(builder: (_, k) {
              final lg = k.maxWidth >= 700;
              String dt(DateTime x) => '${x.day.toString().padLeft(2, '0')}/${x.month.toString().padLeft(2, '0')}/${x.year}';
              final fourChamp = ChampM('Fournisseur', DropdownButtonFormField<String>(
                initialValue: '${four['id']}',
                isExpanded: true,
                items: [for (final f in F) DropdownMenuItem(value: '${f['id']}', child: Text('${f['numero'] != null ? '${f['numero']} · ' : ''}${f['nom']}', overflow: TextOverflow.ellipsis))],
                onChanged: (v) {
                  set(() { four = F.firstWhere((f) => '${f['id']}' == v); trouves = []; });
                  chercher(set);
                },
              ), requis: true, bas: 0);
              final livChamp = ChampM('Livraison souhaitée', InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: () async {
                  final j = await showDatePicker(context: d, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)), initialDate: livraison ?? DateTime.now().add(const Duration(days: 7)));
                  if (j != null) set(() => livraison = j);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(suffixIcon: Icon(Icons.calendar_today_outlined, size: 15)),
                  child: Text(livraison == null ? 'Facultatif' : dt(livraison!), style: texte(13.5, c: livraison == null ? const Color(0xFF9AA197) : kN)),
                ),
              ), bas: 0);
              final envoiChamp = ChampM('Envoi', InputDecorator(decoration: const InputDecoration(), child: Text(four['modeEnvoi'] == 'manuel' ? 'Commande manuelle' : 'Par mail (PDF)', style: texte(13.5))), bas: 0);
              final hd = texte(11, c: const Color(0xFF8A9187), w: FontWeight.w500).copyWith(letterSpacing: .3);
              Widget cel(Widget c, {double? w, bool fin = false}) => w == null ? Expanded(child: c) : SizedBox(width: w, child: Align(alignment: fin ? Alignment.centerRight : Alignment.centerLeft, child: c));
              return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (lg) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 2, child: fourChamp), const SizedBox(width: 16), Expanded(child: livChamp), const SizedBox(width: 16), Expanded(child: envoiChamp)])
                else ...[fourChamp, const SizedBox(height: 12), livChamp, const SizedBox(height: 12), envoiChamp],
                const TraitF(),
                const TitreSection('Articles'),
                TextField(controller: q, decoration: const InputDecoration(hintText: 'Ajouter un article : réf. ou désignation du catalogue', prefixIcon: Icon(Icons.search_rounded, size: 17)), onChanged: (_) {
                  attente?.cancel();
                  attente = Timer(const Duration(milliseconds: 350), () => chercher(set));
                }, onSubmitted: (_) => chercher(set)),
                if (trouves.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 190),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFD3D8CF))),
                    child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
                      for (final (i, p) in trouves.take(12).map(_m).indexed)
                        InkWell(
                          onTap: () => set(() => lignes.add({'ref': p['ref'] ?? '', 'produitRef': p['produitRef'] ?? '', 'designation': p['designation'], 'qte': 1, 'pu': (p['pu'] as num?) ?? 0})),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: kTrait2))),
                            child: Row(children: [
                              const Icon(Icons.add_rounded, size: 15, color: kGris2),
                              const SizedBox(width: 8),
                              Expanded(child: Text('${p['designation']}', style: texte(13), overflow: TextOverflow.ellipsis)),
                              Text(['${p['ref'] ?? ''}'.isEmpty ? '' : 'Réf. ${p['ref']}', p['pu'] != null ? '${euros(p['pu'] as num?)} HT' : ''].where((x) => x.isNotEmpty).join(' · '), style: texte(12, c: kGris2)),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                if (trouves.length > 12) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${trouves.length - 12} autre(s) : précise la recherche.', style: texte(12, c: kGris2))),
                if (rechMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(rechMsg, style: texte(12, c: kGris2))),
                const SizedBox(height: 12),
                Container(
                  color: const Color(0xFFFAFBF9),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: null,
                  child: Row(children: [
                    if (lg) cel(Text('RÉF.', style: hd), w: 120),
                    cel(Text('DÉSIGNATION', style: hd)),
                    cel(Text('QTÉ', style: hd), w: 80, fin: true),
                    const SizedBox(width: 10),
                    cel(Text('PU HT', style: hd), w: 100, fin: true),
                    if (lg) cel(Text('TOTAL HT', style: hd), w: 100, fin: true),
                    const SizedBox(width: 36),
                  ]),
                ),
                Container(height: 1, color: kTrait),
                for (final (i, l) in lignes.indexed)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))),
                    child: Row(children: [
                      if (lg) cel(Text('${l['ref'] ?? ''}', style: texte(13)), w: 120),
                      cel(Text('${l['designation']}', style: texte(13), overflow: TextOverflow.ellipsis)),
                      cel(TextFormField(key: ValueKey('q${l.hashCode}'), initialValue: '${l['qte']}', textAlign: TextAlign.right, decoration: const InputDecoration(contentPadding: EdgeInsets.fromLTRB(8, 6, 8, 6)), onChanged: (v) => set(() => l['qte'] = n(v))), w: 80),
                      const SizedBox(width: 10),
                      cel(TextFormField(key: ValueKey('p${l.hashCode}'), initialValue: '${l['pu']}'.replaceAll('.', ','), textAlign: TextAlign.right, decoration: const InputDecoration(suffixText: ' €', contentPadding: EdgeInsets.fromLTRB(8, 6, 8, 6)), onChanged: (v) => set(() => l['pu'] = n(v))), w: 100),
                      if (lg) cel(Text(euros((l['qte'] as num) * (l['pu'] as num)), style: texte(13, w: FontWeight.w600)), w: 100, fin: true),
                      SizedBox(width: 36, child: InkWell(onTap: () => set(() => lignes.removeAt(i)), child: const Icon(Icons.close_rounded, size: 15, color: Color(0xFF9AA197)))),
                    ]),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))),
                  child: Row(children: [
                    if (lg) SizedBox(width: 120, child: Padding(padding: const EdgeInsets.only(right: 10), child: TextField(controller: ref, decoration: const InputDecoration(hintText: 'Réf.', contentPadding: EdgeInsets.fromLTRB(8, 6, 8, 6))))),
                    Expanded(child: TextField(controller: des, decoration: const InputDecoration(hintText: 'Autre article (désignation)', contentPadding: EdgeInsets.fromLTRB(8, 6, 8, 6)))),
                    const SizedBox(width: 10),
                    SizedBox(width: 80, child: TextField(controller: qte, textAlign: TextAlign.right, decoration: const InputDecoration(hintText: 'Qté', contentPadding: EdgeInsets.fromLTRB(8, 6, 8, 6)))),
                    const SizedBox(width: 10),
                    SizedBox(width: 100, child: TextField(controller: pu, textAlign: TextAlign.right, decoration: const InputDecoration(hintText: '0,00', contentPadding: EdgeInsets.fromLTRB(8, 6, 8, 6)))),
                    if (lg) const SizedBox(width: 100),
                    SizedBox(width: 36, child: Align(alignment: Alignment.centerRight, child: BoutonM('', () {
                      if (des.text.trim().isEmpty) return;
                      set(() => lignes.add({'ref': ref.text.trim(), 'designation': des.text.trim(), 'qte': n(qte.text), 'pu': n(pu.text)}));
                      ref.clear(); des.clear(); pu.clear(); qte.text = '1';
                    }, ic: Icons.add_rounded))),
                  ]),
                ),
                const TraitF(),
                ChampM('Note pour le fournisseur', TextField(controller: note, minLines: 3, maxLines: 5, decoration: const InputDecoration(hintText: 'Facultatif')), bas: 0),
              ]);
            })),
          actions: [
            BoutonM('Annuler', () => Navigator.pop(d, false)),
            _bouton('Créer la commande', lignes.isEmpty ? null : () => Navigator.pop(d, true)),
          ],
        );
      }));
  if (ok != true || !context.mounted) return;
  final r = await Api.post('/api/commandes-fournisseurs/admin', {'fournisseurId': four['id'], 'lignes': lignes, 'note': note.text.trim(), if (livraison != null) 'livraisonSouhaitee': '${livraison!.year}-${livraison!.month.toString().padLeft(2, '0')}-${livraison!.day.toString().padLeft(2, '0')}'});
  if (!context.mounted) return;
  _dire(context, r.ok ? 'Commande ${_m(_m(r.json)['commande'])['numero'] ?? ''} créée : envoie-la quand tu es prêt.' : r.erreur);
  if (r.ok) {
    apres();
    final c = _m(_m(r.json)['commande']);
    if (c.isNotEmpty) await ouvrirCommandeF(context, c, apres);
  }
}

// ————————————————————————— Formulaires 2027 : aperçu avant envoi d'une commande fournisseur (maquette v3, écran 3)
Future<bool> apercuEnvoiCommandeF(BuildContext context, Map c) async {
  final manuel = c['modeEnvoi'] == 'manuel', mail = '${c['emailCommandes'] ?? ''}', num = '${c['numero'] ?? ''}', four = '${c['fournisseurNom'] ?? ''}';
  final r = await ouvrirPage<bool>(context, (d) {
    final large = MediaQuery.sizeOf(d).width >= 900;
    final pdf = Container(
      decoration: BoxDecoration(color: const Color(0xFFEEF0EC), borderRadius: BorderRadius.circular(10), border: Border.all(color: kTrait)),
      padding: const EdgeInsets.all(22),
      child: SingleChildScrollView(child: Center(child: Container(decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 4, offset: Offset(0, 1))]), child: ApercuPdf('/api/commandes-fournisseurs/admin/${c['id']}/pdf', largeur: large ? 430 : MediaQuery.sizeOf(d).width - 80)))),
    );
    Widget lig(String a, Widget b) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))),
          child: Row(children: [SizedBox(width: 60, child: Text(a, style: texte(13, c: const Color(0xFF8A9187)))), Expanded(child: b)]),
        );
    final droite = CadreResume(manuel ? 'Commande manuelle' : 'Le mail', [
      if (manuel)
        Padding(padding: const EdgeInsets.all(18), child: Text('Rien n’est envoyé : tu passes la commande $num chez $four (téléphone, site…), puis elle passe « À réceptionner ».', style: texte(13.5)))
      else ...[
        lig('À', Text(mail.isEmpty ? four : '$four ($mail)', style: texte(13))),
        lig('Copie', Text('toi', style: texte(13))),
        lig('Objet', Text('Bon de commande $num — Atelier Mika', style: texte(13))),
        lig('PJ', Row(children: [
          Container(
            padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFD3D8CF))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1), decoration: BoxDecoration(color: const Color(0xFFFFD6E2), borderRadius: BorderRadius.circular(3)), child: Text('PDF', style: texte(10, c: const Color(0xFFB0204A), w: FontWeight.w600))),
              const SizedBox(width: 6),
              Text('$num.pdf', style: texte(12)),
            ]),
          ),
        ])),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Bonjour,\n\nVeuillez trouver ci-joint notre bon de commande $num${'${c['livraisonSouhaitee'] ?? ''}'.isEmpty ? '' : ', pour une livraison souhaitée le ${'${c['livraisonSouhaitee']}'.split('-').reversed.join('/')}'}.${'${c['note'] ?? ''}'.isEmpty ? '' : '\n${c['note']}'}\n\nMerci de nous confirmer la prise en compte et de rappeler le n° $num sur le bon de livraison et la facture.\n\nCordialement,', style: texte(13.5).copyWith(height: 1.6)),
            const SizedBox(height: 12),
            Row(children: [
              SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: 16),
              const SizedBox(width: 12),
              Flexible(child: Text('02 59 15 42 75 · atelier-mika.fr', style: texte(12, c: const Color(0xFF8A9187)))),
            ]),
          ]),
        ),
      ],
    ]);
    return PageF(
      fil: 'Fournisseurs › Commandes',
      titre: Text('Commande $num'),
      etape: 2,
      etape2: manuel ? 'Aperçu' : 'Aperçu et envoi',
      cadre: false,
      defile: true,
      boutons: [
        BoutonM('‹ Modifier', () => Navigator.pop(d, false), leger: true),
        BoutonM('Garder en brouillon', () => Navigator.pop(d, false)),
        BoutonM(manuel ? 'Oui, elle est passée' : 'Envoyer maintenant', () => Navigator.pop(d, true), vert: true),
      ],
      corps: large
          ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: 11, child: pdf), const SizedBox(width: 24), Expanded(flex: 10, child: SingleChildScrollView(child: droite))])
          : ListView(children: [SizedBox(height: 520, child: pdf), const SizedBox(height: 16), droite]),
    );
  });
  return r == true;
}

// ————————————————————————— Fournisseurs › Commandes : une commande (envoyer, réceptionner, PDF)
Future<void> ouvrirCommandeF(BuildContext context, Map c, VoidCallback apres) async {
  final id = '${c['id']}';
  final L = _l(c['lignes']);
  final recu = [for (final l in L) TextEditingController(text: '${_m(l)['qte'] ?? ''}')];
  await showDialog(context: context, builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('${c['numero']} · ${c['fournisseurNom'] ?? ''}', style: titre(19)),
        content: SizedBox(width: 560, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${c['statutLib'] ?? c['statut']} · ${euros(_m(c['totaux'])['ttc'] as num?)} TTC', style: texte(14, w: FontWeight.w700)),
          const SizedBox(height: 10),
          for (final (i, l) in L.indexed)
            Row(children: [
              Expanded(child: Text('${_m(l)['designation']} × ${_m(l)['qte']}', style: texte(13.5))),
              if (c['statut'] == 'envoyee' || c['statut'] == 'recue_partie') SizedBox(width: 80, child: TextField(controller: recu[i], decoration: const InputDecoration(isDense: true, hintText: 'reçu'))),
            ]),
        ]))),
        actions: [
          BoutonM('Bon de commande (PDF)', () => Api.ouvrirPdf('/api/commandes-fournisseurs/admin/$id/pdf', '${c['numero']}'), haut: 38),
          if (c['statut'] == 'a_envoyer')
            _bouton(c['modeEnvoi'] == 'manuel' ? 'Commande passée' : 'Envoyer au fournisseur', () async {
              // Garde-fou : aperçu avant envoi (le bon de commande en PDF + le mail qui part), rien ne part sans confirmation
              final manuel = c['modeEnvoi'] == 'manuel';
              final ok = await apercuEnvoiCommandeF(d, c);
              if (ok != true) return;
              final r = await Api.post('/api/commandes-fournisseurs/admin/$id/envoyer', {});
              if (d.mounted) { Navigator.pop(d); _dire(context, r.ok ? (manuel ? 'Commande ${c['numero']} notée comme passée : à réceptionner à l’arrivée.' : 'Commande ${c['numero']} envoyée par mail, toi en copie.') : r.erreur); }
              apres();
            }, ic: c['modeEnvoi'] == 'manuel' ? Icons.check_rounded : Icons.send_rounded),
          if (c['statut'] == 'envoyee' || c['statut'] == 'recue_partie')
            _bouton('Enregistrer la réception', () async {
              final r = await Api.post('/api/commandes-fournisseurs/admin/$id/reception', {'lignes': [for (final t in recu) {'recue': t.text.trim(), 'abime': 0}]});
              if (d.mounted) { Navigator.pop(d); _dire(context, r.ok ? 'Réception enregistrée (bon de réception créé).' : r.erreur); }
              apres();
            }),
          BoutonM('Fermer', () => Navigator.pop(d)),
        ],
      ));
}

/// Lien utile : ouvrir une adresse externe
Future<void> lOuvrir(String u) => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);

/// Paramétrage › Banque et paiement : changer le RIB (mot de passe de la Gestion demandé, mail de confirmation envoyé par le serveur)
Future<Map?> changerRib(BuildContext context, Map b) async {
  final tit = TextEditingController(text: '${b['titulaire'] ?? ''}'), bq = TextEditingController(text: '${b['banque'] ?? ''}'), iban = TextEditingController(), bic = TextEditingController(text: '${b['bic'] ?? ''}'), mdp = TextEditingController();
  final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Changer le RIB', style: titre(20)),
        content: SizedBox(width: 440, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _champ(tit, 'Titulaire'),
          _champ(bq, 'Banque'),
          _champ(iban, 'Nouvel IBAN'),
          _champ(bic, 'BIC'),
          ChampM('Mot de passe de la Gestion', TextField(controller: mdp, obscureText: true)),
          const SizedBox(height: 10),
          Text('Protection contre la fraude au RIB : un mail de confirmation part sur ta boîte de l’atelier.', style: texte(12.5, c: kG)),
        ])),
        actions: [BoutonM('Annuler', () => Navigator.pop(d, false)), _bouton('Changer le RIB', () => Navigator.pop(d, true))],
      ));
  if (ok != true) return null;
  final r = await Api.post('/caisse/api/banque', {'titulaire': tit.text.trim(), 'banque': bq.text.trim(), 'iban': iban.text.trim(), 'bic': bic.text.trim(), 'moyens': b['moyens'], 'motdepasse': mdp.text});
  if (context.mounted) _dire(context, r.ok ? 'RIB enregistré ✓' : r.erreur);
  return r.ok ? _m(r.json) : null;
}
