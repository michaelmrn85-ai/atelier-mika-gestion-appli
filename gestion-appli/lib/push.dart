import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'alerte.dart';

/// Notifications instantanées de la Gestion (Firebase) : nouvelle commande, message du chat, rendez-vous…
/// Sans Firebase (fichier absent), l'appli garde la vérification toutes les 15 minutes.
class Push {
  static bool _pret = false;

  /// Un canal Android par type de notification : chacun apparaît dans les réglages du téléphone (Paramètres › Applis › Gestion › Notifications)
  static const canaux = [
    ['commande', 'Nouvelle commande'], ['paiement', 'Paiement en ligne à facturer'], ['devis', 'Devis accepté ou refusé'], ['rdv', 'Rendez-vous'],
    ['message', 'Messagerie du site'], ['chat', 'Chat, Atelier Live'], ['mail', 'Nouveau mail'], ['avis', 'Avis des clients'],
    ['fichiers', 'Fichiers reçus'], ['perenoel', 'Liste du Père Noël'], ['question', 'Questions et formulaires'],
    ['site', 'Visiteur sur le site'], ['appli', 'Visiteur dans l’appli'], ['panier', 'Visiteur qui commence une commande'], ['client', 'Client connecté'], ['alerte', 'Alerte serveur'],
  ];

  static Future<void> creerCanaux() async {
    try {
      final p = FlutterLocalNotificationsPlugin();
      await p.initialize(const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_m')));
      final a = p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await a?.createNotificationChannel(const AndroidNotificationChannel('atelier', 'Autres', importance: Importance.high));
      for (final c in canaux) {
        final doux = c[0] == 'site' || c[0] == 'appli';
        await a?.createNotificationChannel(AndroidNotificationChannel('am_${c[0]}', c[1], importance: doux ? Importance.defaultImportance : Importance.high));
      }
    } catch (_) {}
  }


  /// Toucher d'une notification : on ouvre directement la rubrique concernée
  static void _ouvrir(RemoteMessage m) => _versRubrique('${m.data['pref'] ?? ''}');
  static void _versRubrique(String pref) {
    const o = {'commande': 1, 'coord': 4, 'alerte': 0, 'paiement': 10, 'devis': 10, 'rdv': 3, 'message': 5, 'chat': 3, 'mail': 2, 'avis': 5, 'fichiers': 1, 'perenoel': 5, 'question': 5, 'site': 13, 'appli': 13, 'panier': 13, 'client': 13};
    final n = o[pref];
    if (n == null) return;
    cleNav.currentState?.popUntil((r) => r.isFirst);
    Alertes.onglet.value = n;
  }

  static Future<void> demarrer() async {
    await creerCanaux();
    try {
      await Firebase.initializeApp();
      _pret = true;
      final p = FlutterLocalNotificationsPlugin();
      await p.initialize(const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_m')), onDidReceiveNotificationResponse: (r) => _versRubrique(r.payload ?? ''));
      await p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(const AndroidNotificationChannel('atelier', 'Atelier Mika', importance: Importance.high));
      FirebaseMessaging.onMessageOpenedApp.listen(_ouvrir);
      final premier = await FirebaseMessaging.instance.getInitialMessage();
      if (premier != null) Future.delayed(const Duration(seconds: 1), () => _ouvrir(premier));
      await FirebaseMessaging.instance.requestPermission();
      FirebaseMessaging.instance.onTokenRefresh.listen((_) => enregistrer());
      // Appli ouverte : Android n'affiche pas seul la notification, on la montre nous-mêmes
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n == null) return;
        p.show(m.hashCode, n.title, n.body, const NotificationDetails(android: AndroidNotificationDetails('atelier', 'Atelier Mika', importance: Importance.high, priority: Priority.high, icon: '@drawable/ic_stat_m')), payload: '${m.data['pref'] ?? ''}');
      });
      await enregistrer();
      await Alertes.demarrer();
    } catch (_) {}
  }

  /// À appeler après chaque connexion (et au démarrage) : le serveur sait alors où envoyer les notifications
  static Future<void> enregistrer() async {
    if (!_pret || !Api.connecte) return;
    try {
      final t = await FirebaseMessaging.instance.getToken();
      if (t == null) return;
      final r = await Api.post('/caisse/api/push/fcm', {'token': t, 'appareil': 'Appli Gestion Android'});
      (await SharedPreferences.getInstance()).setBool('fcm_ok', r.ok);
    } catch (_) {}
  }

  /// Test de CE téléphone : renvoie un texte clair sur ce qui marche ou ce qui bloque
  static Future<String> tester() async {
    if (!_pret) return 'Firebase ne démarre pas sur ce téléphone : les notifications sont indisponibles.';
    try {
      final reg = await FirebaseMessaging.instance.getNotificationSettings();
      if (reg.authorizationStatus == AuthorizationStatus.denied) return 'Les notifications sont bloquées pour cette appli : Réglages Android, Applications, Gestion, Notifications.';
      final t = await FirebaseMessaging.instance.getToken();
      if (t == null) return 'Ce téléphone n’a pas reçu de jeton Firebase (Google Play Services ou réseau).';
      await enregistrer();
      final r = await Api.post('/caisse/api/push/test', {'token': t});
      if (!r.ok) return 'Le serveur a refusé le test : ${r.erreur}';
      final j = r.json is Map ? r.json as Map : {};
      if (j['inconnu'] == true) return 'Ce téléphone n’est pas enregistré sur le serveur. Reconnecte-toi puis réessaie.';
      if ((j['envoyes'] ?? 0) > 0) return 'Notification envoyée à ce téléphone. Si rien n’apparaît, ferme l’appli et refais le test.';
      return 'Le serveur a bien ce téléphone mais Google a refusé l’envoi (jeton périmé). Déconnecte-toi et reconnecte-toi.';
    } catch (e) {
      return 'Test impossible : $e';
    }
  }

  /// Réglages « Trafic et serveur » : le serveur n'envoie à ce téléphone que les notifications cochées
  static Future<bool> reglerTrafic(Map<String, bool> prefs) async {
    if (!_pret || !Api.connecte) return false;
    try {
      final t = await FirebaseMessaging.instance.getToken();
      if (t == null) return false;
      final r = await Api.post('/caisse/api/push/fcm/trafic', {'token': t, 'prefs': prefs});
      return r.ok;
    } catch (_) {
      return false;
    }
  }
}
