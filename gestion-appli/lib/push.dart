import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'alerte.dart';
import 'api.dart';

class Push {
  static final etat = ValueNotifier<String>('Vérification périodique');
  static Future<void>? _demarrage;
  static bool _pret = false;

  static Future<void> demarrer() => _demarrage ??= _initialiser();

  static Future<void> _initialiser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fcm_ok', false);
    try {
      await Firebase.initializeApp();
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(const AndroidNotificationChannel('atelier', 'Gestion Atelier Mika', importance: Importance.high));
      _pret = true;
      FirebaseMessaging.instance.onTokenRefresh.listen((_) => enregistrer());
      await Alertes.demarrer();
      await _enregistrer();
    } catch (_) {
      etat.value = 'Vérification périodique';
    }
  }

  static Future<void> enregistrer() async {
    await demarrer();
    await _enregistrer();
  }

  static Future<void> _enregistrer() async {
    final prefs = await SharedPreferences.getInstance();
    var instantane = false;
    var message = 'Vérification périodique';
    try {
      if (_pret && Api.connecte && (prefs.getBool('notif') ?? true)) {
        final messaging = FirebaseMessaging.instance;
        final autorisation = await messaging.getNotificationSettings();
        if (autorisation.authorizationStatus == AuthorizationStatus.authorized ||
            autorisation.authorizationStatus == AuthorizationStatus.provisional) {
          final token = await messaging.getToken();
          if (token != null && Api.connecte && (prefs.getBool('notif') ?? true)) {
            final rep = await Api.post('/caisse/api/push/fcm', {
              'token': token,
              'appareil': 'Appli Gestion Android',
              'projet': Firebase.app().options.projectId,
            });
            instantane = rep.ok && rep.json is Map && rep.json['actif'] == true;
            if (rep.code == 400 && rep.json is Map && rep.json['erreur'] is String) {
              message = 'Vérification périodique · ' + (rep.json['erreur'] as String);
            }
          }
        } else if (autorisation.authorizationStatus == AuthorizationStatus.denied) {
          message = 'Notifications bloquées dans les réglages Android';
        }
      }
    } catch (_) {}
    instantane = instantane && Api.connecte && (prefs.getBool('notif') ?? true);
    await prefs.setBool('fcm_ok', instantane);
    etat.value = instantane ? 'Notifications instantanées enregistrées' : message;
  }

  static Future<void> desabonner() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fcm_ok', false);
    etat.value = 'Vérification périodique';
    if (!_pret) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && Api.connecte) {
        await Api.post('/caisse/api/push/fcm/desabonnement', {'token': token});
      }
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }
}
