import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'api.dart';
import 'j_commun.dart';
import 'acces_l2.dart';
import 'theme.dart';

/// Comptabilité (maquette 2.0-J validée le 23/12/2026) : le chiffre d'affaires, ce qu'il faut déclarer et la clôture du jour.
/// Les devis et factures restent dans leurs menus ; ici, seulement les totaux et ce qu'il faut faire.

const _moisN = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

String _cle(String quoi) {
  final m = RegExp(r'\(([^)]*)\)').firstMatch(quoi)?.group(1)?.toLowerCase() ?? '';
  if (m.contains('carte') || m.contains('cb') || m.contains('sumup')) return 'carte';
  if (m.contains('esp')) return 'especes';
  if (m.contains('vir')) return 'virement';
  return 'autre';
}

class Cp extends ChangeNotifier {
  static final e = Cp();
  int onglet = 0;
  bool charge = false;
  String? erreur;
  Map? mois, moisAvant, semaine, semaineAvant;
  List<Map> clotures = [];
  String? prochaine;
  List<Map> commandesF = [];
  Map? compteursF;
  DateTime moisDecl = DateTime(DateTime.now().year, DateTime.now().month);
  Map? decl;
  bool chargeDecl = false;

  void maj() => notifyListeners();

  static String q(DateTime a, DateTime b) => '/api/documents-v2/declarations?debut=${jIso(a)}&fin=${jIso(b)}';

  Future<void> charger() async {
    charge = true;
    maj();
    final n = DateTime.now(), auj = DateTime(n.year, n.month, n.day);
    final lundi = auj.subtract(Duration(days: auj.weekday - 1));
    final d1 = DateTime(n.year, n.month), dA = DateTime(n.year - 1, n.month), fA = DateTime(n.year - 1, n.month + 1, 0);
    final r = await Future.wait([
      Api.get(q(d1, auj)),
      Api.get(q(dA, fA)),
      Api.get(q(lundi, auj)),
      Api.get(q(lundi.subtract(const Duration(days: 7)), auj.subtract(const Duration(days: 7)))),
      Api.get('/caisse/api/finance/clotures'),
      Api.get('/api/commandes-fournisseurs/admin'),
    ]);
    charge = false;
    if (!r[0].ok) {
      erreur = r[0].erreur;
      return maj();
    }
    erreur = null;
    Map? m(int i) => r[i].ok && r[i].json is Map ? r[i].json as Map : null;
    mois = m(0);
    moisAvant = m(1);
    semaine = m(2);
    semaineAvant = m(3);
    final c = m(4);
    clotures = ((c?['clotures'] as List?) ?? []).whereType<Map>().toList();
    prochaine = c?['prochaine'] as String?;
    final f = m(5);
    commandesF = ((f?['commandes'] as List?) ?? []).whereType<Map>().toList();
    compteursF = f?['compteurs'] as Map?;
    if (jIso(moisDecl).substring(0, 7) == jIso(d1).substring(0, 7)) decl = mois;
    maj();
  }

  Future<void> chargerDecl() async {
    chargeDecl = true;
    maj();
    final fin = DateTime(moisDecl.year, moisDecl.month + 1, 0), n = DateTime.now();
    final r = await Api.get(q(moisDecl, fin.isAfter(n) ? DateTime(n.year, n.month, n.day) : fin));
    chargeDecl = false;
    decl = r.ok && r.json is Map ? r.json as Map : null;
    maj();
  }

  static num total(Map? d) => (((d?['urssaf'] as Map?)?['totalTTC']) as num?) ?? 0;

  /// Encaissements (hors lignes « TVA seule »)
  static List<Map> encaissements(Map? d) => ((d?['lignes'] as List?) ?? []).whereType<Map>().where((l) => l['tvaSeule'] != true).toList();

  num jour(DateTime j) => encaissements(semaine ?? mois).where((l) => l['date'] == jIso(j)).fold<num>(0, (t, l) => t + ((l['ttc'] as num?) ?? 0));

  Map<String, num> moyensDuJour() {
    final k = jIso(DateTime.now()), r = <String, num>{'carte': 0, 'especes': 0, 'virement': 0, 'autre': 0};
    for (final l in encaissements(semaine ?? mois).where((l) => l['date'] == k)) {
      final c = _cle('${l['quoi'] ?? ''}');
      r[c] = r[c]! + ((l['ttc'] as num?) ?? 0);
    }
    return r;
  }

