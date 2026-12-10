import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'theme.dart';
import 'alerte.dart';

Map<String, dynamic> ficheJson(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : {};
List<Map<String, dynamic>> fichesJson(dynamic v) =>
    v is List ? v.whereType<Map>().map(ficheJson).toList() : [];
String val(dynamic v) => v?.toString() ?? '';
String idUrl(dynamic v) => Uri.encodeComponent(val(v));
String montant(dynamic v) => euros(num.tryParse(val(v)) ?? 0);

Future<dynamic> donneesNatives(String route) async {
  final r = await Api.get(route);
  if (!r.ok) throw Exception(r.erreur);
  return r.json;
}

Future<bool> confirmerAction(BuildContext context, String titre, String texte) async {
  return await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(title: Text(titre), content: Text(texte), actions: [
      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirmer')),
    ]),
  ) ?? false;
}

typedef ActionGestion = Future<Rep?> Function(Future<Rep> Function());

class ModuleNatif<T> extends StatefulWidget {
  final String nom;
  final Future<T> Function() charger;
  final List<Widget> Function(BuildContext, T, Future<void> Function(), ActionGestion) contenu;
  const ModuleNatif(this.nom, this.charger, this.contenu, {super.key});
  @override
  State<ModuleNatif<T>> createState() => _ModuleNatifState<T>();
}

class _ModuleNatifState<T> extends State<ModuleNatif<T>> {
  late Future<T> _donnees = widget.charger();
  bool _action = false;
  Future<void> _recharger() async {
    if (!mounted) return;
    final requete = widget.charger();
    setState(() => _donnees = requete);
    try { await requete; } catch (_) {}
  }

  Future<Rep?> _agir(Future<Rep> Function() operation) async {
    if (_action) return null;
    setState(() => _action = true);
    try {
      final resultat = await operation();
      if (!mounted) return null;
      if (!resultat.ok) {
        message(context, resultat.erreur);
        return null;
      }
      return resultat;
    } finally {
      if (mounted) setState(() => _action = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: BarreHaut(widget.nom, actions: const [ClocheGestion(couleur: Colors.white)]),
    backgroundColor: kFond,
    body: FutureBuilder<T>(future: _donnees, builder: (context, resultat) {
      if (resultat.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (resultat.hasError) {
        return Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            Text(resultat.error.toString().replaceFirst('Exception: ', ''), textAlign: TextAlign.center),
            TextButton(onPressed: _recharger, child: const Text('Réessayer')),
          ],
        )));
      }
      return RefreshIndicator(onRefresh: _recharger, child: ListView(
        physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16),
        children: [
          if (_action) const LinearProgressIndicator(),
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.contenu(context, resultat.data as T, _recharger, _agir)),
          )),
        ],
      ));
    }),
  );
}

Widget bloc(String nom, List<Widget> enfants) => Card(
  color: Colors.white,
  child: Padding(padding: const EdgeInsets.all(16), child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(nom, style: titre(17)), const SizedBox(height: 8), ...enfants,
    ],
  )),
);
Widget ligneInfo(String label, dynamic valeur) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(child: Text(label, style: texte(13, c: kG))), const SizedBox(width: 8),
    Expanded(child: SelectableText(val(valeur).isEmpty ? '—' : val(valeur), textAlign: TextAlign.end)),
  ]),
);
Widget actionsNatives(List<Widget> enfants) => Wrap(spacing: 8, runSpacing: 8, children: enfants);

