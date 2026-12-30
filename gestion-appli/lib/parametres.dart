import 'package:flutter/material.dart';
import 'api.dart';
import 'j_commun.dart';
import 'radio.dart' show ouvrirRadio;
import 'signature_apercu.dart';
import 'acces_l2.dart';
import 'theme.dart';

/// Paramétrage (maquette 2.0-J validée le 23/12/2026) : 9 tuiles claires au lieu de 11 onglets ; chacune s'ouvre à côté
/// (Chromebook) ou en plein écran (téléphone). Chaque réglage est enregistré tout de suite sur le serveur.

const _joursN = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
// clé du serveur : 0 = dimanche … 6 = samedi
String _cleJour(int i) => '${(i + 1) % 7}';

String _hm(int m) => '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
String _hCourt(int m) => m % 60 == 0 ? '${m ~/ 60}h' : '${m ~/ 60}h${(m % 60).toString().padLeft(2, '0')}';

class Pa extends ChangeNotifier {
  static final e = Pa();
  String? tuile = 'horaires';
  String q = '';
  Map? horaires, banque, nettoyage;
  List<Map> signatures = [];
  bool modifie = false, envoi = false;

  void maj() => notifyListeners();

  Future<void> charger() async {
    final r = await Future.wait([Api.get('/caisse/api/horaires'), Api.get('/caisse/api/banque'), Api.get('/caisse/api/signatures'), Api.get('/api/nettoyage')]);
    if (r[0].ok && r[0].json is Map && !modifie) horaires = Map.of(r[0].json as Map);
    if (r[1].ok && r[1].json is Map) banque = r[1].json as Map;
    if (r[2].ok && r[2].json is Map) signatures = (((r[2].json as Map)['signatures'] as List?) ?? []).whereType<Map>().map((m) => Map.of(m)).toList();
    if (r[3].ok && r[3].json is Map) nettoyage = r[3].json as Map;
    maj();
  }

  Map get semaine => (horaires?['semaine'] as Map?) ?? const {};
  List<List<int>> plages(int i) => ((semaine[_cleJour(i)] as List?) ?? []).whereType<List>().map((p) => [(p[0] as num).toInt(), (p[1] as num).toInt()]).toList();
  List<Map> get fermetures => ((horaires?['fermetures'] as List?) ?? []).whereType<Map>().toList();

  void setPlages(int i, List<List<int>> p) {
    final s = Map.of(semaine);
    s[_cleJour(i)] = p;
    horaires = {...?horaires, 'semaine': s};
    modifie = true;
    maj();
  }

  void setFermetures(List<Map> f) {
    horaires = {...?horaires, 'fermetures': f};
    modifie = true;
    maj();
  }

  Future<String?> enregistrerHoraires() async {
    envoi = true;
    maj();
    final r = await Api.post('/caisse/api/horaires', {'semaine': semaine, 'fermetures': fermetures});
    envoi = false;
    if (!r.ok) {
      maj();
      return r.erreur;
    }
    modifie = false;
    if (r.json is Map) horaires = Map.of(r.json as Map);
    maj();
    return null;
  }

  String resumeHoraires() {
    if (horaires == null) return '…';
    String j(int i) {
      final p = plages(i);
      if (p.isEmpty) return '';
      return '${_hCourt(p.first[0])}–${_hCourt(p.last[1])}';
    }

    final lv = j(0), sam = j(5);
    final memes = [for (var i = 0; i < 5; i++) j(i)].toSet().length == 1;
    return [if (lv.isNotEmpty) memes ? 'Lun–ven $lv' : 'Semaine variable', if (sam.isNotEmpty) 'sam $sam'].join(' · ');
  }
}

class _Tuile {
  final String cle;
  final IconData ic;
  final String nom;
  final String Function() sous;
  const _Tuile(this.cle, this.ic, this.nom, this.sous);
}

