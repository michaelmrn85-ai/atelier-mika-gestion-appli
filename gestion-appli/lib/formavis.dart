import 'package:flutter/material.dart';
import 'api.dart';
import 'j_commun.dart';
import 'donnees.dart' show Chiffres;
import 'menu.dart' show Nav;
import 'prisecommande.dart' show Pc, Cli;
import 'theme.dart';

/// Formulaires et avis (maquette 2.0-J validée le 23/12/2026) : les demandes à traiter avec la réponse prête
/// (écrite par l'assistant, à relire), et les avis à publier. Un avis à 3 étoiles ou moins n'est jamais publié sans toi.

class Fa extends ChangeNotifier {
  static final e = Fa();
  int onglet = 0;
  List<Map> demandes = [];
  List<Map> avis = [];
  Map avisInfo = const {};
  String? erreur;
  bool charge = false;
  String? sel;
  final reponse = TextEditingController();
  final brouillons = <String, String>{};
  bool redaction = false, envoi = false, _premier = true;

  void maj() => notifyListeners();

  int get aTraiter => demandes.where((d) => d['statut'] != 'traite').length;
  int get aValider => avis.where((a) => a['statut'] == 'a_valider').length;

  Future<void> charger() async {
    charge = true;
    maj();
    final r = await Future.wait([Api.get('/api/messages'), Api.get('/caisse/api/avis-clients')]);
    charge = false;
    if (!r[0].ok) {
      erreur = r[0].erreur;
      return maj();
    }
    erreur = null;
    demandes = (r[0].json is List ? r[0].json as List : const []).whereType<Map>().toList()..sort((a, b) => '${b['date'] ?? ''}'.compareTo('${a['date'] ?? ''}'));
    if (r[1].ok && r[1].json is Map) {
      avisInfo = r[1].json as Map;
      avis = ((avisInfo['avis'] as List?) ?? []).whereType<Map>().toList()..sort((a, b) => (a['statut'] == 'a_valider' ? 0 : 1).compareTo(b['statut'] == 'a_valider' ? 0 : 1));
    }
    // Des avis attendent ton feu vert et aucune demande à traiter : on ouvre directement l'onglet Avis
    if (_premier && aValider > 0 && aTraiter == 0) onglet = 1;
    _premier = false;
    maj();
  }

  Map? get cur {
    for (final d in demandes) {
      if ('${d['id']}' == sel) return d;
    }
    return null;
  }

  Future<void> ouvrir(Map d) async {
    if (sel != null) brouillons[sel!] = reponse.text;
    sel = '${d['id']}';
    reponse.text = brouillons[sel!] ?? '';
    maj();
    if (d['statut'] == 'nouveau') {
      d['statut'] = 'encours';
      Api.post('/api/messages/${d['id']}/statut', {'statut': 'encours'});
    }
    if (reponse.text.isEmpty) await rediger();
  }

  Future<void> rediger() async {
    final id = sel;
    if (id == null) return;
    redaction = true;
    maj();
    final r = await Api.post('/api/messages/$id/brouillon', {});
    redaction = false;
    if (sel == id && r.ok && r.json is Map) {
      final t = '${(r.json as Map)['text'] ?? (r.json as Map)['texte'] ?? ''}'.trim();
      if (t.isNotEmpty) {
        reponse.text = t;
        brouillons[id] = t;
      }
    }
    maj();
  }

  Future<String?> statut(Map d, String s) async {
    final r = await Api.post('/api/messages/${d['id']}/statut', {'statut': s});
    if (!r.ok) return r.erreur;
    d['statut'] = s;
    maj();
    return null;
  }

  Future<String?> envoyer() async {
    final d = cur;
    if (d == null) return 'Choisis une demande.';
    final t = reponse.text.trim();
    if (t.isEmpty) return 'Écris la réponse.';
    if ('${d['email'] ?? ''}'.trim().isEmpty) return 'Cette demande n’a pas d’adresse mail.';
    envoi = true;
    maj();
    final r = await Api.postLong('/caisse/api/mail/send', {
      'to': '${d['email']}',
      'subject': 'Re : ${d['sujetLibelle'] ?? 'votre demande'}',
      'heading': 'Réponse à votre demande',
      'paragraphs': t.split(RegExp(r'\n\s*\n')).map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
      'plain': true,
    });
    envoi = false;
    if (!r.ok) {
      maj();
      return r.erreur;
    }
    brouillons.remove('${d['id']}');
    await statut(d, 'traite');
    return null;
  }

