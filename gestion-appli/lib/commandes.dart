import 'package:flutter/services.dart';
import 'a_faire.dart';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'data.dart';
import 'viewer.dart';
import 'etapes.dart';
import 'production_situation.dart';
import 'scan_qr.dart';

/// Maquette H4 : commandes de l'appli et du site, filtres Toutes / Appli / Site, recherche
class Commandes extends StatefulWidget {
  final Future<void> Function() recharger;
  const Commandes({super.key, required this.recharger});
  @override
  State<Commandes> createState() => _CommandesState();
}

class _CommandesState extends State<Commandes> {
  Cmd? ouverte; // tablette : la commande ouverte s'affiche à la place de la liste (maquette T02)

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.of(context).size.width >= 700;
    // Maquette AS-3 (Chromebook, validée le 22/12/2026) : en-tête blanc (titre, recherche, Scanner un QR),
    // la liste à gauche (300 px) et la commande ouverte à droite ; Échap referme la commande
    if (MediaQuery.of(context).size.width >= 1100) {
      final tous = Donnees.parOrigine('t');
      final nCours = tous.where((c) => c.confirmee && (c.situation == 'nouveau' || c.situation == 'production')).length;
      final nPretes = tous.where((c) => c.situation == 'retrait' || c.situation == 'livraison').length;
      final liste = ListeCommandes(filtre: 't', recharger: widget.recharger, ouverte: ouverte?.cle, sansRecherche: true, onOuvrir: (c) => setState(() => ouverte = c));
      return CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => setState(() => ouverte = null)},
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: kFond27,
            body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              EnteteProduction(sous: '$nCours commande${nCours > 1 ? 's' : ''} en cours · $nPretes prête${nPretes > 1 ? 's' : ''}'),
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(width: 300, child: liste),
                  Container(width: 1.5, color: kT),
                  Expanded(
                    child: ouverte == null
                        ? Center(child: Text('Choisis une commande à gauche.', style: texte(15, c: kG)))
                        : EtapesPages(ouverte!, key: ValueKey('etapes-${ouverte!.cle}'), onChange: () {}, retour: () async {
                            setState(() => ouverte = null);
                            await widget.recharger();
                          }),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
    }
    if (large && ouverte != null) {
      return EtapesPages(ouverte!, key: ValueKey('etapes-${ouverte!.cle}'), onChange: () {}, retour: () async {
        setState(() => ouverte = null);
        await widget.recharger();
      });
    }
    return Scaffold(
        backgroundColor: kFond27,
        appBar: BarreHaut('Production', sous: '${Donnees.parOrigine('t').where((c) => c.confirmee && (c.situation == 'nouveau' || c.situation == 'production')).length} commandes en cours', actions: [
          BoutonRond(Icons.search, () => ListeCommandes.chercher.value = !ListeCommandes.chercher.value),
        ]),
        body: ListeCommandes(filtre: 't', recharger: widget.recharger, onOuvrir: large ? (c) => setState(() => ouverte = c) : null));
  }
}

class ListeCommandes extends StatefulWidget {
  final String filtre;
  final bool aTraiterSeul;
  final Future<void> Function()? recharger;
  final void Function(Cmd)? onOuvrir;
  final String? ouverte; // maquette AS : la commande ouverte à droite est entourée de vert dans la liste
  final bool sansRecherche; // maquette AS-3 : la recherche est dans l'en-tête
  const ListeCommandes({super.key, this.filtre = 't', this.aTraiterSeul = false, this.recharger, this.onOuvrir, this.ouverte, this.sansRecherche = false});
  /// Texte cherché depuis l'en-tête de la Production (maquette AS-3)
  static final ValueNotifier<String> requete = ValueNotifier('');
  /// Loupe de l'en-tête : montre ou cache la recherche
  static final ValueNotifier<bool> chercher = ValueNotifier(false);
  @override
  State<ListeCommandes> createState() => _ListeState();
}

class _ListeState extends State<ListeCommandes> {
  late String f = widget.filtre;
  String q = '';
  String vue = 'cours';

  @override
  void initState() {
    super.initState();
    ListeCommandes.chercher.addListener(_maj);
    ListeCommandes.requete.addListener(_maj);
  }

  // Onglets de la maquette 2027 : À traiter · En cours · Prêtes · Retirées
  String _vueDe(Cmd c) => c.situation;

