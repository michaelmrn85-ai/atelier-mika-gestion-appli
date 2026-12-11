import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'data.dart';
import 'viewer.dart';
import 'etapes.dart';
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
    if (large && ouverte != null) {
      return EtapesPages(ouverte!, key: ValueKey('etapes-${ouverte!.cle}'), onChange: () {}, retour: () async {
        setState(() => ouverte = null);
        await widget.recharger();
      });
    }
    return Scaffold(
        backgroundColor: kFond27,
        appBar: BarreHaut('Production', sous: '${Donnees.aTraiter('t')} à traiter · impression et fournisseurs', actions: [
          BoutonRond(Icons.qr_code_scanner, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EcranScan()))),
        ]),
        body: ListeCommandes(filtre: 't', recharger: widget.recharger, onOuvrir: large ? (c) => setState(() => ouverte = c) : null));
  }
}

class ListeCommandes extends StatefulWidget {
  final String filtre;
  final bool aTraiterSeul;
  final Future<void> Function()? recharger;
  final void Function(Cmd)? onOuvrir;
  const ListeCommandes({super.key, this.filtre = 't', this.aTraiterSeul = false, this.recharger, this.onOuvrir});
  @override
  State<ListeCommandes> createState() => _ListeState();
}

class _ListeState extends State<ListeCommandes> {
  late String f = widget.filtre;
  String q = '';
  String vue = 'nouveau';
  List atelier = [];

  @override
  void initState() {
    super.initState();
    if (!widget.aTraiterSeul) _chargerAtelier();
  }

  /// Commandes Atelier : devis validés dans la Gestion (même liste que la Gestion web)
  Future<void> _chargerAtelier() async {
    final r = await Api.get('/caisse/api/devis-manuel');
    if (!mounted || !r.ok || r.json is! Map) return;
    final suivi = Donnees.suivi;
    setState(() => atelier = [
          for (final d in (r.json['devis'] is List ? r.json['devis'] as List : const []))
            if (d is Map && d['statut'] == 'valide' && d['commandeAtelier'] != null && !(suivi['atelier:${d['id']}'] is Map && (suivi['atelier:${d['id']}'] as Map)['supprimee'] != null)) d
        ]);
  }

  String _vueAtelier(Map d) {
    final s = Donnees.suivi['atelier:${d['id']}'];
    if (s is Map) {
      if (s['termine'] != null) return 'terminee';
      if (s['colis'] != null || s['prevenu'] != null) return 'prete';
    }
    return 'nouveau';
  }

  Widget _carteAtelier(Map d) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(8)), child: Text('Atelier', style: texte(11.5, w: FontWeight.w700))),
              const SizedBox(width: 8),
              Expanded(child: Text('${d['ref'] ?? ''} · Commande Atelier${d['client'] is Map && (d['client'] as Map)['nom'] != null ? ' · ${(d['client'] as Map)['nom']}' : ''}', style: titre(15), overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 4),
            Text('${(d['lignes'] is List ? (d['lignes'] as List).length : 0)} ligne(s)', style: texte(13, c: kG)),
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerRight, child: Text(euros(d['totaux'] is Map ? ((d['totaux'] as Map)['ttc'] is num ? (d['totaux'] as Map)['ttc'] as num : 0) : 0), style: texte(13, w: FontWeight.w800))),
          ]),
        ),
      );
  // Onglets de la maquette 2027 : À traiter · En cours · Prêtes · Retirées
  String _vueDe(Cmd c) {
    if (c.statut == 'terminee') return 'terminee';
    if (c.statut == 'prete') return 'prete';
    final cour = Parcours.courante(c);
    return cour == 'bon' || cour == 'verif' ? 'nouveau' : 'cours';
  }

  bool _dans(Cmd c) => _vueDe(c) == vue;
  static const _vues = ['nouveau', 'cours', 'prete', 'terminee'];

  Widget _chip(String t, String k) {
    final on = vue == k;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => vue = k),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)),
          child: Text(t, style: texte(13, c: on ? Colors.white : kG, w: on ? FontWeight.w800 : FontWeight.w600)),
        ),
      ),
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
    final e = Parcours.etapes(c);
    final cour = Parcours.courante(c);
    var n = e.indexWhere((x) => x[0] == cour);
    if (n < 0) n = e.length - 1;
    final termine = c.suiviMap['termine'] != null;
    final libelle = termine ? 'Terminée' : e[n][1];
    final pastille = termine ? 'Terminé' : cour == 'bon' ? 'Nouveau' : cour == 'verif' ? 'Fichiers à valider' : c.circuitFourn ? 'Fournisseur' : libelle;
    final vert = pastille == 'Nouveau';
    final clair = pastille == 'Fichiers à valider';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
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
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${c.ref} · ${c.nom}', style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              pill27(pastille, vert ? 'v' : termine ? 'g' : clair ? 'o' : c.statut == 'prete' ? 'n' : 'g'),
            ]),
            Padding(padding: const EdgeInsets.fromLTRB(0, 4, 0, 8), child: Text('${_type(c)} · ${c.description}', style: texte(12.5, c: const Color(0xFF4A4F4A)), maxLines: 2, overflow: TextOverflow.ellipsis)),
            Row(children: [
              const Icon(Icons.schedule, size: 14, color: kG),
              const SizedBox(width: 5),
              Expanded(child: Text(c.retrait.isEmpty ? 'Étape ${n + 1} / ${e.length} · $libelle' : c.retrait, style: texte(11.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
              bt27(termine ? 'Voir' : cour == 'bon' ? 'Lancer' : cour == 'verif' ? 'Vérifier' : c.statut == 'prete' ? 'Remettre' : 'Ouvrir', null, vert: vert),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var l = Donnees.parOrigine(f);
    if (widget.aTraiterSeul) l = l.where((c) => c.aTraiter).toList();
    final tous = l;
    final ateliers = widget.aTraiterSeul ? <dynamic>[] : atelier.where((d) => _vueAtelier(d as Map) == vue).toList();
    if (!widget.aTraiterSeul) l = l.where(_dans).toList();
    if (q.trim().isNotEmpty) {
      final k = q.trim().toLowerCase();
      l = l.where((c) => c.nom.toLowerCase().contains(k) || c.ref.toLowerCase().contains(k) || c.id.toLowerCase().contains(k)).toList();
    }
    final corps = ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
      if (!widget.aTraiterSeul)
        Onglets27(const ['À traiter', 'En cours', 'Prêtes', 'Retirées'], _vues.indexOf(vue), (i) => setState(() => vue = _vues[i]), nombres: [
          for (final k in _vues.take(3)) tous.where((c) => _vueDe(c) == k).length + atelier.where((d) => _vueAtelier(d as Map) == k).length,
        ]),
      if (!widget.aTraiterSeul) const SizedBox(height: 12),
      Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(child: TextField(onChanged: (v) => setState(() => q = v), style: texte(14), decoration: InputDecoration(border: InputBorder.none, isDense: true, hintText: 'Rechercher une commande, un client', hintStyle: texte(14, c: kG)))),
          const Icon(Icons.search, color: kG, size: 18),
        ]),
      ),
      const SizedBox(height: 12),
      for (final d in ateliers) _carteAtelier(d as Map),
      if (l.isEmpty && ateliers.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(widget.aTraiterSeul ? 'Aucune commande.' : vue == 'nouveau' ? 'Aucune nouvelle commande.' : vue == 'cours' ? 'Aucune commande en cours.' : vue == 'prete' ? 'Aucune commande prête.' : 'Aucune commande retirée.', style: texte(14, c: kG)))),
      for (final c in l) _carte(c),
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
