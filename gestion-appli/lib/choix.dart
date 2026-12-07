import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';
import 'commandes.dart';
import 'bandeau.dart';

/// Maquette H1 : « Que veux-tu gérer ? »
class Choix extends StatelessWidget {
  final Future<void> Function() recharger;
  final bool charge;
  final VoidCallback versCommandes, versChat;
  const Choix({super.key, required this.recharger, required this.charge, required this.versCommandes, required this.versChat});

  Widget _gros(BuildContext c, String t, String sous, String o, bool sombre, String l1, String l2) {
    final fg = sombre ? Colors.white : kN, sg = sombre ? const Color(0xFFAAB3A6) : kG;
    return GestureDetector(
      onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => Section(o))),
      child: Container(
        padding: const EdgeInsets.all(18),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: sombre ? kN : Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(22)),
        child: Stack(children: [
          Positioned(right: -30, top: -14, child: Transform(transform: Matrix4.skewX(-0.35), child: Container(width: 110, height: 36, color: kV))),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: titre(24, c: fg)),
            Text(sous, style: texte(13.5, c: sg)),
            const SizedBox(height: 14),
            Row(children: [
              _p(l1, kV, kN),
              const SizedBox(width: 8),
              _p(l2, sombre ? const Color(0xFF2A2F2A) : kD, sombre ? Colors.white : const Color(0xFF2D5A0C)),
            ]),
            const SizedBox(height: 14),
            Row(children: [Text('Ouvrir', style: texte(14.5, c: fg, w: FontWeight.w700)), Icon(Icons.chevron_right, color: fg, size: 20)]),
          ]),
        ]),
      ),
    );
  }

  Widget _p(String t, Color bg, Color fg) => Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)), child: Text(t, style: texte(13, c: fg, w: FontWeight.w700)));

  Widget _stat(String v, String l) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: titre(22)), Text(l, style: texte(12.5, c: kG))]),
        ),
      );

  String _s(int n, String mot) => '$n $mot${n > 1 ? 's' : ''}';

  @override
  Widget build(BuildContext context) {
    final na = Donnees.aTraiter('a'), ns = Donnees.aTraiter('s');
    return Scaffold(
      appBar: const BarreHaut('Gestion de Atelier Mika'),
      body: RefreshIndicator(
        color: kN,
        onRefresh: recharger,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Bonjour Michaël. Que veux-tu gérer ?', style: texte(15, c: kG, w: FontWeight.w600)),
          const SizedBox(height: 14),
          _gros(context, 'Appli client', 'Android · Google Play', 'a', true, _s(na, 'commande'), '${Donnees.messages('a')} message${Donnees.messages('a') > 1 ? 's' : ''}'),
          const SizedBox(height: 14),
          _gros(context, 'Site web et mobile', 'atelier-mika.fr', 's', false, _s(ns, 'commande'), '${Donnees.messages('s')} message${Donnees.messages('s') > 1 ? 's' : ''}'),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: versCommandes,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Tout ensemble', style: texte(15, w: FontWeight.w700)),
                  Text('Commandes, chat et factures de l’appli et du site', style: texte(12.5, c: kG)),
                ])),
                const Icon(Icons.chevron_right, color: kG),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            _stat(euros(Donnees.aujourdhui('a')), 'Appli aujourd’hui'),
            const SizedBox(width: 8),
            _stat(euros(Donnees.aujourdhui('s')), 'Site aujourd’hui'),
          ]),
          if (!charge) const Padding(padding: EdgeInsets.only(top: 20), child: Center(child: CircularProgressIndicator(color: kN))),
        ]),
      ),
    );
  }
}

/// Maquettes H2 (appli client) et H3 (site web et mobile)
class Section extends StatefulWidget {
  final String origine;
  const Section(this.origine, {super.key});
  @override
  State<Section> createState() => _SectionState();
}

class _SectionState extends State<Section> {
  late String o = widget.origine;

  Widget _bascule() {
    Widget b(String t, String k) => Expanded(
          child: GestureDetector(
            onTap: () => setState(() => o = k),
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: o == k ? kN : Colors.white, border: o == k ? null : Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(12)),
              child: Text(t, style: texte(14, c: o == k ? kV : kN, w: FontWeight.w700)),
            ),
          ),
        );
    return Row(children: [b('Appli client', 'a'), const SizedBox(width: 8), b('Site web et mobile', 's')]);
  }

  Widget _h2(String t) => Row(children: [
        Transform(transform: Matrix4.skewX(-0.24), child: Container(width: 7, height: 24, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2)))),
        const SizedBox(width: 10),
        Text(t, style: titre(20)),
      ]);

  Widget _todo(int n, String t, Color c, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Container(constraints: const BoxConstraints(minWidth: 34), height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(17)), child: Text('$n', style: titre(16, c: Colors.white))),
              const SizedBox(width: 12),
              Expanded(child: Text(t, style: texte(15, w: FontWeight.w700))),
              const Icon(Icons.chevron_right, color: kG),
            ]),
          ),
        ),
      );

  Widget _lien(String t, String s, [VoidCallback? onTap]) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: onTap ?? () => message(context, 'Pour l’instant, cela se règle dans la Gestion web.'),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: texte(15, w: FontWeight.w700)),
                if (s.isNotEmpty) Text(s, style: texte(12.5, c: kG)),
              ])),
              if (onTap == null) Text('bientôt', style: texte(12, c: kG)) else const Icon(Icons.chevron_right, color: kG),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final appli = o == 'a';
    return Scaffold(
      appBar: BarreHaut(appli ? 'Appli client' : 'Site web et mobile', retour: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _bascule(),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(appli ? 'Android · Google Play' : 'Site', style: texte(12.5, c: const Color(0xFFAAB3A6))),
              Text(appli ? 'Appli client' : 'atelier-mika.fr', style: titre(20, c: Colors.white)),
            ])),
            Pastille(Donnees.serveurOk ? 'En ligne' : 'Hors ligne', fond: Donnees.serveurOk ? kD : const Color(0xFFFEE2E2), texteC: Donnees.serveurOk ? const Color(0xFF2D5A0C) : const Color(0xFFB91C1C)),
          ]),
        ),
        const SizedBox(height: 16),
        _h2('À traiter'),
        const SizedBox(height: 12),
        _todo(Donnees.aTraiter(o), appli ? 'Commandes de l’appli' : 'Commandes du site', kVf, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(appBar: BarreHaut('Commandes', retour: true), body: ListeCommandes(filtre: o, aTraiterSeul: true))))),
        _todo(Donnees.messages(o), appli ? 'Messages du chat de l’appli' : 'Message du chat du site', const Color(0xFFDC2626), () => message(context, 'Les messages sont dans l’onglet Chat.')),
        const SizedBox(height: 6),
        _h2(appli ? 'Réglages de l’appli' : 'Réglages du site'),
        const SizedBox(height: 12),
        if (appli) ...[
          _lien('Catalogue et prix', 'Même grille que le site'),
          _lien('Bandeau d’information', 'Message affiché en haut de l’accueil', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Bandeau()))),
          _lien('Comptes clients de l’appli', 'Connexion, Google, suppression de compte'),
          _lien('Notifications', 'Commande prête, réponse du chat'),
        ] else ...[
          _lien('Photos de l’accueil', ''),
          _lien('Catégories et produits', ''),
          _lien('Prix et tarifs', 'TTC, arrondis au centime'),
          _lien('Réductions et fidélité', ''),
          _lien('Horaires et fermetures', ''),
        ],
      ]),
    );
  }
}