List<_Tuile> get _tuiles {
  final e = Pa.e;
  final net = (e.nettoyage?['reglages'] as Map?) ?? const {};
  final moy = ((e.banque?['moyens'] as Map?)?['particulier'] as Map?) ?? const {};
  return [
    _Tuile('horaires', Icons.schedule_rounded, 'Horaires et retraits', e.resumeHoraires),
    _Tuile('banque', Icons.account_balance_outlined, 'Banque et paiement', () => e.banque == null ? '…' : ['RIB', if (moy['cb'] != false) 'Crédit Mutuel', 'carte dès 0,01 €'].join(' · ')),
    _Tuile('signatures', Icons.edit_outlined, 'Signatures des mails', () => '${e.signatures.length} signature${e.signatures.length > 1 ? 's' : ''}'),
    _Tuile('notifs', Icons.notifications_none_rounded, 'Notifications', () => 'ce que tu reçois et où'),
    _Tuile('site', Icons.celebration_outlined, 'Événements', () => 'pop-up événement, hivernage'),
    _Tuile('themes', Icons.mail_outline_rounded, 'Lettres au Père Noël', () => 'les lettres reçues'),
    _Tuile('radio', Icons.radio_outlined, 'Radio', () => 'la radio de l’atelier'),
    _Tuile('nettoyage', Icons.delete_sweep_outlined, 'Nettoyage des fichiers', () => e.nettoyage == null ? '…' : (net['actif'] == true ? 'automatique · après ${net['joursCommandes'] ?? 90} jours' : 'coupé')),
  ];
}

class Parametres extends StatefulWidget {
  final bool large;
  const Parametres({super.key, required this.large});
  @override
  State<Parametres> createState() => _ParametresState();
}

class _ParametresState extends State<Parametres> {
  Pa get e => Pa.e;
  @override
  void initState() {
    super.initState();
    e.charger();
  }

  void _ouvrir(BuildContext context, _Tuile t) {
    if (t.cle == 'radio') return ouvrirRadio(context);
    e.tuile = t.cle;
    e.maj();
    if (!widget.large) Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PanneauTel(t)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final large = widget.large;
          final q = e.q.trim().toLowerCase();
          final L = _tuiles.where((t) => q.isEmpty || '${t.nom} ${t.sous()}'.toLowerCase().contains(q)).toList();
          // 2.2-V : cartes compactes (icône, nom, résumé, flèche), deux colonnes, sans vide au milieu
          final grille = GridView(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: large ? 2 : 1, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 74),
            padding: const EdgeInsets.only(right: 4, bottom: 6),
            shrinkWrap: !large,
            physics: large ? null : const NeverScrollableScrollPhysics(),
            children: [for (final t in L) _CarteTuile(t, sel: large && e.tuile == t.cle, onTap: () => _ouvrir(context, t))],
          );
          if (!large) {
            return JPage(
              large: false,
              corps: ListView(children: [
                SizedBox(height: 44, child: _Recherche(onChanged: (v) {
                  e.q = v;
                  e.maj();
                })),
                const SizedBox(height: 10),
                grille,
              ]),
            );
          }
          final t = _tuiles.where((x) => x.cle == e.tuile).firstOrNull;
          return JPage(
            large: true,
            aide: 'Chaque réglage est enregistré tout de suite sur le serveur ; le site et l’appli se mettent à jour seuls.',
            corps: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 120, child: grille),
              const SizedBox(width: 16),
              Expanded(flex: 100, child: SingleChildScrollView(padding: const EdgeInsets.only(right: 6, bottom: 8), child: t == null ? const JCarte(child: JEtat(vide: 'Choisis un réglage.')) : JCarte(titre: t.nom, child: _Panneau(t.cle, large: true)))),
            ]),
          );
        },
      );
}

class _CarteTuile extends StatelessWidget {
  final _Tuile t;
  final bool sel;
  final VoidCallback onTap;
  const _CarteTuile(this.t, {required this.sel, required this.onTap});
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.only(right: 3, bottom: 3),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: sel ? kN : kJBord, width: sel ? 2 : 1.5),
              boxShadow: sel ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null,
            ),
            child: Row(children: [
              CarreM(ic: t.ic, on: sel, taille: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.nom, style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 1),
                  Text(t.sous(), style: texte(12, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              Container(width: 28, height: 28, decoration: BoxDecoration(color: sel ? kV : kD, shape: BoxShape.circle), child: const Icon(Icons.chevron_right_rounded, size: 18, color: kN)),
            ]),
          ),
        ),
      );
}

