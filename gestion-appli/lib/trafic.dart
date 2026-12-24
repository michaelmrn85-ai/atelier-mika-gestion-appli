import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'api.dart';
import 'j_commun.dart';
import 'theme.dart';

/// Trafic et serveur (maquette 2.0-J validée le 23/12/2026) : qui est là en ce moment, où il en est dans sa commande,
/// et le serveur en un coup d'œil.

const _etapes = ['Accueil', 'Produit', 'Fichier', 'Réglages', 'Panier', 'Payé'];

/// Étape du serveur (0 Accueil … 4 Panier, 5 Validation, 6 Terminé) → bande de 6 étapes de la maquette
int _etapeBande(Map v) {
  final e = (v['etape'] as num?)?.toInt() ?? 0;
  if (v['fini'] == true || e >= 6) return 6;
  return e >= 5 ? 4 : e;
}

class Tf extends ChangeNotifier {
  static final e = Tf();
  int onglet = 0;
  Map? live, etat;
  List<Map> histo = [];
  int? latence;
  DateTime? majLe;
  String? erreur;
  Timer? _t;
  int abonnes = 0;

  void maj() => notifyListeners();

  void demarrer() {
    abonnes++;
    if (abonnes > 1) return;
    charger();
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 10), (_) => charger(leger: true));
  }

  void arreter() {
    abonnes--;
    if (abonnes <= 0) {
      abonnes = 0;
      _t?.cancel();
    }
  }

  Future<void> charger({bool leger = false}) async {
    final t0 = DateTime.now();
    final p = await Api.get('/api/serveur/ping');
    latence = p.ok ? DateTime.now().difference(t0).inMilliseconds : null;
    final r = await Future.wait([Api.get('/api/trafic/live'), Api.get('/api/serveur/etat'), if (!leger || histo.isEmpty) Api.get('/api/stats/historique')]);
    if (r[0].ok && r[0].json is Map) {
      live = r[0].json as Map;
      erreur = null;
      majLe = DateTime.now();
    } else {
      erreur = r[0].erreur;
    }
    if (r[1].ok && r[1].json is Map) etat = r[1].json as Map;
    if (r.length > 2 && r[2].ok && r[2].json is Map) histo = (((r[2].json as Map)['jours'] as List?) ?? []).whereType<Map>().toList();
    maj();
  }

  List<Map> get enLigne => ((live?['enLigne'] as List?) ?? []).whereType<Map>().toList();
  List<Map> get recents => ((live?['recents'] as List?) ?? []).whereType<Map>().toList();

  int? visites(DateTime d) {
    final k = jIso(d);
    for (final j in histo) {
      if (j['jour'] == k) return (j['visiteurs'] as num?)?.toInt();
    }
    return null;
  }
}

String _depuis(num? ms, num? now) {
  if (ms == null) return '';
  final s = (((now ?? DateTime.now().millisecondsSinceEpoch) - ms) / 1000).round();
  if (s < 60) return '${math.max(1, s)} s';
  if (s < 3600) return '${s ~/ 60} min';
  return '${s ~/ 3600} h ${(s % 3600) ~/ 60}';
}

String _ilYa(DateTime? d) {
  if (d == null) return '—';
  final s = DateTime.now().difference(d).inSeconds;
  if (s < 60) return 'il y a ${math.max(1, s)} s';
  if (s < 3600) return 'il y a ${s ~/ 60} min';
  return 'il y a ${s ~/ 3600} h';
}

class Trafic extends StatefulWidget {
  final bool large;
  const Trafic({super.key, required this.large});
  @override
  State<Trafic> createState() => _TraficState();
}

class _TraficState extends State<Trafic> {
  Tf get e => Tf.e;
  @override
  void initState() {
    super.initState();
    e.demarrer();
  }