  Future<void> exporter(BuildContext context, DateTime debut, DateTime fin) async {
    final b = await Api.octets('${q(debut, fin)}&format=csv');
    if (!context.mounted) return;
    if (b == null) return message(context, 'L’export n’a pas pu être préparé. Réessaie.');
    final err = await Api.ouvrirOctets(b, 'atelier-mika-compta-${jIso(debut)}-${jIso(fin)}.csv');
    if (err != null && context.mounted) message(context, err);
  }
}

class Compta extends StatefulWidget {
  final bool large;
  const Compta({super.key, required this.large});
  @override
  State<Compta> createState() => _ComptaState();
}

class _ComptaState extends State<Compta> {
  Cp get e => Cp.e;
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
          final ong = JOnglets([('Vue d’ensemble', 0), ('Achats', ((e.compteursF?['aReceptionner'] as num?) ?? 0).toInt()), ('Déclarations', 0)], e.onglet, (i) {
            e.onglet = i;
            e.maj();
            if (i == 2 && e.decl == null) e.chargerDecl();
          }, large: large);
          Widget corps;
          if (e.mois == null) {
            corps = e.erreur != null ? JEtat(erreur: e.erreur, reessayer: e.charger) : const Center(child: ChargementM(legende: 'Je fais les comptes…'));
          } else if (e.onglet == 0) {
            corps = large
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 15, child: ListView(padding: const EdgeInsets.only(right: 4, bottom: 8), children: [_CA(large: true), const SizedBox(height: 14), _ADeclarer(large: true)])),
                    const SizedBox(width: 16),
                    Expanded(flex: 10, child: SingleChildScrollView(padding: const EdgeInsets.only(right: 6), child: _Cloture(large: true))),
                  ])
                : RefreshIndicator(color: kN, onRefresh: e.charger, child: ListView(children: [_CA(large: false), const SizedBox(height: 12), _Cloture(large: false)]));
          } else if (e.onglet == 1) {
            corps = _Achats(large: large);
          } else {
            corps = _Declarations(large: large);
          }
          return JPage(
            large: large,
            onglets: ong,
            aide: 'Les devis et factures restent dans leurs menus ; ici, seulement les totaux et ce qu’il faut faire.',
            corps: corps,
            basTel: e.onglet == 0 && e.mois != null ? JBouton('Clôturer la journée', () => _cloturer(context), ic: Icons.check_rounded, style: JStyle.vert, haut: 50, plein: true) : null,
          );
        },
      );
}

/// La journée en cours se clôture seule à 23 h (règle du serveur) ; le bouton clôture les jours passés oubliés
Future<void> _cloturer(BuildContext context) async {
  final e = Cp.e, n = DateTime.now();
  final faits = e.clotures.map((c) => '${c['jour']}').toSet();
  final manquants = <String>[];
  for (var i = 1; i <= 7; i++) {
    final d = n.subtract(Duration(days: i));
    if (d.weekday == DateTime.sunday) continue;
    if (!faits.contains(jIso(d))) manquants.add(jIso(d));
  }
  if (manquants.isEmpty) {
    message(context, 'La journée d’aujourd’hui se clôture toute seule à 23 h (${e.prochaine?.split(' ').last ?? '23:00'}). Les jours précédents sont déjà clôturés.');
    return;
  }
  if (!await jConfirmer(context, 'Clôturer les jours oubliés ?', 'Aujourd’hui se clôture tout seul à 23 h. Ces jours ne sont pas encore clôturés : ${manquants.map((j) => jDate(j)).join(', ')}. Une clôture n’est jamais refaite.', oui: 'Clôturer')) return;
  var ok = 0;
  String? err;
  for (final j in manquants) {
    final r = await Api.post('/caisse/api/finance/clotures', {'jour': j});
    if (r.ok) {
      ok++;
    } else {
      err ??= r.erreur;
    }
  }
  await e.charger();
  if (context.mounted) message(context, err == null ? '$ok jour${ok > 1 ? 's' : ''} clôturé${ok > 1 ? 's' : ''}.' : '$ok clôturé${ok > 1 ? 's' : ''} ; $err');
}

