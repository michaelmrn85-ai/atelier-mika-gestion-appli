import 'a_faire.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'theme.dart';
import 'assistant_texte.dart';
import 'api.dart';
import 'data.dart';
import 'bon.dart';
import 'commandes.dart';
import 'fichiers_etape.dart';

/// Étapes d'une commande, dans l'ordre voulu par l'atelier.
/// Impression : bon de commande, validation des fichiers, BAT, impression, finition, prévenir, attente, remise, archivé.
/// Fournisseur : bon, validation des fichiers (supports de com'), choix du fournisseur, commande, suivi du fournisseur, remise, archivé.
class Parcours {
  static List<List<String>> etapes(Cmd c) {
    if (c.circuitFourn) {
      return [
        ['bon', 'Bon de commande'],
        if (!c.cartouchesSeules) ['verif', 'Validation des fichiers'],
        ['choix', 'Choix du fournisseur'],
        ['commande', 'Commande au fournisseur'],
        ['suivi', 'Suivi du fournisseur'],
        ['remise', 'Remise'],
        ['archive', 'Archivé'],
      ];
    }
    return [
      ['bon', 'Bon de commande'],
      ['verif', 'Validation des fichiers'],
      ['bat', 'BAT'],
      ['fichiers', 'Impression'],
      ['finition', 'Finition'],
      ['envoi', 'Prévenir le client'],
      ['attente', c.suiviMap['colis'] != null ? 'Suivi de livraison' : 'Attente de retrait'],
      ['remise', 'Remise'],
      ['archive', 'Archivé'],
    ];
  }

  static Map _f(Cmd c) => c.suiviMap['fournisseur'] is Map ? c.suiviMap['fournisseur'] as Map : {};

  static bool _propre(Cmd c, String k) {
    final sv = c.suiviMap;
    switch (k) {
      case 'bon':
      case 'verif':
      case 'finition':
      case 'attente':
        return c.etapeFaite(k) || (k == 'attente' && sv['termine'] != null);
      case 'bat':
        return c.etapeFaite('bat') || (sv['bat'] is Map && (sv['bat'] as Map)['statut'] == 'accepte');
      case 'fichiers':
        if (c.etapeFaite('fichiers')) return true;
        final fs = c.fichiers;
        return fs.isNotEmpty && fs.every((f) {
          final q = f['quantite'] is num ? f['quantite'] as num : (num.tryParse('${f['quantite']}') ?? 1);
          return c.imprime('${f['id']}') >= q;
        });
      case 'choix':
        return _f(c)['nom'] != null;
      case 'commande':
        return _f(c)['nom'] != null && '${_f(c)['etape']}' != 'a_commander';
      case 'suivi':
        return '${_f(c)['etape']}' == 'livraison';
      case 'envoi':
        return sv['prevenu'] != null || sv['colis'] != null || sv['termine'] != null;
      default:
        return sv['termine'] != null;
    }
  }

  /// Une étape est faite si elle l'est elle-même ou si une étape suivante l'est
  static bool faite(Cmd c, String k) {
    final e = etapes(c);
    var dernier = -1;
    for (var i = 0; i < e.length; i++) {
      if (_propre(c, e[i][0])) dernier = i;
    }
    final i = e.indexWhere((x) => x[0] == k);
    return i >= 0 && i <= dernier;
  }

  static String courante(Cmd c) {
    final e = etapes(c);
    for (final x in e) {
      if (!faite(c, x[0])) return x[0];
    }
    return 'archive';
  }

  static String libelle(Cmd c) {
    if (c.suiviMap['termine'] != null) return 'Terminée';
    final k = courante(c);
    return etapes(c).firstWhere((x) => x[0] == k, orElse: () => ['', 'À traiter'])[1];
  }
}

/// Une étape par page : on glisse (ou on touche « Étape précédente / suivante ») de page en page.
class EtapesPages extends StatefulWidget {
  final Cmd c;
  final VoidCallback onChange;
  final bool integre;
  final VoidCallback? retour; // tablette : la page s'affiche à la place de la liste, « Retour » (étape 1) revient à la liste
  const EtapesPages(this.c, {super.key, required this.onChange, this.integre = false, this.retour});
  @override
  State<EtapesPages> createState() => _EtapesState();
}

