import 'package:flutter/material.dart';
import 'api.dart';
import 'j_commun.dart';
import 'theme.dart';

/// Promos (maquette 2.0-J validée le 23/12/2026) : les promos en cartes, une nouvelle promo en 3 étapes
/// (quoi, combien, quand), et les réglages Livraison offerte / Remise pro.

const _familles = {
  'impression': 'Impression de documents',
  'grammage': 'Grammages',
  'support': 'Support de com’',
  'ephemere': 'Produit de saison',
  'traceur': 'Rouleau traceur',
};

class Pr extends ChangeNotifier {
  static final e = Pr();
  List<Map> promos = [];
  List<Map> produits = [];
  Map? regl;
  String? erreur;
  bool charge = false;
  int onglet = 0;
  // éditeur
  bool edition = false;
  String? editId;
  int etape = 0;
  final nom = TextEditingController();
  final valeur = TextEditingController();
  final rech = TextEditingController();
  bool famille = false;
  String fam = 'impression';
  final refs = <String>[];
  bool fixe = false;
  DateTime debut = DateTime.now(), fin = DateTime.now().add(const Duration(days: 7));
  bool envoi = false;

  void maj() => notifyListeners();

  Future<void> charger() async {
    charge = true;
    maj();
    final r = await Future.wait([Api.get('/api/promos-v2/admin'), Api.get('/api/promos-v2/reglages'), if (produits.isEmpty) Api.get('/api/produits-v2/admin')]);
    charge = false;
    if (!r[0].ok) {
      erreur = r[0].erreur;
      return maj();
    }
    erreur = null;
    promos = ((r[0].json as Map)['promos'] as List? ?? []).whereType<Map>().toList();
    if (r[1].ok && r[1].json is Map) regl = r[1].json as Map;
    if (r.length > 2 && r[2].ok && r[2].json is Map) produits = (((r[2].json as Map)['produits'] as List?) ?? []).whereType<Map>().where((p) => p['actif'] != false).toList();
    maj();
  }

  List<Map> liste(String st) => promos.where((p) => p['statut'] == st).toList();

  Map? produit(String ref) {
    for (final p in produits) {
      if (p['ref'] == ref) return p;
    }
    return null;
  }

  void nouvelle() {
    edition = true;
    editId = null;
    etape = 0;
    nom.clear();
    valeur.clear();
    rech.clear();
    famille = false;
    refs.clear();
    fixe = false;
    final a = DateTime.now();
    debut = DateTime(a.year, a.month, a.day);
    fin = debut.add(const Duration(days: 7));
    maj();
  }

  void modifier(Map p) {
    edition = true;
    editId = '${p['id']}';
    etape = 0;
    nom.text = '${p['nom'] ?? ''}';
    famille = p['cible'] == 'famille';
    fam = _familles.containsKey(p['famille']) ? '${p['famille']}' : 'impression';
    refs
      ..clear()
      ..addAll(((p['refs'] as List?) ?? []).map((x) => '$x'));
    fixe = p['mode'] == 'fixe';
    final v = (p['valeur'] as num?) ?? 0;
    valeur.text = v == v.roundToDouble() ? v.toInt().toString() : v.toString().replaceAll('.', ',');
    debut = DateTime.tryParse('${p['debut']}') ?? DateTime.now();
    fin = DateTime.tryParse('${p['fin']}') ?? DateTime.now();
    maj();
  }

  String? verifier(int jusqua) {
    if (jusqua >= 0) {
      if (nom.text.trim().isEmpty) return 'Donne un nom à la promo.';
      if (!famille && refs.isEmpty) return 'Choisis au moins un article.';
    }
    if (jusqua >= 1) {
      final v = num.tryParse(valeur.text.replaceAll(',', '.').trim());
      if (v == null || v <= 0) return fixe ? 'Indique le prix promo TTC.' : 'Indique le pourcentage.';
      if (!fixe && v >= 100) return 'Le pourcentage doit être plus petit que 100.';
    }
    if (jusqua >= 2 && !fin.isAfter(debut)) return 'La fin doit être après le début.';
    return null;
  }

