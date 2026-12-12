import 'api.dart';
import 'production_situation.dart';
import 'etapes.dart';

num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

class Cmd {
  final Map<String, dynamic> j;
  /// Dossiers rattachés à cette commande (même numéro, même client) : regroupés comme dans la Gestion web
  final List<Cmd> enfants = [];
  Cmd(this.j);
  String get id => '${j['id']}';
  String? get parentId => j['parentId'] == null || '${j['parentId']}'.isEmpty ? null : '${j['parentId']}';
  List<Map> get fichiers {
    final l = <Map>[];
    for (final c in [this, ...enfants]) {
      final f = c.j['fichiers'];
      if (f is List) l.addAll(f.whereType<Map>());
    }
    return l;
  }

  /// Clé de suivi de production (même clé que la Gestion web)
  String get cle => 'site:$id';
  Map get _suivi => (Donnees.suivi[cle] is Map) ? Donnees.suivi[cle] as Map : {};
  num imprime(String ligne) {
    final l = _suivi['lignes'];
    if (l is Map && l[ligne] is Map) return _n((l[ligne] as Map)['imprime']);
    return 0;
  }

  bool get appli => j['origine'] == 'appli';
  Map get suiviMap => _suivi;
  bool get cartouchesSeules => j['cartouches'] is Map && (j['cartouches'] as Map)['lignes'] is List && ((j['cartouches'] as Map)['lignes'] as List).isNotEmpty && fichiers.isEmpty;
  bool get circuitFourn => _suivi['fournisseur'] is Map || j['parcours'] == 'support' || cartouchesSeules;
  bool etapeFaite(String k) => _suivi['etapes'] is Map && (_suivi['etapes'] as Map)[k] != null;

  /// Onglets : Nouveau jusqu'à la validation des fichiers (ou au choix du fournisseur pour les cartouches), Terminé à l'archivage, En cours entre les deux
  String get statut {
    if (_suivi['termine'] != null || j['statutAtelier'] == 'terminee') return 'terminee';
    if (_suivi['colis'] != null || _suivi['prevenu'] != null || j['statutAtelier'] == 'prete') return 'prete';
    final f = _suivi['fournisseur'];
    if (f is Map && f['nom'] != null && (cartouchesSeules || '${f['etape']}' != 'a_commander')) return 'prete';
    if (!cartouchesSeules && (etapeFaite('verif') || etapeFaite('bat') || etapeFaite('fichiers') || etapeFaite('finition'))) return 'prete';
    return 'en_cours';
  }

  String get nom => '${j['nomClient'] ?? ''}'.trim().isEmpty ? 'Client' : '${j['nomClient']}'.trim();
  /// Numéro lisible (CMDWEB001…) donné par le serveur, le même que dans la Gestion web
  String get ref => '${Donnees.numeros[id] ?? j['id']}';
  DateTime? get date {
    DateTime? d(dynamic v) => DateTime.tryParse('${v ?? ''}')?.toLocal();
    final p = j['paiement'];
    return (p is Map ? d(p['payeLe']) : null) ?? d(j['confirmeLe']) ?? d(j['dateConfirmation']) ?? d(j['dateCreation']);
  }
  /// Commande réellement passée : confirmée ET payée ou validée (comme la Gestion web) ; paniers abandonnés et paiements non faits ne comptent pas
  bool get confirmee => j['statutClient'] == 'confirme';
  bool get supprimee => _suivi['supprimee'] != null;
  bool estRange(Map<String, Cmd> m) => parentId != null && m[parentId] != null;
  /// Situation en Production, la même que dans la Gestion web : nouveau · production · retrait · livraison · termine
  String get situation => Situation.de(Donnees.prod[id] ?? {'id': id, 'statut': j['statutAtelier'] ?? 'en_cours'}, _suivi, Donnees.bats);
  bool get aTraiter => confirmee && situation == 'nouveau';

  /// Total TTC comme la Gestion web : les dossiers rattachés sont déjà dans « dossiers » (jamais comptés deux fois)
  num get total => _totalPropre;

  num get _totalImpression {
    final e = (j['estimation'] is Map) ? j['estimation'] as Map : {};
    var t = e['net'] != null ? _n(e['net']) : _n(e['total']);
    if (j['dossiers'] is List) {
      for (final d in j['dossiers'] as List) {
        if (d is Map) t += _n(d['net']);
      }
    }
    return t;
  }

  num get _totalPropre {
    final e = (j['estimation'] is Map) ? j['estimation'] as Map : {};
    var t = e['net'] != null ? _n(e['net']) : _n(e['total']);
    final produits = j['parcours'] == 'cartouches';
    if (j['cartouches'] is Map && !produits) t += _n((j['cartouches'] as Map)['total']);
    if (j['dossiers'] is List) {
      for (final d in j['dossiers'] as List) {
        if (d is Map) t += _n(d['net']);
      }
    }
    for (final k in ['codeRemise', 'remiseFidelite', 'bonBienvenue']) {
      if (!produits && j[k] is Map) t -= _n((j[k] as Map)['montant']);
    }
    if (j['livraison'] is Map) t += _n((j['livraison'] as Map)['frais']);
    return t < 0 ? 0 : (t * 100).round() / 100;
  }

