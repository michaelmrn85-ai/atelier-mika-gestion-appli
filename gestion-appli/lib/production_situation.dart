/// Situation d'une commande en Production : exactement la logique de la Gestion web (production-v2.js).
/// Nouvelle · En production · Prête à retirer · En livraison · Terminée.
class Situation {
  static const noms = {'nouveau': 'Nouvelle', 'production': 'En production', 'retrait': 'Prête', 'livraison': 'En livraison', 'termine': 'Terminée'};
  static const ordre = ['nouveau', 'production', 'retrait', 'livraison', 'termine'];

  static Map _m(dynamic v) => v is Map ? v : const {};
  static bool _v(dynamic v) => v != null && v != false && '$v'.isNotEmpty;

  static bool _saison(Map l) => '${l['famille']}' == 'ephemere' && RegExp(r'^EPH', caseSensitive: false).hasMatch('${l['ref'] ?? ''}');

  static List<Map> _lignes(Map p) => [for (final x in (p['lignes'] is List ? p['lignes'] as List : const [])) if (x is Map) x];

  static bool _batAccepte(String id, Map bats) {
    final v = _m(bats[id])['versions'];
    if (v is! List || v.isEmpty) return false;
    final d = v.last;
    return d is Map && d['statut'] == 'accepte';
  }

  static bool fini(Map p, Map s) => s['termine'] != null || '${p['statut']}' == 'terminee';
  static bool dom(Map p) => '${p['mode']}' == 'domicile';

  static bool nouvelle(String statut, Map s) =>
      (statut.isEmpty || statut == 'en_cours') &&
      s['termine'] == null &&
      _m(s['etapes']).isEmpty &&
      !_v(s['prevenu']) &&
      !_v(s['fournisseur']) &&
      !_v(s['mr']) &&
      !_v(s['colis']);

  /// Les étapes de la commande : [identifiant, libellé, faite]
  static List<List<dynamic>> etapes(Map p, Map s, Map bats) {
    final e = _m(s['etapes']), f = _m(s['fournisseur']), mr = _m(s['mr']);
    final t = fini(p, s);
    final l = _lignes(p);
    final avecS = l.any(_saison);
    final avecP = l.isEmpty || l.any((x) => !_saison(x));
    final four = l.any((x) => !_saison(x) && ['support', 'ephemere', 'bache'].contains('${x['famille']}'));
    final base = <List<dynamic>>[
      ['bon', 'Bon de commande', _v(e['bon'])],
      if (avecP) ['fichiers', 'Validation des fichiers', _v(e['fichiers'])],
    ];
    final prep = <List<dynamic>>[if (avecS) ['preparation', 'Préparation de commande', _v(e['preparation'])]];
    final mid = <List<dynamic>>[];
    if (avecP) {
      if (four) {
        mid.addAll([
          ['choix', 'Choix du fournisseur', _v(f['verifie'])],
          ['commande', 'Commande fournisseur', _v(f['verifie']) && _v(f['etape']) && '${f['etape']}' != 'a_commander'],
          ['suivi', 'Suivi fournisseur', _v(e['attente'])],
        ]);
      } else {
        mid.addAll([
          ['bat', 'BAT', _v(e['bat']) || _batAccepte('${p['id']}', bats)],
          ['impression', 'Impression', _v(e['impression'])],
          ['finition', 'Finition', _v(e['finition'])],
        ]);
      }
    }
    final fin = dom(p)
        ? <List<dynamic>>[
            ['envoi', 'Étiquette et envoi', _v(mr['numero']) && _v(mr['clientPrevenuLe'])],
            ['livraison', 'Suivi de livraison', t],
          ]
        : <List<dynamic>>[
            ['prevenir', 'Prévenir le client', _v(s['prevenu'])],
            ['remise', 'Remise au client', t],
          ];
    return [...base, ...mid, ...prep, ...fin, ['archive', 'Archivé', t]];
  }

  static String de(Map p, Map s, Map bats) {
    if (fini(p, s)) return 'termine';
    final st = '${p['statut'] ?? 'en_cours'}';
    if (nouvelle(st, s)) return 'nouveau';
    if (st == 'prete') return dom(p) ? 'livraison' : 'retrait';
    final e = etapes(p, s, bats);
    final iFin = e.indexWhere((x) => x[0] == 'envoi' || x[0] == 'prevenir');
    if (e.take(iFin < 0 ? e.length : iFin).every((x) => x[2] == true)) return dom(p) ? 'livraison' : (_v(s['prevenu']) ? 'retrait' : 'production');
    return 'production';
  }

  /// Libellé de l'étape en cours
  static String etapeEnCours(Map p, Map s, Map bats) {
    final e = etapes(p, s, bats);
    final i = e.indexWhere((x) => x[2] != true);
    return '${e[i < 0 ? e.length - 1 : i][1]}';
  }
}
