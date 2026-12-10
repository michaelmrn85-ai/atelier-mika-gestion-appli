import 'package:flutter/material.dart';
import 'api.dart';
import 'devis_v2.dart';
import 'modules_natifs.dart';
import 'theme.dart';
import 'viewer.dart';

class ComptabiliteNative extends StatefulWidget {
  const ComptabiliteNative({super.key});
  @override
  State<ComptabiliteNative> createState() => _ComptabiliteNativeState();
}
class _ComptabiliteNativeState extends State<ComptabiliteNative> {
  String _type = 'facture', _filtre = 'tous', _recherche = '';

  Future<List<Map<String, dynamic>>> _charger() async {
    final donnees = await Future.wait([
      donneesNatives('/api/documents-v2'),
      donneesNatives('/caisse/api/facture-auto-liste'),
      donneesNatives('/caisse/api/devis-manuel'),
    ]);
    final v2 = fichesJson(ficheJson(donnees[0])['documents']);
    final v2Refs = v2.map((x) => val(x['ref'])).toSet();
    final avoirs = v2.where((x) => x['type'] == 'avoir').map((x) => x['origineId']).toSet();
    final resultat = [
      for (final d in v2)
        {...d, 'v2': true, 'annulee': avoirs.contains(d['id']), 'pdf': '/api/documents-v2/${idUrl(d['id'])}/pdf'},
      for (final f in fichesJson(ficheJson(donnees[1])['factures']).where((f) => !v2Refs.contains(val(f['ref']))))
        {
          ...f, 'type': f['avoir'] == true ? 'avoir' : 'facture', 'id': f['cle'],
          'totaux': {'ttc': f['ttc'], 'paye': f['paye'], 'reste': f['reste']},
          'statut': f['payee'] == true ? 'confirmee' : 'brouillon',
          'pdf': val(f['pdfUrl']).isNotEmpty ? f['pdfUrl'] : '/caisse/api/facture-auto/${idUrl(f['cle'])}/pdf',
        },
      for (final d in fichesJson(ficheJson(donnees[2])['devis']).where((d) => !v2Refs.contains(val(d['ref']))))
        {...d, 'type': 'devis', 'pdf': '/caisse/api/devis-manuel/${idUrl(d['id'])}/pdf'},
    ];
    return resultat..sort((a, b) => val(b['date'] ?? b['creeLe']).compareTo(val(a['date'] ?? a['creeLe'])));
  }

  String _client(Map d) => d['client'] is Map ? val(ficheJson(d['client'])['nom']) : val(d['client']);
  String _statut(Map d) => d['annulee'] == true ? 'Annulée' : switch (d['statut']) {
    'confirmee' => 'Payée', 'brouillon' => 'Brouillon', 'a_valider' || 'attente' => 'En attente',
    'valide' => 'Accepté', 'refuse' => 'Refusé', _ => val(d['statut']),
  };
  num _nombre(dynamic n) => num.tryParse(val(n).replaceAll(',', '.')) ?? 0;

