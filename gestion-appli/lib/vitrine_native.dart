import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'alerte.dart';
import 'api.dart';
import 'modules_natifs.dart';
import 'theme.dart';

class VitrineNative extends StatefulWidget {
  const VitrineNative({super.key});
  @override
  State<VitrineNative> createState() => _VitrineNativeState();
}
class _VitrineNativeState extends State<VitrineNative> {
  String _cible = 'site';
  Map<String, dynamic> _brouillons = {}, _publies = {};
  List<Map<String, dynamic>> _produits = [];
  bool _occupe = true;
  String? _erreur;
  String _publieLe = '';
  int _revisionImage = 0;
  Map<String, dynamic> get _courant => _brouillons[_cible] as Map<String, dynamic>;

  @override
  void initState() { super.initState(); _charger(); }

  Future<void> _charger() async {
    try {
      final resultats = await Future.wait([
        donneesNatives('/api/vitrine/brouillon'), donneesNatives('/api/produits-v2/admin'),
      ]);
      if (!mounted) return;
      final d = ficheJson(resultats[0]);
      setState(() {
        _brouillons = ficheJson(d['brouillon']);
        _publies = ficheJson(d['publie']);
        _publieLe = val(d['publieLe']);
        _produits = fichesJson(ficheJson(resultats[1])['produits']).where((p) => p['actif'] != false).toList();
        _erreur = null;
        _occupe = false;
      });
    } catch (e) {
      if (mounted) setState(() { _erreur = e.toString().replaceFirst('Exception: ', ''); _occupe = false; });
    }
  }

  Future<void> _enregistrer({bool publier = false}) async {
    if (_occupe) return;
    if (publier && !await confirmerAction(context, 'Publier la vitrine ?', 'Les deux brouillons deviendront visibles sur le site et dans l’application client.')) return;
    if (!mounted) return;
    setState(() => _occupe = true);
    for (final cible in publier ? ['site', 'appli'] : [_cible]) {
      final r = await Api.post('/api/vitrine/brouillon/$cible', ficheJson(_brouillons[cible]));
      if (!mounted) return;
      if (!r.ok) {
        setState(() => _occupe = false);
        message(context, r.erreur);
        return;
      }
      _brouillons[cible] = ficheJson(r.json)['brouillon'];
    }
    if (publier) {
      final r = await Api.post('/api/vitrine/publier', {});
      if (!mounted) return;
      if (!r.ok) {
        setState(() => _occupe = false);
        message(context, r.erreur);
        return;
      }
      await _charger();
    } else {
      setState(() => _occupe = false);
    }
    if (mounted) message(context, publier ? 'Vitrine publiée.' : 'Brouillon enregistré.');
  }