  @override
  void dispose() {
    e.arreter();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final large = widget.large;
          final ong = JOnglets([('En direct', e.enLigne.length), ('Aujourd’hui', 0), ('Serveur', ((e.etat?['nbErreurs'] as num?) ?? 0).toInt())], e.onglet, (i) {
            e.onglet = i;
            e.maj();
          }, large: large);
          Widget corps;
          if (e.live == null) {
            corps = e.erreur != null ? JEtat(erreur: e.erreur, reessayer: e.charger) : const Center(child: ChargementM(legende: 'Je regarde qui est là…'));
          } else if (e.onglet == 0) {
            final gauche = [_kpis(large), const SizedBox(height: 12), ..._visiteurs(large)];
            corps = large
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 16, child: ListView(padding: const EdgeInsets.only(right: 4, bottom: 8), children: gauche)),
                    const SizedBox(width: 16),
                    Expanded(flex: 10, child: SingleChildScrollView(padding: const EdgeInsets.only(right: 6), child: _Serveur(large: true))),
                  ])
                : RefreshIndicator(color: kN, onRefresh: e.charger, child: ListView(children: gauche));
          } else if (e.onglet == 1) {
            corps = _Aujourdhui(large: large);
          } else {
            corps = ListView(children: [_Serveur(large: large, detail: true)]);
          }
          return JPage(large: large, onglets: ong, aide: 'Anonyme pour les visiteurs (ville approximative) ; le nom apparaît seulement si c’est un client connecté.', corps: corps);
        },
      );

  Widget _kpis(bool large) {
    final now = DateTime.now();
    final auj = (e.live?['aujourdhui'] as num?) ?? e.visites(now);
    final avant = e.visites(now.subtract(const Duration(days: 7)));
    final ev = jEvol(auj, avant, 'sem. dernière');
    final k = [
      JKpi(nombre(e.enLigne.length), 'en ce moment'),
      JKpi(nombre(auj), 'visites aujourd’hui', evol: large ? ev : null, baisse: ev?.startsWith('−') ?? false),
      if (large) JKpi(nombre((e.live?['nbPanier'] as num?) ?? 0), 'paniers'),
      if (large) JKpi(nombre((e.etat?['donnees'] as Map?)?['commandesJour'] as num?), 'commandes'),
    ];
    return JKpis(k);
  }

  List<Widget> _visiteurs(bool large) {
    final L = e.enLigne;
    if (L.isEmpty) return [Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text('Personne sur le site ni dans l’appli pour le moment.', textAlign: TextAlign.center, style: texte(14, c: kG, w: FontWeight.w600)))];
    return [for (final v in L) Padding(padding: const EdgeInsets.only(bottom: 10), child: _CarteVisiteur(v, maintenant: e.live?['maintenant'] as num?))];
  }
}

class _CarteVisiteur extends StatelessWidget {
  final Map v;
  final num? maintenant;
  const _CarteVisiteur(this.v, {this.maintenant});
  @override
  Widget build(BuildContext context) {
    final c = v['client'] as Map?;
    final nom = c != null && '${c['nom'] ?? ''}'.trim().isNotEmpty ? '${c['nom']}' : 'Visiteur';
    final appli = v['canal'] == 'appli';
    final lieu = [if ('${v['ville'] ?? ''}'.isNotEmpty) '${v['ville']}', if ('${v['pays'] ?? ''}'.isNotEmpty) '${v['pays']}'].join(', ');
    final src = '${v['source'] ?? ''}';
    final sous = [appli ? 'Appli' : 'Site', if (lieu.isNotEmpty) lieu, if (src.isNotEmpty && src != 'direct') 'via $src', _depuis(v['depuis'] as num?, maintenant)].join(' · ');
    final et = _etapeBande(v);
    return JC(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          nom == 'Visiteur' ? Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(11), border: Border.all(color: kJBord, width: 1.5)), child: Text('?', style: titre(15, c: kG))) : JInitiales(nom),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nom, style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis),
              Row(children: [
                Icon(appli ? Icons.phone_iphone_rounded : Icons.language_rounded, size: 13, color: kG),
                const SizedBox(width: 4),
                Flexible(child: Text(sous, style: texte(12.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ]),
          ),
          const _PointLive(),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (var i = 0; i < _etapes.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i < et ? kV : i == et ? kN : kFond,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(_etapes[i], style: texte(11, c: i < et ? kN : i == et ? kV : const Color(0xFF8A9285), w: FontWeight.w800))),
              ),
            ),
          ],
        ]),
        if ('${v['ecran'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 6), Text('Sur : ${v['ecran']}${v['panier'] == true ? ' · panier rempli' : ''}', style: texte(12, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)],
        // Parcours : les pages vues, dans l'ordre (la dernière en gras = là où il est)
        if (v['parcours'] is List && (v['parcours'] as List).isNotEmpty) ...[
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'Parcours : ', style: texte(12, c: kG, w: FontWeight.w800)),
              for (final (i, p) in (v['parcours'] as List).whereType<Map>().indexed) ...[
                if (i > 0) TextSpan(text: '  ›  ', style: texte(12, c: kG)),
                TextSpan(text: '${p['nom'] ?? ''}', style: texte(12, c: i == (v['parcours'] as List).length - 1 ? kN : kG, w: i == (v['parcours'] as List).length - 1 ? FontWeight.w800 : FontWeight.w600)),
              ],
            ]),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ]),
    );
  }
}