  // Maquette AD : En cours (nouvelles + en production) · Prêtes (à retirer + en livraison) · Remises
  static const _groupe = {'nouveau': 'cours', 'production': 'cours', 'retrait': 'pretes', 'livraison': 'pretes', 'termine': 'remises'};
  bool _dans(Cmd c) => _groupe[_vueDe(c)] == vue && (vue != 'cours' || c.confirmee);

  @override
  void dispose() {
    ListeCommandes.chercher.removeListener(_maj);
    ListeCommandes.requete.removeListener(_maj);
    super.dispose();
  }

  void _maj() {
    if (mounted) setState(() {});
  }

  /// Étapes de fabrication de la commande (sans le bon, la remise et l'archivage) : faite · en cours · à venir
  static const _horsBarre = {'bon', 'prevenir', 'remise', 'envoi', 'livraison', 'archive'};
  static const _courts = {'Validation des fichiers': 'Fichiers', 'Choix du fournisseur': 'Fournisseur', 'Commande fournisseur': 'Fournisseur', 'Suivi fournisseur': 'Fournisseur', 'Préparation de commande': 'Préparation', 'Prévenir le client': 'Prévenir', 'Remise au client': 'À remettre', 'Étiquette et envoi': 'Envoi', 'Suivi de livraison': 'En livraison', 'Bon de commande': 'Bon de commande'};
  Widget _barres(Cmd c) {
    final p = Donnees.prod[c.id] ?? {'id': c.id, 'statut': c.j['statutAtelier'] ?? 'en_cours'};
    final e = Situation.etapes(p, c.suiviMap, Donnees.bats).where((x) => !_horsBarre.contains(x[0])).toList();
    final i = e.indexWhere((x) => x[2] != true);
    return Row(children: [
      for (var k = 0; k < e.length; k++) ...[
        if (k > 0) const SizedBox(width: 4),
        Expanded(child: Container(height: 5, decoration: BoxDecoration(color: e[k][2] == true ? kN : k == i ? kV : const Color(0xFFDFE4DA), borderRadius: BorderRadius.circular(9)))),
      ],
    ]);
  }

