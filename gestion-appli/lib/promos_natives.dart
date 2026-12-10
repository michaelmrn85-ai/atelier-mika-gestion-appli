import 'package:flutter/material.dart';
import 'api.dart';
import 'modules_natifs.dart';
import 'theme.dart';

const _promos = '/api/promos-v2/admin';
const _familles = {
  'impression': 'Impression de documents', 'grammage': 'Grammages',
  'support': 'Supports de communication', 'ephemere': 'Éphémère', 'traceur': 'Traceur',
};

class PromosNatives extends StatefulWidget {
  const PromosNatives({super.key});
  @override
  State<PromosNatives> createState() => _PromosNativesState();
}

class _PromosNativesState extends State<PromosNatives> {
  String _filtre = 'en_cours';

  @override
  Widget build(BuildContext context) => ModuleNatif(
    'Promos', () async {
      final resultats = await Future.wait([donneesNatives(_promos), donneesNatives('/api/produits-v2/admin')]);
      return (
        fichesJson(ficheJson(resultats[0])['promos']),
        fichesJson(ficheJson(resultats[1])['produits']).where((p) => p['actif'] != false).toList(),
      );
    },
    (ctx, d, recharger, agir) {
      Future<void> editer([Map<String, dynamic>? promo]) async {
        final ok = await Navigator.of(ctx).push<bool>(MaterialPageRoute(
          builder: (_) => _ModifierPromo(promo ?? {}, d.$2),
        ));
        if (ok == true) await recharger();
      }
      final visibles = d.$1.where((p) => p['statut'] == _filtre);
      return [
        Align(alignment: Alignment.centerRight,
          child: FilledButton.icon(onPressed: editer, icon: const Icon(Icons.add), label: const Text('Nouvelle promo'))),
        actionsNatives([
          for (final (code, nom) in [('en_cours', 'En cours'), ('programmee', 'Programmées'), ('terminee', 'Terminées')])
            ChoiceChip(label: Text(nom), selected: _filtre == code, onSelected: (_) => setState(() => _filtre = code)),
        ]),
        if (visibles.isEmpty) bloc('Promos', [const Text('Aucune promotion dans cette liste.')]),
        for (final p in visibles) bloc(val(p['nom']), [
          Text(p['cible'] == 'famille' ? (_familles[p['famille']] ?? val(p['famille']))
            : '${(p['refs'] as List?)?.length ?? 0} articles'),
          Text(p['mode'] == 'fixe' ? 'Prix fixe TTC · ${montant(p['valeur'])}' : 'Remise de ${p['valeur']} %'),
          Text('${p['debut']} → ${p['fin']}'),
          actionsNatives([
            OutlinedButton(onPressed: () => editer(p), child: const Text('Modifier')),
            if (p['statut'] != 'terminee') TextButton(onPressed: () async {
              if (!await confirmerAction(ctx, 'Arrêter la promotion ?', 'Les tarifs normaux reprendront immédiatement.')) return;
              if (await agir(() => Api.post('$_promos/${idUrl(p['id'])}/arreter', {})) != null) await recharger();
            }, child: const Text('Arrêter')),
          ]),
        ]),
      ];
    },
  );
}

class _ModifierPromo extends StatefulWidget {
  final Map<String, dynamic> promo;
  final List<Map<String, dynamic>> produits;
  const _ModifierPromo(this.promo, this.produits);
  @override
  State<_ModifierPromo> createState() => _ModifierPromoState();
}
class _ModifierPromoState extends State<_ModifierPromo> {
  late final _nom = TextEditingController(text: val(widget.promo['nom']));
  late final _valeur = TextEditingController(text: val(widget.promo['valeur']).replaceAll('.', ','));
  late final _refs = (widget.promo['refs'] as List? ?? []).map(val).toSet();
  late String _cible = widget.promo['cible'] == 'famille' ? 'famille' : _refs.length > 1 ? 'lot' : 'un';
  late String _famille = val(widget.promo['famille']);
  late String _mode = widget.promo['mode'] == 'fixe' ? 'fixe' : 'pct';
  late DateTime? _debut = DateTime.tryParse(val(widget.promo['debut']));
  late DateTime? _fin = DateTime.tryParse(val(widget.promo['fin']));
  bool _selection = false, _sauvegarde = false;
  String _recherche = '';

  @override
  void dispose() { _nom.dispose(); _valeur.dispose(); super.dispose(); }

  Future<void> _choisirDate(bool debut) async {
    final actuel = (debut ? _debut : _fin) ?? DateTime.now();
    final date = await showDatePicker(context: context, initialDate: actuel,
      firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (date == null || !mounted) return;
    final heure = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(actuel));
    if (heure == null || !mounted) return;
    final t = DateTime(date.year, date.month, date.day, heure.hour, heure.minute);
    setState(() { if (debut) { _debut = t; } else { _fin = t; } });
  }

