import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'api.dart';
import 'push.dart';
import 'alerte.dart';

final _plugin = FlutterLocalNotificationsPlugin();
const _tache = 'am-verif';

@pragma('vm:entry-point')
void notifDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      await Notif.verifier();
    } catch (_) {}
    return true;
  });
}

/// Notifications sur le téléphone : une vérification toutes les 15 minutes (même appli fermée) signale
/// les nouvelles commandes à traiter et les nouveaux messages du chat. Elle s'arrête quand la session de la Gestion
/// expire (chaque nuit à 2 h) : il suffit de rouvrir l'appli et de se reconnecter.
class Notif {
  static Future<bool> actives() async => (await SharedPreferences.getInstance()).getBool('notif') ?? true;

  static Future<void> demarrer() async {
    try {
      await Workmanager().initialize(notifDispatcher);
      if (await actives()) {
        await Workmanager().registerPeriodicTask(_tache, _tache, frequency: const Duration(minutes: 15), constraints: Constraints(networkType: NetworkType.connected));
      } else {
        await Workmanager().cancelByUniqueName(_tache);
      }
    } catch (_) {}
  }

  static Future<bool> regler(bool on) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('notif', on);
    if (on) {
      await _init();
      final ok = await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      await demarrer();
      await Push.enregistrer();
      return ok ?? true;
    }
    await Push.desabonner();
    await demarrer();
    return true;
  }

  static Future<void> _init() async {
    await _plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: (reponse) => Alertes.aller(reponse.payload ?? ''),
    );
  }

  static Future<void> ouvrirAuDemarrage() async {
    try {
      await _init();
      final lancement = await _plugin.getNotificationAppLaunchDetails();
      if (lancement?.didNotificationLaunchApp == true) {
        await Alertes.aller(lancement?.notificationResponse?.payload ?? '');
      }
    } catch (_) {}
  }

  static Future<void> _montrer(int id, String t, String c, String canal, String nomCanal, String tag) async {
    await _init();
    await _plugin.show(id, t, c, NotificationDetails(android: AndroidNotificationDetails(canal, nomCanal, importance: Importance.high, priority: Priority.high)), payload: tag);
  }

  /// Les autres alertes de la Gestion web (messages, rendez-vous, devis du site, envois du mobile, avis).
  /// Même source que la cloche web (/caisse/api/nouveautes) et même état « lu / supprimé » partagé (/caisse/api/notifs-etat) :
  /// ce qui est déjà lu ou supprimé sur la Gestion web ne sonne pas sur le téléphone.
  static Future<void> _autres(SharedPreferences p) async {
    final r = await Api.get('/caisse/api/nouveautes');
    if (!r.ok || r.json is! Map) return;
    final ecartes = <String>{};
    final e = await Api.get('/caisse/api/notifs-etat');
    if (e.ok && e.json is Map) {
      for (final k in ['lus', 'supprimees']) {
        final l = e.json[k];
        if (l is List) ecartes.addAll(l.map((x) => '$x'));
      }
    }
    final j = r.json as Map;
    List liste(String k) => j[k] is List ? j[k] as List : const [];
    final items = <List<String>>[];
    for (final x in liste('messages')) {
      if (x is Map) items.add(['M${x['id']}', 'Message de ${x['nom'] ?? 'un client'}', '${x['extrait'] ?? ''}']);
    }
    for (final x in liste('rdvs')) {
      if (x is Map) items.add(['R${x['id']}', 'Rendez-vous demandé : ${x['nom'] ?? ''}', '${x['objet'] ?? x['quand'] ?? ''}']);
    }
    for (final x in liste('devis')) {
      if (x is Map) items.add(['D${x['id']}', '${x['etat'] == 'accepte' ? 'Devis accepté' : 'Devis refusé'} : ${x['nom'] ?? ''}', x['etat'] == 'accepte' ? 'Le client a signé : à lancer en production' : '']);
    }
    for (final x in liste('envois')) {
      if (x is! Map) continue;
      final nb = x['nb'] is num ? x['nb'] as num : 1;
      items.add(['EV${x['id']}', 'Reçu du mobile : $nb fichier${nb > 1 ? 's' : ''}', '${x['nom'] ?? ''}']);
    }
    for (final x in liste('avis')) {
      if (x is! Map) continue;
      final lib = '${x['libelle'] ?? ''}';
      items.add(['AV${x['id']}', lib.isEmpty ? 'Nouvel avis' : 'Nouvel avis : $lib', '${x['texte'] ?? ''}']);
    }
    final deja = p.getStringList('notif_autres');
    await p.setStringList('notif_autres', items.map((i) => i[0]).toList());
    if (deja == null) return;   // première vérification : on ne sonne pas pour l'existant
    final neufs = items.where((i) => !deja.contains(i[0]) && !ecartes.contains(i[0])).toList();
    if (neufs.isEmpty) return;
    await _montrer(3, neufs.length > 1 ? '${neufs.length} nouveautés' : neufs.first[1], neufs.length > 1 ? neufs.take(3).map((i) => i[1]).join(' · ') : neufs.first[2], 'alertes', 'Alertes', neufs.first[0]);
  }

  static Future<void> verifier() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    await Api.init();
    if (!Api.connecte || !await actives()) return;
    if (p.getBool('fcm_ok') ?? false) return;
    try {
      await _autres(p);   // messages, rendez-vous, devis, envois du mobile, avis : mêmes alertes que la cloche de la Gestion web
    } catch (_) {}
    final r = await Api.get('/api/orders');
    if (r.ok && r.json is List) {
      final ids = <String>{};
      final nouvelles = <Map>[];
      final deja = p.getStringList('notif_cmd');
      for (final x in r.json as List) {
        if (x is! Map) continue;
        final pere = x['parentId'];
        if (x['statutClient'] == 'confirme' && '${x['statutAtelier'] ?? 'en_cours'}' == 'en_cours' && (pere == null || '$pere'.isEmpty) && x['parcours'] != 'devis' && x['lienPaiement'] == null) {
          ids.add('${x['id']}');
          if (deja != null && !deja.contains('${x['id']}')) nouvelles.add(x);
        }
      }
      await p.setStringList('notif_cmd', ids.toList());
      if (nouvelles.isNotEmpty) {
        final n = nouvelles.first;
        final nom = '${n['nomClient'] ?? 'Client'}';
        await _montrer(1, nouvelles.length > 1 ? '${nouvelles.length} nouvelles commandes' : 'Nouvelle commande', nouvelles.length > 1 ? 'Dont celle de $nom' : '$nom · ${n['origine'] == 'appli' ? 'appli' : 'site'}', 'commandes', 'Commandes', 'O${n['id']}');
      }
    }
    final c = await Api.get('/api/chat-atelier');
    if (c.ok && c.json is Map && c.json['conversations'] is List) {
      var nonLus = 0;
      for (final x in c.json['conversations'] as List) {
        if (x is Map && x['nonLus'] is num && (x['nonLus'] as num) > 0) nonLus++;
      }
      final avant = p.getInt('notif_chat');
      await p.setInt('notif_chat', nonLus);
      if (avant != null && nonLus > avant) await _montrer(2, 'Nouveau message', nonLus == 1 ? 'Un client attend votre réponse' : '$nonLus clients attendent votre réponse', 'chat', 'Chat', 'L');
    }
  }
}