  Widget _seg(List<Cmd> tous) {
    int n(String g) => tous.where((c) => _groupe[_vueDe(c)] == g && (g != 'cours' || c.confirmee)).length;
    final o = [['cours', 'En cours', n('cours')], ['pretes', 'Prêtes', n('pretes')], ['remises', 'Remises', 0]];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        for (final x in o)
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => vue = x[0] as String),
              child: Container(
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: vue == x[0] ? kN : Colors.transparent, borderRadius: BorderRadius.circular(9)),
                child: Text((x[2] as int) > 0 ? '${x[1]} ${x[2]}' : '${x[1]}', style: texte(12.5, c: vue == x[0] ? Colors.white : kG, w: FontWeight.w700)),
              ),
            ),
          ),
      ]),
    );
  }

  String _type(Cmd c) {
    final sv = c.j['service'];
    if (sv is Map && sv['libelle'] != null) return '${sv['libelle']}';
    if (c.cartouchesSeules) return 'Cartouches';
    if (c.j['parcours'] == 'support') return 'Support com’';
    return 'Impression de documents';
  }

  Widget _carte(Cmd c) {
    final sit = c.situation;
    final etp = Situation.etapeEnCours(Donnees.prod[c.id] ?? {'id': c.id, 'statut': c.j['statutAtelier'] ?? 'en_cours'}, c.suiviMap, Donnees.bats);
    final manque = sit != 'termine' && c.fichiers.isEmpty && etp == 'Validation des fichiers' && !c.cartouchesSeules;
    final pastille = sit == 'termine' ? 'Remise' : sit == 'nouveau' ? 'Nouvelle' : manque ? 'Fichier manquant' : (_courts[etp] ?? etp);
    final genre = manque ? 'o' : sit == 'nouveau' ? 'v' : etp == 'BAT' ? 'n' : etp == 'Impression' ? 'v' : 'g';
    final sous = [c.retrait.isEmpty ? 'Retrait atelier' : c.retrait, if (c.j['dateRetrait'] != null && sit != 'termine' && !c.retrait.contains('${c.j['dateRetrait']}')) 'pour le ${c.j['dateRetrait']}'].join(' · ');
    return GestureDetector(
      onTap: () async {
        if (widget.onOuvrir != null) {
          widget.onOuvrir!(c);
          return;
        }
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EtapesPages(c, onChange: () {})));
        if (widget.recharger != null) await widget.recharger!();
        if (mounted) setState(() {});
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
        decoration: BoxDecoration(color: widget.ouverte == c.cle ? kD : Colors.white, border: Border.all(color: widget.ouverte == c.cle ? kN : kBord, width: widget.ouverte == c.cle ? 2 : 1.5), borderRadius: BorderRadius.circular(14), boxShadow: widget.ouverte == c.cle ? const [BoxShadow(color: kV, offset: Offset(-4, 0), spreadRadius: -1)] : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text('${c.ref} · ${_type(c) == 'Impression de documents' ? c.nom : _type(c)}', style: texte(13.5, w: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            if (sit != 'termine' && pastilleAFaire(c.id) != null) ...[pastilleAFaire(c.id)!, const SizedBox(width: 6)],
            pill27(pastille, genre),
          ]),
          Padding(padding: const EdgeInsets.fromLTRB(0, 2, 0, 7), child: Text(sous, style: texte(11.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis)),
          _barres(c),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var l = Donnees.parOrigine(f);
    if (widget.aTraiterSeul) l = l.where((c) => c.aTraiter).toList();
    final tous = l;
    if (!widget.aTraiterSeul) l = l.where(_dans).toList();
    final qq = widget.sansRecherche ? ListeCommandes.requete.value : q;
    if (qq.trim().isNotEmpty) {
      final k = qq.trim().toLowerCase();
      l = l.where((c) => c.nom.toLowerCase().contains(k) || c.ref.toLowerCase().contains(k) || c.id.toLowerCase().contains(k)).toList();
    }
    final corps = ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
      if (!widget.aTraiterSeul) _seg(tous),
      if (!widget.aTraiterSeul) const SizedBox(height: 8),
      if (!widget.sansRecherche && (widget.aTraiterSeul || ListeCommandes.chercher.value || q.isNotEmpty)) Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(child: TextField(onChanged: (v) => setState(() => q = v), style: texte(14), decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: 'Rechercher une commande, un client', hintStyle: texte(14, c: kG)))),
          const Icon(Icons.search, color: kG, size: 18),
        ]),
      ),
      if (!widget.sansRecherche && (widget.aTraiterSeul || ListeCommandes.chercher.value || q.isNotEmpty)) const SizedBox(height: 8),
      if (l.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(widget.aTraiterSeul ? 'Aucune commande.' : vue == 'cours' ? 'Aucune commande en cours.' : vue == 'pretes' ? 'Aucune commande prête.' : 'Aucune commande remise.', style: texte(14, c: kG)))),
      for (final c in l) _carte(c),
      if (!widget.aTraiterSeul && !widget.sansRecherche)
        GestureDetector(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EcranScan())),
          child: Container(
            height: 50,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(13)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.qr_code_scanner, size: 19, color: kN), const SizedBox(width: 8), Text('Scanner le QR d’une commande', style: titre(14))]),
          ),
        ),
    ]);
    return widget.recharger == null ? corps : RefreshIndicator(color: kN, onRefresh: widget.recharger!, child: corps);
  }
}

class DetailCommande extends StatefulWidget {
  final Cmd c;
  const DetailCommande(this.c, {super.key});
  @override
  State<DetailCommande> createState() => _DetailState();
}

class _DetailState extends State<DetailCommande> {
  bool occupe = false;

