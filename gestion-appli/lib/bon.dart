import 'package:flutter/material.dart';
import 'data.dart';
import 'viewer.dart';

class BonCommande extends StatelessWidget {
  final Cmd c;
  const BonCommande(this.c, {super.key});

  @override
  Widget build(BuildContext context) => Visionneuse(
        chemin: '/api/orders/${Uri.encodeComponent(c.id)}/bon-commande.pdf',
        nom: 'Bon de commande ${c.ref}.pdf',
        type: 'application/pdf',
      );
}