class _CA extends StatelessWidget {
  final bool large;
  _CA({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Cp.e, n = DateTime.now();
    final auj = e.jour(DateTime(n.year, n.month, n.day));
    final sem = Cp.total(e.semaine), semA = Cp.total(e.semaineAvant), mo = Cp.total(e.mois), moA = Cp.total(e.moisAvant);
    final evS = jEvol(sem, semA, 'sem. dernière'), evM = jEvol(mo, moA, '${jMoisCourt(n)} ${n.year - 1}');
    final kp = [
      JKpi(euros(auj).replaceAll(',00', ''), 'aujourd’hui'),
      if (large) JKpi(euros(sem).replaceAll(',00', ''), 'cette semaine', evol: evS, baisse: evS?.startsWith('−') ?? false),
      JKpi(euros(mo).replaceAll(',00', ''), 'ce mois', evol: evM, baisse: evM?.startsWith('−') ?? false),
    ];
    if (!large) return JKpis(kp);
    final lundi = DateTime(n.year, n.month, n.day).subtract(Duration(days: n.weekday - 1));
    final jours = [for (var i = 0; i < 6; i++) lundi.add(Duration(days: i))];
    final vals = [for (final d in jours) e.jour(d)];
    final mx = math.max<num>(1, vals.fold<num>(0, math.max));
    return JCarte(
      titre: 'Chiffre d’affaires',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        JKpis(kp),
        const SizedBox(height: 14),
        SizedBox(
          height: 110,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, d) in jours.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(vals[i] > 0 ? euros(vals[i]).replaceAll(RegExp(r',\d\d'), '') : '', style: texte(10.5, c: kG, w: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Container(height: math.max(4, 70 * vals[i] / mx).toDouble(), decoration: BoxDecoration(color: jIso(d) == jIso(n) ? kV : const Color(0xFFD7DDD2), borderRadius: const BorderRadius.vertical(top: Radius.circular(6)), border: jIso(d) == jIso(n) ? Border.all(color: kN, width: 1.5) : null)),
                    const SizedBox(height: 4),
                    Text(['L', 'M', 'M', 'J', 'V', 'S'][i], style: texte(11.5, c: kG, w: FontWeight.w800)),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _ADeclarer extends StatelessWidget {
  final bool large;
  const _ADeclarer({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Cp.e, n = DateTime.now(), m = _moisN[n.month - 1];
    final ach = ((e.mois?['achats'] as List?) ?? []).whereType<Map>().toList();
    final achT = ach.fold<num>(0, (t, a) => t + ((a['ttc'] as num?) ?? 0));
    final tiers = ach.map((a) => '${a['tiers'] ?? ''}').where((x) => x.isNotEmpty).toSet().take(2).join(', ');
    final lim = DateTime(n.year, n.month + 2, 0);
    Widget ligne(String t, String s, String v, {bool gris = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: titre(14.5)), Text(s, style: texte(12.5, c: kG, w: FontWeight.w600))])),
            JValeur(v, gris: gris),
          ]),
        );
    return JCarte(
      titre: 'À déclarer',
      large: large,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ligne('URSSAF · $m', 'chiffre d’affaires à déclarer avant le ${lim.day}/${lim.month.toString().padLeft(2, '0')}', euros(((e.mois?['urssaf'] as Map?)?['totalHT'] as num?) ?? Cp.total(e.mois)).replaceAll(',00', '')),
        ligne('Achats fournisseurs · $m', ach.isEmpty ? 'aucune facture saisie' : '${ach.length} facture${ach.length > 1 ? 's' : ''}${tiers.isNotEmpty ? ' · $tiers${ach.length > 2 ? '…' : ''}' : ''}', euros(achT).replaceAll(',00', ''), gris: true),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          JBouton('Exporter pour le comptable', () => e.exporter(context, DateTime(n.year, n.month), DateTime(n.year, n.month, n.day)), ic: Icons.download_rounded),
          JBouton('Commandes fournisseurs', () {
            e.onglet = 1;
            e.maj();
          }),
        ]),
      ]),
    );
  }
}