  String _d(DateTime d, {bool finJ = false}) => '${jIso(d)}T${finJ ? '23:59' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'}';

  Future<String?> enregistrer() async {
    final err = verifier(2);
    if (err != null) return err;
    envoi = true;
    maj();
    final corps = {
      'nom': nom.text.trim(),
      'cible': famille ? 'famille' : 'articles',
      'refs': refs,
      'famille': fam,
      'mode': fixe ? 'fixe' : 'pct',
      'valeur': valeur.text.replaceAll(',', '.').trim(),
      'debut': _d(debut),
      'fin': _d(fin, finJ: true),
    };
    final r = editId == null ? await Api.post('/api/promos-v2/admin', corps) : await Api.put('/api/promos-v2/admin/$editId', corps);
    envoi = false;
    if (!r.ok) {
      maj();
      return r.erreur;
    }
    edition = false;
    await charger();
    return null;
  }

  Future<String?> arreter(Map p) async {
    final r = await Api.post('/api/promos-v2/admin/${p['id']}/arreter', {});
    if (!r.ok) return r.erreur;
    await charger();
    return null;
  }

  Future<String?> livraison(bool actif, num seuil) async {
    final r = await Api.post('/api/promos-v2/reglages', {
      'livraison': {'actif': actif, 'seuil': seuil}
    });
    if (!r.ok) return r.erreur;
    if (r.json is Map) regl = r.json as Map;
    maj();
    return null;
  }
}

String _dateC(String? s) {
  final d = DateTime.tryParse(s ?? '');
  return d == null ? '' : '${d.day}/${d.month.toString().padLeft(2, '0')}';
}

String _valeur(Map p) {
  final v = (p['valeur'] as num?) ?? 0;
  return p['mode'] == 'fixe' ? (p['cible'] == 'famille' ? '${euros(v)} l’unité' : euros(v)) : '−${v == v.roundToDouble() ? v.toInt() : v.toString().replaceAll('.', ',')} %';
}

String _cible(Map p) {
  if (p['cible'] == 'famille') return 'Toute la famille ${_familles[p['famille']] ?? ''}'.trim();
  final n = ((p['refs'] as List?) ?? []).length;
  if (n == 1) {
    final pr = Pr.e.produit('${(p['refs'] as List).first}');
    return pr != null ? '${pr['nom']}' : 'Un article';
  }
  return 'Un lot de $n articles';
}

class Promos extends StatefulWidget {
  final bool large;
  const Promos({super.key, required this.large});
  @override
  State<Promos> createState() => _PromosState();
}

class _PromosState extends State<Promos> {
  Pr get e => Pr.e;
  @override
  void initState() {
    super.initState();
    e.charger();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final st = ['en_cours', 'programmee', 'terminee'][e.onglet];
          final L = e.liste(st);
          final ong = JOnglets([('En cours', e.liste('en_cours').length), ('Programmées', e.liste('programmee').length), ('Terminées', 0)], e.onglet, (i) {
            e.onglet = i;
            e.maj();
          }, large: widget.large);
          final cartes = <Widget>[
            if (e.promos.isEmpty && (e.charge || e.erreur != null)) JEtat(erreur: e.erreur, reessayer: e.erreur != null ? e.charger : null),
            if (!e.charge && e.erreur == null && L.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Text(['Aucune promo en cours.', 'Aucune promo programmée.', 'Aucune promo terminée.'][e.onglet], textAlign: TextAlign.center, style: texte(14, c: kG, w: FontWeight.w600))),
            for (final p in L) Padding(padding: const EdgeInsets.only(bottom: 10), child: _CartePromo(p, sel: e.edition && e.editId == '${p['id']}', large: widget.large)),
            const SizedBox(height: 4),
            _Reglages(large: widget.large),
          ];
          if (!widget.large) {
            return JPage(
              large: false,
              onglets: ong,
              corps: RefreshIndicator(color: kN, onRefresh: e.charger, child: ListView(children: cartes)),
              basTel: JBouton('Nouvelle promo', () {
                e.nouvelle();
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _EditeurTel()));
              }, ic: Icons.add_rounded, style: JStyle.vert, haut: 50, plein: true),
            );
          }
          return JPage(
            large: true,
            onglets: ong,
            aide: 'Pas de cumul : la meilleure remise s’applique. Le site et l’appli barrent l’ancien prix tout seuls, aux dates choisies.',
            corps: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: RefreshIndicator(color: kN, onRefresh: e.charger, child: ListView(padding: const EdgeInsets.only(right: 4, bottom: 8), children: cartes))),
              const SizedBox(width: 16),
              Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(right: 6, bottom: 8), child: e.edition ? _Editeur(large: true) : _Vide(onTap: e.nouvelle))),
            ]),
          );
        },
      );
}