  String get description {
    final p = <String>[];
    final f = fichiers;
    if (f.isNotEmpty) p.add('${f.length} fichier${f.length > 1 ? 's' : ''}');
    if (j['service'] is Map && (j['service'] as Map)['libelle'] != null) p.add('${(j['service'] as Map)['libelle']}');
    if (j['support'] is Map && (j['support'] as Map)['detail'] != null) p.add('${(j['support'] as Map)['detail']}');
    if (f.isNotEmpty && f.first['nomFichier'] != null) p.insert(0, '${f.first['nomFichier']}${f.length > 1 ? ' +${f.length - 1}' : ''}');
    return p.isEmpty ? 'Commande' : p.join(' · ');
  }

  String get retrait {
    if (j['modeRecuperation'] == 'atelier') return 'Retrait atelier ${j['dateRetrait'] ?? ''} ${j['heureRetrait'] ?? ''}'.trim();
    if (j['modeRecuperation'] == 'domicile') return 'Livraison à domicile';
    return j['modeRecuperation'] == null ? '' : 'Livraison ${j['modeRecuperation']}';
  }

  String get paiement {
    final p = j['paiement'];
    if (p is Map && p['etat'] == 'paye') return 'Payée en ligne';
    return 'À régler à l’atelier';
  }

  String get statutLibelle => Parcours.libelle(this);
}

class Conv {
  final Map<String, dynamic> j;
  Conv(this.j);
  String get id => '${j['id']}';
  String get nom => '${j['nom'] ?? 'Client'}';
  int get nonLus => _n(j['nonLus']).toInt();
  String get motif => '${j['motifLibelle'] ?? ''}';
}

class Donnees {
  static List<Cmd> commandes = [];
  static List<Conv> chats = [];
  static int mailNonLus = 0;
  static bool serveurOk = false;
  static Map<String, dynamic> suivi = {};
  static Map<String, dynamic> numeros = {};
  static Map<String, Map> prod = {};
  static Map bats = {};

  /// Recharge commandes et chat. Retourne false si la session a expiré.
  static Future<bool> charger() async {
    final sv = await Api.get('/caisse/api/production-suivi');
    if (sv.ok && sv.json is Map && sv.json['commandes'] is Map) suivi = Map<String, dynamic>.from(sv.json['commandes'] as Map);
    if (sv.ok && sv.json is Map && sv.json['numeros'] is Map) numeros = Map<String, dynamic>.from(sv.json['numeros'] as Map);
    final r = await Api.get('/api/orders');
    if (r.expiree) return false;
    // La liste de la Production est celle de la Gestion web (/api/production-v2/commandes) : mêmes commandes, aucune copie.
    final pv = r.ok ? await Api.get('/api/production-v2/commandes') : r;
    final idsProd = <String>{};
    prod = {};
    if (pv.ok && pv.json is Map && pv.json['commandes'] is List) {
      for (final x in pv.json['commandes'] as List) {
        if (x is Map && x['id'] != null) {
          idsProd.add('${x['id']}');
          prod['${x['id']}'] = x;
        }
      }
    }
    final bt = pv.ok ? await Api.get('/caisse/api/bat-v2') : pv;
    bats = bt.ok && bt.json is Map && bt.json['bats'] is Map ? bt.json['bats'] as Map : {};
    serveurOk = r.ok && pv.ok;
    if (!serveurOk) {
      // serveur en panne : aucune copie gardée (pas de serveur, pas de fonctionnement)
      commandes = [];
      chats = [];
      suivi = {};
      numeros = {};
      prod = {};
      bats = {};
      mailNonLus = 0;
    }
    if (serveurOk && r.json is List) {
      final toutes = [for (final x in r.json as List) if (x is Map<String, dynamic>) Cmd(x)];
      final parId = {for (final c in toutes) c.id: c};
      // les dossiers rattachés se rangent sous leur commande ; paniers abandonnés, bons cadeaux et devis ne comptent pas (comme la Gestion web)
      for (final c in toutes) {
        final p = c.parentId == null ? null : parId[c.parentId];
        if (p != null) p.enfants.add(c);
      }
      commandes = toutes.where((c) => idsProd.contains(c.id) && !c.supprimee).toList()
        ..sort((a, b) => (b.date ?? DateTime(2000)).compareTo(a.date ?? DateTime(2000)));
    }
    final c = await Api.get('/api/chat-atelier');
    if (c.ok && c.json is Map && c.json['conversations'] is List) {
      chats = [for (final x in c.json['conversations'] as List) if (x is Map<String, dynamic>) Conv(x)];
    }
    final m = await Api.get('/caisse/api/inbox/status');
    if (m.ok && m.json is Map) mailNonLus = _n(m.json['unseen']).toInt();
    return true;
  }

  static Future<void> rechargerSuivi() async {
    final sv = await Api.get('/caisse/api/production-suivi');
    if (sv.ok && sv.json is Map && sv.json['commandes'] is Map) suivi = Map<String, dynamic>.from(sv.json['commandes'] as Map);
  }

  static List<Cmd> parOrigine(String o) => o == 'a' ? commandes.where((c) => c.appli).toList() : o == 's' ? commandes.where((c) => !c.appli).toList() : commandes;
  static int aTraiter(String o) => parOrigine(o).where((c) => c.aTraiter).length;
  static int messages(String o) => chats.where((c) => c.nonLus > 0).length;

  static num aujourdhui(String o) {
    final n = DateTime.now();
    return parOrigine(o).where((c) => c.date != null && c.date!.year == n.year && c.date!.month == n.month && c.date!.day == n.day).fold<num>(0, (s, c) => s + c.total);
  }
}