class _Recherche extends StatelessWidget {
  final ValueChanged<String> onChanged;
  const _Recherche({required this.onChanged});
  @override
  Widget build(BuildContext context) => TextField(
        onChanged: onChanged,
        style: texte(14, w: FontWeight.w600),
        decoration: InputDecoration(
          hintText: 'Chercher un réglage',
          hintStyle: texte(14, c: kG2, w: FontWeight.w600),
          prefixIcon: const Icon(Icons.search, size: 20, color: kG2),
          filled: true,
          fillColor: Colors.white,
          contentPadding: EdgeInsets.zero,
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kN, width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
        ),
      );
}

class _PanneauTel extends StatelessWidget {
  final _Tuile t;
  const _PanneauTel(this.t);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Pa.e,
        builder: (context, _) => Scaffold(
          backgroundColor: kFond,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: const Border(bottom: BorderSide(color: kV, width: 3)),
            title: Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Flexible(child: Text(t.nom, style: titre(20), overflow: TextOverflow.ellipsis))]),
          ),
          body: ListView(padding: const EdgeInsets.all(14), children: [JCarte(large: false, child: _Panneau(t.cle, large: false))]),
        ),
      );
}

class _Panneau extends StatelessWidget {
  final String cle;
  final bool large;
  const _Panneau(this.cle, {required this.large});
  @override
  Widget build(BuildContext context) => switch (cle) {
        'horaires' => _Horaires(),
        'banque' => _Banque(),
        'signatures' => _Signatures(),
        'nettoyage' => _Nettoyage(),
        'notifs' => const LNotifs(),
        'site' => const LSiteAppli(),
        'themes' => const LThemes(),
        _ => const SizedBox(),
      };
}

// ——————————————————— Horaires et retraits
class _Horaires extends StatelessWidget {
  _Horaires();
  @override
  Widget build(BuildContext context) {
    final e = Pa.e;
    if (e.horaires == null) return const Padding(padding: EdgeInsets.all(20), child: Center(child: ChargementM(taille: 48)));
    final auj = jIso(DateTime.now());
    final ferm = e.fermetures.where((f) => '${f['fin'] ?? f['debut'] ?? ''}'.compareTo(auj) >= 0).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < 7; i++)
        InkWell(
          onTap: () => _modifierJour(context, i),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF0F2EE), width: 1.5))),
            child: Row(children: [
              SizedBox(width: 90, child: Text(_joursN[i], style: texte(13.5, w: FontWeight.w800))),
              Expanded(child: Text(e.plages(i).isEmpty ? 'Fermé' : e.plages(i).map((p) => '${_hm(p[0])} – ${_hm(p[1])}').join(' · '), style: texte(13.5, c: e.plages(i).isEmpty ? kG : kN, w: FontWeight.w600))),
              if (e.plages(i).isNotEmpty) Padding(padding: const EdgeInsets.only(right: 8), child: _Crayon(() => _modifierJour(context, i))),
              JInter(e.plages(i).isNotEmpty, (v) => e.setPlages(i, v ? (i == 5 ? [[540, 720]] : [[540, 720], [840, 1080]]) : [])),
            ]),
          ),
        ),
      const SizedBox(height: 10),
      for (final f in ferm)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: JInfo('Fermeture exceptionnelle : ${f['debut'] == f['fin'] || f['fin'] == null ? 'le ${jDate('${f['debut']}')}' : 'du ${jDate('${f['debut']}')} au ${jDate('${f['fin']}')}'}${'${f['motif'] ?? ''}'.isNotEmpty ? ' · ${f['motif']}' : ''} · affichée sur le site et l’appli', or: true, ic: Icons.event_busy_outlined)),
            IconButton(onPressed: () => e.setFermetures(e.fermetures.where((x) => x != f).toList()), icon: const Icon(Icons.close_rounded, size: 18), tooltip: 'Retirer'),
          ]),
        ),
      const SizedBox(height: 6),
      Row(children: [
        JBouton('Ajouter une fermeture', () => _ajouterFermeture(context), ic: Icons.add_rounded),
        const Spacer(),
        JBouton(e.modifie ? 'Enregistrer' : 'Enregistré', e.modifie
            ? () async {
                final err = await e.enregistrerHoraires();
                if (context.mounted) message(context, err ?? 'Horaires enregistrés : le site et l’appli sont à jour.');
              }
            : null, style: JStyle.vert, occupe: e.envoi, ic: e.modifie ? null : Icons.check_rounded),
      ]),
    ]);
  }

  Future<void> _modifierJour(BuildContext context, int i) async {
    final e = Pa.e;
    final p = e.plages(i).map((x) => [...x]).toList();
    if (p.isEmpty) p.add([540, 720]);
    final res = await showDialog<List<List<int>>>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          Future<void> heure(int k, int j) async {
            final h = await showTimePicker(context: d, initialTime: TimeOfDay(hour: p[k][j] ~/ 60, minute: p[k][j] % 60));
            if (h != null) set(() => p[k][j] = h.hour * 60 + h.minute);
          }

          Widget champ(int k, int j) => InkWell(
                onTap: () => heure(k, j),
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: kMenuBord, width: 1.5)), child: Text(_hm(p[k][j]), style: titre(16))),
              );
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Text(_joursN[i], style: titre(20)),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var k = 0; k < p.length; k++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [champ(k, 0), Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('–', style: titre(16))), champ(k, 1), const Spacer(), IconButton(onPressed: () => set(() => p.removeAt(k)), icon: const Icon(Icons.close_rounded, size: 18))]),
                ),
              if (p.length < 3) Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => set(() => p.add([840, 1080])), icon: const Icon(Icons.add_rounded, color: kN), label: Text('Ajouter une plage', style: texte(13.5, w: FontWeight.w700)))),
            ]),
            actions: [
              BoutonM('Annuler', () => Navigator.pop(d)),
              FilledButton(onPressed: () => Navigator.pop(d, p), style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), child: Text('OK', style: titre(14))),
            ],
          );
        },
      ),
    );
    if (res == null) return;
    if (res.any((x) => x[1] <= x[0])) {
      if (context.mounted) message(context, 'Chaque plage doit finir après son début.');
      return;
    }
    res.sort((a, b) => a[0].compareTo(b[0]));
    e.setPlages(i, res);
  }

  Future<void> _ajouterFermeture(BuildContext context) async {
    final n = DateTime.now();
    final r = await showDateRangePicker(context: context, firstDate: DateTime(n.year, n.month, n.day), lastDate: n.add(const Duration(days: 365)), helpText: 'Fermeture exceptionnelle');
    if (r == null || !context.mounted) return;
    final motif = TextEditingController(text: 'Congés');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Motif (affiché aux clients)', style: titre(18)),
        content: JChamp(motif, aide: 'Congés, inventaire…'),
        actions: [
          BoutonM('Annuler', () => Navigator.pop(d, false)),
          FilledButton(onPressed: () => Navigator.pop(d, true), style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), child: Text('Ajouter', style: titre(14))),
        ],
      ),
    );
    if (ok != true) return;
    Pa.e.setFermetures([...Pa.e.fermetures, {'debut': jIso(r.start), 'fin': jIso(r.end), 'motif': motif.text.trim(), 'plages': []}]);
  }
}

