import 'package:flutter/material.dart';
import 'data.dart';
import 'theme.dart';

/// Visualiseur du bon de commande : feuille blanche qu'on agrandit et déplace en pinçant.
class BonCommande extends StatelessWidget {
  final Cmd c;
  const BonCommande(this.c, {super.key});

  static double _r2(num n) => (n * 100).round() / 100;

  Widget _l(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(a, style: texte(13, c: kG))),
        Expanded(child: Text(b, style: texte(13.5, w: FontWeight.w600))),
      ]));

  @override
  Widget build(BuildContext context) {
    final cart = c.j['cartouches'] is Map ? c.j['cartouches'] as Map : {};
    final lignes = [for (final x in (cart['lignes'] is List ? cart['lignes'] as List : const [])) if (x is Map) x];
    final fich = c.fichiers;
    return Scaffold(
      backgroundColor: const Color(0xFF2B2F2A),
      appBar: BarreHaut('Bon de commande', retour: true),
      body: InteractiveViewer(
        minScale: 0.5,
        maxScale: 6,
        boundaryMargin: const EdgeInsets.all(80),
        child: Center(
          child: Container(
            width: 360,
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('BON DE COMMANDE', style: titre(18)),
              Text('Atelier Mika · ${c.ref}', style: texte(13, c: kG)),
              const Divider(height: 22, color: kT),
              _l('Client', c.nom),
              if (c.retrait.isNotEmpty) _l('Retrait', c.retrait),
              _l('Paiement', c.paiement),
              const Divider(height: 22, color: kT),
              Text('Produits', style: titre(14)),
              const SizedBox(height: 6),
              if (lignes.isNotEmpty)
                for (final x in lignes)
                  Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [
                    Expanded(child: Text('${x['nom'] ?? x['ref'] ?? ''} × ${x['qte'] ?? 1}', style: texte(13.5))),
                    Text(euros(_r2((x['prix'] is num ? x['prix'] as num : 0) * (x['qte'] is num ? x['qte'] as num : 1))), style: texte(13.5, w: FontWeight.w700)),
                  ]))
              else ...[
                Text(c.description, style: texte(13.5)),
                for (final f in fich) Padding(padding: const EdgeInsets.only(top: 3), child: Text('• ${f['nomFichier'] ?? f['nom'] ?? 'Fichier'}', style: texte(12.5, c: kG))),
              ],
              const Divider(height: 22, color: kT),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Total TTC', style: titre(15)), Text(euros(c.total), style: titre(18))]),
            ]),
          ),
        ),
      ),
    );
  }
}
