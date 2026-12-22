import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'theme.dart';
import 'api.dart';

/// Connexion (identifiant, mot de passe, code de double authentification) — même accès que la Gestion web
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
    setState(() {
      occupe = true;
      err = null;
    });
    final e = await Api.connecter(id.text.trim(), mdp.text, code.text.trim());
    if (!mounted) return;
    if (e == null) {
      widget.onOk();
    } else {
      setState(() {
        occupe = false;
        err = e;
      });
    }
  }

  Widget _champ(String lib, TextEditingController c, {bool secret = false, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lib.toUpperCase(), style: etiquette(10.5)),
          const SizedBox(height: 5),
          TextField(
            controller: c,
            obscureText: secret,
            keyboardType: type,
            style: texte(15),
            onSubmitted: (_) => _go(),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: kGrisBtn,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kN,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
                Center(child: SvgPicture.asset('assets/logo/logo-long-blanc-vert.svg', height: 34)),
                const SizedBox(height: 12),
                Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(6)), child: Text('GESTION', style: etiquette(11, c: kN)))),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Text('Connexion', style: titre(21))]),
                    const SizedBox(height: 4),
                    Text('Réservée à l’atelier', style: texte(13.5, c: kG)),
                    const SizedBox(height: 16),
                    _champ('Identifiant', id),
                    _champ('Mot de passe', mdp, secret: true),
                    _champ('Code de double authentification (6 chiffres)', code, type: TextInputType.number),
                    if (err != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(err!, style: texte(13.5, c: const Color(0xFFDC2626), w: FontWeight.w700))),
                    occupe ? const SizedBox(height: 52, child: Center(child: CircularProgressIndicator(color: kN))) : BoutonVert('Me connecter', _go),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}
