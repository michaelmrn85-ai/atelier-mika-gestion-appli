import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'defilement.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'api.dart';
import 'connexion.dart';
import 'miseajour.dart';
import 'push.dart';
import 'shell.dart';
import 'theme.dart';
import 'visionneuse.dart';
import 'vers_telephone.dart';
import 'alerte_commande.dart';

/// Gestion d'Atelier Mika — version 2.0, reconstruite écran par écran à partir de la Gestion web (maquettes validées).
final cleNav = GlobalKey<NavigatorState>();

Future<void> main() async {
  DefilementDoux.installer(); // molette petit à petit
  WidgetsFlutterBinding.ensureInitialized();
  contexteVisionneuse = () => cleNav.currentContext;
  contexteGlobal = () => cleNav.currentContext;
  calqueGlobal = () => cleNav.currentState?.overlay;
  VersTel.contexte = () => cleNav.currentContext;
  AlerteCommande.contexte = () => cleNav.currentContext;   // 2.2-J : fenêtre « Nouvelle commande »   // 2.2-H : photos et scans demandés par le Chromebook
  // Radio : lecture en arrière-plan, avec lecture / pause dans la barre de notification Android
  try {
    await JustAudioBackground.init(androidNotificationChannelId: 'fr.ateliermika.gestion.radio', androidNotificationChannelName: 'Radio', androidNotificationOngoing: true, androidNotificationIcon: 'drawable/ic_stat_m');
  } catch (_) {}
  try { await Brouillons.charger(); } catch (_) {}   // Formulaires 2027
  runApp(const GestionAtelierMika());
  Future.delayed(const Duration(seconds: 4), () => MiseAJour.verifier(() => cleNav.currentContext, 'de la Gestion'));
  Api.init().then((_) => Push.demarrer());
}

class GestionAtelierMika extends StatefulWidget {
  const GestionAtelierMika({super.key});
  @override
  State<GestionAtelierMika> createState() => _GState();
}

class _GState extends State<GestionAtelierMika> {
  bool pret = false, connecte = false;

  @override
  void initState() {
    super.initState();
    Api.init().then((_) => setState(() {
          pret = true;
          connecte = Api.connecte;
        }));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: cleNav,
        title: 'Gestion Atelier Mika',
        debugShowCheckedModeBanner: false,
        // Tout en français : calendriers, choix de l'heure, copier/coller…
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        theme: theme(),
        builder: (context, child) => Stack(children: [
          if (child != null) Positioned.fill(child: child),
          Positioned.fill(
            child: ValueListenableBuilder<bool>(
              valueListenable: Api.serveurHs,
              builder: (_, hs, __) => hs && pret && connecte ? const ServiceIndisponible() : const SizedBox.shrink(),
            ),
          ),
        ]),
        home: !pret
            ? const Scaffold(backgroundColor: kN, body: Center(child: CircularProgressIndicator(color: kV)))
            : connecte
                ? Shell(onDeconnexion: () => setState(() => connecte = false))
                : Connexion(onOk: () => setState(() => connecte = true)),
      );
}

/// Pas de serveur, pas de fonctionnement : tant que la Gestion ne répond pas, l'appli n'affiche rien d'autre
class ServiceIndisponible extends StatefulWidget {
  const ServiceIndisponible({super.key});
  @override
  State<ServiceIndisponible> createState() => _ServiceIndisponibleState();
}

class _ServiceIndisponibleState extends State<ServiceIndisponible> {
  bool essai = false;

  Future<void> _reessayer() async {
    setState(() => essai = true);
    await Api.get('/api/compte/config');
    if (mounted) setState(() => essai = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 72, height: 72, decoration: const BoxDecoration(color: kPale, shape: BoxShape.circle), child: const Icon(Icons.cloud_off_outlined, size: 34, color: kN)),
                const SizedBox(height: 18),
                Text('Service momentanément indisponible', textAlign: TextAlign.center, style: titre(21)),
                const SizedBox(height: 8),
                Text('Le serveur ne répond pas pour le moment. Vérifiez votre connexion puis réessayez.', textAlign: TextAlign.center, style: texte(15, c: kG)),
                const SizedBox(height: 22),
                SizedBox(width: 240, child: BoutonVert(essai ? 'Connexion…' : 'Réessayer', essai ? null : _reessayer)),
              ]),
            ),
          ),
        ),
      );
}