  String _iso(DateTime? t) => t?.toIso8601String().substring(0, 16) ?? '';
  Future<void> _sauver() async {
    if (_sauvegarde) return;
    if (_nom.text.trim().isEmpty || _debut == null || _fin == null ||
        !_fin!.isAfter(_debut!) || (_cible == 'famille' ? _famille.isEmpty : _refs.isEmpty)) {
      message(context, 'Renseigne le nom, la cible et les dates de la promotion.');
      return;
    }
    final donnees = {
      'nom': _nom.text.trim(), 'cible': _cible == 'famille' ? 'famille' : 'articles',
      'famille': _famille, 'refs': _refs.toList(), 'mode': _mode, 'valeur': _valeur.text,
      'debut': _iso(_debut), 'fin': _iso(_fin),
    };
    setState(() => _sauvegarde = true);
    final id = idUrl(widget.promo['id']);
    final r = id.isEmpty ? await Api.post(_promos, donnees) : await Api.put('$_promos/$id', donnees);
    if (!mounted) return;
    if (r.ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _sauvegarde = false);
      message(context, r.erreur);
    }
  }

  @override
  Widget build(BuildContext context) {
    final termes = _recherche.toLowerCase().trim().split(RegExp(r'\s+'));
    final visibles = widget.produits.where((p) {
      if (_selection) return _refs.contains(val(p['ref']));
      final texte = '${p['nom']} ${p['ref']}'.toLowerCase();
      return termes.every(texte.contains);
    }).toList();
    return Scaffold(
      appBar: BarreHaut(widget.promo.isEmpty ? 'Nouvelle promo' : 'Modifier la promo', retour: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        champ('Nom de la promo', _nom),
        actionsNatives([
          for (final (k, t) in [('un', 'Un article'), ('lot', 'Lot d’articles'), ('famille', 'Famille entière')])
            ChoiceChip(label: Text(t), selected: _cible == k, onSelected: (_) => setState(() {
              _cible = k;
              if (k == 'un' && _refs.length > 1) {
                final premier = _refs.first;
                _refs..clear()..add(premier);
              }
            })),
        ]),
        const SizedBox(height: 12),
        if (_cible == 'famille') DropdownButtonFormField<String>(
          initialValue: _familles.containsKey(_famille) ? _famille : null,
          decoration: const InputDecoration(labelText: 'Famille'),
          items: [for (final e in _familles.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() => _famille = v ?? ''),
        ) else ...[
          TextField(enabled: !_selection, decoration: const InputDecoration(labelText: 'Chercher par nom ou référence'),
            onChanged: (v) => setState(() => _recherche = v)),
          actionsNatives([
            if (_cible == 'lot' && !_selection) TextButton(
              onPressed: visibles.isEmpty ? null : () => setState(() => _refs.addAll(visibles.map((p) => val(p['ref'])))),
              child: const Text('Tout sélectionner')),
            FilterChip(label: Text('Sélection (${_refs.length})'), selected: _selection,
              onSelected: (v) => setState(() => _selection = v)),
            TextButton(onPressed: _refs.isEmpty ? null : () => setState(_refs.clear), child: const Text('Vider')),
          ]),
          SizedBox(height: 290, child: ListView.builder(
            key: ValueKey(_selection), primary: false, itemCount: visibles.length, itemBuilder: (_, i) {
              final p = visibles[i], ref = val(p['ref']);
              return CheckboxListTile(
                value: _refs.contains(ref), title: Text(val(p['nom'])),
                subtitle: Text('$ref · ${montant(p['ttc'])}'),
                onChanged: (on) => setState(() {
                  if (on == true) {
                    if (_cible == 'un') _refs.clear();
                    _refs.add(ref);
                  } else {
                    _refs.remove(ref);
                  }
                }),
              );
            },
          )),
        ],
        actionsNatives([
          ChoiceChip(label: const Text('Pourcentage'), selected: _mode == 'pct', onSelected: (_) => setState(() => _mode = 'pct')),
          ChoiceChip(label: const Text('Prix fixe TTC'), selected: _mode == 'fixe', onSelected: (_) => setState(() => _mode = 'fixe')),
        ]),
        champ(_mode == 'fixe' ? 'Prix par article (€ TTC)' : 'Réduction (%)', _valeur,
          type: const TextInputType.numberWithOptions(decimal: true)),
        actionsNatives([
          OutlinedButton(onPressed: () => _choisirDate(true), child: Text('Début : ${_debut == null ? 'Choisir' : _iso(_debut).replaceFirst('T', ' ')}')),
          OutlinedButton(onPressed: () => _choisirDate(false), child: Text('Fin : ${_fin == null ? 'Choisir' : _iso(_fin).replaceFirst('T', ' ')}')),
        ]),
        const SizedBox(height: 14),
        FilledButton(onPressed: _sauvegarde ? null : _sauver, child: const Text('Enregistrer la promo')),
      ]),
    );
  }
}