class _Vide extends StatelessWidget {
  final VoidCallback onTap;
  const _Vide({required this.onTap});
  @override
  Widget build(BuildContext context) => JCarte(
        titre: 'Nouvelle promo',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const JEtapes(['Quoi', 'Combien', 'Quand'], 0),
          const SizedBox(height: 16),
          Text('Choisis un article ou une famille, la réduction, puis les dates. Le site et l’appli affichent le prix barré tout seuls.', style: texte(14, c: kG, w: FontWeight.w600)),
          const SizedBox(height: 16),
          Align(alignment: Alignment.centerRight, child: JBouton('Commencer →', onTap, style: JStyle.vert)),
        ]),
      );
}

class _CartePromo extends StatelessWidget {
  final Map p;
  final bool sel, large;
  const _CartePromo(this.p, {this.sel = false, this.large = true});
  @override
  Widget build(BuildContext context) {
    final st = '${p['statut']}';
    final s = switch (st) { 'en_cours' => ('En cours', JStatut.vert), 'programmee' => ('Programmée', JStatut.or), _ => ('Terminée', JStatut.gris) };
    return JC(
      sel: sel,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const JIcone(Icons.percent_rounded),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['nom']}', style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('${_cible(p)} · du ${_dateC(p['debut'])} au ${_dateC(p['fin'])}', style: texte(12.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          const SizedBox(width: 8),
          JValeur(_valeur(p), gris: st == 'terminee'),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          JStatut(s.$1, s.$2.$1, s.$2.$2),
          const Spacer(),
          if (st != 'terminee') ...[
            TextButton(
              onPressed: () async {
                if (!await jConfirmer(context, 'Arrêter la promo ?', '« ${p['nom']} » s’arrête tout de suite sur le site et l’appli.', oui: 'Arrêter')) return;
                final err = await Pr.e.arreter(p);
                if (context.mounted) message(context, err ?? 'Promo arrêtée.');
              },
              child: Text('Arrêter', style: texte(12.5, c: kJRouge, w: FontWeight.w800)),
            ),
            const SizedBox(width: 4),
          ],
          JBouton(st == 'terminee' ? 'Relancer' : 'Modifier', () {
            Pr.e.modifier(p);
            if (st == 'terminee') {
              final a = DateTime.now();
              Pr.e.debut = DateTime(a.year, a.month, a.day);
              Pr.e.fin = Pr.e.debut.add(const Duration(days: 7));
              Pr.e.editId = null;
            }
            if (!large) Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _EditeurTel()));
          }, haut: 32),
        ]),
      ]),
    );
  }
}

