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

  static Future<void> demarrer() async {
    try {
      await Firebase.initializeApp();
      _pret = true;
      final p = FlutterLocalNotificationsPlugin();
      await p.initialize(const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_m')));
      await p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(const AndroidNotificationChannel('atelier', 'Atelier Mika', importance: Importance.high));
      await FirebaseMessaging.instance.requestPermission();
      FirebaseMessaging.instance.onTokenRefresh.listen((_) => enregistrer());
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
