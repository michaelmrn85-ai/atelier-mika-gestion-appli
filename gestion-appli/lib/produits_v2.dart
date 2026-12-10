import 'package:flutter/material.dart';
import 'api.dart';
import 'alerte.dart';
import 'theme.dart';

const _familles = {
  'impression': 'Documents',
  'support': 'Support com’',
  'ephemere': 'Éphémère',
  'photo': 'Photos',
  'traceur': 'Plans et affiches',
  'grammage': 'Grammages',
  'livret': 'Livrets',
  'depliant': 'Dépliants',
  'catalogue': 'Catalogues',
  'bache': 'Bâches',
  'livre': 'Livres photo',
};

class ProduitsV2 extends StatefulWidget {
  const ProduitsV2({super.key});
  @override
  State<ProduitsV2> createState() => _ProduitsV2State();
}

class _ProduitsV2State extends State<ProduitsV2> {
  List<Map> produits = [];
  String famille = 'impression', recherche = '';
  String? erreur;
  bool charge = true;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() {
      charge = true;
      erreur = null;
    });
    final r = await Api.get('/api/produits-v2/admin');
    if (!mounted) return;
    final liste = r.json is Map ? r.json['produits'] : null;
    setState(() {
      charge = false;
      if (r.ok && liste is List) {
        produits =
            liste.whereType<Map>().where((p) => p['ref'] is String).toList();
      } else {
        erreur = r.ok ? 'Réponse du catalogue invalide.' : r.erreur;
      }
    });
  }

  Future<void> _ouvrir([Map? produit]) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _FicheProduit(produit, famille),
    ));
    if (mounted && ok == true) await _charger();
  }

  @override
  Widget build(BuildContext context) {
    final visibles = produits
        .where((p) =>
            p['famille'] == famille &&
            '${p['ref']} ${p['nom']}'.toLowerCase().contains(recherche))
        .toList();
    final familles = {
      ..._familles,
      for (final p in produits)
        if (p['famille'] is String && !_familles.containsKey(p['famille']))
          p['famille'] as String: p['famille'] as String,
    };
    return Scaffold(
      backgroundColor: kFond,
      appBar: const BarreHaut('Produits',
          sous: 'Catalogue et tarifs V2',
          actions: [ClocheGestion(couleur: Colors.white)]),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: [
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final e in familles.entries)
                  if (const ['impression', 'support', 'ephemere']
                          .contains(e.key) ||
                      produits.any((p) => p['famille'] == e.key))
                    ChoiceChip(
                        label: Text(e.value),
                        selected: famille == e.key,
                        onSelected: (_) => setState(() => famille = e.key)),
              ]),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) =>
                    setState(() => recherche = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Chercher par référence ou désignation',
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              if (!charge &&
                  erreur == null &&
                  const ['support', 'ephemere'].contains(famille))
                Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: () => _ouvrir(),
                      icon: const Icon(Icons.add),
                      label: Text(famille == 'support'
                          ? 'Ajouter un lot'
                          : 'Ajouter un produit'),
                    )),
              if (charge) const LinearProgressIndicator(),
              if (erreur case final e?) ...[
                Text(e),
                TextButton(onPressed: _charger, child: const Text('Réessayer')),
              ],
              if (!charge && erreur == null && visibles.isEmpty)
                const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Aucun produit dans cette sélection.')),
              for (final p in visibles)
                Card(
                    child: ListTile(
                  onTap: charge ? null : () => _ouvrir(p),
                  title: Text('${p['nom'] ?? p['ref']}', style: titre(14)),
                  subtitle: Text(
                      '${p['ref']} · ${p['actif'] == false ? 'Inactif' : 'Actif'}'),
                  trailing: Text(p['ttc'] is num ? euros(p['ttc']) : '—',
                      style: titre(14)),
                )),
            ]),
      ),
    );
  }
}

class _FicheProduit extends StatefulWidget {
  final Map? produit;
  final String famille;
  const _FicheProduit(this.produit, this.famille);

  @override
  State<_FicheProduit> createState() => _FicheProduitState();
}

class _FicheProduitState extends State<_FicheProduit> {
  final champs = <String, TextEditingController>{};
  bool envoi = false;
  String? erreur;
  late bool appli, site;
  late String impression;
  bool get replie =>
      const ['livret', 'depliant', 'catalogue'].contains(widget.famille);
  bool get support => widget.famille == 'support';