  Future<String?> statutAvis(Map a, String s) async {
    final r = await Api.post('/caisse/api/avis-clients/${a['id']}/statut', {'statut': s});
    if (!r.ok) return r.erreur;
    a['statut'] = s;
    Chiffres.avisAValider.removeWhere((x) => x['id'] == a['id']);
    Chiffres.tic.value++;
    maj();
    return null;
  }
}

/// « Faire un devis » : la Prise de commande s'ouvre avec le client (trouvé dans Clients, sinon prérempli)
Future<void> _faireDevis(Map d) async {
  if (Cli.e.L.isEmpty && !Cli.e.charge) await Cli.e.charger();
  final mail = '${d['email'] ?? ''}'.trim().toLowerCase();
  Map? c;
  for (final x in Cli.e.L) {
    if (mail.isNotEmpty && '${x['email'] ?? ''}'.trim().toLowerCase() == mail) {
      c = x;
      break;
    }
  }
  if (c != null) {
    Pc.e.choisirClient(c);
  } else {
    final n = '${d['nom'] ?? ''}'.trim().split(RegExp(r'\s+'));
    Pc.e.client = null;
    Pc.e.neuf = {'type': 'particulier', 'siret': '', 'prenom': n.length > 1 ? n.first : '', 'nom': n.length > 1 ? n.sublist(1).join(' ') : n.first, 'email': mail, 'telephone': '${d['telephone'] ?? ''}'};
    Pc.e.maj();
  }
  Nav.aller('prisecommande');
}

class FormAvis extends StatefulWidget {
  final bool large;
  const FormAvis({super.key, required this.large});
  @override
  State<FormAvis> createState() => _FormAvisState();
}

class _FormAvisState extends State<FormAvis> {
  Fa get e => Fa.e;
  @override
  void initState() {
    super.initState();
    e.charger();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final large = widget.large;
          final ong = JOnglets([('Demandes', e.aTraiter), ('Avis', e.aValider)], e.onglet, (i) {
            e.onglet = i;
            e.maj();
          }, large: large);
          Widget corps;
          if (e.demandes.isEmpty && e.avis.isEmpty && (e.charge || e.erreur != null)) {
            corps = e.erreur != null ? JEtat(erreur: e.erreur, reessayer: e.charger) : const Center(child: ChargementM());
          } else if (e.onglet == 0) {
            final liste = [
              if (e.demandes.isEmpty) const JEtat(vide: 'Aucune demande pour le moment.'),
              for (final d in e.demandes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _CarteDemande(d, sel: large && '${d['id']}' == e.sel, onTap: () {
                    e.ouvrir(d);
                    if (!large) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _DemandeTel()));
                  }),
                ),
            ];
            corps = large
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 10, child: RefreshIndicator(color: kN, onRefresh: e.charger, child: ListView(padding: const EdgeInsets.only(right: 4, bottom: 8), children: liste))),
                    const SizedBox(width: 16),
                    Expanded(flex: 15, child: SingleChildScrollView(padding: const EdgeInsets.only(right: 6, bottom: 8), child: e.cur == null ? const JCarte(child: JEtat(vide: 'Choisis une demande dans la liste : la réponse est prête à relire.')) : JCarte(child: _Demande()))),
                  ])
                : RefreshIndicator(color: kN, onRefresh: e.charger, child: ListView(children: liste));
          } else {
            corps = _Avis(large: large);
          }
          return JPage(large: large, onglets: ong, aide: 'Un avis à 3 étoiles ou moins n’est jamais publié sans toi.', corps: corps);
        },
      );
}

