import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'connexion.dart';
import 'shell.dart';
import 'notif.dart';
import 'push.dart';
import 'alerte.dart';
import 'miseajour.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GestionAtelierMika());
  Future.delayed(const Duration(seconds: 4), () => MiseAJour.verifier(() => cleNav.currentContext, 'de la Gestion'));
  Notif.demarrer();
  Api.init().then((_) => Push.demarrer());
}

class GestionAtelierMika extends StatefulWidget {
  const GestionAtelierMika({super.key});
  @override
  State<GestionAtelierMika> createState() => _GState();
}

class _GState extends State<GestionAtelierMika> {
  bool pret = false;
  bool connecte = false;

  @override
  void initState() {
    super.initState();
    Api.init().then((_) => setState(() { pret = true; connecte = Api.connecte; }));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: cleNav,
        title: 'Gestion de Atelier Mika',
        debugShowCheckedModeBanner: false,
        theme: theme(),
        home: !pret
            ? const Scaffold(backgroundColor: kN, body: Center(child: CircularProgressIndicator(color: kV)))
            : connecte
                ? Shell(onDeconnexion: () => setState(() => connecte = false))
                : Connexion(onOk: () => setState(() => connecte = true)),
      );
}