  @override
  void initState() {
    super.initState();
    final p = widget.produit ?? {};
    for (final cle in [
      'nom',
      'produit',
      'format',
      'support',
      'fournisseur',
      'qte',
      'ttc',
      'pa',
      'marge',
      'delai',
      'facon'
    ]) {
      champs[cle] = TextEditingController(text: '${p[cle] ?? ''}');
    }
    impression = p['impression'] == 'RV' ? 'RV' : 'R';
    appli =
        p['actifAppli'] is bool ? p['actifAppli'] as bool : p['actif'] != false;
    site =
        p['actifSite'] is bool ? p['actifSite'] as bool : p['actif'] != false;
  }

  @override
  void dispose() {
    for (final c in champs.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _val(String cle) => champs[cle]!.text.trim();

  Future<void> _enregistrer() async {
    setState(() {
      envoi = true;
      erreur = null;
    });
    final corps = <String, dynamic>{
      'famille': widget.famille,
      'actifAppli': appli,
      'actifSite': site,
      if (widget.famille == 'ephemere') 'nom': _val('nom'),
      if (support) ...{
        for (final cle in [
          'produit',
          'format',
          'support',
          'fournisseur',
          'qte'
        ])
          cle: _val(cle),
        'impression': impression,
      },
      'delai': _val('delai'),
      if (replie)
        'facon': _val('facon')
      else ...{
        for (final cle in ['ttc', 'pa', 'marge']) cle: _val(cle),
      },
    };
    final ref = widget.produit?['ref'];
    const route = '/api/produits-v2/admin';
    final r = ref == null
        ? await Api.post(route, corps)
        : await Api.put('$route/${Uri.encodeComponent('$ref')}', corps);
    if (!mounted) return;
    if (r.ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        envoi = false;
        erreur = r.erreur;
      });
    }
  }

  Widget _champ(String cle, String libelle, {bool nombre = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: champs[cle],
          enabled: !envoi,
          keyboardType: nombre
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(
              labelText: libelle, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !envoi,
        child: Scaffold(
          appBar: BarreHaut(
              widget.produit == null
                  ? 'Nouveau produit'
                  : '${widget.produit!['ref']}',
              retour: true),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            if (widget.produit != null)
              Text('${widget.produit!['nom'] ?? ''}', style: titre(18)),
            const SizedBox(height: 12),
            if (widget.famille == 'ephemere') _champ('nom', 'Désignation'),
            if (support) ...[
              _champ('produit', 'Produit'),
              _champ('format', 'Format'),
              Wrap(spacing: 8, children: [
                for (final (valeur, nom) in const [
                  ('R', 'Recto'),
                  ('RV', 'Recto-verso')
                ])
                  ChoiceChip(
                      label: Text(nom),
                      selected: impression == valeur,
                      onSelected: envoi
                          ? null
                          : (_) => setState(() => impression = valeur)),
              ]),
              _champ('support', 'Papier et grammage'),
              _champ('fournisseur', 'Fournisseur'),
              _champ('qte', 'Quantité par lot', nombre: true),
            ],
            if (replie)
              _champ('facon', 'Façonnage par exemplaire (€)', nombre: true)
            else ...[
              _champ('ttc', 'Vente TTC (€)', nombre: true),
              _champ('pa', 'Achat HT (€)', nombre: true),
              _champ('marge', 'Marge (%)', nombre: true),
            ],
            _champ('delai', 'Délai de fabrication (jours ouvrés)',
                nombre: true),
            SwitchListTile(
                title: const Text('Visible dans l’application client'),
                value: appli,
                onChanged: envoi ? null : (v) => setState(() => appli = v)),
            SwitchListTile(
                title: const Text('Visible sur le site'),
                value: site,
                onChanged: envoi ? null : (v) => setState(() => site = v)),
            if (erreur != null)
              Text(erreur!, style: texte(14, c: const Color(0xFFB3261E))),
            FilledButton(
                onPressed: envoi ? null : _enregistrer,
                child: Text(envoi ? 'Enregistrement…' : 'Enregistrer')),
          ]),
        ),
      );
}
