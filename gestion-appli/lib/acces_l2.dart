// Maquette 2.0-L : Paramétrage (Fournisseurs, Site et appli, Thèmes et Père Noël, Notifications) et Compta › Commandes fournisseurs,
// sans passer par la Gestion web. Mêmes adresses que la Gestion web : tout part sur Render.
import 'dart:async';
import 'dart:math';
import 'package:app_settings/app_settings.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'push.dart';
import 'saisie.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'theme.dart';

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

Widget _champ(TextEditingController c, String lib, {int lignes = 1}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(controller: c, minLines: lignes, maxLines: lignes, style: texte(14), decoration: InputDecoration(isDense: true, labelText: lib, labelStyle: texte(13, c: kG), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
    );

Widget _bouton(String t, VoidCallback? f, {bool vert = true, IconData? ic}) => FilledButton.icon(
      onPressed: f,
      style: FilledButton.styleFrom(backgroundColor: vert ? kV : kN, foregroundColor: vert ? kN : Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      icon: Icon(ic ?? Icons.check_rounded, size: 18),
      label: Text(t, style: titre(14, c: vert ? kN : Colors.white)),
    );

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

// ————————————————————————— Paramétrage › Fournisseurs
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
                    Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: rech, style: texte(14), onSubmitted: (_) => chercher(), decoration: InputDecoration(isDense: true, labelText: 'Chercher par SIRET, SIREN, n° de TVA ou nom', labelStyle: texte(13, c: kG), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))))),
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
                  AdresseRecherche(key: ValueKey(cleAdr), rue: rue, cp: cp, ville: ville, large: deux, champ: (t, lib, {change, clavier}) => Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: t, onChanged: change, keyboardType: clavier, style: texte(14), decoration: InputDecoration(isDense: true, labelText: lib, labelStyle: texte(13, c: kG), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))))),
                  _sec('Coordonnées'),
                  r2('contact', 'telephone'),
                  r2('email', 'emailCommandes'),
                  _sec('Commandes'),
                  r2('numClient', 'delaiLivraison'),
                  r2('franco', 'fraisPort'),
                  _champ(c['notes']!, 'Notes', lignes: 2),
                  Text('Envoi des commandes', style: texte(13, c: kG, w: FontWeight.w700)),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(segments: const [ButtonSegment(value: 'mail', label: Text('Par mail')), ButtonSegment(value: 'edi', label: Text('EDI (bientôt)')), ButtonSegment(value: 'manuel', label: Text('Manuel'))], selected: {mode}, onSelectionChanged: (s) => set(() => mode = s.first)),
                ]),
              );
            })),
            actions: [
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(right: 8), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: Text(err, style: texte(12.5, c: const Color(0xFFC62828), w: FontWeight.w700)))),
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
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

  Widget _sec(String t) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Row(children: [Transform(transform: Matrix4.skewX(-0.45), child: Container(width: 14, height: 5, color: kV)), const SizedBox(width: 8), Text(t.toUpperCase(), style: texte(11, c: kG, w: FontWeight.w800).copyWith(letterSpacing: 1.3))]),
      );

  Widget _tva(TextEditingController t, bool? ok) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: t, style: texte(14), decoration: InputDecoration(isDense: true, labelText: 'N° de TVA', labelStyle: texte(13, c: kG), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), suffixIcon: ok == true ? Padding(padding: const EdgeInsets.only(right: 8), child: Center(widthFactor: 1, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFE8FFD9), borderRadius: BorderRadius.circular(99)), child: Text('✓ vérifié', style: texte(11, c: const Color(0xFF2F7A0C), w: FontWeight.w700))))) : null)),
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
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), _bouton('Mettre en ligne', () => Navigator.pop(d, true))],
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
            TextField(controller: t, maxLength: 60, decoration: const InputDecoration(labelText: 'Texte (60 caractères)')),
            _champ(du, 'Du (AAAA-MM-JJTHH:MM)'),
            _champ(au, 'Au (AAAA-MM-JJTHH:MM)'),
            _champ(lien, 'Lien (page du site, ex. famille.html?f=saison)'),
            SegmentedButton<String>(segments: const [ButtonSegment(value: 'vert', label: Text('Vert')), ButtonSegment(value: 'noir', label: Text('Noir')), ButtonSegment(value: 'blanc', label: Text('Blanc'))], selected: {coul}, onSelectionChanged: (s) => set(() => coul = s.first)),
          ])),
          actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), _bouton('Enregistrer', () => Navigator.pop(d, true))],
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
    Widget bouton(String t, bool vert, VoidCallback f) => Expanded(
          child: Material(
            color: vert ? kV : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kBordBouton, width: 1.5)),
            child: InkWell(borderRadius: BorderRadius.circular(14), onTap: f, child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Center(child: Text(t, style: titre(14.5))))),
          ),
        );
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