class _CarteDemande extends StatelessWidget {
  final Map d;
  final bool sel;
  final VoidCallback onTap;
  const _CarteDemande(this.d, {required this.sel, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final nom = '${d['nom'] ?? ''}'.trim().isEmpty ? '${d['email'] ?? 'Sans nom'}' : '${d['nom']}';
    final dt = DateTime.tryParse('${d['date'] ?? ''}')?.toLocal();
    String quand() {
      if (dt == null) return '';
      final n = DateTime.now();
      if (jIso(dt) == jIso(n)) return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      if (jIso(dt) == jIso(n.subtract(const Duration(days: 1)))) return 'Hier';
      return '${dt.day} ${jMoisCourt(dt)}';
    }

    final st = '${d['statut'] ?? 'nouveau'}';
    return JC(
      sel: sel,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          JInitiales(nom),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(nom, style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis), Text('${d['sujetLibelle'] ?? 'Demande'} · ${'${d['message'] ?? ''}'.replaceAll('\n', ' ')}', style: texte(12.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)])),
          const SizedBox(width: 8),
          Text(quand(), style: texte(12, c: kG, w: FontWeight.w700)),
        ]),
        if (st != 'traite') ...[const SizedBox(height: 6), st == 'nouveau' ? const JStatut('À traiter', kPale, kVt) : const JStatut('En cours', kJOrFond, kJOrTexte)],
      ]),
    );
  }
}

class _Demande extends StatelessWidget {
  _Demande();
  @override
  Widget build(BuildContext context) {
    final e = Fa.e, d = e.cur!;
    final nom = '${d['nom'] ?? ''}'.trim().isEmpty ? '${d['email'] ?? ''}' : '${d['nom']}';
    final dt = DateTime.tryParse('${d['date'] ?? ''}')?.toLocal();
    final quand = dt == null ? '' : (jIso(dt) == jIso(DateTime.now()) ? 'aujourd’hui à ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}' : 'le ${jourLong(dt)}');
    final tel = '${d['telephone'] ?? ''}'.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        JInitiales(nom),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nom, style: titre(18)),
            Text([d['sujetLibelle'] ?? 'Demande', quand, if (tel.isNotEmpty) tel, if ('${d['email'] ?? ''}'.isNotEmpty) '${d['email']}'].join(' · '), style: texte(12.5, c: kG, w: FontWeight.w600)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14), border: const Border(left: BorderSide(color: kV, width: 4))),
        child: SelectableText('« ${'${d['message'] ?? ''}'.trim()} »', style: texte(14, w: FontWeight.w500)),
      ),
      const SizedBox(height: 12),
      Row(children: [
        const Expanded(child: JLib('Réponse', plus: 'écrite par l’assistant, à relire')),
        TextButton.icon(onPressed: e.redaction ? null : e.rediger, icon: const Icon(Icons.auto_awesome_outlined, size: 16, color: kN), label: Text('Réécrire', style: texte(12.5, w: FontWeight.w800))),
      ]),
      if (e.redaction && e.reponse.text.isEmpty)
        const Padding(padding: EdgeInsets.all(16), child: Center(child: ChargementM(taille: 48, legende: 'L’assistant écrit la réponse…')))
      else
        JChamp(e.reponse, lignes: 5, aide: 'Ta réponse…', onChanged: (v) => e.brouillons['${d['id']}'] = v),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        JBouton('Envoyer la réponse', () async {
          final err = await e.envoyer();
          if (context.mounted) message(context, err ?? 'Réponse envoyée, demande traitée.');
        }, ic: Icons.send_rounded, style: JStyle.vert, occupe: e.envoi),
        JBouton('Faire un devis', () => _faireDevis(d), ic: Icons.request_quote_outlined),
        if (d['statut'] != 'traite')
          JBouton('Marquer traité', () async {
            final err = await e.statut(d, 'traite');
            if (context.mounted) message(context, err ?? 'Demande traitée.');
          }, ic: Icons.check_rounded)
        else
          JBouton('Remettre à traiter', () => e.statut(d, 'nouveau'), ic: Icons.undo_rounded),
        JBouton('Supprimer', () async {
          if (!await jConfirmer(context, 'Supprimer la demande ?', 'La demande de $nom sera effacée.', oui: 'Supprimer')) return;
          final r = await Api.supprimer('/api/messages/${d['id']}');
          if (!context.mounted) return;
          if (!r.ok) return message(context, r.erreur);
          e.demandes.remove(d);
          e.sel = null;
          e.maj();
          Navigator.of(context).canPop() && MediaQuery.of(context).size.width < kLarge ? Navigator.of(context).pop() : null;
        }, ic: Icons.delete_outline_rounded, style: JStyle.rouge),
      ]),
    ]);
  }
}