class _Reglages extends StatelessWidget {
  final bool large;
  const _Reglages({required this.large});
  @override
  Widget build(BuildContext context) {
    final r = Pr.e.regl;
    final l = (r?['livraison'] as Map?) ?? const {};
    final ult = r?['ultime'] as Map?;
    final actif = l['actif'] == true || (l.isEmpty && ((r?['effectif'] as num?) ?? 30) < ((r?['normal'] as num?) ?? 30));
    final seuil = (l['seuil'] as num?) ?? (r?['effectif'] as num?) ?? 10;
    final pro = (r?['remisePro'] as Map?) ?? const {};
    final proOn = pro['suspendue'] != true;
    Widget ligne(String t, String s, Widget droite, {VoidCallback? onTap}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: titre(14.5)), Text(s, style: texte(12.5, c: kG, w: FontWeight.w600))])),
              const SizedBox(width: 10),
              droite,
              if (onTap != null) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.chevron_right_rounded, color: kG)),
            ]),
          ),
        );
    return JCarte(
      large: large,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ligne(
          'Livraison offerte dès ${euros(seuil).replaceAll(',00', '')}',
          ult != null ? 'Carte Ultime en cours : ${euros(ult['seuil'] as num?).replaceAll(',00', '')} jusqu’au ${_dateC('${ult['fin']}')}' : 'Point relais · site et appli · touche pour changer le montant',
          JInter(actif, r == null
              ? null
              : (v) async {
                  final err = await Pr.e.livraison(v, seuil);
                  if (context.mounted) message(context, err ?? (v ? 'Livraison offerte dès ${euros(seuil)}.' : 'Livraison offerte coupée : retour à ${euros((r['normal'] as num?) ?? 30)}.'));
                }),
          onTap: r == null ? null : () => _montant(context, seuil, actif),
        ),
        const Divider(height: 1, color: Color(0xFFF0F2EE), thickness: 1.5),
        ligne(
          'Remise pro',
          proOn ? '−${pro['pct'] ?? 10} % pour les comptes Pro' : 'Suspendue pendant la carte Ultime',
          JInter(proOn, (_) => message(context, 'La remise pro (−${pro['pct'] ?? 10} %) est automatique pour tous les comptes Pro ; elle se met en pause seule pendant la carte Ultime.')),
        ),
      ]),
    );
  }

  Future<void> _montant(BuildContext context, num seuil, bool actif) async {
    final c = TextEditingController(text: seuil == seuil.roundToDouble() ? seuil.toInt().toString() : '$seuil');
    final v = await showDialog<num>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Livraison offerte dès…', style: titre(20)),
        content: Row(children: [Expanded(child: JChamp(c, clavier: const TextInputType.numberWithOptions(decimal: true), taille: 18)), const SizedBox(width: 8), Text('€ TTC', style: titre(16))]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text('Annuler', style: texte(14, w: FontWeight.w700))),
          FilledButton(onPressed: () => Navigator.pop(d, num.tryParse(c.text.replaceAll(',', '.'))), style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), child: Text('Enregistrer', style: titre(14))),
        ],
      ),
    );
    if (v == null) return;
    final err = await Pr.e.livraison(true, v);
    if (context.mounted) message(context, err ?? 'Livraison offerte dès ${euros(v)}.');
  }
}

