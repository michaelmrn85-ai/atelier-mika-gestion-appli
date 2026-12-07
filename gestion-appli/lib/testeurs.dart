import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';

/// Inscriptions du formulaire « Testez l'appli » (atelier-mika.fr/testeurs-android.html)
class Testeurs extends StatefulWidget {
  const Testeurs({super.key});
  @override
  State<Testeurs> createState() => _TesteursState();
}

class _TesteursState extends State<Testeurs> {
  List? l;
  String? err;

  @override
  void initState() {
    super.initState();
    Api.get('/caisse/api/testeurs-android').then((r) {
      if (!mounted) return;
      setState(() {
        if (r.ok && r.json is List) {
          l = (r.json as List).reversed.toList();
        } else {
          err = r.erreur;
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BarreHaut('Testeurs Android', retour: true),
        body: l == null && err == null
            ? const Center(child: CircularProgressIndicator(color: kN))
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (err != null) Text(err!, style: texte(14, c: const Color(0xFFDC2626))),
                Text('${l?.length ?? 0} inscrit${(l?.length ?? 0) > 1 ? 's' : ''}', style: titre(18)),
                const SizedBox(height: 4),
                Text('À ajouter dans Google Play Console (testeurs internes) et dans Google Cloud (utilisateurs test).', style: texte(13, c: kG)),
                const SizedBox(height: 12),
                for (final t in l ?? [])
                  if (t is Map)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${t['prenom'] ?? ''} ${t['nom'] ?? ''}'.trim(), style: texte(15, w: FontWeight.w700)),
                        SelectableText('Gmail Play Store : ${t['gmail'] ?? ''}', style: texte(13.5)),
                        Text('${t['email'] ?? ''}${(t['modele'] ?? '') != '' ? ' · ${t['modele']}' : ''}', style: texte(13, c: kG)),
                        if ('${t['message'] ?? ''}'.isNotEmpty) Text('${t['message']}', style: texte(13, c: kG)),
                      ]),
                    ),
              ]),
      );
}