class _DemandeTel extends StatelessWidget {
  const _DemandeTel();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Fa.e,
        builder: (context, _) => Scaffold(
          backgroundColor: kFond,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: const Border(bottom: BorderSide(color: kV, width: 3)),
            title: Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Text('Demande', style: titre(20))]),
          ),
          body: Fa.e.cur == null ? const SizedBox() : ListView(padding: const EdgeInsets.all(14), children: [JCarte(large: false, child: _Demande())]),
        ),
      );
}

class _Etoiles extends StatelessWidget {
  final int n;
  const _Etoiles(this.n);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 5; i++) Icon(Icons.star_rounded, size: 17, color: i < n ? const Color(0xFFE0A800) : const Color(0xFFDDE2D8))]);
}

class _Avis extends StatelessWidget {
  final bool large;
  const _Avis({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Fa.e;
    final moy = (e.avisInfo['moyenne'] as num?) ?? 0;
    final cartes = [
      for (final a in e.avis)
        JC(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              _Etoiles(((a['note'] as num?) ?? 0).toInt()),
              const SizedBox(width: 8),
              Expanded(child: Text('${a['nom'] ?? ''}'.trim().isEmpty ? 'Client anonyme' : '${a['nom']}', style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
              switch ('${a['statut']}') { 'publie' => const JStatut('Sur le site', kPale, kVt), 'masque' => const JStatut('Privé', kFond, Color(0xFF4A4F4A)), _ => const JStatut('À valider', kJOrFond, kJOrTexte) },
            ]),
            if ('${a['commentaire'] ?? ''}'.trim().isNotEmpty) ...[const SizedBox(height: 6), Text('${a['commentaire']}', style: texte(13.5))],
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (a['statut'] != 'publie')
                JBouton('Publier', () async {
                  if (((a['note'] as num?) ?? 0) <= 3 && !await jConfirmer(context, 'Publier cet avis ?', 'Il a ${a['note']} étoile${((a['note'] as num?) ?? 0) > 1 ? 's' : ''}. Il sera visible sur le site et l’appli.', oui: 'Publier')) return;
                  final err = await e.statutAvis(a, 'publie');
                  if (context.mounted) message(context, err ?? 'Avis publié sur le site et l’appli.');
                }, style: JStyle.vert, haut: 32),
              if (a['email'] != null && '${a['email']}'.contains('@'))
                JBouton('Répondre', () => Nav.aller('mail'), haut: 32),
              if (a['statut'] != 'masque')
                JBouton(a['statut'] == 'publie' ? 'Retirer du site' : 'Garder privé', () async {
                  final err = await e.statutAvis(a, 'masque');
                  if (context.mounted) message(context, err ?? 'Avis gardé privé.');
                }, haut: 32),
            ]),
          ]),
        ),
    ];
    return RefreshIndicator(
      color: kN,
      onRefresh: e.charger,
      child: ListView(children: [
        JKpis([
          JKpi(moy.toStringAsFixed(1).replaceAll('.', ','), ic: Icons.star_rounded, 'moyenne · ${e.avisInfo['total'] ?? e.avis.length} avis'),
          JKpi(nombre(e.aValider), 'à valider'),
          if (large) JKpi(nombre((e.avisInfo['publies'] as num?) ?? e.avis.where((a) => a['statut'] == 'publie').length), 'sur le site'),
        ]),
        const SizedBox(height: 12),
        if (cartes.isEmpty) const JEtat(vide: 'Aucun avis pour le moment.'),
        if (large)
          Wrap(spacing: 10, runSpacing: 10, children: [for (final c in cartes) LayoutBuilder(builder: (_, __) => SizedBox(width: 440, child: c))])
        else
          for (final c in cartes) Padding(padding: const EdgeInsets.only(bottom: 10), child: c),
      ]),
    );
  }
}