// ——————————————————— Banque et paiement
class _Banque extends StatelessWidget {
  _Banque();
  @override
  Widget build(BuildContext context) {
    final e = Pa.e, b = e.banque;
    if (b == null) return const Padding(padding: EdgeInsets.all(20), child: Center(child: ChargementM(taille: 48)));
    final moy = Map<String, dynamic>.from((b['moyens'] as Map?) ?? const {});
    Map<String, dynamic> grp(String k) => Map<String, dynamic>.from((moy[k] as Map?) ?? const {});
    Future<void> changer(String g, String k, bool v) async {
      final m = Map<String, dynamic>.from(moy);
      if (g == 'chorus') {
        m['chorus'] = v;
      } else {
        final x = grp(g);
        x[k] = v;
        m[g] = x;
      }
      final r = await Api.post('/caisse/api/banque', {'moyens': m});
      if (r.ok && r.json is Map) {
        e.banque = r.json as Map;
        e.maj();
      }
      if (context.mounted) message(context, r.ok ? 'Enregistré : le site et l’appli sont à jour.' : r.erreur);
    }

    Widget ligne(String t, bool on, ValueChanged<bool> f) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [Expanded(child: Text(t, style: texte(13.5, w: FontWeight.w600))), JInter(on, f)]),
        );
    final iban = '${b['iban'] ?? ''}';
    final ibanAff = iban.isEmpty ? 'Pas encore de RIB' : iban.replaceAllMapped(RegExp(r'.{4}'), (m) => '${m[0]} ').trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('RIB repris sur les devis et factures', style: etiquette(10.5, c: kVt)),
          const SizedBox(height: 6),
          Text('${b['titulaire'] ?? ''}', style: titre(15)),
          SelectableText(ibanAff, style: texte(13.5, w: FontWeight.w700)),
          Text('${b['bic'] ?? ''}${'${b['banque'] ?? ''}'.isNotEmpty ? ' · ${b['banque']}' : ''}', style: texte(12.5, c: kG, w: FontWeight.w600)),
        ]),
      ),
      const SizedBox(height: 6),
      Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () async { final n = await changerRib(context, b); if (n != null && n.isNotEmpty) { e.banque = Map.of(n); e.maj(); } }, child: Text('Changer le RIB (mot de passe demandé)', style: texte(12.5, w: FontWeight.w800)))),
      const _Monetico(),
      const SizedBox(height: 10),
      const JLib('Particuliers'),
      ligne('Carte bancaire (Crédit Mutuel, dès 0,01 €)', grp('particulier')['cb'] != false, (v) => changer('particulier', 'cb', v)),
      ligne('Virement instantané', grp('particulier')['virementInstantane'] == true, (v) => changer('particulier', 'virementInstantane', v)),
      ligne('Virement', grp('particulier')['virement'] == true, (v) => changer('particulier', 'virement', v)),
      const SizedBox(height: 6),
      const JLib('Professionnels'),
      ligne('Carte bancaire (Crédit Mutuel, dès 0,01 €)', grp('pro')['cb'] != false, (v) => changer('pro', 'cb', v)),
      ligne('Virement instantané', grp('pro')['virementInstantane'] == true, (v) => changer('pro', 'virementInstantane', v)),
      ligne('Virement', grp('pro')['virement'] == true, (v) => changer('pro', 'virement', v)),
      ligne('Chorus Pro (administrations)', moy['chorus'] == true, (v) => changer('chorus', '', v)),
    ]);
  }
}

