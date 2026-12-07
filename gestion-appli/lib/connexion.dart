import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'theme.dart';
import 'api.dart';

class Connexion extends StatefulWidget {
  final VoidCallback onOk;
  const Connexion({super.key, required this.onOk});
  @override
  State<Connexion> createState() => _ConnexionState();
}

class _ConnexionState extends State<Connexion> {
  final id = TextEditingController(), mdp = TextEditingController(), code = TextEditingController();
  String? err;
  bool occupe = false;

  Future<void> _go() async {
    setState(() { occupe = true; err = null; });
    final e = await Api.connecter(id.text.trim(), mdp.text, code.text.trim());
    if (!mounted) return;
    if (e == null) {
      widget.onOk();
    } else {
      setState(() { occupe = false; err = e; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kN,
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const SizedBox(height: 30),
            Center(child: SvgPicture.asset('assets/logo/m-blanc-vert.svg', height: 64)),
            const SizedBox(height: 16),
            Center(child: Text('Gestion de Atelier Mika', style: titre(22, c: Colors.white))),
            const SizedBox(height: 6),
            Center(child: Text('Connexion réservée à l’atelier', style: texte(14, c: const Color(0xFFAAB3A6)))),
            const SizedBox(height: 26),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: Column(children: [
                champ('Identifiant', id),
                champ('Mot de passe', mdp, secret: true),
                champ('Code de double authentification', code, type: TextInputType.number, aide: '6 chiffres'),
                if (err != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(err!, style: texte(13.5, c: const Color(0xFFDC2626), w: FontWeight.w700))),
                occupe ? const SizedBox(height: 52, child: Center(child: CircularProgressIndicator(color: kN))) : BoutonVert('Me connecter', _go),
              ]),
            ),
          ]),
        ),
      );
}