  Future<Map<String, dynamic>?> _montant(BuildContext context, Map d, {required bool avoir}) async {
    final t = ficheJson(d['totaux']);
    final montantMax = avoir ? _nombre(t['ttc']).abs() - _nombre(d['avoirTtc']) : _nombre(t['reste'] ?? t['ttc']);
    final champMontant = TextEditingController(text: montantMax.toStringAsFixed(2).replaceAll('.', ','));
    final moyens = avoir
      ? {'origine': 'Encaissement d’origine', 'credit': 'Cagnotte', 'carte': 'Carte', 'especes': 'Espèces', 'virement': 'Virement'}
      : {'cb': 'Carte bancaire', 'especes': 'Espèces', 'cheque': 'Chèque', 'virement': 'Virement'};
    var moyen = avoir ? 'origine' : 'cb';
    var partiel = false;
    String? erreur;
    try {
      return await showDialog<Map<String, dynamic>>(context: context, builder: (ctx) => StatefulBuilder(
        builder: (_, interne) => AlertDialog(
          title: Text(avoir ? 'Créer un avoir' : 'Encaisser ${d['ref']}'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!avoir) SwitchListTile(title: const Text('Acompte'), value: partiel, onChanged: (v) => interne(() => partiel = v)),
            if (avoir || partiel) TextField(
              controller: champMontant, enabled: !avoir || d['v2'] != true,
              decoration: const InputDecoration(labelText: 'Montant TTC', suffixText: '€'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ) else Text('Solde à encaisser : ${euros(montantMax)}'),
            DropdownButtonFormField<String>(
              initialValue: moyen,
              decoration: InputDecoration(labelText: avoir ? 'Sortie de l’avoir' : 'Moyen de paiement'),
              items: [for (final e in moyens.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => interne(() => moyen = v ?? moyen),
            ),
            if (erreur != null) Text(erreur!, style: const TextStyle(color: Colors.red)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(onPressed: () {
              final demande = avoir || partiel ? _nombre(champMontant.text) : montantMax;
              if (demande <= 0 || demande > montantMax + .0001) {
                interne(() => erreur = 'Indique un montant entre 0 et ${euros(montantMax)}.');
                return;
              }
              Navigator.pop(ctx, {'moyen': moyen, 'montant': demande, 'partiel': partiel, 'total': (demande - montantMax).abs() < .005});
            }, child: const Text('Confirmer')),
          ],
        ),
      ));
    } finally { champMontant.dispose(); }
  }

  Future<void> _operation(BuildContext ctx, Map d, bool avoir, ActionGestion agir, Future<void> Function() recharger) async {
    final choix = await _montant(ctx, d, avoir: avoir);
    if (choix == null || !ctx.mounted) return;
    final id = idUrl(d['id']), moyen = val(choix['moyen']), v2 = d['v2'] == true;
    final route = v2 ? '/api/documents-v2/$id' : '/caisse/api/facture-auto/$id';
    final action = avoir ? 'avoir' : (v2 || choix['partiel'] != true ? 'encaisser' : 'acompte');
    final corps = avoir
        ? (v2 ? {'sortie': moyen == 'credit' ? 'cagnotte' : moyen, 'motif': ''}
            : {'mode': moyen, 'montant': choix['montant'], 'total': choix['total'], 'motif': ''})
        : {'moyen': v2 && moyen == 'cb' ? 'carte' : moyen,
            if (choix['partiel'] == true) 'montant': choix['montant']};
    if (avoir && moyen == 'credit' && !await confirmerAction(ctx, 'Créer l’avoir et créditer la cagnotte ?',
        'L’avoir de ${montant(choix['montant'])} sera inscrit dans la comptabilité.')) return;
    final r = await agir(() => Api.post('$route/$action', corps));
    if (r == null || !ctx.mounted) return;
    if (avoir && moyen == 'credit') {
      final retour = ficheJson(r.json), document = ficheJson(retour['document']);
      final client = v2 ? ficheJson(document['client'])['numero'] : retour['clientId'];
      final ref = v2 ? document['ref'] : retour['ref'];
      final solde = val(client).isEmpty ? null : await agir(() => Api.post(
        v2 ? '/api/clients-v2/admin/${idUrl(client)}/credit' : '/caisse/api/clients/${idUrl(client)}/credit',
        {'montant': choix['montant'], if (v2) ...{'mode': 'ajouter', 'motif': 'Avoir $ref'} else 'ref': ref},
      ));
      if (solde == null && ctx.mounted) message(ctx, 'Avoir créé. Le crédit de la cagnotte reste à vérifier.');
    }
    await recharger();
  }

  @override
  Widget build(BuildContext context) => ModuleNatif(
    'Comptabilité', _charger, (ctx, documents, recharger, agir) {
      final visibles = documents.where((d) {
        final type = d['type'];
        if (_type == 'devis' ? type != 'devis' : type != 'facture' && type != 'avoir') return false;
        if (_filtre == 'avoir' && type != 'avoir') return false;
        if (_filtre == 'reste' && (type != 'facture' || d['annulee'] == true || d['statut'] == 'confirmee')) return false;
        return '${d['ref']} ${_client(d)}'.toLowerCase().contains(_recherche);
      });
      return [
        actionsNatives([
          for (final (code, texte) in [('facture', 'Factures et avoirs'), ('devis', 'Devis')])
            ChoiceChip(label: Text(texte), selected: _type == code, onSelected: (_) => setState(() { _type = code; _filtre = 'tous'; })),
          OutlinedButton(onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const DevisV2())), child: const Text('Devis et encaissement')),
          TextButton(onPressed: () async {
            if (!await confirmerAction(ctx, 'Créer une copie de la comptabilité ?', 'Le serveur sauvegardera les données comptables.')) return;
            final r = await agir(() => Api.post('/caisse/api/compta-archive', {}));
            if (r != null && ctx.mounted) message(ctx, 'Copie créée.');
          }, child: const Text('Créer une sauvegarde')),
        ]),
        TextField(decoration: const InputDecoration(labelText: 'Chercher par référence ou client'),
          onChanged: (v) => setState(() => _recherche = v.trim().toLowerCase())),
        if (_type == 'facture') actionsNatives([
          for (final (k, t) in [('tous', 'Tous'), ('reste', 'À encaisser'), ('avoir', 'Avoirs')])
            FilterChip(label: Text(t), selected: _filtre == k, onSelected: (_) => setState(() => _filtre = k)),
        ]),
        if (visibles.isEmpty) bloc('Documents', [const Text('Aucun document dans cette liste.')]),
        for (final d in visibles) bloc('${d['ref'] ?? 'Document'} · ${_client(d)}', [
          Text('${d['date'] ?? d['creeLe'] ?? ''} · ${_statut(d)}'),
          ligneInfo('Total TTC', montant(ficheJson(d['totaux'])['ttc'])),
          if (d['type'] == 'facture') ligneInfo('Reste à payer', montant(ficheJson(d['totaux'])['reste'])),
          actionsNatives([
            OutlinedButton(onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) =>
              Visionneuse(chemin: val(d['pdf']), nom: '${d['ref']}.pdf', type: 'application/pdf'))), child: const Text('Ouvrir le PDF')),
            if (d['type'] == 'facture' && d['annulee'] != true) ...[
              if (d['statut'] != 'confirmee') OutlinedButton(onPressed: () => _operation(ctx, d, false, agir, recharger), child: const Text('Encaisser')),
              TextButton(onPressed: () => _operation(ctx, d, true, agir, recharger), child: const Text('Créer un avoir')),
            ],
            if (d['type'] == 'devis' && d['v2'] != true && ['brouillon', 'attente'].contains(d['statut']))
              TextButton(onPressed: () async {
                if (!await confirmerAction(ctx, 'Envoyer le devis ?', 'Le client recevra le devis.')) return;
                if (await agir(() => Api.post('/caisse/api/devis-manuel/${idUrl(d['id'])}/envoyer', {})) != null) await recharger();
              }, child: Text(d['statut'] == 'attente' ? 'Renvoyer le devis' : 'Envoyer le devis')),
          ]),
        ]),
      ];
    },
  );
}