// ——————————————————— Paiement en ligne Crédit Mutuel – Monetico (30/12/2026) : état + paiement d'essai
class _Monetico extends StatefulWidget {
  const _Monetico();
  @override
  State<_Monetico> createState() => _MoneticoState();
}

class _MoneticoState extends State<_Monetico> {
  Map? et;
  bool occupe = false;
  String msg = '';
  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    final r = await Api.get('/caisse/api/paiement-en-ligne/etat');
    if (mounted) setState(() => et = r.ok && r.json is Map ? r.json as Map : {'erreur': r.erreur});
  }

  Future<void> essai() async {
    setState(() { occupe = true; msg = ''; });
    final r = await Api.get('/caisse/api/paiement-en-ligne/essai/lien?montant=0.01');
    if (!mounted) return;
    setState(() => occupe = false);
    if (r.ok && r.json is Map && (r.json['url'] ?? '') != '') {
      await lOuvrir('${r.json['url']}');
      if (mounted) setState(() => msg = 'Paie 0,01 € sur la page de la banque, puis touche « Actualiser » pour voir le résultat.');
    } else {
      setState(() => msg = r.erreur);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = et;
    final actif = e?['actif'] == true, prod = e?['mode'] == 'production';
    final essais = (e?['essais'] as List?) ?? const [];
    final dernier = essais.isNotEmpty ? essais.first as Map : null;
    const etats = {'paye': '✅ accepté', 'en_attente': '⏳ en attente', 'refuse': '❌ refusé ou annulé', 'montant_incorrect': '⚠️ montant différent'};
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 1.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('PAIEMENT EN LIGNE', style: etiquette(10.5, c: kVt)),
        const SizedBox(height: 4),
        Text('Crédit Mutuel · Monetico', style: titre(15)),
        const SizedBox(height: 4),
        if (e == null)
          Text('…', style: texte(13, c: kG))
        else if (e['erreur'] != null)
          Text('${e['erreur']}', style: texte(13, c: kRouge2, w: FontWeight.w600))
        else ...[
          Text(!actif ? 'Codes manquants sur Render : MONETICO_TPE, MONETICO_SOCIETE, MONETICO_CLE (et MONETICO_MODE).' : prod ? 'En service pour les clients (mode production), dès 0,01 €.' : 'Mode test : seul le paiement d’essai passe. Les clients le verront en mode production.',
              style: texte(13, w: FontWeight.w600, c: actif ? (prod ? kVt : kN) : kRouge2)),
          if (actif && e['format'] is Map && (e['format'] as Map).values.any((v) => v != true))
            Padding(padding: const EdgeInsets.only(top: 4), child: Text('⚠️ Vérifie sur Render : ${[if (e['format']['tpe'] != true) 'TPE (7 caractères)', if (e['format']['societe'] != true) 'code société', if (e['format']['cle'] != true) 'clé (40 caractères)'].join(', ')}.', style: texte(12.5, c: kRouge2, w: FontWeight.w600))),
          if (dernier != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Dernier essai : ${etats[dernier['etat']] ?? dernier['etat']} · ${'${dernier['montant']}'.replaceAll('.', ',')} € · mode ${dernier['mode']}', style: texte(12.5, c: kG, w: FontWeight.w600))),
          const SizedBox(height: 4),
          SelectableText('Adresse de retour à déclarer chez Monetico : ${e['urlRetour'] ?? ''}', style: texte(12, c: kG)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (actif) BoutonM('Payer 0,01 € pour essayer', occupe ? null : essai, vert: true, occupe: occupe, ic: Icons.credit_card_rounded, haut: 40),
            BoutonM('Actualiser', charger, ic: Icons.refresh_rounded, haut: 40),
          ]),
          if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg, style: texte(12.5, w: FontWeight.w600))),
        ],
      ]),
    );
  }
}