// ————————————————————————— Compta › Commandes fournisseurs : nouvelle commande
Future<void> nouvelleCommandeF(BuildContext context, VoidCallback apres) async {
  final rf = await Api.get('/api/fournisseurs/admin');
  final F = [for (final f in _l(_m(rf.json)['fournisseurs'])) if (_m(f)['actif'] != false) _m(f)];
  if (!context.mounted) return;
  if (F.isEmpty) return _dire(context, 'Aucun fournisseur actif : ajoute-le dans Paramétrage › Fournisseurs.');
  Map four = F.first;
  final lignes = <Map<String, dynamic>>[];
  List trouves = [];
  var rechMsg = '', tour = 0;
  Timer? attente;
  final q = TextEditingController(), ref = TextEditingController(), des = TextEditingController(), qte = TextEditingController(text: '1'), pu = TextEditingController(), note = TextEditingController();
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
          title: Text('Nouvelle commande fournisseur', style: titre(20)),
          content: SizedBox(width: 600, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DropdownButtonFormField<String>(
              initialValue: '${four['id']}',
              decoration: const InputDecoration(labelText: 'Fournisseur'),
              items: [for (final f in F) DropdownMenuItem(value: '${f['id']}', child: Text('${f['numero'] != null ? '${f['numero']} · ' : ''}${f['nom']}'))],
              onChanged: (v) {
                set(() { four = F.firstWhere((f) => '${f['id']}' == v); trouves = []; });
                chercher(set);
              },
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: q, decoration: const InputDecoration(isDense: true, labelText: 'Chercher par réf. ou désignation chez ce fournisseur'), onChanged: (_) {
                attente?.cancel();
                attente = Timer(const Duration(milliseconds: 350), () => chercher(set));
              }, onSubmitted: (_) => chercher(set))),
              IconButton(icon: const Icon(Icons.search_rounded), onPressed: () => chercher(set)),
            ]),
            const SizedBox(height: 8),
            if (trouves.isNotEmpty)
              PucesVertes(ic: Icons.inventory_2_outlined, [for (final p in trouves.take(12).map(_m)) (t: '${p['designation']}', s: ['${p['ref'] ?? ''}'.isEmpty ? '' : 'Réf. ${p['ref']}', p['pu'] != null ? '${euros(p['pu'] as num?)} HT' : ''].where((x) => x.isNotEmpty).join(' · '))], onTap: (i) {
                final p = _m(trouves[i]);
                set(() => lignes.add({'ref': p['ref'] ?? '', 'produitRef': p['produitRef'] ?? '', 'designation': p['designation'], 'qte': 1, 'pu': (p['pu'] as num?) ?? 0}));
              }),
            if (trouves.length > 12) Text('${trouves.length - 12} autre(s) : précise la recherche.', style: texte(12, c: kG)),
            if (rechMsg.isNotEmpty) Text(rechMsg, style: texte(12.5, c: kG)),
            const Divider(),
            Text('LIGNES', style: texte(11, c: kG, w: FontWeight.w800)),
            for (final (i, l) in lignes.indexed)
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${l['designation']}', style: texte(13.5)),
                  if ('${l['ref'] ?? ''}'.isNotEmpty) Text('Réf. ${l['ref']}', style: texte(11.5, c: kG, w: FontWeight.w700)),
                ])),
                SizedBox(width: 60, child: TextFormField(initialValue: '${l['qte']}', decoration: const InputDecoration(isDense: true, labelText: 'Qté'), onChanged: (v) => set(() => l['qte'] = n(v)))),
                const SizedBox(width: 6),
                SizedBox(width: 80, child: TextFormField(initialValue: '${l['pu']}'.replaceAll('.', ','), decoration: const InputDecoration(isDense: true, labelText: 'PU HT'), onChanged: (v) => set(() => l['pu'] = n(v)))),
                IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => set(() => lignes.removeAt(i))),
              ]),
            Row(children: [
              SizedBox(width: 110, child: TextField(controller: ref, decoration: const InputDecoration(isDense: true, hintText: 'Réf.'))),
              const SizedBox(width: 6),
              Expanded(child: TextField(controller: des, decoration: const InputDecoration(isDense: true, hintText: 'Autre article (désignation)'))),
              const SizedBox(width: 6),
              SizedBox(width: 60, child: TextField(controller: qte, decoration: const InputDecoration(isDense: true, hintText: 'Qté'))),
              const SizedBox(width: 6),
              SizedBox(width: 80, child: TextField(controller: pu, decoration: const InputDecoration(isDense: true, hintText: 'PU HT'))),
              IconButton(icon: const Icon(Icons.add_rounded), onPressed: () {
                if (des.text.trim().isEmpty) return;
                set(() => lignes.add({'ref': ref.text.trim(), 'designation': des.text.trim(), 'qte': n(qte.text), 'pu': n(pu.text)}));
                ref.clear(); des.clear(); pu.clear(); qte.text = '1';
              }),
            ]),
            const SizedBox(height: 8),
            TextField(controller: note, minLines: 1, maxLines: 3, decoration: const InputDecoration(isDense: true, labelText: 'Note pour le fournisseur (facultatif)')),
            const SizedBox(height: 10),
            Text('Total ${euros(tot)} HT', style: titre(16), textAlign: TextAlign.right),
          ]))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
            _bouton('Créer la commande', lignes.isEmpty ? null : () => Navigator.pop(d, true)),
          ],
        );
      }));
  if (ok != true || !context.mounted) return;
  final r = await Api.post('/api/commandes-fournisseurs/admin', {'fournisseurId': four['id'], 'lignes': lignes, 'note': note.text.trim()});
  if (!context.mounted) return;
  _dire(context, r.ok ? 'Commande ${_m(_m(r.json)['commande'])['numero'] ?? ''} créée : envoie-la quand tu es prêt.' : r.erreur);
  if (r.ok) {
    apres();
    final c = _m(_m(r.json)['commande']);
    if (c.isNotEmpty) await ouvrirCommandeF(context, c, apres);
  }
}

