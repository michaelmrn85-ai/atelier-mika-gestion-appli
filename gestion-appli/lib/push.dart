import 'dart:ui' show Color;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'menu.dart';
import 'vers_telephone.dart';
import 'alerte_commande.dart';
import 'notifs.dart';
import 'prisecommande.dart' show Prod;

/// Message silencieux reçu même appli fermée : une rubrique a été lue sur un autre appareil, on efface ici ses notifications
@pragma('vm:entry-point')
Future<void> fondFirebase(RemoteMessage m) async {
  final k = '${m.data['effacer'] ?? ''}';
  if (k.isNotEmpty) await Push.effacerLocal(k);
}

/// Notifications instantanées de la Gestion (Firebase). Bulle à la charte : fond noir, M blanc.
class Push {
  static bool _pret = false;

  /// Jeton de cet appareil (réglages et notification d'essai de Paramétrage › Notifications)
  static Future<String?> jeton() async {
    if (!_pret) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Une notification vient d'arriver (appli ouverte) : la cloche se recharge
  static final recu = ValueNotifier<int>(0);
  static final dernierEssai = ValueNotifier<DateTime?>(null);
  /// Bulle système du dernier essai : 'ok' (visible dans la zone en bas à droite), 'absente' (ChromeOS l'a masquée) ou le texte de l'erreur
  static final bulleEssai = ValueNotifier<String?>(null);

  /// 2.2-J : notifications autorisées sur cet appareil (Android / ChromeOS) ?
  static Future<bool?> autorisees() async {
    try {
      return await (await _plugin()).resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.areNotificationsEnabled();
    } catch (_) {
      return null;
    }
  }

  static Future<void> demanderAutorisation() async {
    try {
      await (await _plugin()).resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    } catch (_) {}
  }

  static const _icone = '@drawable/ic_stat_m';
  static const _noir = Color(0xFF0D0F0D);

  /// Un canal Android par type de notification (Paramètres › Applis › Gestion › Notifications)
  static const canaux = [
    ['commande', 'Nouvelle commande'], ['paiement', 'Paiement en ligne à facturer'], ['devis', 'Devis accepté ou refusé'], ['rdv', 'Rendez-vous'],
    ['message', 'Messagerie du site'], ['chat', 'Chat, Atelier Live'], ['mail', 'Nouveau mail'], ['avis', 'Avis des clients'],
    ['fichiers', 'Fichiers reçus'], ['perenoel', 'Liste du Père Noël'], ['question', 'Questions et formulaires'], ['mailing', 'Mailing ouvert ou cliqué'],
    ['site', 'Visiteur sur le site'], ['appli', 'Visiteur dans l’appli'], ['panier', 'Visiteur qui commence une commande'], ['client', 'Client connecté'], ['alerte', 'Alerte serveur'],
  ];

  static Future<FlutterLocalNotificationsPlugin> _plugin() async {
    final p = FlutterLocalNotificationsPlugin();
    await p.initialize(const InitializationSettings(android: AndroidInitializationSettings(_icone)), onDidReceiveNotificationResponse: (r) => _aller(r.payload ?? ''));
    return p;
  }

  static Future<void> creerCanaux() async {
    try {
      final a = (await _plugin()).resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await a?.createNotificationChannel(const AndroidNotificationChannel('atelier', 'Autres', importance: Importance.high));
      for (final c in canaux) {
        final doux = c[0] == 'site' || c[0] == 'appli' || c[0] == 'mailing';
        await a?.createNotificationChannel(AndroidNotificationChannel('am_${c[0]}', c[1], importance: doux ? Importance.defaultImportance : Importance.high));
      }
    } catch (_) {}
  }

  /// Toucher une notification : on ouvre directement la bonne rubrique
  static void _aller(String cle) {
    if (cle.isEmpty) return;
    if (cle.startsWith('tel:')) {   // 2.2-H : tâche envoyée par le Chromebook (signature, photo, scan)
      final m = cle.substring(4);
      if (m.isNotEmpty && m != 'telephone') Nav.aller(m);
      VersTel.sonner();
      return;
    }
    // 30/12/2026 : notification d'une commande = la commande s'ouvre directement dans la Production
    if (cle.startsWith('commande:')) {
      Nav.aller('productionv2');
      Prod.ouverte.value = cle.substring(9);
      Prod.e.charger();
      return;
    }
    Nav.aller(cle);
  }

  static String _destination(RemoteMessage m) {
    final tag = '${m.data['tag'] ?? ''}', menu = '${m.data['menu'] ?? ''}', url = '${m.data['url'] ?? ''}', pref = '${m.data['pref'] ?? ''}';
    if (tag.startsWith('tel-')) return 'tel:$menu';
    if (tag.startsWith('live-') || url.contains('prisecommande')) return 'prisecommande';
    if (RegExp(r'^ML\d+$').hasMatch(tag)) return 'mail:${tag.substring(2)}';
    if (pref == 'chat') return 'chat';
    final cmd = RegExp(r'^O(.+)$').firstMatch(tag) ?? RegExp(r'^bat-(.+)-\d+$').firstMatch(tag);
    if (cmd != null && (menu == 'productionv2' || pref == 'commande')) return 'commande:${cmd[1]}';
    if (menu.isNotEmpty) return cleRubrique(menu);
    return const {'commande': 'productionv2', 'fichiers': 'productionv2', 'paiement': 'factures', 'devis': 'devislist', 'rdv': 'chatrdv', 'chat': 'chat', 'mail': 'mail', 'message': 'formavis', 'avis': 'formavis', 'question': 'formavis', 'mailing': 'mailingnotif', 'site': 'trafserv', 'appli': 'trafserv', 'panier': 'trafserv', 'client': 'clientsv2'}[pref] ??
        'accueil';
  }

  /// Efface de ce téléphone les notifications d'un type (canal am_<type>)
  static Future<void> effacerLocal(String pref) async {
    try {
      final p = await _plugin();
      final a = p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      for (final n in await a?.getActiveNotifications() ?? <ActiveNotification>[]) {
        if (n.channelId == 'am_$pref' && n.id != null) await p.cancel(n.id!, tag: n.tag);
      }
    } catch (_) {}
  }

  static Future<void> demarrer() async {
    await creerCanaux();
    try {
      await Firebase.initializeApp();
      _pret = true;
      FirebaseMessaging.onBackgroundMessage(fondFirebase);
      final p = await _plugin();
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _aller(_destination(m)));
      final premier = await FirebaseMessaging.instance.getInitialMessage();
      if (premier != null) Future.delayed(const Duration(seconds: 1), () => _aller(_destination(premier)));
      await FirebaseMessaging.instance.requestPermission();
      FirebaseMessaging.instance.onTokenRefresh.listen((_) => enregistrer());
      // Appli ouverte : Android n'affiche pas seul la notification, on la montre nous-mêmes (même bulle noire au M blanc)
      FirebaseMessaging.onMessage.listen((m) {
        final k = '${m.data['effacer'] ?? ''}';
        if (k.isNotEmpty) {
          effacerLocal(k);
          return;
        }
        recu.value++;
        // 2.2-J : essai reçu ici, ou commande : la grande fenêtre s'ouvre tout de suite
        if ('${m.data['tag'] ?? ''}'.startsWith('test-')) {
          dernierEssai.value = DateTime.now();
          AlerteCommande.essai();
        } else if ('${m.data['pref'] ?? ''}' == 'commande') {
          Cloche.charger();
        }
        final n = m.notification;
        if (n == null) return;
        final pref = '${m.data['pref'] ?? ''}';
        final canal = canaux.any((c) => c[0] == pref) ? 'am_$pref' : 'atelier';
        final nom = canaux.firstWhere((c) => c[0] == pref, orElse: () => ['atelier', 'Autres'])[1];
        final essai = '${m.data['tag'] ?? ''}'.startsWith('test-');
        final id = m.hashCode & 0x7fffffff;
        () async {
          try {
            await p.show(id, n.title, n.body, NotificationDetails(android: AndroidNotificationDetails(canal, nom, importance: Importance.high, priority: Priority.high, icon: _icone, color: _noir)), payload: _destination(m));
          } catch (e) {
            // Icône refusée par l'appareil : on la montre quand même, avec l'icône de l'appli
            try {
              await p.show(id, n.title, n.body, NotificationDetails(android: AndroidNotificationDetails(canal, nom, importance: Importance.high, priority: Priority.high)), payload: _destination(m));
            } catch (e2) {
              if (essai) bulleEssai.value = '$e2';
              return;
            }
          }
          if (!essai) return;
          try {
            final a = p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
            final l = await a?.getActiveNotifications() ?? <ActiveNotification>[];
            bulleEssai.value = l.any((x) => x.id == id) ? 'ok' : 'absente';
          } catch (_) {
            bulleEssai.value = 'ok';
          }
        }();
      });
      await enregistrer();
    } catch (_) {}
  }

  /// À appeler après chaque connexion (et au démarrage) : le serveur sait alors où envoyer les notifications
  static Future<void> enregistrer() async {
    if (!_pret || !Api.connecte) return;
    try {
      final t = await FirebaseMessaging.instance.getToken();
      if (t == null) return;
      final r = await Api.post('/caisse/api/push/fcm', {'token': t, 'appareil': 'Appli Gestion 2.0 Android'});
      (await SharedPreferences.getInstance()).setBool('fcm_ok', r.ok);
    } catch (_) {}
  }
}