class _PointLive extends StatefulWidget {
  const _PointLive();
  @override
  State<_PointLive> createState() => _PointLiveState();
}

class _PointLiveState extends State<_PointLive> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: .35, end: 1.0).animate(a),
        child: Container(width: 12, height: 12, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kMenuBord, width: 1.5))),
      );
}

class _Serveur extends StatelessWidget {
  final bool large, detail;
  const _Serveur({required this.large, this.detail = false});
  @override
  Widget build(BuildContext context) {
    final e = Tf.e, s = e.etat;
    final d = s?['disque'] as Map?;
    final tot = (d?['total'] as num?) ?? 0, lib = (d?['libre'] as num?) ?? 0;
    final pct = tot > 0 ? ((tot - lib) / tot * 100).round() : null;
    final sauv = DateTime.tryParse('${(s?['donnees'] as Map?)?['sauvegarde'] ?? ''}')?.toLocal();
    final enLigne = e.latence != null;
    Widget ligne(bool ok, String t, Widget sous, {bool alerte = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: ok ? (alerte ? kJOrFond : kV) : const Color(0xFFFDEDEB), shape: BoxShape.circle, border: Border.all(color: ok ? (alerte ? kJOrTexte : kN) : kJRouge, width: 1.5)),
              child: Icon(ok ? (alerte ? Icons.priority_high_rounded : Icons.check_rounded) : Icons.close_rounded, size: 15, color: ok ? (alerte ? kJOrTexte : kN) : kJRouge),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [t.contains('\u21C4') ? Text.rich(TextSpan(children: [TextSpan(text: t.split('\u21C4').first), const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.symmetric(horizontal: 3), child: Icon(Icons.sync_alt_rounded, size: 15))), TextSpan(text: t.split('\u21C4').last)]), style: titre(14.5)) : Text(t, style: titre(14.5)), const SizedBox(height: 2), sous])),
          ]),
        );
    String heureSauv() {
      if (sauv == null) return 'pas encore de sauvegarde';
      final a = DateTime.now();
      final h = '${sauv.hour.toString().padLeft(2, '0')}:${sauv.minute.toString().padLeft(2, '0')}';
      if (jIso(sauv) == jIso(a)) return '${sauv.hour < 7 ? 'cette nuit' : 'aujourd’hui'} à $h';
      if (jIso(sauv) == jIso(a.subtract(const Duration(days: 1)))) return 'hier à $h';
      return 'le ${jDate(sauv.toIso8601String())} à $h';
    }

    final vieille = sauv == null || DateTime.now().difference(sauv).inHours > 30;
    final liaisonOk = e.majLe != null && DateTime.now().difference(e.majLe!).inSeconds < 60;
    return JCarte(
      titre: 'Serveur',
      large: large,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ligne(enLigne, enLigne ? 'En ligne' : 'Hors ligne', Text(enLigne ? 'répond en ${(e.latence! / 1000).toStringAsFixed(1).replaceAll('.', ',')} s' : 'le serveur ne répond pas', style: texte(12.5, c: kG, w: FontWeight.w600))),
        ligne(
          pct != null,
          pct != null ? 'Disque $pct %' : 'Disque',
          pct == null
              ? Text('inconnu', style: texte(12.5, c: kG, w: FontWeight.w600))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(value: pct / 100, minHeight: 8, color: pct > 85 ? kJRouge : kV, backgroundColor: kFond)),
                  const SizedBox(height: 3),
                  Text('${(lib / 1073741824).toStringAsFixed(1).replaceAll('.', ',')} Go libres sur ${(tot / 1073741824).toStringAsFixed(0)} Go', style: texte(11.5, c: kG, w: FontWeight.w600)),
                ]),
          alerte: (pct ?? 0) > 85,
        ),
        ligne(sauv != null, 'Sauvegarde', Text(heureSauv(), style: texte(12.5, c: kG, w: FontWeight.w600)), alerte: vieille && sauv != null),
        ligne(liaisonOk, 'Liaison Gestion \u21C4 site et appli', Text('à jour ${_ilYa(e.majLe)}', style: texte(12.5, c: kG, w: FontWeight.w600))),
        if (detail && s != null) ...[
          const Divider(height: 18, color: Color(0xFFF0F2EE), thickness: 1.5),
          JLigne('Mémoire utilisée', '${s['memoire']?['rssMo'] ?? '—'} Mo'),
          JLigne('Démarré', jDateHeure('${s['demarreLe'] ?? ''}')),
          JLigne('Version en ligne', '${s['commit'] ?? '—'}'.isEmpty ? '—' : '${s['commit']}'),
          JLigne('Erreurs récentes', nombre(s['nbErreurs'] as num?), dernier: true),
          for (final er in ((s['erreurs'] as List?) ?? []).whereType<Map>().where((x) => x['niveau'] == 'erreur').take(5))
            Padding(padding: const EdgeInsets.only(top: 4), child: Text('• ${jDateHeure('${er['t'] ?? er['at'] ?? ''}')} ${er['message'] ?? er['msg'] ?? ''}', style: texte(12, c: kJRouge, w: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
        ],
      ]),
    );
  }
}

