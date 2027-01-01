import 'dart:async';
import 'package:flutter/foundation.dart';
import 'api.dart';

/// Chiffres de l'Accueil et pastilles du menu — mêmes sources et mêmes règles que la Gestion web (nouvelle-gestion/accueil.js)
class Chiffres {
  static final tic = ValueNotifier<int>(0);
  static int? mails, devisAtt, prod, produits, clients, commandes, chats, fournisseurs, rachat;
  static double? caJ, caS, caM, caJ0, caS0, caM0; // 0 = même période juste avant
  static DateTime? jRef, sRef0, mRef0, mRef1; // pour les libellés « vs … »
  // Accueil allégé (maquette 2.2-Z6 v2) : listes de « À faire maintenant »
  static List<Map> aProduire = [], pretes = [], facRetard = [], rdvAFaire = [], avisAValider = [];
  static double? aEncaisser;
  static Timer? _t;

  static void demarrer() {
    charger();
    _t?.cancel();
    _t = Timer.periodic(const Duration(minutes: 2), (_) => charger());
  }

  static void _maj() => tic.value++;
  static bool _vrai(dynamic x) => x != null && x != false && x != '' && x != 0;

  static String iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// CA encaissé TTC d'une période, calculé par le serveur comme les déclarations
  static Future<double?> ca(DateTime debut, DateTime fin) async {
    final r = await Api.get('/api/documents-v2/declarations?debut=${iso(debut)}&fin=${iso(fin)}');
    if (!r.ok || r.json is! Map) return null;
    final u = (r.json as Map)['urssaf'];
    if (u is! Map) return null;
    final v = u['totalTTC'] ?? u['totalHT'];
    return v is num ? v.toDouble() : double.tryParse('$v');
  }