// ————————————————————————— Compta › Commandes fournisseurs : une commande (envoyer, réceptionner, PDF)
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
              if (c['statut'] == 'envoyee' || c['statut'] == 'recue_partie') SizedBox(width: 80, child: TextField(controller: recu[i], decoration: const InputDecoration(isDense: true, labelText: 'reçu'))),
            ]),
        ]))),
        actions: [
          TextButton(onPressed: () => Api.ouvrirPdf('/api/commandes-fournisseurs/admin/$id/pdf', '${c['numero']}'), child: const Text('Bon de commande (PDF)')),
          if (c['statut'] == 'a_envoyer')
            _bouton('Envoyer au fournisseur', () async {
              final r = await Api.post('/api/commandes-fournisseurs/admin/$id/envoyer', {});
              if (d.mounted) { Navigator.pop(d); _dire(context, r.ok ? 'Commande envoyée.' : r.erreur); }
              apres();
            }, ic: Icons.send_rounded),
          if (c['statut'] == 'envoyee' || c['statut'] == 'recue_partie')
            _bouton('Enregistrer la réception', () async {
              final r = await Api.post('/api/commandes-fournisseurs/admin/$id/reception', {'lignes': [for (final t in recu) {'recue': t.text.trim(), 'abime': 0}]});
              if (d.mounted) { Navigator.pop(d); _dire(context, r.ok ? 'Réception enregistrée (bon de réception créé).' : r.erreur); }
              apres();
            }),
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Fermer')),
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
          TextField(controller: mdp, obscureText: true, decoration: const InputDecoration(labelText: 'Mot de passe de la Gestion')),
          const SizedBox(height: 10),
          Text('Protection contre la fraude au RIB : un mail de confirmation part sur ta boîte de l’atelier.', style: texte(12.5, c: kG)),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), _bouton('Changer le RIB', () => Navigator.pop(d, true))],
      ));
  if (ok != true) return null;
  final r = await Api.post('/caisse/api/banque', {'titulaire': tit.text.trim(), 'banque': bq.text.trim(), 'iban': iban.text.trim(), 'bic': bic.text.trim(), 'moyens': b['moyens'], 'motdepasse': mdp.text});
  if (context.mounted) _dire(context, r.ok ? 'RIB enregistré ✓' : r.erreur);
  return r.ok ? _m(r.json) : null;
}