/// Nouvelle promo en 3 étapes : Quoi → Combien → Quand
class _Editeur extends StatelessWidget {
  final bool large;
  _Editeur({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Pr.e;
    final corps = switch (e.etape) { 0 => _quoi(context, e), 1 => _combien(e), _ => _quand(context, e) };
    final bas = Row(children: [
      JBouton(e.etape == 0 ? 'Annuler' : 'Retour', () {
        if (e.etape == 0) {
          e.edition = false;
          if (!large) Navigator.of(context).maybePop();
        } else {
          e.etape--;
        }
        e.maj();
      }),
      const Spacer(),
      JBouton(e.etape == 0 ? 'Suivant : combien →' : e.etape == 1 ? 'Suivant : quand →' : (e.editId == null ? 'Lancer la promo' : 'Enregistrer'), () async {
        final err = e.verifier(e.etape);
        if (err != null) return message(context, err);
        if (e.etape < 2) {
          e.etape++;
          return e.maj();
        }
        final err2 = await e.enregistrer();
        if (!context.mounted) return;
        message(context, err2 ?? 'Promo enregistrée : le site et l’appli sont à jour.');
        if (err2 == null && !large) Navigator.of(context).maybePop();
      }, style: JStyle.vert, ic: e.etape == 2 ? Icons.check_rounded : null, occupe: e.envoi),
    ]);
    final contenu = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      JEtapes(const ['Quoi', 'Combien', 'Quand'], e.etape, onTap: (i) {
        e.etape = i;
        e.maj();
      }),
      const SizedBox(height: 12),
      corps,
      const SizedBox(height: 16),
      bas,
    ]);
    return large ? JCarte(titre: e.editId == null ? 'Nouvelle promo' : 'Modifier la promo', child: contenu) : contenu;
  }

  Widget _quoi(BuildContext context, Pr e) {
    final q = e.rech.text.trim().toLowerCase();
    final res = q.isEmpty ? const <Map>[] : e.produits.where((p) => !e.refs.contains(p['ref']) && '${p['nom']} ${p['ref']}'.toLowerCase().contains(q)).take(6).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const JLib('Nom de la promo', plus: 'visible par toi seulement'),
      JChamp(e.nom, aide: 'Ex. : Flyers de Noël'),
      const SizedBox(height: 8),
      const JLib('Sur quoi'),
      JSeg(const ['Des articles', 'Toute une famille'], e.famille ? 1 : 0, (i) {
        e.famille = i == 1;
        e.maj();
      }),
      const SizedBox(height: 10),
      if (e.famille)
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final f in _familles.entries)
            ChoiceChip(
              label: Text(f.value, style: texte(13, c: e.fam == f.key ? kV : kN, w: FontWeight.w700)),
              selected: e.fam == f.key,
              showCheckmark: false,
              selectedColor: kN,
              backgroundColor: Colors.white,
              side: BorderSide(color: e.fam == f.key ? kN : kBord, width: 1.5),
              shape: const StadiumBorder(),
              onSelected: (_) {
                e.fam = f.key;
                e.maj();
              },
            ),
        ])
      else ...[
        for (final r in e.refs)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(12), border: Border.all(color: kMenuBord, width: 1.5)),
            child: Row(children: [
              Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '${e.produit(r)?['nom'] ?? r}', style: titre(14)), TextSpan(text: '  ${euros(e.produit(r)?['ttc'] as num?)}', style: texte(12, c: kG, w: FontWeight.w600))]))),
              InkWell(
                onTap: () {
                  e.refs.remove(r);
                  e.maj();
                },
                child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 18)),
              ),
            ]),
          ),
        JChamp(e.rech, aide: e.produits.isEmpty ? 'Chargement des articles…' : 'Chercher un article à ajouter', onChanged: (_) => e.maj()),
        for (final p in res)
          InkWell(
            onTap: () {
              e.refs.add('${p['ref']}');
              e.rech.clear();
              if (e.nom.text.trim().isEmpty) e.nom.text = '${p['nom']}';
              e.maj();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
              child: Row(children: [
                const Icon(Icons.add_circle_outline_rounded, size: 18, color: kVt),
                const SizedBox(width: 8),
                Expanded(child: Text('${p['nom']}', style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(euros(p['ttc'] as num?), style: texte(12.5, c: kG, w: FontWeight.w600)),
              ]),
            ),
          ),
      ],
    ]);
  }

  Widget _combien(Pr e) {
    final v = num.tryParse(e.valeur.text.replaceAll(',', '.').trim());
    final p = !e.famille && e.refs.isNotEmpty ? e.produit(e.refs.first) : null;
    final avant = (p?['ttc'] as num?)?.toDouble();
    double? apres;
    if (avant != null && v != null && v > 0) apres = e.fixe ? v.toDouble() : avant * (1 - v / 100);
    final pct = avant != null && apres != null && avant > 0 ? ((1 - apres / avant) * 100).round() : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(e.famille ? _familles[e.fam]! : e.refs.map((r) => '${e.produit(r)?['nom'] ?? r}').join(', '), style: titre(15), maxLines: 2, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 8),
      const JLib('Réduction'),
      JSeg(const ['En %', 'Prix fixe TTC'], e.fixe ? 1 : 0, (i) {
        e.fixe = i == 1;
        e.maj();
      }),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kMenuBord, width: 1.5)),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: e.valeur,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => e.maj(),
              textAlign: TextAlign.center,
              style: titre(44),
              decoration: InputDecoration(border: InputBorder.none, hintText: e.fixe ? '9,90' : '20', hintStyle: titre(44, c: const Color(0xFFCFD6C9))),
            ),
          ),
          Text(e.fixe ? '€' : '%', style: titre(30, c: kG)),
        ]),
      ),
      if (avant != null) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Text('Le client verra', style: texte(12.5, c: kG, w: FontWeight.w700)),
            const Spacer(),
            Text(euros(avant), style: texte(14, c: kG, w: FontWeight.w600).copyWith(decoration: TextDecoration.lineThrough)),
            const SizedBox(width: 10),
            Text(apres != null ? euros(apres) : '—', style: titre(20)),
            if (pct != null && pct > 0) ...[const SizedBox(width: 8), JValeur('−$pct %')],
          ]),
        ),
      ],
    ]);
  }

  Widget _quand(BuildContext context, Pr e) {
    Future<void> choisir(bool d) async {
      final x = await showDatePicker(context: context, initialDate: d ? e.debut : e.fin, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now().add(const Duration(days: 730)));
      if (x == null) return;
      if (d) {
        final a = DateTime.now();
        e.debut = jIso(x) == jIso(a) ? DateTime(a.year, a.month, a.day) : x;
        if (!e.fin.isAfter(e.debut)) e.fin = e.debut.add(const Duration(days: 7));
      } else {
        e.fin = x;
      }
      e.maj();
    }

    Widget date(String lib, DateTime d, bool deb) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => choisir(deb),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kMenuBord, width: 1.5)),
              child: Row(children: [
                const Icon(Icons.calendar_month_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(lib, style: etiquette(10.5, c: kVt)), Text(jourLong(d), style: titre(15))])),
              ]),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${e.nom.text.trim()} · ${e.fixe ? euros(num.tryParse(e.valeur.text.replaceAll(',', '.')) ?? 0) : '−${e.valeur.text.trim()} %'}', style: titre(15)),
      const SizedBox(height: 8),
      const JLib('Dates'),
      Row(children: [date('Début', e.debut, true), const SizedBox(width: 8), date('Fin (jusqu’à 23:59)', e.fin, false)]),
      const SizedBox(height: 12),
      JInfo(jIso(e.debut) == jIso(DateTime.now()) ? 'La promo démarre tout de suite sur le site et l’appli.' : 'La promo démarrera toute seule le ${jourLong(e.debut)}.'),
    ]);
  }
}

class _EditeurTel extends StatelessWidget {
  const _EditeurTel();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Pr.e,
        builder: (context, _) => Scaffold(
          backgroundColor: kFond,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: const Border(bottom: BorderSide(color: kV, width: 3)),
            title: Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Text(Pr.e.editId == null ? 'Nouvelle promo' : 'Modifier la promo', style: titre(20))]),
          ),
          body: ListView(padding: const EdgeInsets.all(14), children: [_Editeur(large: false)]),
        ),
      );
}

/// En-tête Chromebook : titre + bouton « Nouvelle promo »
class EnTetePromos extends StatelessWidget {
  const EnTetePromos({super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        const TraitVert(h: 22),
        const SizedBox(width: 10),
        Text('Promos', style: titre(23)),
        const Spacer(),
        JBouton('Nouvelle promo', Pr.e.nouvelle, ic: Icons.add_rounded, style: JStyle.vert, haut: 42),
        const SizedBox(width: 12),
      ]);
}