  static Future<void> charger() async {
    if (!Api.connecte) return;
    final auj = DateTime.now();
    final a = DateTime(auj.year, auj.month, auj.day);
    final lun = a.subtract(Duration(days: a.weekday - 1));
    final deb = DateTime(a.year, a.month, 1);
    // Période d'avant, à la même date : même jour la semaine dernière ; lundi → même jour la semaine dernière ; 1er → même jour du mois d'avant
    final j0 = a.subtract(const Duration(days: 7));
    final lun0 = lun.subtract(const Duration(days: 7));
    final debM0 = DateTime(a.year, a.month - 1, 1);
    final finM0 = DateTime(debM0.year, debM0.month, a.day.clamp(1, DateTime(debM0.year, debM0.month + 1, 0).day));
    jRef = j0;
    sRef0 = lun0;
    mRef0 = debM0;
    mRef1 = finM0;

    unawaited(Api.get('/caisse/api/inbox/status').then((r) {
      final j = r.json;
      mails = r.ok && j is Map && j['configured'] == true ? (j['unseen'] as num?)?.toInt() ?? 0 : null;
      _maj();
    }));
    unawaited(Api.get('/api/serveur/etat').then((r) {
      final d = r.ok && r.json is Map ? (r.json as Map)['donnees'] : null;
      if (d is Map) {
        produits = (d['produitsV2'] as num?)?.toInt();
        clients = (d['clientsV2'] as num?)?.toInt();
        commandes = (d['commandes'] as num?)?.toInt();
      }
      _maj();
    }));
    unawaited(Api.get('/caisse/api/devis-manuel').then((r) {
      final l = r.ok && r.json is Map ? (r.json as Map)['devis'] : null;
      if (l is List) devisAtt = l.whereType<Map>().where((d) => d['statut'] == 'attente' && '${d['envoyeLe'] ?? ''}'.isNotEmpty).length;
      _maj();
    }));
    // En production = ni terminée, ni prête, ni client prévenu (même règle que la Gestion web)
    unawaited(Future.wait([Api.get('/api/production-v2/commandes'), Api.get('/caisse/api/production-suivi')]).then((x) {
      final l = x[0].ok && x[0].json is Map ? (x[0].json as Map)['commandes'] : null;
      final sv = x[1].ok && x[1].json is Map && (x[1].json as Map)['commandes'] is Map ? (x[1].json as Map)['commandes'] as Map : const {};
      // 30/12/2026 : sans le suivi de production (pas encore chargé au démarrage), on ne compte pas : sinon le badge montrait toutes les anciennes commandes (18) avant le bon chiffre
      if (l is List && x[1].ok) {
        prod = l.whereType<Map>().where((c) {
          final s = sv['site:${c['id']}'];
          final m = s is Map ? s : const {};
          return !_vrai(m['termine']) && !_vrai(m['supprimee']) && !_vrai(m['prevenu']) && !const ['terminee', 'prete', 'annulee', 'livree', 'retiree'].contains(c['statut']);
        }).length;
        final enCours = l.whereType<Map>().where((c) {
          final s = sv['site:${c['id']}'];
          final m = s is Map ? s : const {};
          return !_vrai(m['termine']) && !_vrai(m['supprimee']) && !const ['terminee', 'annulee', 'livree', 'retiree'].contains(c['statut']);
        }).toList();
        bool pret(Map c) {
          final s = sv['site:${c['id']}'];
          return c['statut'] == 'prete' || (s is Map && _vrai(s['prevenu']));
        }
        aProduire = enCours.where((c) => !pret(c)).toList()..sort((a, b) => '${a['date'] ?? ''}'.compareTo('${b['date'] ?? ''}'));
        pretes = enCours.where(pret).toList();
      }
      _maj();
    }));
    // Fournisseurs : commandes à réceptionner (pastille du menu)
    unawaited(Api.get('/api/commandes-fournisseurs/admin').then((r) {
      final c = r.json is Map ? (r.json as Map)['compteurs'] : null;
      if (c is Map) fournisseurs = (c['aReceptionner'] as num?)?.toInt();
    }));
    // Rachat de cartouches : vides à contrôler (pastille du menu)
    unawaited(Api.get('/api/rachat/admin').then((r) {
      final l = r.json is Map ? (r.json as Map)['aControler'] : null;
      if (l is List) rachat = l.length;
    }));
    // À encaisser : factures pas encore payées (hors différé en cours) ; en retard = plus de 30 jours
    unawaited(Api.get('/api/documents-v2').then((r) {
      final l = r.ok && r.json is Map ? (r.json as Map)['documents'] : null;
      if (l is List) {
        final a = l.whereType<Map>().where((d) => d['type'] == 'facture' && d['statut'] != 'confirmee' && !(d['differe'] is Map && !_vrai((d['differe'] as Map)['cloture']))).toList();
        double reste(Map d) => ((d['totaux'] is Map ? (d['totaux'] as Map)['reste'] : 0) as num? ?? 0).toDouble();
        aEncaisser = a.fold<double>(0, (t, d) => t + reste(d));
        facRetard = a.where((d) {
          final t = DateTime.tryParse('${d['echeance'] ?? d['date'] ?? ''}');
          return t != null && DateTime.now().difference(t).inDays > 30;
        }).toList();
      }
      _maj();
    }));
    // Avis laissés par les clients après leur commande : à valider avant d'apparaître sur le site et l'appli
    unawaited(Api.get('/caisse/api/avis-clients').then((r) {
      final l = r.ok && r.json is Map ? (r.json as Map)['avis'] : null;
      if (l is List) avisAValider = l.whereType<Map>().where((a) => a['statut'] == 'a_valider').toList();
      _maj();
    }));
    // Rendez-vous : à confirmer, ou prévus aujourd'hui
    unawaited(Api.get('/caisse/api/rdv-demandes').then((r) {
      if (r.ok && r.json is List) {
        final auj = iso(DateTime.now());
        rdvAFaire = (r.json as List).whereType<Map>().where((x) => !const ['annule', 'refuse', 'termine'].contains(x['statut']) && (x['statut'] == 'demande' || '${x['date'] ?? ''}'.startsWith(auj))).toList();
      }
      _maj();
    }));
    unawaited(Api.get('/api/chat-atelier').then((r) {
      final l = r.ok && r.json is Map ? (r.json as Map)['conversations'] : null;
      if (l is List) chats = l.whereType<Map>().where((c) => ((c['nonLus'] as num?) ?? 0) > 0).length;
      _maj();
    }));
    final res = await Future.wait([ca(a, a), ca(lun, a), ca(deb, a), ca(j0, j0), ca(lun0, j0), ca(debM0, finM0)]);
    caJ = res[0];
    caS = res[1];
    caM = res[2];
    caJ0 = res[3];
    caS0 = res[4];
    caM0 = res[5];
    _maj();
  }
}