// ——————————————————— Signatures des mails
class _Signatures extends StatelessWidget {
  _Signatures();
  @override
  Widget build(BuildContext context) {
    final e = Pa.e;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (e.signatures.isEmpty) Text('Aucune signature.', style: texte(13.5, c: kG)),
      for (final s in e.signatures)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: JC(
            onTap: () => _modifier(context, s),
            child: Row(children: [
              JInitiales('${s['nomAffiche'] ?? s['nom'] ?? ''}'),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${s['nom'] ?? ''}', style: titre(14.5)), Text([s['nomAffiche'], s['role'], s['tel']].where((x) => '${x ?? ''}'.isNotEmpty).join(' · '), style: texte(12.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)])),
              if (s['defaut'] == true) const JStatut('Par défaut', kPale, kVt),
              const SizedBox(width: 2),
              IconButton(onPressed: () => fenetreSignature(context, s), tooltip: 'Aperçu en grand', icon: const Icon(Icons.visibility_outlined, size: 19)),
              const Icon(Icons.edit_outlined, size: 18),
            ]),
          ),
        ),
      if (e.signatures.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('APERÇU · CE QUE LE CLIENT VOIT', style: texte(10.5, c: kG, w: FontWeight.w800).copyWith(letterSpacing: .8)),
        const SizedBox(height: 6),
        ApercuSignature(e.signatures.firstWhere((x) => x['defaut'] == true, orElse: () => e.signatures.first), haut: 170),
      ],
    ]);
  }

  Future<void> _modifier(BuildContext context, Map s) async {
    final champs = {'nom': 'Nom de la signature', 'nomAffiche': 'Nom affiché', 'role': 'Fonction', 'tel': 'Téléphone', 'site': 'Site', 'adresse': 'Adresse', 'services': 'Services'};
    final c = {for (final k in champs.keys) k: TextEditingController(text: '${s[k] ?? ''}')};
    var defaut = s['defaut'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Text('Signature', style: titre(20)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final k in champs.keys) ...[JLib(champs[k]!), JChamp(c[k]!, lignes: k == 'services' || k == 'adresse' ? 2 : 1)],
                const SizedBox(height: 8),
                Row(children: [Expanded(child: Text('Signature par défaut', style: texte(13.5, w: FontWeight.w700))), JInter(defaut, (v) => set(() => defaut = v))]),
              ]),
            ),
          ),
          actions: [
            BoutonM('Annuler', () => Navigator.pop(d, false)),
            FilledButton(onPressed: () => Navigator.pop(d, true), style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), child: Text('Enregistrer', style: titre(14))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final e = Pa.e;
    final L = [
      for (final x in e.signatures)
        if (identical(x, s)) {...x, for (final k in champs.keys) k: c[k]!.text.trim(), 'defaut': defaut} else {...x, if (defaut) 'defaut': false}
    ];
    final r = await Api.put('/caisse/api/signatures', {'signatures': L});
    if (r.ok && r.json is Map) {
      e.signatures = (((r.json as Map)['signatures'] as List?) ?? []).whereType<Map>().map((m) => Map.of(m)).toList();
      e.maj();
    }
    if (context.mounted) message(context, r.ok ? 'Signature enregistrée.' : r.erreur);
  }
}