class _Cloture extends StatelessWidget {
  final bool large;
  _Cloture({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Cp.e, m = e.moyensDuJour();
    final tot = m.values.fold<num>(0, (t, v) => t + v);
    final derniere = e.clotures.isNotEmpty ? e.clotures.first : null;
    return JCarte(
      titre: 'Clôture du jour',
      large: large,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        JLigne('Carte (SumUp)', euros(m['carte']), ic: Icons.credit_card_rounded),
        JLigne('Espèces', euros(m['especes']), ic: Icons.payments_outlined),
        JLigne('Virement', euros(m['virement']), ic: Icons.account_balance_outlined, dernier: m['autre'] == 0),
        if (m['autre']! > 0) JLigne('Chèque et autres', euros(m['autre']), ic: Icons.receipt_long_outlined, dernier: true),
        Container(height: 2, color: kN, margin: const EdgeInsets.only(top: 4)),
        JLigne('Total encaissé', euros(tot), total: true),
        const SizedBox(height: 6),
        if (large) ...[JBouton('Clôturer la journée', () => _cloturer(context), ic: Icons.check_rounded, style: JStyle.vert, plein: true, haut: 44), const SizedBox(height: 10)],
        Text('Se clôture toute seule à 23 h, avec son PDF.', style: texte(12, c: kG, w: FontWeight.w600), textAlign: TextAlign.center),
        if (derniere != null) ...[
          const SizedBox(height: 10),
          InkWell(
            onTap: () => Api.ouvrirPdf('/caisse/api/finance/clotures/${derniere['id']}.pdf', 'cloture-${derniere['jour']}'),
            child: Text('Dernière clôture : ${jDate('${derniere['jour']}')} · ${euros(derniere['ca'] as num?)} · voir le PDF', textAlign: TextAlign.center, style: texte(12.5, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline, decorationColor: kV, decorationThickness: 3)),
          ),
        ],
      ]),
    );
  }
}

class _Achats extends StatelessWidget {
  final bool large;
  const _Achats({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Cp.e;
    final ach = ((e.mois?['achats'] as List?) ?? []).whereType<Map>().toList().reversed.toList();
    final c = e.compteursF ?? const {};
    const st = {'a_envoyer': ('À envoyer', JStatut.or), 'envoyee': ('Envoyée', JStatut.vert), 'recue_partie': ('Reçue en partie', JStatut.or), 'recue': ('Reçue', JStatut.gris)};
    final cmd = [
      JKpis([
        JKpi(nombre(c['aEnvoyer'] as num?), 'à envoyer'),
        JKpi(nombre(c['aReceptionner'] as num?), 'à réceptionner'),
        if (large) JKpi(nombre(c['recuesMois'] as num?), 'reçues ce mois'),
      ]),
      const SizedBox(height: 12),
      JTitre('Commandes fournisseurs', taille: 16, droite: JBouton('Nouvelle commande', () => nouvelleCommandeF(context, () => e.charger()), haut: 32, ic: Icons.add_rounded, style: JStyle.vert)),
      const SizedBox(height: 8),
      if (e.commandesF.isEmpty) Text('Aucune commande fournisseur.', style: texte(13.5, c: kG)),
      for (final x in e.commandesF.take(20))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: JC(
            onTap: () => ouvrirCommandeF(context, x, () => e.charger()),
            child: Row(children: [
              const JIcone(Icons.local_shipping_outlined, doux: true),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${x['fournisseurNom'] ?? x['fournisseur'] ?? x['numero'] ?? 'Commande'}', style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis), Text('${x['numero'] ?? ''} · ${jDate('${x['creeLe'] ?? x['date'] ?? ''}')}', style: texte(12.5, c: kG, w: FontWeight.w600))])),
              if (st[x['statut']] != null) JStatut(st[x['statut']]!.$1, st[x['statut']]!.$2.$1, st[x['statut']]!.$2.$2),
            ]),
          ),
        ),
    ];
    final fac = [
      JTitre('Factures d’achat · ${_moisN[DateTime.now().month - 1]}', taille: 16),
      const SizedBox(height: 8),
      if (ach.isEmpty) Text('Aucune facture d’achat saisie ce mois-ci.', style: texte(13.5, c: kG)),
      for (final a in ach)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: JC(
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${a['tiers'] ?? '—'}', style: titre(14.5)), Text('${a['piece'] ?? ''} · ${jDate('${a['date']}')} · HT ${euros(a['ht'] as num?)}', style: texte(12.5, c: kG, w: FontWeight.w600))])),
              Text(euros(a['ttc'] as num?), style: titre(15)),
            ]),
          ),
        ),
    ];
    return RefreshIndicator(
      color: kN,
      onRefresh: e.charger,
      child: large
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: ListView(children: cmd)), const SizedBox(width: 16), Expanded(child: ListView(children: fac))])
          : ListView(children: [...cmd, const SizedBox(height: 14), ...fac]),
    );
  }
}

