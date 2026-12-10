import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'theme.dart';
import 'alerte.dart';

import 'api.dart';
import 'viewer.dart';

class ClientsV2 extends StatefulWidget {
  const ClientsV2({super.key});
  @override
  State<ClientsV2> createState() => _ClientsV2State();
}

class _ClientsV2State extends State<ClientsV2> {
  String filtre = 'tous', q = '';
  String? erreur;
  List<Map> clients = [];
  Map? sel;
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
    final r = await Api.get('/api/clients-v2/admin');
    if (!mounted) return;
    setState(() {
      charge = false;
      final liste = r.json is Map ? r.json['clients'] : null;
      if (!r.ok || liste is! List) {
        erreur = r.ok ? 'Réponse de la liste des clients invalide.' : r.erreur;
        return;
      }
      final numero = sel?['numero'];
      clients = liste.whereType<Map>().toList();
      sel = clients.where((c) => c['numero'] == numero).firstOrNull;
    });
  }

  Future<void> _creer() async {
    final cree = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const _NouveauClient()));
    if (cree == true && mounted) await _charger();
  }

  Widget _etatListe(List<Map> liste) {
    if (charge) return const Center(child: CircularProgressIndicator());
    if (erreur case final texteErreur?) {
      return Column(children: [
        Text(texteErreur, textAlign: TextAlign.center, style: texte(14)),
        TextButton(onPressed: _charger, child: const Text('Réessayer')),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Center(
          child: Text(
        liste.isEmpty ? 'Aucun client pour cette recherche.' : '',
        textAlign: TextAlign.center,
        style: texte(14, c: kG),
      )),
    );
  }

  Widget _onglet(String t, String k) {
    final on = filtre == k;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => filtre = k),
        child: Container(
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: on ? kN : Colors.transparent,
                borderRadius: BorderRadius.circular(10)),
            child: Text(t,
                style: texte(13,
                    c: on ? Colors.white : kG,
                    w: on ? FontWeight.w800 : FontWeight.w600))),
      ),
    );
  }

  String _ini(String n) {
    final m =
        n.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (m.isEmpty) return '?';
    return (m.first.length > 1 && m.length == 1
            ? m.first.substring(0, 2)
            : m.length == 1
                ? m.first
                : m.first[0] + m[1][0])
        .toUpperCase();
  }

  Widget _ligne(Map c) => GestureDetector(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => _FicheClient(c))),
      child: _carteLigne(c));

  Widget _carteLigne(Map c) {
    final nom = '${c['nom'] ?? ''}', type = '${c['type'] ?? ''}';
    final lib = type == 'pro'
        ? 'Pro'
        : type == 'association'
            ? 'Association'
            : type == 'administration'
                ? 'Administration'
                : 'Particulier';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5),
          borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFF1FAEA),
                border: Border.all(color: kN, width: 1.5)),
            child: Text(_ini(nom), style: titre(18))),
        const SizedBox(width: 11),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(nom,
              style: titre(14.5), maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('${c['numero'] ?? ''} · $lib', style: texte(12.5, c: kG))
        ])),
        if (c['reglement'] == 'differe')
          Container(
              constraints: const BoxConstraints(minHeight: 22),
              padding: const EdgeInsets.symmetric(horizontal: 9),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: const Color(0xFFF1FAEA),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: kV)),
              child: Text('Différé',
                  style: texte(11.5, c: kN, w: FontWeight.w700))),
      ]),
    );
  }

  /// Version tablette (maquette T04) : liste à gauche, fiche du client choisi à droite
  Widget _tablette(List<Map> l) => Scaffold(
        backgroundColor: kFond,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Clients V2', style: titre(25)),
                              Text(
                                  'Liste unique atelier et Web · fiche, fidélité et crédit',
                                  style: texte(13, c: kG)),
                            ]),
                        Stack(clipBehavior: Clip.none, children: [
                          const ClocheGestion(),
                          Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                      color: kV,
                                      shape: BoxShape.circle,
                                      border:
                                          Border.all(color: kFond, width: 2)))),
                        ]),
                      ]),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: 300,
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 44),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14),
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        border: Border.all(
                                            color: const Color(0xFFCFD6C8),
                                            width: 1.5),
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                    child: Row(children: [
                                      Expanded(
                                          child: TextField(
                                              onChanged: (v) =>
                                                  setState(() => q = v),
                                              style: texte(14),
                                              decoration: InputDecoration(
                                                  border: InputBorder.none,
                                                  isDense: true,
                                                  hintText:
                                                      'Nom, e-mail, numéro CLI',
                                                  hintStyle:
                                                      texte(14, c: kG)))),
                                      const Icon(Icons.search,
                                          color: kG, size: 18),
                                    ]),
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                        color: const Color(0xFFE9EDE5),
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                    child: Row(children: [
                                      _onglet('Tous', 'tous'),
                                      const SizedBox(width: 2),
                                      _onglet('Part.', 'particulier'),
                                      const SizedBox(width: 2),
                                      _onglet('Pros', 'pro'),
                                      const SizedBox(width: 2),
                                      _onglet('Différé', 'differe')
                                    ]),
                                  ),
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: ListView(
                                        padding: EdgeInsets.zero,
                                        children: [
                                          for (final c in l)
                                            GestureDetector(
                                                onTap: () =>
                                                    setState(() => sel = c),
                                                child: _carteLigne(c)),
                                          if (l.isEmpty || erreur != null)
                                            _etatListe(l),
                                        ]),
                                  ),
                                  GestureDetector(
                                    onTap: _creer,
                                    child: Container(
                                        height: 46,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                            color: kV,
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                        child: Text('+ Créer un client',
                                            style:
                                                texte(14, w: FontWeight.w800))),
                                  ),
                                ]),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: sel == null
                                ? Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                        color: Colors.white,
                                        border: Border.all(
                                            color: const Color(0xFFDFE4DB),
                                            width: 1.5),
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                    child: Text(
                                        'Choisis un client dans la liste.',
                                        style: texte(13.5,
                                            c: kG, w: FontWeight.w600)))
                                : _FicheClient(sel!,
                                    integre: true,
                                    key: ValueKey('${sel!['numero']}')),
                          ),
                        ]),
                  ),
                ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final k = q.trim().toLowerCase();
    final l = clients.where((c) {
      if (filtre == 'particulier' && c['type'] != 'particulier') return false;
      if (filtre == 'pro' && c['type'] == 'particulier') return false;
      if (filtre == 'differe' && c['reglement'] != 'differe') return false;
      return k.isEmpty ||
          '${c['nom']} ${c['email']} ${c['numero']}'.toLowerCase().contains(k);
    }).toList();
    if (MediaQuery.of(context).size.width >= 700) return _tablette(l);
    return Scaffold(
      backgroundColor: kFond,
      appBar:
          BarreHaut('Clients', sous: 'Liste unique atelier et Web', actions: [
        Stack(clipBehavior: Clip.none, children: [
          const ClocheGestion(couleur: Colors.white),
          Positioned(
              right: -1,
              top: -1,
              child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                      color: kV,
                      shape: BoxShape.circle,
                      border: Border.all(color: kN, width: 2)))),
        ]),
      ]),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(14), children: [
            Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                  color: Colors.white,
                  border:
                      Border.all(color: const Color(0xFFCFD6C8), width: 1.5),
                  borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(
                    child: TextField(
                        onChanged: (v) => setState(() => q = v),
                        style: texte(14),
                        decoration: InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            hintText: 'Nom, e-mail, numéro CLI',
                            hintStyle: texte(14, c: kG)))),
                const Icon(Icons.search, color: kG, size: 18),
              ]),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                  color: const Color(0xFFE9EDE5),
                  borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                _onglet('Tous', 'tous'),
                const SizedBox(width: 2),
                _onglet('Particuliers', 'particulier'),
                const SizedBox(width: 2),
                _onglet('Pros', 'pro'),
                const SizedBox(width: 2),
                _onglet('Différé', 'differe')
              ]),
            ),
            const SizedBox(height: 12),
            for (final c in l) _ligne(c),
            if (l.isEmpty || erreur != null) _etatListe(l),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
          child: GestureDetector(
            onTap: _creer,
            child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: kV, borderRadius: BorderRadius.circular(14)),
                child: Text('+ Créer un client', style: titre(15))),
          ),
        ),
      ]),
    );
  }
}