// ——————————————————— Nettoyage des fichiers
class _Nettoyage extends StatelessWidget {
  _Nettoyage();
  @override
  Widget build(BuildContext context) {
    final e = Pa.e, n = e.nettoyage;
    if (n == null) return const Padding(padding: EdgeInsets.all(20), child: Center(child: ChargementM(taille: 48)));
    final r = (n['reglages'] as Map?) ?? const {};
    final choix = ((n['choix'] as List?) ?? const [7, 14, 21, 30, 60, 90]).map((x) => (x as num).toInt()).toList();
    final nuit = (n['cetteNuit'] as Map?) ?? const {};
    Future<void> regler(Map<String, dynamic> b) async {
      final x = await Api.post('/api/nettoyage/reglages', b);
      if (x.ok && x.json is Map) {
        e.nettoyage = x.json as Map;
        e.maj();
      }
      if (context.mounted && !x.ok) message(context, x.erreur);
    }

    Widget duree(String t, String k) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(t, style: texte(13.5, w: FontWeight.w600))),
            DropdownButton<int>(
              value: choix.contains((r[k] as num?)?.toInt()) ? (r[k] as num).toInt() : choix.last,
              underline: const SizedBox(),
              borderRadius: BorderRadius.circular(14),
              dropdownColor: Colors.white,
              style: titre(14),
              items: [for (final c in choix) DropdownMenuItem(value: c, child: Text('après $c jours'))],
              onChanged: r['actif'] == true ? (v) => regler({k: v}) : null,
            ),
          ]),
        );
    final mo = (((nuit['octets'] as num?) ?? 0) / 1048576).round();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [Expanded(child: Text('Nettoyage automatique chaque nuit', style: titre(14.5))), JInter(r['actif'] == true, (v) => regler({'actif': v}))]),
      const SizedBox(height: 6),
      duree('Fichiers des commandes terminées', 'joursCommandes'),
      duree('Fichiers du chat Atelier live', 'joursLive'),
      duree('Fichiers des devis', 'joursDevis'),
      const SizedBox(height: 8),
      JInfo('Cette nuit : ${nuit['commandes'] ?? 0} commande(s), ${nuit['live'] ?? 0} chat(s), ${nuit['devis'] ?? 0} devis · environ $mo Mo libérés. Les commandes, factures et clients ne sont jamais effacés, seulement les fichiers.', ic: Icons.info_outline),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerRight,
        child: JBouton('Nettoyer maintenant', () async {
          if (!await jConfirmer(context, 'Nettoyer maintenant ?', 'Les fichiers listés pour cette nuit sont effacés tout de suite (environ $mo Mo).', oui: 'Nettoyer')) return;
          final x = await Api.post('/api/nettoyage/maintenant', {'confirmer': true});
          if (context.mounted) message(context, x.ok ? 'Nettoyage fait.' : x.erreur);
          e.charger();
        }, ic: Icons.delete_sweep_outlined),
      ),
    ]);
  }
}

class EnTeteParam extends StatelessWidget {
  const EnTeteParam({super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        const TraitVert(h: 22),
        const SizedBox(width: 10),
        Text('Paramétrage', style: titre(23)),
        const Spacer(),
        SizedBox(width: 280, height: 42, child: _Recherche(onChanged: (v) {
          Pa.e.q = v;
          Pa.e.maj();
        })),
        const SizedBox(width: 12),
      ]);
}


/// Petit bouton « Modifier » (crayon) : montre qu'une ligne se change d'un clic
class _Crayon extends StatelessWidget {
  final VoidCallback onTap;
  const _Crayon(this.onTap);
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: const BorderSide(color: kN, width: 2)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.fromLTRB(8, 4, 10, 4), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.edit_outlined, size: 14, color: kN), const SizedBox(width: 4), Text('Modifier', style: texte(11.5, w: FontWeight.w800))])),
        ),
      );
}