class _EtapesState extends State<EtapesPages> {
  /// Télécharger, imprimer ou envoyer : le PDF du bon de commande s'ouvre dans l'appli du téléphone (imprimer, partager, envoyer par mail…)
  Future<void> _ouvrirBon(BuildContext context, Cmd c) async {
    final e = await Api.ouvrirPdf('/api/orders/${c.id}/bon-commande.pdf', 'bon-commande-${c.id}');
    if (e != null && context.mounted) message(context, e);
  }

  bool occupe = false;
  final numero = TextEditingController(), lien = TextEditingController(), code = TextEditingController();
  bool sendcloud = false;
  String? err;
  late final PageController _pc;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    final e = Parcours.etapes(c), cour = Parcours.courante(c);
    final i = c.suiviMap['termine'] != null ? e.length - 1 : e.indexWhere((x) => x[0] == cour);
    _page = i < 0 ? 0 : i;
    _pc = PageController(initialPage: _page);
  }

  @override
  void dispose() {
    _pc.dispose();
    numero.dispose();
    lien.dispose();
    code.dispose();
    super.dispose();
  }

  void _aller(int i) {
    if (widget.integre || widget.retour != null) {
      setState(() {
        _page = i;
        err = null;
      });
      return;
    }
    if (_pc.hasClients) _pc.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  Cmd get c => widget.c;
  String get _base => '/caisse/api/production-suivi/${Uri.encodeComponent(c.cle)}';
  bool get _cartouches => c.cartouchesSeules;

  Future<void> _poster(String chemin, Map<String, dynamic> corps, {String? ok}) async {
    final reste = chemin == '/prevenu' ? resteAFaire(c.id) : 0; // maquette AM : cases orange pas toutes cochées
    if (reste > 0) {
      final suite = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
                title: Text('À faire par l’atelier', style: titre(18)),
                content: Text('Il reste $reste ${reste > 1 ? 'choses' : 'chose'} à faire sur cette commande (cases orange). Continuer quand même ?', style: texte(14.5)),
                actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Continuer'))],
              ));
      if (suite != true || !mounted) return;
    }
    setState(() {
      occupe = true;
      err = null;
    });
    final r = await Api.post('$_base$chemin', corps);
    if (r.ok) await Donnees.rechargerSuivi();
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (!r.ok) err = r.erreur;
    });
    if (r.ok) {
      if (ok != null) message(context, ok);
      widget.onChange();
      // Étape validée : on passe tout de suite à la page de l'étape suivante
      final e = Parcours.etapes(c), cour = Parcours.courante(c);
      final i = e.indexWhere((x) => x[0] == cour);
      if (i >= 0 && mounted) _aller(i);
    }
  }

  Future<void> _etape(String k) => _poster('/etape', {'etape': k, 'fait': true});
  Future<void> _actualiser() async {
    setState(() => occupe = true);
    await Api.post('/caisse/api/production-suivi/verifier', {});
    await Donnees.rechargerSuivi();
    if (!mounted) return;
    setState(() => occupe = false);
    widget.onChange();
  }

  Future<void> _avancer(String e) => _poster('/avancement', {'etape': e});

  Future<void> _photo() async {
    final f = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
    if (f == null) return;
    final b = await f.readAsBytes();
    await _poster('/preuve', {'mode': 'photo', 'raison': 'livre', 'donnees': base64Encode(b), 'email': '${c.j['emailClient'] ?? ''}', 'numero': c.ref}, ok: 'Livraison enregistrée : commande archivée.');
  }

  Future<void> _remise() async {
    final attendu = '${c.j['codeRetrait'] ?? ''}'.trim();
    if (attendu.isNotEmpty && code.text.trim().toUpperCase() != attendu.toUpperCase()) {
      setState(() => err = 'Ce code n’est pas celui de la commande.');
      return;
    }
    await _poster('/termine', {'raison': 'remise'}, ok: 'Remise enregistrée : commande archivée.');
  }

  Future<void> _etiquetteMr() async {
    setState(() {
      occupe = true;
      err = null;
    });
    final r = await Api.post('$_base/etiquette-mr', {});
    if (r.ok) await Donnees.rechargerSuivi();
    if (!mounted) return;
    final m = c.suiviMap['mr'];
    setState(() {
      occupe = false;
      if (!r.ok) err = r.erreur;
      if (r.ok && m is Map) {
        numero.text = '${m['numero'] ?? ''}';
        lien.text = '${m['url'] ?? ''}';
      }
    });
    if (r.ok) message(context, 'Étiquette créée : numéro et lien de suivi remplis.');
  }

  /// Étiquettes du colis : la demi-A4 de l'atelier (logo + nom du client, maquette AB3) et l'étiquette Mondial Relay A6 créée par le serveur
  bool get _expedie => RegExp('livr|relais', caseSensitive: false).hasMatch(c.retrait) || c.suiviMap['mr'] is Map;
  Future<void> _ouvrirEtiquette(bool mr) async {
    final e = mr ? await Api.ouvrirPdf('$_base/etiquette', 'etiquette-mondial-relay-${c.ref}') : await Api.ouvrirPdf('/api/reception/etiquettes.pdf?ids=${Uri.encodeComponent(c.id)}', 'etiquette-${c.ref}');
    if (e != null && mounted) message(context, e);
  }

  List<Widget> _etiquettes() => [
        if (_expedie) BoutonContour('🖨 Imprimer l’étiquette A4 (logo + nom du client)', () => _ouvrirEtiquette(false)),
        if (c.suiviMap['etiquette'] != null) BoutonContour('🖨 Imprimer l’étiquette Mondial Relay (A6)', () => _ouvrirEtiquette(true)),
      ];

  Future<void> _colis() async {
    if (!RegExp(r'^https://\S{4,}$').hasMatch(lien.text.trim())) {
      setState(() => err = 'Collez le lien de suivi (adresse commençant par https://).');
      return;
    }
    await _poster('/colis', {'transporteur': 'mondial_relay', 'numero': numero.text.trim(), 'url': lien.text.trim()}, ok: 'Colis enregistré : le suivi Mondial Relay prend le relais.');
  }

  Widget _boutons(List<Widget> l) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(children: [for (var i = 0; i < l.length; i++) ...[if (i > 0) const SizedBox(height: 8), SizedBox(width: double.infinity, child: l[i])]]),
      );

  Widget _champ(TextEditingController t, String l, {TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: champTexteLibre(l, type: type) ? ChampIA(controller: t, champ: l, ecran: 'Commande', child: TextField(controller: t, keyboardType: type, decoration: InputDecoration(labelText: l, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))))) : TextField(controller: t, keyboardType: type, decoration: InputDecoration(labelText: l, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)))),
      );

  List<Widget> _choixMode() {
    if (sendcloud) {
      return [
        _boutons([if (c.suiviMap['etiquette'] == null) BoutonContour('Créer l’étiquette Mondial Relay (A6)', _etiquetteMr), ..._etiquettes()]),
        _champ(numero, 'N° de suivi'),
        _champ(lien, 'Lien de suivi Mondial Relay (https://…)', type: TextInputType.url),
        _boutons([BoutonVert('Enregistrer le colis', _colis), BoutonContour('Retour', () => setState(() => sendcloud = false))]),
      ];
    }
    return [
      _boutons([
        BoutonVert('Retrait à l’atelier', () => _poster('/prevenu', {'mode': 'retrait'}, ok: 'Client prévenu.')),
        BoutonContour('Livraison par l’atelier', () => _poster('/prevenu', {'mode': 'livraison_atelier'}, ok: 'Client prévenu.')),
        BoutonContour('Livraison Mondial Relay', () { final m = c.suiviMap['mr']; if (m is Map) { if (numero.text.isEmpty) numero.text = '${m['numero'] ?? ''}'; if (lien.text.isEmpty) lien.text = '${m['url'] ?? ''}'; } setState(() => sendcloud = true); }),
        ..._etiquettes(),
      ]),
    ];
  }

  List<Widget> _completion() {
    final sv = c.suiviMap;
    if (sv['colis'] != null) {
      return [Text('Livraison chez le client : aucune vérification, le suivi Mondial Relay fait tout.', style: texte(13, c: kG)), _boutons(_etiquettes())];
    }
    final mode = sv['prevenu'] is Map ? '${(sv['prevenu'] as Map)['mode']}' : '';
    if (mode == 'livraison_atelier') {
      return [
        Text('Livraison par l’atelier : prends une photo de la livraison.', style: texte(13, c: kG)),
        _boutons([BoutonVert('Photo de la livraison', _photo)]),
      ];
    }
    if (mode == 'retrait') {
      return [
        Text('Retrait à l’atelier : saisis le code du client.', style: texte(13, c: kG)),
        _champ(code, 'Code de retrait'),
        _boutons([BoutonVert('Remise au client', _remise)]),
      ];
    }
    return _choixMode();
  }

  List<Widget> _action(String k) {
    final f = Parcours._f(c), fe = '${f['etape']}';
    switch (k) {
      case 'bon':
        return [_boutons([BoutonVert('Bon de commande validé', () => _etape('bon'))])];
      case 'verif':
        return [_boutons([BoutonVert('Fichiers validés', () => _etape('verif'))])];
      case 'bat':
        return [_boutons([BoutonVert('BAT accepté', () => _etape('bat'))])];
      case 'fichiers':
        return [Text('Coche les fichiers imprimés plus haut, puis valide.', style: texte(13, c: kG)), _boutons([BoutonVert('Impression terminée', () => _etape('fichiers'))])];
      case 'finition':
        return [_boutons([BoutonVert('Finition faite', () => _etape('finition')), BoutonContour('Pas de finition', () => _etape('finition'))])];
      case 'envoi':
        return _choixMode();
      case 'attente':
        if (c.suiviMap['colis'] != null) {
          return [
            Text('Le suivi Mondial Relay fait tout : l’archivage est automatique à la livraison.', style: texte(13, c: kG)),
            _boutons([BoutonContour('Actualiser le suivi', _actualiser)]),
          ];
        }
        return [_boutons([BoutonVert('Prêt à remettre au client', () => _etape('attente'))])];
      case 'choix':
        return [Text('Choisis le fournisseur et corrige le prix d’achat dans la Gestion web : il est enregistré dans la fiche produit.', style: texte(13, c: kG))];
      case 'commande':
        return [_boutons([BoutonVert('Commande passée', () => _avancer('commandee'))])];
      case 'suivi':
        if (fe == 'commandee') return [_boutons([BoutonVert(_cartouches ? 'Produit récupéré' : 'Production en cours', () => _avancer('production'))])];
        return [_boutons([BoutonVert(_cartouches ? 'Retrait atelier ou livraison client' : 'Livraison en cours', () => _avancer('livraison'))])];
      case 'remise':
        return _completion();
      default:
        return [];
    }
  }

  Widget _sousEtapes() {
    final fe = '${Parcours._f(c)['etape']}';
    const ordre = ['commandee', 'production', 'livraison'];
    final noms = _cartouches ? ['Commande passée', 'Produit récupéré', 'Retrait atelier ou livraison client'] : ['Fichier validé', 'Production en cours', 'Livraison en cours'];
    final i = ordre.indexOf(fe);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var n = 0; n < 3; n++)
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.only(left: 7),
            decoration: BoxDecoration(border: Border(left: BorderSide(color: n <= i ? kV : kT, width: 2))),
            child: Text(noms[n], style: texte(12, c: n <= i ? kN : kG)),
          ),
      ]),
    );
  }

  static const _consignes = {
    'bon': 'Vérifie le bon de commande, puis valide-le.',
    'verif': 'Vérifie les fichiers du client, puis valide-les.',
    'bat': 'Le client a-t-il accepté le BAT ?',
    'finition': 'La finition (pliage, découpe…) est-elle faite ?',
    'envoi': 'Prévenir le client : choisis comment il récupère sa commande.',
  };

  Color _segment(List<List<String>> e, int i, String cour, bool fini) {
    if (fini || Parcours.faite(c, e[i][0])) return kN;
    return e[i][0] == cour ? kV : kT;
  }

  Widget _carte(List<Widget> l) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l),
      );

  Widget _pageEtape(int n, List<String> x, String cour, bool fini) {
    final fait = Parcours.faite(c, x[0]) || (fini && x[0] == 'archive');
    final actuelle = !fait && x[0] == cour && !fini;
    final consigne = _consignes[x[0]];
    return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 14), children: [
      if (!fini) BlocAFaire(c.id, onChange: () => setState(() {})),
      if (fait) _carte([Text('Étape terminée.', style: texte(15, w: FontWeight.w700))]),
      if (!fait && !actuelle) _carte([Text('Cette étape viendra après les précédentes.', style: texte(15, c: kG))]),
      if (actuelle && consigne != null) _carte([Text(consigne, style: texte(15))]),
      if (x[0] == 'bon') ...[
        GestureDetector(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BonCommande(c))),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(16)),
            child: Center(child: _apercuBon()),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (final t in ['Télécharger', 'Imprimer', 'Envoyer']) ...[
            if (t != 'Télécharger') const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: () => _ouvrirBon(context, c),
                child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text(t, style: texte(14, w: FontWeight.w800))),
              ),
            ),
          ],
        ]),
      ],
      if (x[0] == 'verif') ...[ApercuFichiers(c), const SizedBox(height: 12)],
      if (x[0] == 'fichiers')
        _carte([
          BoutonContour('Voir la fiche et les fichiers', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailCommande(c)))),
          const SizedBox(height: 10),
        ]),
      if (x[0] == 'fichiers')
        _carte([
          Text(actuelle ? 'Coche les fichiers imprimés dans la fiche de la commande, puis valide.' : 'Fichiers imprimés', style: texte(15)),
          const SizedBox(height: 6),
          for (final f in c.fichiers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(children: [
                Expanded(child: Text('${f['nom'] ?? f['name'] ?? 'Fichier'}', style: texte(14, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text('${c.imprime('${f['id']}')} / ${f['quantite'] ?? 1}', style: texte(14, w: FontWeight.w800)),
              ]),
            ),
        ]),
      if (x[0] == 'suivi' && (actuelle || fait)) _carte([_sousEtapes()]),
    ]);
  }

  static String _d2(int n) => n < 10 ? '0$n' : '$n';

  Widget _apercuBon() {
    final cart = c.j['cartouches'] is Map ? c.j['cartouches'] as Map : {};
    final lignes = [for (final x in (cart['lignes'] is List ? cart['lignes'] as List : const []) as List) if (x is Map) x];
    final r = <List<String>>[];
    if (lignes.isNotEmpty) {
      for (final x in lignes.take(4)) {
        final q = x['qte'] is num ? x['qte'] as num : 1, pr = x['prix'] is num ? x['prix'] as num : 0;
        r.add(['${x['nom'] ?? x['ref'] ?? ''}', '$q', euros((pr * q * 100).round() / 100)]);
      }
    } else {
      for (final f in c.fichiers.take(4)) {
        r.add(['${f['nomFichier'] ?? f['nom'] ?? 'Fichier'}', '${f['quantite'] ?? 1}', '']);
      }
      if (r.isEmpty) r.add([c.description, '1', '']);
    }
    final d = c.date;
    final quand = d == null ? '' : '${_d2(d.day)}/${_d2(d.month)}/${d.year} ${_d2(d.hour)}:${_d2(d.minute)}';
    final p7 = texte(7, c: kG).copyWith(height: 1.5);
    return Container(
      width: 236,
      padding: const EdgeInsets.only(bottom: 13),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFCFD6C8)), boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 20, offset: Offset(0, 6))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: const BoxDecoration(color: kN, border: Border(bottom: BorderSide(color: kV, width: 3))),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Atelier Mika', style: titre(12, c: Colors.white)), Text('BON DE COMMANDE', style: texte(7, c: kV, w: FontWeight.w700))]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 11, 13, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(style: p7, children: [TextSpan(text: 'N° ${c.ref}', style: p7.copyWith(color: kN, fontWeight: FontWeight.w700)), TextSpan(text: '\n$quand')])),
              Flexible(child: Text.rich(textAlign: TextAlign.right, TextSpan(style: p7, children: [TextSpan(text: c.nom, style: p7.copyWith(color: kN, fontWeight: FontWeight.w700)), TextSpan(text: '\n${c.retrait}')]))),
            ]),
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 3),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE3E8DF)))),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Désignation', style: texte(7, c: kG)), Text('Qté', style: texte(7, c: kG)), Text('Total TTC', style: texte(7, c: kG))]),
            ),
            for (final l in r)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 3),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE3E8DF)))),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text(l[0], style: texte(7, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis)), Text('  ${l[1]}  ', style: texte(7, c: kG)), Text(l[2], style: texte(7, c: kG))]),
              ),
            const SizedBox(height: 7),
            Align(alignment: Alignment.centerRight, child: Text('Total TTC ${euros(c.total)}', style: titre(10))),
            const SizedBox(height: 9),
            Text('Fichiers joints · options · remarques du client', style: texte(6, c: kG)),
          ]),
        ),
      ]),
    );
  }

  Widget _navBoutons(int nb) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _page > 0 ? () => _aller(_page - 1) : (widget.integre ? null : () => Navigator.of(context).pop()),
              style: OutlinedButton.styleFrom(
                foregroundColor: kN,
                disabledForegroundColor: const Color(0xFFB4BAB0),
                side: BorderSide(color: _page > 0 || !widget.integre ? kN : kT, width: 1.5),
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text('Retour', style: titre(15, c: _page > 0 || !widget.integre ? kN : const Color(0xFFB4BAB0))),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: _page < nb - 1 ? () => _aller(_page + 1) : null,
              style: FilledButton.styleFrom(
                backgroundColor: kV,
                foregroundColor: kN,
                disabledBackgroundColor: kT,
                disabledForegroundColor: const Color(0xFFB4BAB0),
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text('Suivant', style: titre(15, c: _page < nb - 1 ? kN : const Color(0xFFB4BAB0))),
            ),
          ),
        ]),
      );

  Widget _integre() {
    final e = Parcours.etapes(c), cour = Parcours.courante(c);
    final fini = c.suiviMap['termine'] != null;
    final i = _page.clamp(0, e.length - 1);
    final k = e[i];
    final fait = Parcours.faite(c, k[0]) || (fini && k[0] == 'archive');
    final actuelle = !fait && k[0] == cour && !fini;
    final consigne = _consignes[k[0]];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (var j = 0; j < e.length; j++) Expanded(child: Container(height: 6, margin: EdgeInsets.only(right: j < e.length - 1 ? 5 : 0), decoration: BoxDecoration(color: _segment(e, j, cour, fini), borderRadius: BorderRadius.circular(3)))),
      ]),
      const SizedBox(height: 10),
      Text('Étape ${i + 1} sur ${e.length}', style: texte(13, c: kG, w: FontWeight.w600)),
      const SizedBox(height: 2),
      Text(k[1], style: titre(19)),
      const SizedBox(height: 6),
      if (fait)
        Text('Étape terminée.', style: texte(14, w: FontWeight.w700))
      else if (!actuelle)
        Text('Cette étape viendra après les précédentes.', style: texte(14, c: kG))
      else if (consigne != null)
        Text(consigne, style: texte(14)),
      const SizedBox(height: 10),
      if (err != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(err!, style: texte(13, c: const Color(0xFFB91C1C)))),
      if (occupe) const Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator(color: kN))) else if (actuelle) ..._action(k[0]),
      _navBoutons(e.length),
    ]);
  }

  Widget _boutonPlat(String t, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: Container(height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text(t, style: texte(12.5, w: FontWeight.w800))),
        ),
      );

  /// Version tablette (maquette T02) : titre, avancement, visualisateur + bon de commande, Retour / Suivant
  Widget _tablette() {
    final e = Parcours.etapes(c), cour = Parcours.courante(c);
    final fini = c.suiviMap['termine'] != null;
    final k = e[_page.clamp(0, e.length - 1)];
    final fait = Parcours.faite(c, k[0]) || (fini && k[0] == 'archive');
    final actuelle = !fait && k[0] == cour && !fini;
    final carteBon = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('BON DE COMMANDE', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
        const SizedBox(height: 6),
        Center(child: SizedBox(width: 200, child: FittedBox(child: _apercuBon()))),
        const SizedBox(height: 8),
        Row(children: [
          _boutonPlat('PDF', () => _ouvrirBon(context, c)),
          const SizedBox(width: 6),
          _boutonPlat('Imprimer', () => _ouvrirBon(context, c)),
          const SizedBox(width: 6),
          _boutonPlat('Envoyer', () => _ouvrirBon(context, c)),
        ]),
      ]),
    );
    return Scaffold(
      backgroundColor: kFond,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Production V2', style: titre(25)),
                  Container(width: 48, height: 4, margin: const EdgeInsets.fromLTRB(0, 7, 0, 5), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2))),
                  Text('${c.ref} · étape ${_page + 1} sur ${e.length} : ${k[1].toLowerCase()}', style: texte(13, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              Stack(clipBehavior: Clip.none, children: [
                const Icon(Icons.notifications_none, size: 24, color: kN),
                Positioned(right: -2, top: -2, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kFond, width: 2)))),
              ]),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              for (var i = 0; i < e.length; i++)
                Expanded(child: Container(height: 8, margin: EdgeInsets.only(right: i < e.length - 1 ? 4 : 0), decoration: BoxDecoration(color: (fini || Parcours.faite(c, e[i][0]) || e[i][0] == cour) ? kV : const Color(0xFFDFE4DB), borderRadius: BorderRadius.circular(4)))),
            ]),
            const SizedBox(height: 14),
            Expanded(
              child: k[0] == 'verif'
                  ? ApercuFichiers(c, key: ValueKey('verif-${c.cle}'), tablette: true, droite: carteBon)
                  : Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: _pageEtape(_page + 1, k, cour, fini))),
            ),
            if (err != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err!, style: texte(13, c: const Color(0xFFB91C1C)))),
            if (occupe)
              const Padding(padding: EdgeInsets.all(10), child: Center(child: CircularProgressIndicator(color: kN)))
            else if (actuelle)
              Align(
                alignment: Alignment.centerRight,
                child: ConstrainedBox(constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.of(context).size.height * 0.3), child: SingleChildScrollView(child: Column(children: _action(k[0])))),
              ),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              SizedBox(
                width: 160,
                height: 50,
                child: OutlinedButton(
                  onPressed: _page > 0 ? () => _aller(_page - 1) : widget.retour,
                  style: OutlinedButton.styleFrom(foregroundColor: kN, side: const BorderSide(color: kN, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: Text('Retour', style: titre(14)),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 220,
                height: 50,
                child: FilledButton(
                  onPressed: _page < e.length - 1 ? () => _aller(_page + 1) : null,
                  style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN, disabledBackgroundColor: kT, disabledForegroundColor: const Color(0xFFB4BAB0), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: Text('Suivant', style: titre(14)),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  /// Maquette AS-3 (Chromebook, validée le 22/12/2026) : la commande ouverte à droite de la liste.
  /// En-tête (référence · client, résumé, bon de commande), frise des étapes nommées, l'étape en grand, Retour et l'action en vert.
  Widget _frise(List<List<String>> e, String cour, bool fini) {
    final enfants = <Widget>[];
    for (var i = 0; i < e.length; i++) {
      final fait = fini || Parcours.faite(c, e[i][0]);
      final enCours = !fait && e[i][0] == cour;
      final vue = i == _page;
      enfants.add(Expanded(
        child: GestureDetector(
          onTap: () => _aller(i),
          child: Column(children: [
            Row(children: [
              Expanded(child: Container(height: 2, color: i == 0 ? Colors.transparent : (fait || enCours ? kN : const Color(0xFFE1E7DC)))),
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: fait ? kN : enCours ? kV : Colors.white,
                  border: Border.all(color: fait || enCours ? kN : const Color(0xFFCFD6CA), width: vue ? 3 : 2),
                ),
                child: fait ? const Icon(Icons.check, size: 14, color: kV) : Text('${i + 1}', style: titre(11.5, c: enCours ? kN : const Color(0xFF8A9285))),
              ),
              Expanded(child: Container(height: 2, color: i == e.length - 1 ? Colors.transparent : (fait ? kN : const Color(0xFFE1E7DC)))),
            ]),
            const SizedBox(height: 5),
            Text(e[i][1], textAlign: TextAlign.center, maxLines: 2, style: texte(10.5, c: fait || enCours ? kN : const Color(0xFF8A9285), w: enCours || vue ? FontWeight.w800 : FontWeight.w600).copyWith(height: 1.15)),
          ]),
        ),
      ));
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 9),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: enfants),
    );
  }

  Widget _lien(String t, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(left: 16),
        child: InkWell(onTap: f, child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(t, style: texte(14, w: FontWeight.w600)))),
      );

  Widget _chromebook() {
    final e = Parcours.etapes(c), cour = Parcours.courante(c);
    final fini = c.suiviMap['termine'] != null;
    final k = e[_page.clamp(0, e.length - 1)];
    final fait = Parcours.faite(c, k[0]) || (fini && k[0] == 'archive');
    final actuelle = !fait && k[0] == cour && !fini;
    final resume = [c.description, '${euros(c.total)} TTC', c.retrait.isEmpty ? 'retrait atelier' : c.retrait.toLowerCase()].where((x) => x.trim().isNotEmpty).join(' · ');
    final carteBon = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('BON DE COMMANDE', style: texte(10.5, c: kG, w: FontWeight.w800).copyWith(letterSpacing: 1.4)),
        const SizedBox(height: 6),
        Center(child: SizedBox(width: 200, child: FittedBox(child: _apercuBon()))),
        const SizedBox(height: 8),
        Row(children: [
          _boutonPlat('PDF', () => _ouvrirBon(context, c)),
          const SizedBox(width: 6),
          _boutonPlat('Imprimer', () => _ouvrirBon(context, c)),
        ]),
      ]),
    );
    return Container(
      color: kFond27,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Transform(transform: Matrix4.skewX(-0.32), child: Container(width: 5, height: 19, color: kV)),
                const SizedBox(width: 10),
                Expanded(child: Text('${c.ref} · ${c.nom}', style: titre(21), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
              Padding(padding: const EdgeInsets.only(left: 15, top: 3), child: Text(resume, style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ]),
          ),
          _lien('Bon de commande', () => _ouvrirBon(context, c)),
        ]),
        const SizedBox(height: 12),
        _frise(e, cour, fini),
        const SizedBox(height: 12),
        Expanded(
          child: k[0] == 'verif'
              ? ApercuFichiers(c, key: ValueKey('verif-${c.cle}'), tablette: true, droite: carteBon)
              : Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(16)),
                  child: _pageEtape(_page + 1, k, cour, fini),
                ),
        ),
        if (err != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err!, style: texte(13, c: const Color(0xFFB91C1C)))),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          SizedBox(
            height: 46,
            child: OutlinedButton(
              onPressed: _page > 0 ? () => _aller(_page - 1) : widget.retour,
              style: OutlinedButton.styleFrom(foregroundColor: kN, backgroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 18), side: const BorderSide(color: kN, width: 2), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text(_page > 0 ? '← ${e[_page - 1][1]}' : 'Retour', style: titre(14)),
            ),
          ),
          const Spacer(),
          Padding(padding: const EdgeInsets.only(right: 12, bottom: 14), child: Text('Échap : revenir à la liste', style: texte(11, c: kG))),
          if (occupe)
            const Padding(padding: EdgeInsets.all(10), child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: kN)))
          else if (actuelle)
            ConstrainedBox(constraints: BoxConstraints(maxWidth: 440, maxHeight: MediaQuery.of(context).size.height * 0.32), child: BoutonsVertsAS(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: _action(k[0])))))
          else if (_page < e.length - 1)
            SizedBox(
              height: 46,
              child: FilledButton(
                onPressed: () => _aller(_page + 1),
                style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN, padding: const EdgeInsets.symmetric(horizontal: 22), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: Text('${e[_page + 1][1]} →', style: titre(14)),
              ),
            ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.integre) return _integre();
    if (widget.retour != null && MediaQuery.of(context).size.width >= 1100) return _chromebook();
    if (widget.retour != null && MediaQuery.of(context).size.width >= 700) return _tablette();
    final e = Parcours.etapes(c), cour = Parcours.courante(c);
    final fini = c.suiviMap['termine'] != null;
    final k = e[_page.clamp(0, e.length - 1)];
    final fait = Parcours.faite(c, k[0]) || (fini && k[0] == 'archive');
    final actuelle = !fait && k[0] == cour && !fini;
    return Scaffold(
      backgroundColor: kFond,
      appBar: BarreHaut(c.ref, sous: k[0] == 'verif' ? 'Photos en JPEG ou PNG, le reste en PDF' : 'Client ${c.nom}', actions: [
        Stack(clipBehavior: Clip.none, children: [
          const Icon(Icons.notifications_none, color: kN, size: 24),
          Positioned(right: -1, top: -1, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2)))),
        ]),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          child: Column(children: [
            Row(children: [
              for (var i = 0; i < e.length; i++)
                Expanded(child: Container(height: 7, margin: EdgeInsets.only(right: i < e.length - 1 ? 4 : 0), decoration: BoxDecoration(color: (fini || Parcours.faite(c, e[i][0]) || e[i][0] == cour) ? kV : const Color(0xFFDFE4DB), borderRadius: BorderRadius.circular(4)))),
            ]),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Expanded(child: Text('${_page + 1} · ${k[1]}', style: titre(20), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text('${_page + 1} / ${e.length}', style: texte(12.5, c: kG)),
            ]),
          ]),
        ),
        Expanded(
          child: PageView(
            controller: _pc,
            physics: const NeverScrollableScrollPhysics(),
            onPageChanged: (i) => setState(() {
              _page = i;
              err = null;
            }),
            children: [for (var i = 0; i < e.length; i++) _pageEtape(i + 1, e[i], cour, fini)],
          ),
        ),
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(color: kFond),
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.55),
              child: SingleChildScrollView(
                child: Column(children: [
                  if (err != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(err!, style: texte(13, c: const Color(0xFFB91C1C)))),
                  if (occupe) const Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator(color: kN))) else if (actuelle) ..._action(k[0]),
                  _navBoutons(e.length),
                  const SizedBox(height: 10),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Dans la fiche de la commande : la carte des étapes, avec « Retour » et « Suivant » (pas de choix d'étape).
class EtapesCommande extends StatelessWidget {
  final Cmd c;
  final VoidCallback onChange;
  const EtapesCommande(this.c, {super.key, required this.onChange});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.all(14),
        child: EtapesPages(c, onChange: onChange, integre: true),
      );
}