  Future<void> _statut(String s, String titreTxt, String texteTxt) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(titreTxt),
        content: Text(texteTxt),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Confirmer'))],
      ),
    );
    if (ok != true) return;
    setState(() => occupe = true);
    final r = await Api.post('/api/orders/${widget.c.id}/statut', {'statut': s});
    if (!mounted) return;
    if (r.ok && r.json is Map) {
      widget.c.j['statutAtelier'] = (r.json as Map)['statutAtelier'] ?? s;
      setState(() => occupe = false);
      message(context, 'Commande mise à jour.');
    } else {
      setState(() => occupe = false);
      message(context, r.erreur);
    }
  }

  Future<bool> _confirmer(String titreTxt, String texteTxt) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(titreTxt),
        content: Text(texteTxt),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Confirmer'))],
      ),
    );
    return ok == true;
  }

  /// Commande déjà finie : rangée dans Terminé, sans e-mail au client
  Future<void> _terminer() async {
    if (!await _confirmer('Ranger dans Terminé ?', 'La commande ${widget.c.ref} passe dans Terminé. Aucun e-mail n’est envoyé au client.')) return;
    setState(() => occupe = true);
    final r = await Api.post('/caisse/api/production-suivi/${Uri.encodeComponent(widget.c.cle)}/termine', {'raison': 'remise'});
    if (r.ok) await Donnees.rechargerSuivi();
    if (!mounted) return;
    setState(() => occupe = false);
    message(context, r.ok ? 'Commande rangée dans Terminé.' : r.erreur);
    if (r.ok) Navigator.of(context).pop();
  }

  Future<void> _supprimer() async {
    if (!await _confirmer('Supprimer la commande ?', 'La commande ${widget.c.ref} disparaît de la Gestion. Les factures déjà créées ne sont pas touchées.')) return;
    setState(() => occupe = true);
    final r = await Api.supprimer('/api/orders/${Uri.encodeComponent(widget.c.id)}');
    if (r.ok) await Donnees.charger();
    if (!mounted) return;
    setState(() => occupe = false);
    message(context, r.ok ? 'Commande supprimée.' : r.erreur);
    if (r.ok) Navigator.of(context).pop();
  }

  Future<void> _imprime(Map f, num v) async {
    final c = widget.c, id = '${f['id']}';
    if (id.isEmpty || id == 'null') return;
    if (v < 0) v = 0;
    final toutes = c.fichiers;
    bool finie = true;
    for (final x in toutes) {
      final q = x['quantite'] is num ? x['quantite'] as num : (num.tryParse('${x['quantite']}') ?? 1);
      final dejaFait = '${x['id']}' == id ? v : c.imprime('${x['id']}');
      if (dejaFait < q) finie = false;
    }
    final r = await Api.post('/caisse/api/production-suivi/${c.cle}', {'ligne': id, 'imprime': v, 'finie': finie});
    if (!mounted) return;
    if (r.ok) {
      final m = Map<String, dynamic>.from(Donnees.suivi[c.cle] is Map ? Donnees.suivi[c.cle] as Map : {'lignes': {}});
      final l = Map<String, dynamic>.from(m['lignes'] is Map ? m['lignes'] as Map : {});
      l[id] = {'imprime': v};
      m['lignes'] = l;
      Donnees.suivi[c.cle] = m;
      setState(() {});
    } else {
      message(context, r.erreur);
    }
  }

  Widget _fichier(Map f) {
    final c = widget.c;
    final nom = '${f['nomFichier'] ?? 'Fichier'}', type = '${f['mimetype'] ?? ''}', chemin = '${f['cheminRelatif'] ?? ''}', id = '${f['id']}';
    final qte = f['quantite'] is num ? f['quantite'] as num : (num.tryParse('${f['quantite']}') ?? 1);
    final fait = c.imprime(id);
    final termine = fait >= qte && qte > 0;
    final detail = [
      if (f['support'] is Map && (f['support'] as Map)['detail'] != null) '${(f['support'] as Map)['detail']}',
      '$qte ex.',
    ].join(' · ');
    final pdf = Visionneuse.estPdf(nom, type), img = Visionneuse.estImage(nom, type);
    String n(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v'.replaceAll('.', ',');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: termine ? kVf : kT, width: 1.5), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: chemin.isEmpty ? null : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Visionneuse(chemin: Uri.encodeFull(chemin), nom: nom, type: type))),
            child: Row(children: [
              Icon(pdf ? Icons.picture_as_pdf_outlined : img ? Icons.image_outlined : Icons.insert_drive_file_outlined, color: kN),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nom, style: texte(14, w: FontWeight.w700), overflow: TextOverflow.ellipsis),
                Text(detail, style: texte(12.5, c: kG)),
              ])),
              Text('Voir', style: texte(13, c: kVf, w: FontWeight.w700)),
              const Icon(Icons.chevron_right, color: kG),
            ]),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Text('Imprimé', style: texte(13, c: kG)),
            const SizedBox(width: 8),
            IconButton(visualDensity: VisualDensity.compact, onPressed: fait > 0 ? () => _imprime(f, fait - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
            Text('${n(fait)} / ${n(qte)}', style: texte(15, w: FontWeight.w800)),
            IconButton(visualDensity: VisualDensity.compact, onPressed: () => _imprime(f, fait + 1), icon: const Icon(Icons.add_circle_outline)),
            const Spacer(),
            termine
                ? Pastille('Imprimé')
                : GestureDetector(
                    onTap: () => _imprime(f, qte),
                    child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)), child: Text('Tout imprimé', style: texte(13, w: FontWeight.w800))),
                  ),
          ]),
        ]),
      ),
    );
  }

  Widget _l(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 110, child: Text(a, style: texte(13.5, c: kG))), Expanded(child: Text(b.isEmpty ? '—' : b, style: texte(14, w: FontWeight.w700)))]),
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.c, j = c.j;
    final d = c.date;
    final fichiers = c.fichiers;
    return Scaffold(
      appBar: BarreHaut('${c.ref} · ${c.nom}', retour: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Pastille(c.appli ? 'Appli' : 'Site', fond: c.appli ? kN : Colors.white, texteC: c.appli ? kV : kN),
          const SizedBox(width: 8),
          Pastille(c.statutLibelle),
          const Spacer(),
          Text(euros(c.total), style: titre(22)),
        ]),
        const SizedBox(height: 14),
        _l('Client', c.nom),
        _l('Téléphone', '${j['telephoneClient'] ?? ''}'),
        _l('E-mail', '${j['emailClient'] ?? ''}'),
        _l('Commandée le', d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} à ${d.hour}h${d.minute.toString().padLeft(2, '0')}'),
        _l('Récupération', c.retrait),
        _l('Paiement', c.paiement),
        if ('${j['notes'] ?? ''}'.isNotEmpty) _l('Message', '${j['notes']}'),
        const SizedBox(height: 10),
        Text('Contenu', style: titre(17)),
        const SizedBox(height: 8),
        Text(c.description, style: texte(14)),
        if (fichiers.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('Fichiers du client (${fichiers.length})', style: titre(17)),
          const SizedBox(height: 8),
          for (final f in fichiers) _fichier(f),
        ],
        const SizedBox(height: 18),
        Text('Étapes', style: titre(17)),
        const SizedBox(height: 8),
        EtapesCommande(c, onChange: () => setState(() {})),
        const SizedBox(height: 20),
        BoutonContour('Ranger dans Terminé (déjà finie)', occupe ? () {} : _terminer),
        const SizedBox(height: 8),
        TextButton(onPressed: occupe ? null : _supprimer, child: Text('Supprimer la commande', style: texte(14, c: const Color(0xFFB3261E), w: FontWeight.w800))),
        const SizedBox(height: 20),
      ]),
    );
  }
}