class _NouveauClient extends StatefulWidget {
  const _NouveauClient();

  @override
  State<_NouveauClient> createState() => _NouveauClientState();
}

class _NouveauClientState extends State<_NouveauClient> {
  String type = 'particulier', reglement = 'commande';
  final champs = {
    for (final k in [
      'nom',
      'prenom',
      'email',
      'telephone',
      'siret',
      'tva',
      'adresse',
      'cp',
      'ville'
    ])
      k: TextEditingController(),
  };
  String? erreur;
  bool envoi = false;

  @override
  void dispose() {
    for (final c in champs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enregistrer() async {
    setState(() {
      envoi = true;
      erreur = null;
    });
    final r = await Api.post('/api/clients-v2/admin', {
      'type': type,
      'reglement': type == 'particulier' ? 'commande' : reglement,
      for (final e in champs.entries)
        if (type != 'particulier' || !const ['siret', 'tva'].contains(e.key))
          e.key: e.value.text.trim(),
    });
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

  Widget _champ(String cle, String nom, {TextInputType? clavier}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: champs[cle],
          enabled: !envoi,
          keyboardType: clavier,
          decoration: InputDecoration(
              labelText: nom, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !envoi,
        child: Scaffold(
          backgroundColor: kFond,
          appBar: const BarreHaut('Nouveau client', retour: true),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Wrap(spacing: 8, children: [
              for (final (valeur, nom) in const [
                ('particulier', 'Particulier'),
                ('pro', 'Professionnel'),
                ('association', 'Association'),
                ('administration', 'Administration'),
              ])
                ChoiceChip(
                    label: Text(nom),
                    selected: type == valeur,
                    onSelected:
                        envoi ? null : (_) => setState(() => type = valeur)),
            ]),
            const SizedBox(height: 12),
            if (type != 'particulier')
              _champ('siret',
                  type == 'association' ? 'SIRET (facultatif)' : 'SIRET',
                  clavier: TextInputType.number),
            _champ('nom', type == 'particulier' ? 'Nom' : 'Raison sociale'),
            if (type == 'particulier') _champ('prenom', 'Prénom'),
            _champ('email', 'Adresse e-mail',
                clavier: TextInputType.emailAddress),
            _champ('telephone', 'Téléphone', clavier: TextInputType.phone),
            _champ('adresse', 'Adresse', clavier: TextInputType.streetAddress),
            _champ('cp', 'Code postal', clavier: TextInputType.number),
            _champ('ville', 'Ville'),
            if (type != 'particulier') ...[
              _champ('tva', 'Numéro de TVA'),
              SwitchListTile(
                title: const Text('Compte différé'),
                value: reglement == 'differe',
                onChanged: envoi
                    ? null
                    : (v) =>
                        setState(() => reglement = v ? 'differe' : 'commande'),
              ),
            ],
            if (erreur != null)
              Text(erreur!, style: texte(14, c: const Color(0xFFB3261E))),
            FilledButton(
                onPressed: envoi ? null : _enregistrer,
                child: Text(envoi ? 'Enregistrement…' : 'Créer le client')),
          ]),
        ),
      );
}

class _FicheClient extends StatefulWidget {
  final Map c;
  final bool integre;
  const _FicheClient(this.c, {super.key, this.integre = false});

  @override
  State<_FicheClient> createState() => _FicheState();
}

class _FicheState extends State<_FicheClient> {
  Map? historique;
  String? erreur;
  String onglet = 'devis';
  bool charge = true;
  String get _base =>
      '/api/clients-v2/admin/${Uri.encodeComponent('${widget.c['numero']}')}';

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
    final r = await Api.get('$_base/historique');
    if (!mounted) return;
    setState(() {
      charge = false;
      if (r.ok && r.json is Map) {
        historique = r.json;
      } else {
        erreur = r.erreur;
      }
    });
  }

  Future<void> _credit(String mode) async {
    final valeurs = await showDialog<(String, String)>(
      context: context,
      builder: (context) => const _SaisieCredit(),
    );
    if (!mounted || valeurs == null) return;
    setState(() => charge = true);
    final r = await Api.post('$_base/credit', {
      'mode': mode,
      'montant': valeurs.$1,
      'motif': valeurs.$2,
    });
    if (!mounted) return;
    if (r.ok) {
      await _charger();
    } else {
      setState(() {
        charge = false;
        erreur = r.erreur;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c, h = historique;
    final liste = h?[onglet];
    final lignes = liste is List ? liste.whereType<Map>() : const <Map>[];
    final fidelite = h?['fidelite'];
    final ca = h?['ca'];
    final totaux = ca is Map ? ca['total'] : null;
    final adresse = [c['adresse'], c['cp'], c['ville']]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(' ');
    return Scaffold(
      backgroundColor: kFond,
      appBar: widget.integre
          ? null
          : BarreHaut('${c['nom'] ?? 'Client'}',
              sous: '${c['numero'] ?? ''}', retour: true),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: [
              Text(
                  [c['prenom'], c['nom']]
                      .whereType<String>()
                      .where((s) => s.isNotEmpty)
                      .join(' '),
                  style: titre(19)),
              Text('${c['numero']} · ${c['type']}', style: texte(13, c: kG)),
              if (adresse.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(adresse)),
              Wrap(children: [
                if ((c['telephone'] ?? '').toString().isNotEmpty)
                  TextButton.icon(
                      onPressed: () => launchUrl(
                          Uri(scheme: 'tel', path: '${c['telephone']}')),
                      icon: const Icon(Icons.call_outlined),
                      label: const Text('Appeler')),
                if ((c['email'] ?? '').toString().isNotEmpty)
                  TextButton.icon(
                      onPressed: () => launchUrl(
                          Uri(scheme: 'mailto', path: '${c['email']}')),
                      icon: const Icon(Icons.mail_outline),
                      label: const Text('Écrire')),
              ]),
              if (charge) const LinearProgressIndicator(),
              if (erreur != null) ...[
                Text(erreur!, style: texte(14, c: const Color(0xFFB3261E))),
                TextButton(
                    onPressed: charge ? null : _charger,
                    child: const Text('Réessayer')),
              ],
              if (h != null) ...[
                Card(
                    child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (fidelite is Map && fidelite['achats'] is num)
                          Text(
                              'Achats fidélité · ${euros(fidelite['achats'])}'),
                        if (totaux is Map && totaux['ttc'] is num)
                          Text(
                              'Chiffre d’affaires · ${euros(totaux['ttc'])} TTC'),
                        if (h['credit'] is num)
                          Text('Crédit · ${euros(h['credit'])}',
                              style: titre(16)),
                        Wrap(children: [
                          TextButton(
                              onPressed:
                                  charge ? null : () => _credit('ajouter'),
                              child: const Text('Ajouter du crédit')),
                          TextButton(
                              onPressed:
                                  charge ? null : () => _credit('retirer'),
                              child: const Text('Retirer du crédit')),
                        ]),
                      ]),
                )),
                Wrap(spacing: 6, children: [
                  for (final (cle, nom) in const [
                    ('devis', 'Devis'),
                    ('commandes', 'Commandes'),
                    ('factures', 'Factures')
                  ])
                    ChoiceChip(
                        label: Text(nom),
                        selected: cle == onglet,
                        onSelected: (_) => setState(() => onglet = cle)),
                ]),
                if (lignes.isEmpty)
                  const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Aucun document dans cet onglet.')),
                for (final l in lignes)
                  ListTile(
                    title: Text('${l['ref'] ?? l['id'] ?? ''}'),
                    subtitle: Text(
                        '${l['date'] ?? ''} · ${l['etat'] ?? l['statut'] ?? ''}'),
                    trailing: l['pdf'] is String &&
                            (l['pdf'] as String).startsWith('/')
                        ? IconButton(
                            tooltip: 'Ouvrir le PDF',
                            icon: const Icon(Icons.picture_as_pdf_outlined),
                            onPressed: () =>
                                Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => Visionneuse(
                                          chemin: l['pdf'],
                                          nom: '${l['ref'] ?? 'Document'}.pdf',
                                          type: 'application/pdf',
                                        ))),
                          )
                        : null,
                  ),
              ],
            ]),
      ),
    );
  }
}

class _SaisieCredit extends StatefulWidget {
  const _SaisieCredit();
  @override
  State<_SaisieCredit> createState() => _SaisieCreditState();
}

class _SaisieCreditState extends State<_SaisieCredit> {
  final montant = TextEditingController(), motif = TextEditingController();
  @override
  void dispose() {
    montant.dispose();
    motif.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Modifier le crédit'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: montant,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Montant en euros')),
          TextField(
              controller: motif,
              decoration: const InputDecoration(labelText: 'Motif')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
          TextButton(
              onPressed: () => Navigator.pop(
                  context, (montant.text.trim(), motif.text.trim())),
              child: const Text('Confirmer')),
        ],
      );
}