class _Declarations extends StatelessWidget {
  final bool large;
  const _Declarations({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Cp.e, d = e.decl, m = e.moisDecl;
    final n = DateTime.now();
    final u = (d?['urssaf'] as Map?) ?? const {}, t = (d?['tva'] as Map?) ?? const {};
    final fin = DateTime(m.year, m.month + 1, 0);
    final choix = Row(children: [
      IconButton(
        onPressed: () {
          e.moisDecl = DateTime(m.year, m.month - 1);
          e.chargerDecl();
        },
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Expanded(child: Text('${_moisN[m.month - 1][0].toUpperCase()}${_moisN[m.month - 1].substring(1)} ${m.year}', textAlign: TextAlign.center, style: titre(18))),
      IconButton(
        onPressed: m.year == n.year && m.month == n.month
            ? null
            : () {
                e.moisDecl = DateTime(m.year, m.month + 1);
                e.chargerDecl();
              },
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ]);
    final gauche = JCarte(
      titre: 'URSSAF et TVA',
      large: large,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        choix,
        if (e.chargeDecl) const Padding(padding: EdgeInsets.all(20), child: Center(child: ChargementM(taille: 48)))
        else if (d == null) Text('Pas de chiffres pour ce mois.', style: texte(13.5, c: kG))
        else ...[
          JLigne('Encaissé (TTC)', euros(u['totalTTC'] as num?)),
          JLigne('Chiffre d’affaires URSSAF (HT)', euros(u['totalHT'] as num?)),
          if (u['biensHT'] != null) JLigne('  dont ventes de biens', euros(u['biensHT'] as num?)),
          if (u['servicesHT'] != null) JLigne('  dont services', euros(u['servicesHT'] as num?)),
          JLigne('TVA collectée', euros(t['collectee'] as num?)),
          JLigne('TVA déductible (achats)', euros(t['deductible'] as num?)),
          JLigne('TVA à payer', euros(t['solde'] as num?), total: true),
          const SizedBox(height: 10),
          JBouton('Exporter pour le comptable', () => e.exporter(context, m, fin.isAfter(n) ? DateTime(n.year, n.month, n.day) : fin), ic: Icons.download_rounded, plein: true),
          const SizedBox(height: 8),
          Text('Estimation à vérifier avant de déclarer. Le fichier s’ouvre dans un tableur (ventes, achats, totaux).', style: texte(12, c: kG, w: FontWeight.w600)),
        ],
      ]),
    );
    final droite = JCarte(
      titre: 'Clôtures',
      large: large,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (e.clotures.isEmpty) Text('Aucune clôture pour le moment.', style: texte(13.5, c: kG)),
        for (final c in e.clotures.take(31))
          InkWell(
            onTap: () => Api.ouvrirPdf('/caisse/api/finance/clotures/${c['id']}.pdf', 'cloture-${c['jour']}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                const Icon(Icons.picture_as_pdf_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(jourLong(DateTime.parse('${c['jour']}')), style: texte(13.5, w: FontWeight.w700))),
                if (((c['ecart'] as num?) ?? 0) != 0) ...[JStatut('écart ${euros(c['ecart'] as num?)}', kJOrFond, kJOrTexte), const SizedBox(width: 6)],
                Text(euros(c['ca'] as num?), style: titre(14)),
              ]),
            ),
          ),
      ]),
    );
    return RefreshIndicator(
      color: kN,
      onRefresh: () async {
        await e.chargerDecl();
        await e.charger();
      },
      child: large
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: ListView(children: [gauche])), const SizedBox(width: 16), Expanded(child: ListView(children: [droite]))])
          : ListView(children: [gauche, const SizedBox(height: 12), droite]),
    );
  }
}
