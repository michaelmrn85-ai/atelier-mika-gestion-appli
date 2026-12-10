import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';
import 'viewer.dart';

class DevisV2 extends StatefulWidget {
  const DevisV2({super.key});
  @override
  State<DevisV2> createState() => _DevisV2State();
}

class _DevisV2State extends State<DevisV2> {
  final lignes = <Map<String, dynamic>>[];
  final remise = TextEditingController();
  List<Map> clients = [], produits = [];
  Map? client;
  String mode = 'devis', moyen = 'carte';
  String? erreur;
  bool charge = true, envoi = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    remise.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    setState(() {
      charge = true;
      erreur = null;
    });
    final resultats = await Future.wait([
      Api.get('/api/clients-v2/admin'),
      Api.get('/api/produits-v2/admin'),
    ]);
    if (!mounted) return;
    final c = resultats[0], p = resultats[1];
    setState(() {
      charge = false;
      if (!c.ok ||
          !p.ok ||
          c.json is! Map ||
          p.json is! Map ||
          c.json['clients'] is! List ||
          p.json['produits'] is! List) {
        erreur = !c.ok
            ? c.erreur
            : !p.ok
                ? p.erreur
                : 'Réponse de la Gestion invalide.';
        return;
      }
      clients = (c.json['clients'] as List)
          .whereType<Map>()
          .where((x) => x['actif'] != false)
          .toList();
      produits = (p.json['produits'] as List)
          .whereType<Map>()
          .where((x) =>
              x['actif'] != false &&
              x['retire'] != true &&
              x['ttc'] is num &&
              x['ttc'] > 0)
          .toList();
    });
  }

  Future<Map?> _choisir(String titreChoix, List<Map> donnees, String sousCle) {
    var recherche = '';
    return showModalBottomSheet<Map>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
          builder: (context, redessiner) => FractionallySizedBox(
                heightFactor: .75,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                      16, 16, 16, MediaQuery.viewInsetsOf(context).bottom),
                  child: Column(children: [
                    Text(titreChoix, style: titre(16)),
                    TextField(
                      decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Rechercher'),
                      onChanged: (v) =>
                          redessiner(() => recherche = v.trim().toLowerCase()),
                    ),
                    Expanded(
                        child: ListView(children: [
                      for (final d in donnees)
                        if ('${d['nom']} ${d[sousCle]} ${d['email'] ?? ''}'
                            .toLowerCase()
                            .contains(recherche))
                          ListTile(
                            title: Text('${d['nom']}'),
                            subtitle: Text('${d[sousCle]}'),
                            trailing:
                                d['ttc'] is num ? Text(euros(d['ttc'])) : null,
                            onTap: () => Navigator.pop(context, d),
                          ),
                    ])),
                  ]),
                ),
              )),
    );
  }

  Future<void> _ajouterProduit() async {
    final p = await _choisir('Choisir un produit V2', produits, 'ref');
    if (!mounted || p == null) return;
    final ref = p['ref'];
    setState(() {
      final existante = lignes.where((l) => l['ref'] == ref).firstOrNull;
      if (existante != null) {
        existante['qte'] = (existante['qte'] as int) + 1;
        return;
      }
      lignes.add({
        'ref': ref,
        'nom': p['nom'],
        'qte': 1,
        'prix': p['ttc'],
        'type': const ['support', 'ephemere'].contains(p['famille'])
            ? p['famille']
            : 'impression',
        'paTtc': p['pa'] is num ? (p['pa'] as num) * 1.2 : 0,
      });
    });
  }

  Future<void> _ajouterLibre() async {
    final ligne = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => const _LigneLibre());
    if (mounted && ligne != null) setState(() => lignes.add(ligne));
  }

  double get _remise => double.tryParse(remise.text.replaceAll(',', '.')) ?? 0;
  num get _total =>
      lignes.fold<num>(0, (s, l) => s + (l['prix'] as num) * (l['qte'] as int));
  String get _action => switch (mode) {
        'devis' => 'Créer le devis',
        'encaisser' => 'Encaisser et facturer',
        _ => 'Créer la facture à encaisser',
      };

  Future<void> _enregistrer() async {
    if (envoi || charge || lignes.isEmpty) return;
    setState(() {
      envoi = true;
      erreur = null;
    });
    final accord = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$_action ?'),
        content: Text(
            '${client?['nom'] ?? 'Client de passage'} · ${euros((_total - _remise).clamp(0, _total))} TTC'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmer')),
        ],
      ),
    );
    if (!mounted) return;
    if (accord != true) {
      setState(() => envoi = false);
      return;
    }
    final r = await Api.post(
        '/api/documents-v2/${mode == 'devis' ? 'devis' : 'facture'}', {
      'client': client,
      'lignes': lignes,
      'remise':
          _remise > 0 ? {'type': 'eur', 'valeur': _remise} : {'type': 'aucune'},
      if (mode == 'encaisser') 'encaisser': {'moyen': moyen},
    });
    if (!mounted) return;
    final doc = r.json is Map ? r.json['document'] : null;
    setState(() {
      envoi = false;
      if (!r.ok || doc is! Map || doc['id'] == null) {
        erreur = r.ok ? 'Réponse du document invalide.' : r.erreur;
      } else {
        lignes.clear();
        remise.clear();
      }
    });
    if (r.ok && doc is Map && doc['id'] != null) {
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => Visionneuse(
                chemin:
                    '/api/documents-v2/${Uri.encodeComponent('${doc['id']}')}/pdf',
                nom: '${doc['ref']}.pdf',
                type: 'application/pdf',
              )));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kFond,
        appBar: const BarreHaut('Devis et encaissement', sous: 'Documents V2'),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Wrap(spacing: 8, children: [
            for (final (valeur, nom) in const [
              ('devis', 'Devis'),
              ('encaisser', 'Encaisser'),
              ('attente', 'À encaisser')
            ])
              ChoiceChip(
                  label: Text(nom),
                  selected: mode == valeur,
                  onSelected:
                      envoi ? null : (_) => setState(() => mode = valeur)),
          ]),
          if (charge || envoi) const LinearProgressIndicator(),
          if (erreur != null) ...[
            Text(erreur!, style: texte(14, c: const Color(0xFFB3261E))),
            TextButton(
                onPressed: envoi ? null : _charger,
                child: const Text('Actualiser les données')),
          ],
          Card(
              child: ListTile(
            title: Text('${client?['nom'] ?? 'Client de passage'}'),
            subtitle: Text('${client?['numero'] ?? ''}'),
            trailing: const Icon(Icons.person_search_outlined),
            onTap: charge || envoi
                ? null
                : () async {
                    final c = await _choisir(
                        'Choisir un client V2', clients, 'numero');
                    if (mounted && c != null) setState(() => client = c);
                  },
          )),
          Wrap(spacing: 8, children: [
            OutlinedButton(
                onPressed: charge || envoi ? null : _ajouterProduit,
                child: const Text('Ajouter un produit')),
            OutlinedButton(
                onPressed: envoi ? null : _ajouterLibre,
                child: const Text('Ajouter une ligne libre')),
          ]),
          for (final l in lignes)
            Card(
                child: ListTile(
              title: Text('${l['nom']}'),
              subtitle: Text(
                  '${l['ref'] ?? 'Ligne libre'} · ${euros(l['prix'])} TTC l’unité'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: 'Retirer une unité',
                    onPressed: envoi
                        ? null
                        : () => setState(() {
                              if (l['qte'] == 1) {
                                lignes.remove(l);
                              } else {
                                l['qte']--;
                              }
                            }),
                    icon: const Icon(Icons.remove)),
                Text('${l['qte']}'),
                IconButton(
                    tooltip: 'Ajouter une unité',
                    onPressed: envoi ? null : () => setState(() => l['qte']++),
                    icon: const Icon(Icons.add)),
              ]),
            )),
          const SizedBox(height: 12),
          TextField(
            controller: remise,
            enabled: !envoi,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Remise en euros', border: OutlineInputBorder()),
          ),
          if (mode == 'encaisser')
            DropdownButtonFormField<String>(
              initialValue: moyen,
              items: const [
                DropdownMenuItem(value: 'carte', child: Text('Carte bancaire')),
                DropdownMenuItem(value: 'especes', child: Text('Espèces')),
                DropdownMenuItem(value: 'cheque', child: Text('Chèque')),
                DropdownMenuItem(value: 'virement', child: Text('Virement')),
              ],
              onChanged: envoi
                  ? null
                  : (v) {
                      if (v != null) setState(() => moyen = v);
                    },
            ),
          const SizedBox(height: 12),
          Text('Total TTC · ${euros((_total - _remise).clamp(0, _total))}',
              style: titre(18)),
          FilledButton(
              onPressed:
                  envoi || charge || lignes.isEmpty ? null : _enregistrer,
              child: Text(_action)),
        ]),
      );
}

class _LigneLibre extends StatefulWidget {
  const _LigneLibre();
  @override
  State<_LigneLibre> createState() => _LigneLibreState();
}

class _LigneLibreState extends State<_LigneLibre> {
  String nom = '', prix = '';
  @override
  Widget build(BuildContext context) {
    final montant = double.tryParse(prix.replaceAll(',', '.'));
    return AlertDialog(
      title: const Text('Ligne libre'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
            decoration: const InputDecoration(labelText: 'Désignation'),
            onChanged: (v) => setState(() => nom = v.trim())),
        TextField(
            decoration: const InputDecoration(labelText: 'Prix TTC'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => setState(() => prix = v.trim())),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler')),
        FilledButton(
            onPressed: nom.isEmpty ||
                    montant == null ||
                    !montant.isFinite ||
                    montant < 0
                ? null
                : () => Navigator.pop(context,
                    <String, dynamic>{'nom': nom, 'prix': montant, 'qte': 1}),
            child: const Text('Ajouter')),
      ],
    );
  }
}