class PaiementsNatifs extends StatelessWidget {
  const PaiementsNatifs({super.key});
  @override
  Widget build(BuildContext context) => ModuleNatif<Map<String, dynamic>>(
    'Paiements en ligne', () async => ficheJson(await donneesNatives('/caisse/api/monetico/liste')),
    (ctx, d, recharger, agir) {
      Future<void> paiement(String action, Map x) async {
        final supprimer = action == 'supprimer';
        if (!await confirmerAction(ctx, supprimer ? 'Supprimer la commande ?' : 'Confirmer l’encaissement ?',
            supprimer ? 'La commande ${x['numero']} sera définitivement supprimée.'
              : 'Vérifie dans Monetico le montant ${montant(x['montant'])} et la référence ${x['ref']} avant de valider.')) return;
        if (await agir(() => Api.post('/caisse/api/monetico/$action', {
          'id': x['id'], if (!supprimer) 'ref': x['ref'],
        })) != null) await recharger();
      }
      return [
        if (d['actif'] != true) const Text('Monetico est indisponible sur le serveur.'),
        if (fichesJson(d['attente']).isEmpty) bloc('Paiements', [const Text('Aucun paiement en attente ou en échec.')]),
        for (final x in fichesJson(d['attente']))
          bloc('Commande ${x['numero']} · ${montant(x['montant'])}', [
            Text([x['client'], x['etat'], x['cree'], if (x['acompte'] == true) 'Acompte'].map(val).where((v) => v.isNotEmpty).join(' · ')),
            actionsNatives([
              OutlinedButton(onPressed: () => paiement('valider', x), child: const Text('Valider le paiement')),
              TextButton(onPressed: () => paiement('supprimer', x), child: const Text('Supprimer')),
            ]),
          ]),
        for (final x in fichesJson(d['solde']))
          bloc('${x['numero']} · ${x['client'] ?? 'Client'}', [
            ligneInfo('Acompte payé', montant(x['acompte'])), ligneInfo('Reste', montant(x['reste'])),
            if (x['soldePaye'] == true) const Pastille('Solde payé')
            else if (val(x['lien']).isNotEmpty) ...[
              SelectableText(val(x['lien'])),
              TextButton(onPressed: () async {
                await Clipboard.setData(ClipboardData(text: val(x['lien'])));
                if (ctx.mounted) message(ctx, 'Lien copié.');
              }, child: const Text('Copier le lien')),
            ] else FilledButton(onPressed: () async {
              if (await agir(() => Api.post('/caisse/api/monetico/solde/creer', {'id': x['id']})) != null) await recharger();
            }, child: const Text('Créer le lien du solde')),
          ]),
      ];
    },
  );
}

class ServeurNatif extends StatelessWidget {
  const ServeurNatif({super.key});
  @override
  Widget build(BuildContext context) => ModuleNatif<Map<String, dynamic>>(
    'Serveur', () async {
      final chrono = Stopwatch()..start();
      final ping = await Api.get('/api/serveur/ping');
      final latence = chrono.elapsedMilliseconds;
      final data = ficheJson(await donneesNatives('/api/serveur/etat'));
      return {...data, 'latence': ping.ok ? '$latence ms' : 'Indisponible'};
    },
    (ctx, e, recharger, agir) {
      final d = ficheJson(e['donnees']), mem = ficheJson(e['memoire']), disque = ficheJson(e['disque']);
      String espace(dynamic octets) => octets is num ? '${(octets / 1048576).round()} Mo' : '—';
      return [
        bloc('État', [
          const Pastille('En ligne'), ligneInfo('Temps de réponse', e['latence']), ligneInfo('Hébergeur', e['hebergeur']),
          ligneInfo('Version déployée', e['commit']), ligneInfo('Branche', e['branche']), ligneInfo('Démarré le', e['demarreLe']),
        ]),
        bloc('Ressources', [
          ligneInfo('Mémoire utilisée', '${mem['rssMo'] ?? '—'} Mo'), ligneInfo('Disque disponible', espace(disque['libre'])),
          ligneInfo('Disque total', espace(disque['total'])), ligneInfo('Node', e['versionNode']),
          ligneInfo('Mondial Relay', ficheJson(e['integrations'])['mondialRelay'] == true ? 'Configuré' : 'Indisponible'),
        ]),
        bloc('Données', [
          ligneInfo('Commandes', d['commandes']), ligneInfo('Comptes', d['comptes']),
          ligneInfo('Produits et clients', '${d['produitsV2'] ?? '—'} / ${d['clientsV2'] ?? '—'}'),
          ligneInfo('Vitrine publiée', e['vitrinePublieeLe']),
        ]),
        bloc('Erreurs récentes (${e['nbErreurs'] ?? 0})', [
          for (final x in fichesJson(e['erreurs'])) Padding(padding: const EdgeInsets.symmetric(vertical: 6),
            child: SelectableText('${x['t'] ?? ''} · ${x['niveau'] ?? ''}\n${x['texte'] ?? x['message'] ?? ''}')),
          if (fichesJson(e['erreurs']).isNotEmpty) TextButton(onPressed: () async {
            if (!await confirmerAction(ctx, 'Vider le journal ?', 'L’historique des erreurs récentes sera effacé.')) return;
            if (await agir(() => Api.post('/api/serveur/erreurs/vider', {})) != null) await recharger();
          }, child: const Text('Vider les erreurs')),
        ]),
      ];
    },
  );
}

