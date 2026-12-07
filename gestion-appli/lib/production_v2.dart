import 'package:flutter/material.dart';
import 'theme.dart';

/// Production V2 : vide, prête à être remplie. Aucune commande n'est lue ni enregistrée.
/// Montre seulement les parcours. Un produit éphémère n'a pas de « choix du fournisseur » : son fournisseur est sur sa fiche produit.
const _impression = ['Bon de commande', 'Validation des fichiers', 'BAT', 'Impression', 'Finition', 'Prévenir le client', 'Attente de retrait ou suivi de livraison', 'Remise', 'Archivé'];
const _ephemere = ['Bon de commande', 'Commande au fournisseur', 'Suivi du fournisseur', 'Remise', 'Archivé'];

class ProductionV2 extends StatelessWidget {
  const ProductionV2({super.key});

  Widget _carte(String t, String note, List<String> e) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kT)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: titre(16)),
        Text(note, style: texte(12.5, c: kG)),
        const SizedBox(height: 8),
        for (var i = 0; i < e.length; i++)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Container(width: 22, height: 22, alignment: Alignment.center, decoration: const BoxDecoration(color: kT, shape: BoxShape.circle), child: Text('${i + 1}', style: texte(11, w: FontWeight.w700))),
                const SizedBox(width: 10),
                Expanded(child: Text(e[i], style: texte(14, c: kG))),
              ])),
      ]));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kFond,
        appBar: const BarreHaut('Production V2'),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kT)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Commandes', style: titre(16)), const SizedBox(height: 6), Text('Aucune commande pour l’instant.', style: texte(13.5, c: kG))])),
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('LES PARCOURS', style: texte(11.5, c: kG, w: FontWeight.w700))),
          _carte('Impression', 'Une étape à la fois, avec son chemin.', _impression),
          _carte('Produit éphémère', 'Pas de choix du fournisseur : il est enregistré sur la fiche du produit.', _ephemere),
        ]),
      );
}
