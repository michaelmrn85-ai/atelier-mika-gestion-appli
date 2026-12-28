import 'package:flutter/material.dart';
import 'acces_l2.dart';
import 'api.dart';
import 'j_commun.dart';
import 'theme.dart';

/// Menu « Fournisseurs » (Administration) : commandes fournisseurs + fiches fournisseurs, sorti de la Comptabilité et du Paramétrage.
class FournisseursEcran extends StatefulWidget {
  final bool large;
  const FournisseursEcran({super.key, required this.large});
  @override
  State<FournisseursEcran> createState() => _FournisseursEcranState();
}

class _FournisseursEcranState extends State<FournisseursEcran> {
  int onglet = 0;
  bool charge = true;
  Map compteurs = {};
  List<Map> commandes = [];

  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    final r = await Api.get('/api/commandes-fournisseurs/admin');
    if (!mounted) return;
    final j = r.json is Map ? r.json as Map : const {};
    setState(() {
      charge = false;
      compteurs = (j['compteurs'] as Map?) ?? const {};
      commandes = ((j['commandes'] as List?) ?? const []).whereType<Map>().toList();
    });
  }

  Widget _commandes({bool recep = false}) {
    final large = widget.large;
    const st = {'a_envoyer': ('À envoyer', JStatut.or), 'envoyee': ('Envoyée', JStatut.vert), 'recue_partie': ('Reçue en partie', JStatut.or), 'recue': ('Reçue', JStatut.gris)};
    if (charge) return const Center(child: CircularProgressIndicator(color: kN));
    return RefreshIndicator(
      color: kN,
      onRefresh: charger,
      child: ListView(children: [
        JKpis([
          JKpi(nombre(compteurs['aEnvoyer'] as num?), 'à envoyer'),
          JKpi(nombre(compteurs['aReceptionner'] as num?), 'à réceptionner'),
          if (large) JKpi(nombre(compteurs['recuesMois'] as num?), 'reçues ce mois'),
        ]),
        const SizedBox(height: 12),
        JTitre(recep ? 'À réceptionner' : 'Commandes fournisseurs', taille: 16, droite: JBouton('Nouvelle commande', () => nouvelleCommandeF(context, charger), haut: 32, ic: Icons.add_rounded, style: JStyle.vert)),
        const SizedBox(height: 8),
        if ((recep ? aRecevoir : commandes).isEmpty) Text(recep ? 'Rien à réceptionner : toutes les commandes envoyées sont arrivées.' : 'Aucune commande fournisseur.', style: texte(13.5, c: kG)),
        for (final x in (recep ? aRecevoir : commandes))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: JC(
              onTap: () => ouvrirCommandeF(context, x, charger),
              child: Row(children: [
                const JIcone(Icons.local_shipping_outlined, doux: true),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${'${x['fournisseurNumero'] ?? ''}'.isNotEmpty ? '${x['fournisseurNumero']} · ' : ''}${x['fournisseurNom'] ?? x['numero'] ?? 'Commande'}', style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${x['numero'] ?? ''} · ${jDate('${x['creeLe'] ?? ''}')}${(x['totaux'] as Map?)?['ttc'] != null ? ' · ${euros((x['totaux'] as Map)['ttc'] as num?)} TTC' : ''}', style: texte(12.5, c: kG, w: FontWeight.w600)),
                ])),
                if (st[x['statut']] != null) JStatut(st[x['statut']]!.$1, st[x['statut']]!.$2.$1, st[x['statut']]!.$2.$2),
              ]),
            ),
          ),
      ]),
    );
  }

  // Maquette 3.4 : module Fournisseurs du menu (Commandes, Réception, Fiches)
  List<Map> get aRecevoir => commandes.where((x) => x['statut'] == 'envoyee' || x['statut'] == 'recue_partie').toList();

  @override
  Widget build(BuildContext context) => JPage(
        large: widget.large,
        onglets: JOnglets([('Commandes', (compteurs['aEnvoyer'] as num?)?.toInt() ?? 0), ('Réception', (compteurs['aReceptionner'] as num?)?.toInt() ?? 0), ('Fiches', 0)], onglet, (i) => setState(() => onglet = i), large: widget.large),
        aide: 'Bons de commande, réception et fiches fournisseurs.',
        corps: onglet == 0 ? _commandes() : onglet == 1 ? _commandes(recep: true) : const SingleChildScrollView(child: LFournisseurs()),
      );
}