class _Aujourdhui extends StatelessWidget {
  final bool large;
  const _Aujourdhui({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Tf.e;
    final hs = ((e.live?['heures'] as List?) ?? []).whereType<Map>().toList();
    final mx = math.max(1, hs.fold<num>(0, (m, x) => math.max(m, (x['n'] as num?) ?? 0)));
    final R = e.recents;
    final abandons = R.where((v) => v['panier'] == true && v['fini'] != true).length;
    // 14 derniers jours
    final now = DateTime.now();
    final jours = [for (var i = 13; i >= 0; i--) now.subtract(Duration(days: i))];
    final vals = [for (final d in jours) e.visites(d) ?? 0];
    final mj = math.max(1, vals.fold<int>(0, math.max));
    Widget barres(List<(String, num, bool)> l, num max) => SizedBox(
          height: 120,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final b in l)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(b.$2 > 0 ? '${b.$2}' : '', style: texte(10, c: kG, w: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Container(height: math.max(4, 80 * b.$2 / max).toDouble(), decoration: BoxDecoration(color: b.$3 ? kV : const Color(0xFFD7DDD2), borderRadius: const BorderRadius.vertical(top: Radius.circular(5)), border: b.$3 ? Border.all(color: kMenuBord, width: 1.5) : null)),
                    const SizedBox(height: 4),
                    Text(b.$1, style: texte(10, c: kG, w: FontWeight.w700)),
                  ]),
                ),
              ),
          ]),
        );
    final cartes = [
      JCarte(
        titre: 'Visiteurs des 12 dernières heures',
        large: large,
        child: hs.isEmpty ? Text('Pas encore de visite aujourd’hui.', style: texte(13.5, c: kG)) : barres([for (final (i, h) in hs.indexed) ('${h['h']}h', (h['n'] as num?) ?? 0, i == hs.length - 1)], mx),
      ),
      JCarte(
        titre: 'Les 14 derniers jours',
        large: large,
        child: barres([for (final (i, d) in jours.indexed) ('${d.day}', vals[i], i == jours.length - 1)], mj),
      ),
      JCarte(
        titre: 'Partis depuis moins de 15 min',
        large: large,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${R.length} visite${R.length > 1 ? 's' : ''}, dont $abandons avec un panier abandonné', style: texte(13.5, w: FontWeight.w600)),
          const SizedBox(height: 8),
          for (final v in R.take(8)) Padding(padding: const EdgeInsets.only(bottom: 8), child: _CarteVisiteur(v, maintenant: e.live?['maintenant'] as num?)),
        ]),
      ),
    ];
    return RefreshIndicator(
      color: kN,
      onRefresh: e.charger,
      child: ListView(children: [
        if (large)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: cartes[0]), const SizedBox(width: 16), Expanded(child: cartes[1])])
        else ...[cartes[0], const SizedBox(height: 12), cartes[1]],
        const SizedBox(height: 14),
        cartes[2],
      ]),
    );
  }
}