/// En-tête de la Production sur grand écran (maquette AS-3) : titre et barre verte inclinée, recherche (Ctrl F), Scanner un QR, ligne verte
class EnteteProduction extends StatefulWidget {
  final String sous;
  const EnteteProduction({super.key, required this.sous});
  @override
  State<EnteteProduction> createState() => _EnteteProductionState();
}

class _EnteteProductionState extends State<EnteteProduction> {
  final ctl = TextEditingController(text: ListeCommandes.requete.value);
  final focus = FocusNode();

  @override
  void initState() {
    super.initState();
    ListeCommandes.chercher.addListener(_ouvrir);
    WidgetsBinding.instance.addPostFrameCallback((_) => _ouvrir());
  }

  // Ctrl F (ou la recherche de l'Accueil) : le curseur va dans la recherche
  void _ouvrir() {
    if (ListeCommandes.chercher.value && mounted) focus.requestFocus();
  }

  @override
  void dispose() {
    ListeCommandes.chercher.removeListener(_ouvrir);
    ctl.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 4))),
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
        child: Row(children: [
          Transform(transform: Matrix4.skewX(-0.32), child: Container(width: 6, height: 24, color: kV)),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Production', style: titre(25)),
            Text(widget.sous, style: texte(13, c: kG)),
          ]),
          const Spacer(),
          Container(
            width: 390,
            height: 44,
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(99)),
            child: Row(children: [
              const SizedBox(width: 14),
              const Icon(Icons.search, size: 17, color: kG),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: ctl,
                  focusNode: focus,
                  onChanged: (v) => ListeCommandes.requete.value = v,
                  style: texte(14),
                  decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: 'Commande, client…', hintStyle: texte(14, c: kG)),
                ),
              ),
              Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(border: Border.all(color: const Color(0xFFCFD6CA)), borderRadius: BorderRadius.circular(5)), child: Text('Ctrl F', style: texte(10.5, w: FontWeight.w700))),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => focus.requestFocus(),
                child: Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 18), alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('Rechercher', style: titre(14))),
              ),
            ]),
          ),
          const SizedBox(width: 14),
          GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EcranScan())),
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [const Icon(Icons.qr_code_scanner, size: 18, color: kN), const SizedBox(width: 7), Text('Scanner un QR', style: titre(14))]),
            ),
          ),
        ]),
      );
}