  Future<void> _editer(Map cible, String titre, Map<String, String> champs, {bool produit = false}) async {
    final controles = champs.map((k, _) => MapEntry(k, TextEditingController(text: val(cible[k]))));
    try {
      final choix = await showDialog<Map<String, String>>(context: context, builder: (ctx) => AlertDialog(
        title: Text(titre),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final e in champs.entries) champ(e.value, controles[e.key]!),
          if (produit) TextButton(onPressed: () async {
            final ref = await showModalBottomSheet<String>(context: ctx, isScrollControlled: true,
              builder: (_) => _ProduitsVitrine(_produits));
            if (ref != null) controles['ref']?.text = ref;
          }, child: const Text('Choisir un produit')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controles.map((k, c) => MapEntry(k, c.text))),
            child: const Text('Appliquer')),
        ],
      ));
      if (choix != null && mounted) setState(() => cible.addAll(choix));
    } finally { for (final c in controles.values) { c.dispose(); } }
  }

  String? _clePhoto(bool banniere) {
    final utilisees = jsonEncode([_brouillons, _publies]);
    for (var n = banniere ? 1 : 20; n <= (banniere ? 10 : 79); n++) {
      final cle = 'vitrine-$_cible-$n';
      if (!utilisees.contains('"$cle"')) return cle;
    }
    return null;
  }

  Future<void> _photo(Map cible, String cleChamp, {bool banniere = false, VoidCallback? ajouter}) async {
    final cle = _clePhoto(banniere);
    if (cle == null) {
      message(context, 'Aucun emplacement photo disponible.');
      return;
    }
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1920, imageQuality: 86);
    if (f == null || !mounted) return;
    setState(() => _occupe = true);
    try {
      final octets = await f.readAsBytes();
      if (octets.length > 3 * 1024 * 1024) throw Exception('Image trop lourde (3 Mo maximum).');
      final r = await Api.envoyerImage('/api/accueil-photos-bin/$cle', octets);
      if (!r.ok) throw Exception(r.erreur);
      if (!mounted) return;
      setState(() {
        cible[cleChamp] = cle;
        _revisionImage++;
        ajouter?.call();
      });
    } catch (e) {
      if (mounted) message(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  Widget _miniature(Map item, String champ) {
    final photo = val(item[champ]), originale = val(item['img']);
    if (photo.isEmpty && originale.isEmpty) return const Icon(Icons.image_outlined, size: 36);
    final url = photo.isNotEmpty ? '/accueil-photo/${idUrl(photo)}?v=$_revisionImage' : '/api/vitrine/existant-photo/${idUrl(originale)}';
    return SizedBox(width: 64, height: 48, child: photo.isNotEmpty
        ? Image.network(base + url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined))
        : FutureBuilder(future: Api.octets(url), builder: (_, resultat) => resultat.data == null
            ? const Icon(Icons.image_outlined) : Image.memory(resultat.data!, fit: BoxFit.cover)));
  }

  void _deplacer(List liste, int i, int pas) => setState(() { final v = liste.removeAt(i); liste.insert(i + pas, v); });

  Widget _cartes(List liste, {bool rubrique = false, bool categories = false}) => Column(children: [
    for (var i = 0; i < liste.length; i++) Card(child: ListTile(
      leading: _miniature(liste[i] as Map, 'photo'),
      title: Text(val(liste[i]['nom']).isEmpty ? 'Carte ${i + 1}' : val(liste[i]['nom'])),
      subtitle: Text([liste[i]['sub'], liste[i]['ref']].map(val).where((v) => v.isNotEmpty).join(' · ')),
      onTap: _occupe ? null : () => _editer(liste[i] as Map, 'Modifier la carte',
        {'nom': 'Titre', 'sub': 'Sous-texte', 'ref': 'Référence', if (rubrique) ...{'go': 'Bouton', 'lien': 'Page associée'}},
        produit: !categories),
      trailing: PopupMenuButton<String>(
        enabled: !_occupe,
        onSelected: (a) {
          if (a == 'haut') _deplacer(liste, i, -1);
          if (a == 'bas') _deplacer(liste, i, 1);
          if (a == 'photo') _photo(liste[i] as Map, 'photo');
          if (a == 'retirer-photo') setState(() => (liste[i] as Map)['photo'] = '');
          if (a == 'supprimer') setState(() => liste.removeAt(i));
          if (a == 'clair') setState(() => (liste[i] as Map)['clair'] = liste[i]['clair'] != true);
        },
        itemBuilder: (_) => [
          if (i > 0) const PopupMenuItem(value: 'haut', child: Text('Monter')),
          if (i + 1 < liste.length) const PopupMenuItem(value: 'bas', child: Text('Descendre')),
          const PopupMenuItem(value: 'photo', child: Text('Importer une photo')),
          if (val(liste[i]['photo']).isNotEmpty) const PopupMenuItem(value: 'retirer-photo', child: Text('Retirer la photo')),
          if (rubrique) const PopupMenuItem(value: 'clair', child: Text('Changer le style du bouton')),
          const PopupMenuItem(value: 'supprimer', child: Text('Supprimer la carte')),
        ],
      ),
    )),
    Align(alignment: Alignment.centerLeft, child: TextButton.icon(
      onPressed: _occupe || liste.length >= (categories ? 30 : 12) ? null : () async {
        final carte = <String, dynamic>{'nom': 'Nouvelle carte'};
        await _editer(carte, 'Nouvelle carte', {'nom': 'Titre', 'sub': 'Sous-texte', 'ref': 'Référence'}, produit: !categories);
        if (!mounted || carte.length == 1) return;
        setState(() => liste.add(carte));
      },
      icon: const Icon(Icons.add), label: const Text('Ajouter une carte'),
    )),
  ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const BarreHaut('Vitrine', actions: [ClocheGestion(couleur: Colors.white)]),
    body: _brouillons.isEmpty
      ? Center(child: _erreur == null ? const CircularProgressIndicator()
          : Column(mainAxisSize: MainAxisSize.min, children: [Text(_erreur!), TextButton(onPressed: _charger, child: const Text('Réessayer'))]))
      : _contenu(),
  );

  Widget _contenu() {
    final d = _courant;
    final b = d.putIfAbsent('banniere', () => <String, dynamic>{'mode': 'fixe', 'delai': 6}) as Map;
    final images = b.putIfAbsent('images', () => <dynamic>[]) as List;
    final sections = d.putIfAbsent('sections', () => <dynamic>[]) as List;
    final textes = d.putIfAbsent('textes', () => <String, dynamic>{}) as Map;
    final tendances = d.putIfAbsent('tendances', () => <dynamic>[]) as List;
    final categories = d.putIfAbsent('categories', () => <dynamic>[]) as List;
    final accueil = d.putIfAbsent('accueil', () => <String, dynamic>{}) as Map;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 950), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_occupe) const LinearProgressIndicator(),
        actionsNatives([
          for (final (k, t) in [('site', 'Site'), ('appli', 'Application client')])
            ChoiceChip(label: Text(t), selected: _cible == k, onSelected: _occupe ? null : (_) => setState(() => _cible = k)),
          OutlinedButton(onPressed: _occupe ? null : () => _enregistrer(), child: const Text('Enregistrer le brouillon')),
          FilledButton(onPressed: _occupe ? null : () => _enregistrer(publier: true), child: const Text('Publier')),
        ]),
        if (_publieLe.isNotEmpty) Text('Dernière publication : $_publieLe'),
        if (_cible == 'site') bloc('Accueil du site', [
          ListTile(leading: _miniature(accueil, 'photo'), title: Text(val(accueil['titre'])),
            subtitle: Text(val(accueil['texte'])), onTap: _occupe ? null : () => _editer(accueil, 'Accueil du site',
              {'titre': 'Titre', 'texte': 'Texte', 'bandeau': 'Bandeau'})),
          actionsNatives([
            TextButton(onPressed: _occupe ? null : () => _photo(accueil, 'photo', banniere: true), child: const Text('Importer la photo')),
            if (val(accueil['photo']).isNotEmpty) TextButton(onPressed: _occupe ? null : () => setState(() => accueil['photo'] = ''), child: const Text('Retirer la photo')),
          ]),
        ]),
        bloc('Bannière', [
          actionsNatives([
            for (final mode in ['fixe', 'carrousel'])
              ChoiceChip(label: Text(mode == 'fixe' ? 'Fixe' : 'Carrousel'), selected: b['mode'] == mode,
                onSelected: _occupe ? null : (_) => setState(() => b['mode'] = mode)),
            if (b['mode'] == 'carrousel') DropdownButton<int>(
              value: [4, 6, 8].contains(b['delai']) ? b['delai'] as int : 6,
              items: [for (final n in [4, 6, 8]) DropdownMenuItem(value: n, child: Text('$n s'))],
              onChanged: _occupe ? null : (v) => setState(() => b['delai'] = v),
            ),
          ]),
          for (var i = 0; i < images.length; i++) ListTile(
            leading: _miniature(images[i] as Map, 'cle'),
            title: Text(val(images[i]['texte']).isEmpty ? 'Image ${i + 1}' : val(images[i]['texte'])),
            onTap: _occupe ? null : () => _editer(images[i] as Map, 'Image de bannière', {'texte': 'Texte'}),
            trailing: PopupMenuButton<String>(
              enabled: !_occupe,
              onSelected: (v) async {
                if (v == 'supprimer') setState(() => images.removeAt(i));
                if (v == 'haut') _deplacer(images, i, -1);
                if (v == 'bas') _deplacer(images, i, 1);
                if (v == 'remplacer') await _photo(images[i] as Map, 'cle', banniere: true);
                if (v == 'lien') {
                  final lien = ficheJson(images[i]['lien']);
                  await _editer(lien, 'Lien de la bannière', {'type': 'Type : produit, categorie ou aucun', 'ref': 'Référence'});
                  if (mounted) setState(() => images[i]['lien'] = lien);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'remplacer', child: Text('Remplacer')),
                const PopupMenuItem(value: 'lien', child: Text('Modifier le lien')),
                if (i > 0) const PopupMenuItem(value: 'haut', child: Text('Monter')),
                if (i + 1 < images.length) const PopupMenuItem(value: 'bas', child: Text('Descendre')),
                const PopupMenuItem(value: 'supprimer', child: Text('Retirer')),
              ],
            ),
          ),
          TextButton(onPressed: _occupe || images.length >= (b['mode'] == 'carrousel' ? 8 : 1) ? null : () {
            final image = <String, dynamic>{};
            _photo(image, 'cle', banniere: true, ajouter: () => images.add(image));
          }, child: const Text('Ajouter une image')),
        ]),
        for (final section in sections)
          bloc(val(section['titre']), [
            if (val(section['sub']).isNotEmpty) Text(val(section['sub'])),
            TextButton(onPressed: _occupe ? null : () => _editer(section as Map, 'Modifier la section',
              {'titre': 'Titre', 'sub': 'Sous-texte'}), child: const Text('Modifier le titre')),
            _cartes(section['tuiles'] as List, rubrique: true),
          ]),
        bloc('Tendances et catégories', [
          TextButton(onPressed: _occupe ? null : () => _editer(textes, 'Titres et sous-textes',
            {'titreT': 'Titre des tendances', 'subT': 'Sous-texte des tendances', 'titreC': 'Titre des catégories', 'subC': 'Sous-texte des catégories'}),
            child: const Text('Modifier les textes')),
          Text('Tendances', style: titre(15)), _cartes(tendances),
          Text('Catégories', style: titre(15)), _cartes(categories, categories: true),
        ]),
      ]))),
    ]);
  }
}

class _ProduitsVitrine extends StatefulWidget {
  final List<Map<String, dynamic>> produits;
  const _ProduitsVitrine(this.produits);
  @override
  State<_ProduitsVitrine> createState() => _ProduitsVitrineState();
}
class _ProduitsVitrineState extends State<_ProduitsVitrine> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final p = widget.produits.where((x) => '${x['ref']} ${x['nom']}'.toLowerCase().contains(_q)).toList();
    return SafeArea(child: FractionallySizedBox(heightFactor: .75, child: Column(children: [
      Padding(padding: const EdgeInsets.all(16), child: TextField(
        decoration: const InputDecoration(labelText: 'Chercher un produit'),
        onChanged: (v) => setState(() => _q = v.toLowerCase()),
      )),
      Expanded(child: ListView.builder(itemCount: p.length, itemBuilder: (_, i) => ListTile(
        title: Text(val(p[i]['nom'])), subtitle: Text(val(p[i]['ref'])),
        onTap: () => Navigator.pop(context, val(p[i]['ref'])),
      ))),
    ])));
  }
}
