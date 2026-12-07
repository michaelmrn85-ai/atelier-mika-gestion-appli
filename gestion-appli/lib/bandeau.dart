import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';

/// Message affiché en haut de l'accueil de l'appli client : rien ne s'affiche s'il est décoché ou vide
class Bandeau extends StatefulWidget {
  const Bandeau({super.key});
  @override
  State<Bandeau> createState() => _BandeauState();
}

class _BandeauState extends State<Bandeau> {
  Map<String, dynamic>? h;
  bool actif = false, occupe = false;
  final t = TextEditingController(), x = TextEditingController();
  String? err;

  @override
  void initState() {
    super.initState();
    Api.get('/caisse/api/horaires').then((r) {
      if (!mounted) return;
      if (r.ok && r.json is Map) {
        h = Map<String, dynamic>.from(r.json as Map);
        final i = h!['info'] is Map ? h!['info'] as Map : {};
        setState(() {
          actif = i['actif'] == true;
          t.text = '${i['titre'] ?? ''}';
          x.text = '${i['texte'] ?? ''}';
        });
      } else {
        setState(() => err = r.erreur);
      }
    });
  }

  Future<void> _enregistrer() async {
    if (h == null) return;
    setState(() => occupe = true);
    h!['info'] = {'actif': actif, 'titre': t.text.trim(), 'texte': x.text.trim()};
    final r = await Api.post('/caisse/api/horaires', h!);
    if (!mounted) return;
    setState(() => occupe = false);
    message(context, r.ok ? 'Enregistré : l’appli le montre tout de suite.' : r.erreur);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BarreHaut('Bandeau d’information', retour: true),
        body: h == null && err == null
            ? const Center(child: CircularProgressIndicator(color: kN))
            : ListView(padding: const EdgeInsets.all(16), children: [
                Text('Quand c’est activé, ce message apparaît en haut de l’accueil de l’appli. Désactivé ou vide : rien ne s’affiche et la place est libérée.', style: texte(14, c: kG)),
                const SizedBox(height: 14),
                if (err != null) Text(err!, style: texte(14, c: const Color(0xFFDC2626), w: FontWeight.w700)),
                SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: kN, activeTrackColor: kV, title: Text('Afficher le message', style: texte(15, w: FontWeight.w700)), value: actif, onChanged: (v) => setState(() => actif = v)),
                const SizedBox(height: 8),
                champ('Titre', t, aide: 'Ex. : Fermé jeudi'),
                champ('Message', x, lignes: 4, aide: 'Votre message aux clients'),
                occupe ? const Center(child: CircularProgressIndicator(color: kN)) : BoutonVert('Enregistrer', h == null ? null : _enregistrer),
              ]),
      );
}