class FormulairesNatifs extends StatefulWidget {
  const FormulairesNatifs({super.key});
  @override
  State<FormulairesNatifs> createState() => _FormulairesNatifsState();
}
class _FormulairesNatifsState extends State<FormulairesNatifs> {
  String _filtre = 'nouveau';
  static const _etats = {'nouveau': 'Nouveau', 'encours': 'En cours', 'traite': 'Traité', 'tous': 'Tous'};

  @override
  Widget build(BuildContext context) => ModuleNatif<List<Map<String, dynamic>>>(
    'Formulaires', () async => fichesJson(await donneesNatives('/api/messages'))
      ..sort((a, b) => val(b['date']).compareTo(val(a['date']))),
    (ctx, messages, recharger, agir) {
      final visibles = messages.where((m) => _filtre == 'tous' || m['statut'] == _filtre);
      return [
        actionsNatives([for (final e in _etats.entries) ChoiceChip(
          label: Text(e.value), selected: _filtre == e.key, onSelected: (_) => setState(() => _filtre = e.key),
        )]),
        if (visibles.isEmpty) bloc('Demandes', [const Text('Aucune demande dans cette liste.')]),
        for (final m in visibles) Card(color: Colors.white, child: ExpansionTile(
          key: ValueKey(m['id']),
          title: Text(val(m['nom']).isEmpty ? 'Sans nom' : val(m['nom']), style: titre(16)),
          subtitle: Text('${m['sujetLibelle'] ?? m['sujet'] ?? ''} · ${m['date'] ?? ''}'),
          childrenPadding: const EdgeInsets.all(16), expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(val(m['message'])),
            if (val(m['email']).isNotEmpty) ligneInfo('E-mail', m['email']),
            if (val(m['telephone']).isNotEmpty) ligneInfo('Téléphone', m['telephone']),
            actionsNatives([
              OutlinedButton(onPressed: () async {
                final r = await agir(() => Api.post('/api/messages/${idUrl(m['id'])}/brouillon', {}));
                if (r != null && ctx.mounted) Navigator.of(ctx).push(MaterialPageRoute(builder: (_) =>
                  _BrouillonFormulaire(m, val(ficheJson(r.json)['text']))));
              }, child: const Text('Préparer une réponse')),
              for (final e in _etats.entries.where((e) => e.key != 'tous' && e.key != m['statut']))
                TextButton(onPressed: () async {
                  if (await agir(() => Api.post('/api/messages/${idUrl(m['id'])}/statut', {'statut': e.key})) != null) await recharger();
                }, child: Text(e.value)),
              TextButton(onPressed: () async {
                if (!await confirmerAction(ctx, 'Supprimer ce message ?', 'Cette suppression est définitive.')) return;
                if (await agir(() => Api.supprimer('/api/messages/${idUrl(m['id'])}')) != null) await recharger();
              }, child: const Text('Supprimer')),
            ]),
          ],
        )),
      ];
    },
  );
}

class _BrouillonFormulaire extends StatefulWidget {
  final Map demande;
  final String texte;
  const _BrouillonFormulaire(this.demande, this.texte);
  @override
  State<_BrouillonFormulaire> createState() => _BrouillonFormulaireState();
}
class _BrouillonFormulaireState extends State<_BrouillonFormulaire> {
  late final _courrier = TextEditingController(text: widget.texte);
  @override
  void dispose() { _courrier.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const BarreHaut('Réponse au formulaire', retour: true),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      champ('Brouillon', _courrier, lignes: 8),
      actionsNatives([
        OutlinedButton(onPressed: () async {
          await Clipboard.setData(ClipboardData(text: _courrier.text));
          if (context.mounted) message(context, 'Brouillon copié.');
        }, child: const Text('Copier')),
        if (val(widget.demande['email']).isNotEmpty) FilledButton(onPressed: () async {
          final sujet = Uri.encodeComponent('Atelier Mika — ${widget.demande['sujetLibelle'] ?? 'Votre demande'}');
          final corps = Uri.encodeComponent(_courrier.text);
          final lien = Uri(scheme: 'mailto', path: val(widget.demande['email']), query: 'subject=$sujet&body=$corps');
          if (!await launchUrl(lien) && context.mounted) message(context, 'Aucune messagerie disponible.');
        }, child: const Text('Ouvrir la messagerie')),
      ]),
    ]),
  );
}
