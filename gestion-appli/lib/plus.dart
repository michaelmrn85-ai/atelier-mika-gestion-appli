import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'bandeau.dart';
import 'testeurs.dart';
import 'atelier.dart';
import 'reglages.dart';

class Plus extends StatelessWidget {
  final VoidCallback onDeconnexion;
  const Plus({super.key, required this.onDeconnexion});

  Widget _lien(BuildContext c, String t, String s, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: texte(15, w: FontWeight.w700)), if (s.isNotEmpty) Text(s, style: texte(12.5, c: kG))])),
              const Icon(Icons.chevron_right, color: kG),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BarreHaut('Plus'),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          _lien(context, 'Atelier à distance', 'Ouvert ou fermé, fermetures, horaires et heures du chat', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Atelier()))),
          _lien(context, 'Bandeau d’information', 'Message affiché en haut de l’accueil de l’appli', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Bandeau()))),
          _lien(context, 'Comptes clients', 'Fiches clients, chiffre d’affaires, reste à encaisser', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ComptesClients()))),
          _lien(context, 'Catalogue et prix', 'Produits et prix TTC de la Gestion', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Catalogue()))),
          _lien(context, 'Notifications', 'Nouvelles commandes et messages sur le téléphone', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Notifications()))),
          _lien(context, 'Testeurs Android', 'Inscriptions du formulaire du site', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Testeurs()))),
          const SizedBox(height: 10),
          BoutonContour('Me déconnecter', () async {
            await Api.deconnecter();
            onDeconnexion();
          }),
          const SizedBox(height: 16),
          Center(child: Text('Gestion de Atelier Mika · 1.0.0', style: texte(12.5, c: kG))),
        ]),
      );
}
