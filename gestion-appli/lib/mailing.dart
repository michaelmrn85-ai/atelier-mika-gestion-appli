import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide showDialog, showModalBottomSheet;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'j_commun.dart';
import 'theme.dart';

/// Mailing et notifications (maquette 2.0-J validée le 23/12/2026) : un envoi en 4 étapes (pour qui, comment,
/// message, quand) avec l'aperçu du client à côté ; les envois programmés ; les résultats (ouvert, cliqué).

const _A = '/caisse/api';
const _play = 'https://play.google.com/store/apps/details?id=fr.ateliermika.app';
const _liens = [
  ('/', 'Accueil de l’appli'),
  ('/?famille=saison', 'Produits de saison'),
  ('/?famille=impression', 'Impression de documents'),
  ('/?famille=supports', 'Supports de com’'),
  ('/?famille=creation', 'Création graphique'),
  ('/compte', 'Mon compte'),
  (_play, 'Télécharger l’appli (Google Play)'),
];

class Mg extends ChangeNotifier {
  static final e = Mg();
  int onglet = 0;
  int etape = 0;
  // Pour qui (2.2-Z, 26/12/2026) : Clients, Associations Vendée, Contacts de Vendée ; les associations ne sont jamais cochées d'office
  List<Map> dest = [];
  List<Map> clientsL = [], contactsL = [], assosL = [];
  bool clientsOn = true, contactsOn = true, assosOn = false;
  // Mairies et intercommunalités (annuaire officiel, 01/01/2027) : jamais cochées d'office, mêmes départements que les associations
  List<Map> mairiesL = [];
  bool mairiesOn = false;
  List<Map> get mairiesDeps => mairiesL.where((a) => deps.contains('${a['dep']}')).toList();
  Map<String, int> get parDepM {
    final o = <String, int>{};
    for (final a in mairiesL) o['${a['dep']}'] = (o['${a['dep']}'] ?? 0) + 1;
    return o;
  }
  Map get parCat {
    final o = <String, int>{};
    for (final a in assosDeps) o['${a['cat']}'] = (o['${a['cat']}'] ?? 0) + 1;
    return o;
  }
  final Set<String> cats = {};
  // 2.2-Z2 : départements des associations (Vendée seule au départ)
  final Set<String> deps = {'85'};
  static const depsA = [('85', 'Vendée'), ('44', 'Loire-Atlantique'), ('49', 'Maine-et-Loire'), ('53', 'Mayenne'), ('72', 'Sarthe'), ('09', 'Ariège'), ('11', 'Aude'), ('12', 'Aveyron'), ('30', 'Gard'), ('31', 'Haute-Garonne'), ('32', 'Gers'), ('34', 'Hérault'), ('46', 'Lot'), ('48', 'Lozère'), ('65', 'Hautes-Pyrénées'), ('66', 'Pyrénées-Orientales'), ('81', 'Tarn'), ('82', 'Tarn-et-Garonne'), ('16', 'Charente'), ('17', 'Charente-Maritime'), ('19', 'Corrèze'), ('23', 'Creuse'), ('24', 'Dordogne'), ('33', 'Gironde'), ('40', 'Landes'), ('47', 'Lot-et-Garonne'), ('64', 'Pyrénées-Atlantiques'), ('79', 'Deux-Sèvres'), ('86', 'Vienne'), ('87', 'Haute-Vienne')];
  Map<String, int> get parDep {
    final o = <String, int>{};
    for (final a in assosL) o['${a['dep']}'] = (o['${a['dep']}'] ?? 0) + 1;
    return o;
  }
  List<Map> get assosDeps => assosL.where((a) => deps.contains('${a['dep']}')).toList();
  final zoneC = TextEditingController();
  static const catsA = ['Sport', 'Fêtes', 'École', 'Culture', 'Solidarité', 'Seniors', 'Loisirs', 'Autre'];
  String _sansAcc(String t) => t.toLowerCase().replaceAll(RegExp('[éèêë]'), 'e').replaceAll(RegExp('[àâä]'), 'a').replaceAll(RegExp('[îï]'), 'i').replaceAll(RegExp('[ôö]'), 'o').replaceAll(RegExp('[ùûü]'), 'u').replaceAll('ç', 'c');
  bool assosFiltreZone(Map a) {
    final z = zoneC.text.split(RegExp('[,;]')).map((x) => _sansAcc(x.trim())).where((x) => x.isNotEmpty).toList();
    final v = _sansAcc('${a['ville'] ?? ''}'), cp = '${a['cp'] ?? ''}';
    return z.isEmpty || z.any((t) => RegExp(r'^\d+$').hasMatch(t) ? cp.startsWith(t) : v.contains(t));
  }
  List<Map> get assosFiltrees {
    final z = zoneC.text.split(RegExp('[,;]')).map((x) => _sansAcc(x.trim())).where((x) => x.isNotEmpty).toList();
    return assosDeps.where((a) {
      if (cats.isNotEmpty && !cats.contains('${a['cat']}')) return false;
      if (z.isEmpty) return true;
      final v = _sansAcc('${a['ville'] ?? ''}'), cp = '${a['cp'] ?? ''}';
      return z.any((t) => RegExp(r'^\d+$').hasMatch(t) ? cp.startsWith(t) : v.contains(t));
    }).toList();
  }
  // Modèles Pros / Administrations 2027 : seulement ce type de clients et de contacts (null = tous)
  String? typeF;
  void recalculer() {
    final vus = <String>{}, out = <Map>[];
    bool garde(Map d) {
      if (typeF == null) return true;
      final t = '${d['type'] ?? ''}';
      return typeF == 'pro' ? (t == 'pro' || t == 'professionnel') : (t == 'admin' || t == 'administration');
    }
    for (final l in [if (clientsOn) clientsL.where(garde), if (contactsOn) contactsL.where(garde), if (assosOn) assosFiltrees, if (mairiesOn) mairiesDeps.where((a) => zoneC.text.trim().isEmpty || assosFiltreZone(a))]) {
      for (final d in l) {
        final m = '${d['to'] ?? ''}'.toLowerCase();
        if (m.isEmpty || vus.contains(m)) continue;
        vus.add(m);
        out.add(d);
      }
    }
    dest = out;
    maj();
  }
  Map exclus = const {};
  bool chargeAud = false;
  String? errAud;
  // Comment : 0 = automatique (notification pour ceux qui ont l'appli, mail pour les autres), 1 = mail seulement, 2 = notification seulement
  int mode = 0;
  int appareils = 0;
  bool fcm = false;
  // Message
  final titreC = TextEditingController();
  final corpsC = TextEditingController();
  final boutonC = TextEditingController(text: 'J’en profite');
  String lien = '/';
  bool assistant = false;
  // Mail en HTML (comme la Gestion web) : fichier .html choisi ou code collé
  bool enHtml = false;
  String html = '', htmlNom = '';
  final codeC = TextEditingController();
  Future<String?> choisirHtml() async {
    final r = await FilePicker.platform.pickFiles(withData: true, type: FileType.custom, allowedExtensions: ['html', 'htm']);
    final f = r?.files.firstOrNull;
    if (f?.bytes == null) return null;
    if (f!.bytes!.length > 400000) return 'Fichier HTML trop lourd (400 Ko maximum : mets les images en ligne, pas dans le fichier).';
    html = utf8.decode(f.bytes!, allowMalformed: true);
    htmlNom = f.name;
    codeC.text = html;
    maj();
    return null;
  }
  // Modèle « Associations 2027 » (maquette validée le 01/01/2027) : le mail des associations, prêt à envoyer ;
  // seules les associations sont cochées, et chacune reçoit son lien personnel de création de compte
  static const modeles = {
    'assos': ('associations-2027.html', 'Modèle Associations 2027', '2027 : −15 % toute l’année pour votre association'),
    'pro': ('pros-2027.html', 'Modèle Pros 2027', '2027 : −10 % toute l’année pour votre entreprise'),
    'admin': ('administrations-2027.html', 'Modèle Administrations 2027', '2027 : −10 % toute l’année pour votre collectivité'),
  };
  Future<String?> modele(String k) async {
    final m = modeles[k]!;
    try {
      final r = await http.get(Uri.parse('$base/mails/${m.$1}?v=${DateTime.now().millisecondsSinceEpoch}')).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return 'Modèle introuvable (code ${r.statusCode}).';
      html = utf8.decode(r.bodyBytes);
    } catch (_) {
      return 'Modèle introuvable : vérifie la connexion.';
    }
    htmlNom = m.$2;
    codeC.text = html;
    enHtml = true;
    mode = 1;
    titreC.text = m.$3;
    clientsOn = k != 'assos';
    contactsOn = k != 'assos';
    assosOn = k == 'assos';
    mairiesOn = k == 'admin';
    typeF = k == 'assos' ? null : k;
    recalculer();
    return null;
  }
  // Quand
  bool plusTard = false;
  DateTime quand = DateTime.now().add(const Duration(hours: 1));
  bool envoi = false;
  // Programmés et résultats
  List<Map> annonces = [];
  List<Map> campagnes = [];
  List<Map> resultats = [];
  String? resultat; // mail ouvert dans Résultats (id)
  int filtreR = 0;
  bool chargeListes = false;

  void maj() => notifyListeners();

  int get avecAppli => dest.where((d) => d['appli'] == true).length;
  int get nbMail => mode == 2 ? 0 : (mode == 0 ? dest.where((d) => d['appli'] != true).length : dest.length);
  bool get notif => mode != 1 && clientsOn;   // une notification ne va qu'aux clients qui ont l'appli

  Future<void> chargerAudience() async {
    chargeAud = true;
    maj();
    final r = await Future.wait([Api.get('$_A/mailing/audience?groupe=vendee'), Api.get('$_A/push/annonces'), Api.get('$_A/mailing/audience?groupe=assos&dep=85,44,49,53,72&objet=${Uri.encodeComponent('Annonce ${DateTime.now().millisecondsSinceEpoch}')}'), Api.get('$_A/mailing/audience?groupe=mairies&dep=${depsA.map((d) => d.$1).join(',')}')]);
    chargeAud = false;
    if (!r[0].ok || r[0].json is! Map) {
      errAud = r[0].erreur;
      return maj();
    }
    final j = r[0].json as Map;
    if (j['pret'] == false) {
      errAud = 'La liste des clients n’est pas encore prête. Réessaie dans un instant.';
      return maj();
    }
    errAud = null;
    final tous = ((j['destinataires'] as List?) ?? []).whereType<Map>().where((d) => d['source'] != 'France').toList();
    clientsL = tous.where((d) => d['source'] == 'client').toList();
    contactsL = tous.where((d) => d['source'] != 'client').toList();
    if (r[2].ok && r[2].json is Map) {
      assosL = (((r[2].json as Map)['destinataires'] as List?) ?? []).whereType<Map>().where((d) => d['deja'] != true).toList();
    }
    if (r[3].ok && r[3].json is Map) mairiesL = (((r[3].json as Map)['destinataires'] as List?) ?? []).whereType<Map>().toList();
    exclus = (j['exclus'] as Map?) ?? const {};
    recalculer();
    if (r[1].ok && r[1].json is Map) {
      final a = r[1].json as Map;
      fcm = a['actif'] == true;
      appareils = (a['appareils'] as num?)?.toInt() ?? 0;
      annonces = ((a['annonces'] as List?) ?? []).whereType<Map>().toList();
    }
    maj();
  }

  Future<void> chargerListes() async {
    chargeListes = true;
    maj();
    final r = await Future.wait([Api.get('$_A/push/annonces'), Api.get('$_A/mail/auto'), Api.get('$_A/campaigns')]);
    chargeListes = false;
    if (r[0].ok && r[0].json is Map) {
      final a = r[0].json as Map;
      fcm = a['actif'] == true;
      appareils = (a['appareils'] as num?)?.toInt() ?? 0;
      annonces = ((a['annonces'] as List?) ?? []).whereType<Map>().toList();
    }
    if (r[1].ok && r[1].json is Map) campagnes = (((r[1].json as Map)['campagnes'] as List?) ?? []).whereType<Map>().toList();
    if (r[2].ok && r[2].json is List) resultats = (r[2].json as List).whereType<Map>().toList();
    maj();
  }

  List<Map> get programmes => [
        ...annonces.where((a) => a['etat'] == 'planifie').map((a) => {...a, '_type': 'notif'}),
        ...campagnes.where((c) => c['statut'] == 'actif' || c['statut'] == 'pause').map((c) => {...c, '_type': 'mail'}),
      ];

  void nouveau() {
    onglet = 0;
    etape = 0;
    titreC.clear();
    html = '';
    htmlNom = '';
    typeF = null;
    codeC.clear();
    corpsC.clear();
    boutonC.text = 'J’en profite';
    lien = '/';
    plusTard = false;
    quand = DateTime.now().add(const Duration(hours: 1));
    maj();
    chargerAudience();
  }

  String? verifier(int jusqua) {
    if (jusqua >= 0 && dest.isEmpty && (mode != 2)) return 'Aucun destinataire : touche au moins une carte.';
    if (jusqua >= 1 && mode == 2 && !clientsOn) return 'Les notifications vont seulement aux clients de l’appli : touche la carte Clients.';
    if (jusqua >= 1) {
      if (notif && (!fcm || appareils == 0) && mode == 2) return 'Aucun téléphone client n’est inscrit aux notifications.';
    }
    if (jusqua >= 2) {
      final t = titreC.text.trim(), c = corpsC.text.trim();
      if (t.isEmpty) return 'Écris le titre.';
      final htmlMail = enHtml && mode != 2;
      if (htmlMail && html.trim().isEmpty) return 'Ajoute ton fichier HTML ou colle le code.';
      if (c.isEmpty && (!htmlMail || notif)) return htmlMail ? 'Écris le texte court de la notification.' : 'Écris le message.';
      if (notif && t.length > 80) return 'Le titre de la notification fait au plus 80 caractères (là : ${t.length}).';
      if (notif && c.length > 200) return 'Le message de la notification fait au plus 200 caractères (là : ${c.length}).';
    }
    if (jusqua >= 3 && plusTard && !quand.isAfter(DateTime.now().add(const Duration(minutes: 2)))) return 'Choisis une heure à venir.';
    return null;
  }

  Future<String?> aider() async {
    final t = corpsC.text.trim();
    assistant = true;
    maj();
    final r = await Api.post('$_A/assistant/texte', {
      'action': t.isEmpty ? 'rediger' : 'ameliorer',
      'consigne': t.isEmpty ? 'Écris un court message promotionnel (2 phrases) pour les clients, sur le sujet du titre.' : 'Garde moins de 200 caractères.',
      'ecran': 'Mailing et notifications',
      'champ': 'Message de la notification et du mail',
      'texte': t,
      'contexte': 'Titre : ${titreC.text.trim()}',
    });
    assistant = false;
    if (r.ok && r.json is Map && (r.json as Map)['texte'] is String) corpsC.text = '${(r.json as Map)['texte']}'.trim();
    maj();
    return r.ok ? null : r.erreur;
  }

  String _paris(DateTime d) => '${jIso(d)}T${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Future<String?> envoyer() async {
    final err = verifier(3);
    if (err != null) return err;
    envoi = true;
    maj();
    final t = titreC.text.trim(), c = corpsC.text.trim();
    final res = <String>[];
    String? echec;
    if (notif && fcm && appareils > 0) {
      final r = await Api.post('$_A/push/annonces', {'titre': t, 'corps': c, 'horaire': plusTard ? _paris(quand) : '', 'lien': lien, 'confirme': true});
      if (r.ok) {
        res.add('notification vers $appareils téléphone${appareils > 1 ? 's' : ''}');
      } else {
        echec = r.erreur;
      }
    }
    final mails = mode == 2 ? const <Map>[] : (mode == 0 ? dest.where((d) => d['appli'] != true).toList() : dest);
    if (echec == null && mails.isNotEmpty) {
      final r = await Api.post('$_A/mail/auto', {
        'subject': t,
        if (enHtml)
          'html': html
        else ...{
          'heading': t,
          'paragraphs': c.split(RegExp(r'\n\s*\n')).map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
          'buttonUrl': lien.startsWith('http') ? lien : 'https://atelier-mika.fr$lien',
          'buttonLabel': boutonC.text.trim().isEmpty ? 'Ouvrir' : boutonC.text.trim(),
        },
        'parJour': 200,
        'debut': 9,
        'fin': 18,
        if (plusTard) 'commenceLe': quand.toUtc().toIso8601String(),
        'destinataires': [for (final d in mails) {'to': d['to'], 'name': d['name'] ?? '', 'ref': d['ref'] ?? ''}],
      });
      if (r.ok) {
        res.add('${mails.length} mail${mails.length > 1 ? 's' : ''}');
      } else {
        echec = r.erreur;
      }
    }
    envoi = false;
    if (echec != null) {
      maj();
      return res.isEmpty ? echec : 'Envoyé en partie (${res.join(' + ')}) ; le reste a échoué : $echec';
    }
    if (res.isEmpty) {
      maj();
      return 'Rien à envoyer.';
    }
    final msg = '${plusTard ? 'Programmé' : 'C’est parti'} : ${res.join(' + ')}.';
    etape = 0;
    titreC.clear();
    corpsC.clear();
    onglet = plusTard ? 1 : 2;
    await chargerListes();
    return '✓$msg';
  }
}

class Mailing extends StatefulWidget {
  final bool large;
  const Mailing({super.key, required this.large});
  @override
  State<Mailing> createState() => _MailingState();
}

class _MailingState extends State<Mailing> {
  Mg get e => Mg.e;
  @override
  void initState() {
    super.initState();
    if (e.dest.isEmpty) e.chargerAudience();
    e.chargerListes();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final ong = JOnglets([('Nouvel envoi', 0), ('Programmés', e.programmes.length), ('Résultats', 0), ('Contacts', 0)], e.onglet, (i) {
            e.onglet = i;
            e.maj();
            if (i == 1 || i == 2) e.chargerListes();
          }, large: widget.large);
          final large = widget.large;
          Widget corps;
          if (e.onglet == 0) {
            corps = large
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 11, child: SingleChildScrollView(padding: const EdgeInsets.only(right: 6, bottom: 8), child: JCarte(child: _Envoi(large: true)))),
                    const SizedBox(width: 16),
                    Expanded(flex: 9, child: SingleChildScrollView(child: _Apercu())),
                  ])
                : ListView(children: [_Envoi(large: false), const SizedBox(height: 14), _Apercu()]);
          } else if (e.onglet == 1) {
            corps = _Programmes(large: large);
          } else if (e.onglet == 2) {
            corps = _Resultats(large: large);
          } else {
            corps = const _Contacts();
          }
          return JPage(
            large: large,
            onglets: ong,
            aide: 'Notification pour ceux qui ont l’appli, mail pour les autres : un seul message, la Gestion choisit toute seule.',
            corps: corps,
            basTel: e.onglet == 0 ? null : JBouton('Nouvel envoi', e.nouveau, ic: Icons.add_rounded, style: JStyle.vert, haut: 50, plein: true),
          );
        },
      );
}

class _Envoi extends StatelessWidget {
  final bool large;
  const _Envoi({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Mg.e;
    final corps = switch (e.etape) { 0 => _quiW(e), 1 => _commentW(e), 2 => _messageW(context, e), _ => _quandW(context, e) };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      JEtapes(const ['Pour qui', 'Comment', 'Message', 'Quand'], e.etape, onTap: (i) {
        e.etape = i;
        e.maj();
      }),
      const SizedBox(height: 12),
      if (e.etape > 0) ...[_resume(e), const SizedBox(height: 10)],
      corps,
      const SizedBox(height: 16),
      Row(children: [
        if (e.etape > 0)
          JBouton('Retour', () {
            e.etape--;
            e.maj();
          }),
        const Spacer(),
        if (e.etape == 2) ...[JBouton('Assistant', e.assistant ? null : () async {
          final err = await e.aider();
          if (err != null && context.mounted) message(context, err);
        }, ic: Icons.auto_awesome_outlined, style: JStyle.noir, occupe: e.assistant), const SizedBox(width: 8)],
        JBouton(e.etape == 3 ? (e.plusTard ? 'Programmer' : 'Envoyer') : ['Suivant : comment →', 'Suivant : message →', 'Suivant : quand →'][e.etape], () async {
          final err = e.verifier(e.etape);
          if (err != null) return message(context, err);
          if (e.etape < 3) {
            e.etape++;
            return e.maj();
          }
          final n = e.nbMail, nt = e.notif && e.fcm ? e.appareils : 0;
          if (!await jConfirmer(context, e.plusTard ? 'Programmer l’envoi ?' : 'Envoyer maintenant ?', [if (nt > 0) 'Notification vers $nt téléphone${nt > 1 ? 's' : ''}', if (n > 0) '$n mail${n > 1 ? 's' : ''} (200 par jour au plus, entre 9 h et 18 h)'].join('\n') + (e.plusTard ? '\nÀ partir du ${jourLong(e.quand)} à ${e.quand.hour}h${e.quand.minute.toString().padLeft(2, '0')}.' : ''), oui: e.plusTard ? 'Programmer' : 'Envoyer')) return;
          final r = await e.envoyer();
          if (context.mounted && r != null) message(context, r.replaceFirst('✓', ''));
        }, style: JStyle.vert, ic: e.etape == 3 ? Icons.send_rounded : null, occupe: e.envoi),
      ]),
    ]);
  }

  Widget _resume(Mg e) => Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(12)),
        child: Wrap(spacing: 16, runSpacing: 4, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.groups_outlined, size: 15), const SizedBox(width: 6), Text.rich(TextSpan(children: [TextSpan(text: 'Clients qui acceptent les offres', style: texte(12.5, w: FontWeight.w800)), TextSpan(text: ' · ${e.dest.length}', style: texte(12.5, w: FontWeight.w600))]))]),
          if (e.etape > 1)
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.phone_iphone_rounded, size: 15),
              const SizedBox(width: 6),
              Text.rich(TextSpan(children: [
                if (e.notif) ...[TextSpan(text: 'Notification', style: texte(12.5, w: FontWeight.w800)), TextSpan(text: ' ${e.fcm ? e.appareils : 0}', style: texte(12.5, w: FontWeight.w600))],
                if (e.notif && e.nbMail > 0) TextSpan(text: ' + ', style: texte(12.5)),
                if (e.nbMail > 0) ...[TextSpan(text: 'Mail', style: texte(12.5, w: FontWeight.w800)), TextSpan(text: ' ${e.nbMail}', style: texte(12.5, w: FontWeight.w600))],
              ])),
            ]),
        ]),
      );

  Widget _quiW(Mg e) {
    if (e.chargeAud && e.dest.isEmpty && e.clientsL.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Center(child: ChargementM(legende: 'Je compte les clients…')));
    if (e.errAud != null) return JEtat(erreur: e.errAud, reessayer: e.chargerAudience);
    final ex = e.exclus;
    final sans = ((ex['sansAccord'] as num?) ?? 0) + ((ex['desinscrits'] as num?) ?? 0) + ((ex['enEchec'] as num?) ?? 0) + ((ex['sansEmail'] as num?) ?? 0);
    // Maquette 2.2-Z : cartes à toucher (une ou plusieurs), bord noir épais, la carte choisie en vert doux avec l'ombre verte
    Widget carte(bool on, IconData ic, String t, String s, int n, String u, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: on ? kD : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: kN, width: 2),
                boxShadow: on ? const [BoxShadow(color: kV, offset: Offset(4, 4))] : null,
              ),
              child: Row(children: [
                Container(width: 44, height: 44, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(14)), child: Icon(ic, color: kV, size: 24)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: titre(16)), Text(s, style: texte(12.5, c: kG, w: FontWeight.w600))])),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(nombre(n), style: titre(18)), Text(u, style: texte(11, c: kG, w: FontWeight.w600))]),
              ]),
            ),
          ),
        );
    Widget puce(String t, bool on, VoidCallback onTap, {int? n}) => GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(color: on ? kN : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 2)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(t, style: titre(12.5, c: on ? kV : kN)),
              if (n != null) Padding(padding: const EdgeInsets.only(left: 4), child: Opacity(opacity: .75, child: Text(nombre(n), style: texte(11, c: on ? kV : kN, w: FontWeight.w600)))),
            ]),
          ),
        );
    final nA = e.assosDeps.length, pd = e.parDep, pdM = e.parDepM;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('À qui ?', style: titre(19)),
      Padding(padding: const EdgeInsets.only(top: 2, bottom: 10), child: Text('Touchez une ou plusieurs cartes.', style: texte(13, c: kG))),
      carte(e.clientsOn, Icons.person_outline_rounded, 'Clients', 'Ceux qui ont accepté les offres', e.clientsL.length, 'clients', () {
        e.clientsOn = !e.clientsOn;
        e.recalculer();
      }),
      carte(e.assosOn, Icons.groups_outlined, 'Associations', 'Clubs, comités, APE, amicales…', nA, 'associations', () {
        e.assosOn = !e.assosOn;
        e.recalculer();
      }),
      carte(e.mairiesOn, Icons.account_balance_outlined, 'Mairies', 'Mairies et intercommunalités (annuaire officiel)', e.mairiesDeps.length, 'mairies', () {
        e.mairiesOn = !e.mairiesOn;
        e.recalculer();
      }),
      carte(e.contactsOn, Icons.star_outline_rounded, 'Contacts de Vendée', 'Pros et contacts ajoutés', e.contactsL.length, 'contacts', () {
        e.contactsOn = !e.contactsOn;
        e.recalculer();
      }),
      if (e.assosOn || e.mairiesOn) ...[
        Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: Text('Quels départements ?', style: titre(16))),
        Wrap(spacing: 7, runSpacing: 7, children: [
          for (final d in Mg.depsA)
            if ((pd[d.$1] ?? 0) > 0 || (e.mairiesOn && (pdM[d.$1] ?? 0) > 0))
              puce(d.$2, e.deps.contains(d.$1), () {
                if (e.deps.contains(d.$1)) {
                  if (e.deps.length > 1) e.deps.remove(d.$1);
                } else {
                  e.deps.add(d.$1);
                }
                e.cats.removeWhere((c) => ((e.parCat[c] as num?) ?? 0) == 0);
                e.recalculer();
              }, n: (e.assosOn ? (pd[d.$1] ?? 0) : 0) + (e.mairiesOn ? (pdM[d.$1] ?? 0) : 0)),
        ]),
        const SizedBox(height: 4),
        if (e.assosOn) ...[
        Padding(padding: const EdgeInsets.only(top: 6, bottom: 8), child: Text('Quelles associations ?', style: titre(16))),
        Wrap(spacing: 7, runSpacing: 7, children: [
          puce('Toutes', e.cats.isEmpty, () {
            e.cats.clear();
            e.recalculer();
          }),
          for (final c in Mg.catsA)
            if (((e.parCat[c] as num?) ?? 0) > 0)
              puce(c, e.cats.contains(c), () {
                e.cats.contains(c) ? e.cats.remove(c) : e.cats.add(c);
                e.recalculer();
              }),
        ]),
        ],
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kV, offset: Offset(3, 3))]),
          child: TextField(
            controller: e.zoneC,
            onChanged: (_) => e.recalculer(),
            style: texte(14),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              prefixIcon: const Icon(Icons.place_outlined, color: kN, size: 20),
              hintText: 'Commune ou code postal (vide = départements choisis)',
              hintStyle: texte(13.5, c: kG),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
      Padding(padding: const EdgeInsets.only(top: 4, bottom: 10), child: Text('${nombre(e.dest.length)} destinataire${e.dest.length > 1 ? 's' : ''}', style: titre(15))),
      JInfo('Pas inclus : $sans client${sans > 1 ? 's' : ''} sans accord pour les offres, désinscrits ou avec une adresse en échec. Chaque mail garde le lien de désinscription.', ic: Icons.verified_user_outlined),
    ]);
  }

  Widget _commentW(Mg e) {
    Widget choix(int i, IconData ic, String t, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: JC(
            sel: e.mode == i,
            onTap: () {
              e.mode = i;
              e.maj();
            },
            child: Row(children: [
              JIcone(ic, doux: e.mode != i),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: titre(14.5)), Text(s, style: texte(12.5, c: kG, w: FontWeight.w600))])),
              if (e.mode == i) const Icon(Icons.check_circle_rounded, color: kVt),
            ]),
          ),
        );
    final nm = e.dest.where((d) => d['appli'] != true).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      choix(0, Icons.auto_mode_rounded, 'Automatique (conseillé)', 'Notification sur ${e.fcm ? e.appareils : 0} téléphone${e.appareils > 1 ? 's' : ''} + mail pour les $nm sans l’appli'),
      choix(1, Icons.mail_outline_rounded, 'Mail seulement', '${e.dest.length} mail${e.dest.length > 1 ? 's' : ''}'),
      choix(2, Icons.notifications_active_outlined, 'Notification seulement', '${e.fcm ? e.appareils : 0} téléphone${e.appareils > 1 ? 's' : ''} avec l’appli'),
      if (!e.fcm || e.appareils == 0) const JInfo('Les notifications ne sont pas disponibles pour le moment : seuls les mails partiront.', or: true, ic: Icons.info_outline),
    ]);
  }

  Widget _messageW(BuildContext context, Mg e) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (e.mode != 2) ...[
          const JLib('Contenu du mail'),
          JSeg(const ['Texte simple', 'Mon fichier HTML'], e.enHtml ? 1 : 0, (i) {
            e.enHtml = i == 1;
            e.maj();
          }),
          const SizedBox(height: 10),
        ],
        JLib(e.enHtml && e.mode != 2 ? 'Titre (objet du mail)' : 'Titre', plus: e.notif ? '${e.titreC.text.length}/80' : null),
        JChamp(e.titreC, aide: 'Ex. : Livraison offerte dès 10 € jusqu’au 31/12', onChanged: (_) => e.maj()),
        const SizedBox(height: 8),
        if (e.enHtml && e.mode != 2) ...[
          const JLib('Fichier HTML'),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final err = await e.choisirHtml();
              if (err != null && context.mounted) message(context, err);
            },
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: e.html.isEmpty ? const Color(0xFFCFD6C9) : kN, width: 1.5)),
              child: Row(children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(8)), child: Text('HTML', style: titre(12, c: kV))),
                const SizedBox(width: 10),
                Expanded(child: Text(e.html.isEmpty ? 'Choisir mon fichier .html (400 Ko maximum)' : '${e.htmlNom.isEmpty ? 'Code collé' : e.htmlNom} · ${(utf8.encode(e.html).length / 1024).ceil()} Ko', style: texte(13.5, w: FontWeight.w700))),
                Text(e.html.isEmpty ? 'Choisir' : 'Changer', style: titre(13).copyWith(decoration: TextDecoration.underline)),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 8, children: [
            for (final k in Mg.modeles.keys)
              PuceM('Modèle « ${Mg.modeles[k]!.$2.substring(7)} »', on: e.htmlNom == Mg.modeles[k]!.$2, ic: k == 'assos' ? Icons.groups_outlined : (k == 'pro' ? Icons.storefront_outlined : Icons.account_balance_outlined), petit: true, onTap: () async {
                final err = await e.modele(k);
                if (context.mounted) message(context, err ?? (k == 'assos' ? 'Modèle chargé : seules les associations sont cochées. Envoie-toi un test pour le voir.' : 'Modèle chargé : seuls les ${k == 'pro' ? 'pros' : 'administrations'} de tes clients et contacts sont cochés (${e.dest.length}). Envoie-toi un test pour le voir.'));
              }),
          ]),
          const SizedBox(height: 8),
          JChamp(e.codeC, aide: 'Ou colle le code HTML ici…', lignes: 4, onChanged: (v) {
            e.html = v;
            if (e.htmlNom.isNotEmpty && v.isEmpty) e.htmlNom = '';
            e.maj();
          }),
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('Le lien « Se désinscrire » est ajouté automatiquement en bas du mail.', style: texte(12, c: kG, w: FontWeight.w600))),
          if (e.notif) ...[
            const SizedBox(height: 10),
            JLib('Texte de la notification', plus: '${e.corpsC.text.length}/200'),
            JChamp(e.corpsC, aide: 'Quelques mots pour ceux qui ont l’appli…', lignes: 2, onChanged: (_) => e.maj()),
          ],
        ] else ...[
        JLib('Message', plus: e.notif ? '${e.corpsC.text.length}/200' : null),
        JChamp(e.corpsC, aide: 'Quelques mots pour vos clients…', lignes: 4, onChanged: (_) => e.maj()),
        const SizedBox(height: 8),
        const JLib('Bouton'),
        Row(children: [
          Expanded(child: JChamp(e.boutonC, aide: 'J’en profite', onChanged: (_) => e.maj())),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFCFD6C9), width: 1.5)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: e.lien,
                  isExpanded: true,
                  icon: const Icon(Icons.expand_more_rounded),
                  style: texte(13.5),
                  borderRadius: BorderRadius.circular(14),
                  dropdownColor: Colors.white,
                  items: [for (final l in _liens) DropdownMenuItem(value: l.$1, child: Text('Vers : ${l.$2}', overflow: TextOverflow.ellipsis))],
                  onChanged: (v) {
                    e.lien = v ?? '/';
                    e.maj();
                  },
                ),
              ),
            ),
          ),
        ]),
        ],
      ]);

  Widget _quandW(BuildContext context, Mg e) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        JSeg(const ['Maintenant', 'Plus tard'], e.plusTard ? 1 : 0, (i) {
          e.plusTard = i == 1;
          e.maj();
        }),
        const SizedBox(height: 12),
        if (e.plusTard)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final d = await showDatePicker(context: context, initialDate: e.quand, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 120)));
              if (d == null || !context.mounted) return;
              final h = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(e.quand));
              if (h == null) return;
              e.quand = DateTime(d.year, d.month, d.day, h.hour, h.minute);
              e.maj();
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kMenuBord, width: 1.5)),
              child: Row(children: [
                const Icon(Icons.event_outlined, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text('${jourLong(e.quand)} à ${e.quand.hour}h${e.quand.minute.toString().padLeft(2, '0')}', style: titre(16))),
                Text('Changer', style: texte(12.5, w: FontWeight.w800).copyWith(decoration: TextDecoration.underline, decorationColor: kV, decorationThickness: 3)),
              ]),
            ),
          ),
        const SizedBox(height: 10),
        JInfo(e.nbMail > 0 ? 'Les mails partent par petits paquets (200 par jour au plus, entre 9 h et 18 h) pour ne pas finir en spam.' : 'La notification arrive sur les téléphones ${e.plusTard ? 'à l’heure choisie' : 'dans la minute'}.'),
      ]);
}

/// Aperçu : la notification et le mail tels que le client les voit
class _Apercu extends StatelessWidget {
  _Apercu();
  @override
  Widget build(BuildContext context) {
    final e = Mg.e;
    final t = e.titreC.text.trim().isEmpty ? 'Le titre de votre message' : e.titreC.text.trim();
    final c = e.corpsC.text.trim().isEmpty ? 'Le message apparaît ici, tel que le client le lira.' : e.corpsC.text.trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const JLib('Aperçu · ce que voit le client'),
      if (e.notif)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 14, offset: Offset(0, 4))]),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 36, height: 36, padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(9)), child: SvgPicture.asset('assets/logo/m-blanc-vert.svg')),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Atelier Mika · ${e.plusTard ? 'programmé' : 'maintenant'}', style: texte(11.5, c: kG, w: FontWeight.w600)),
                Text(t, style: texte(13.5, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(c, style: texte(12.5, c: const Color(0xFF4A4F4A)), maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        ),
      if (e.notif && e.nbMail > 0) const SizedBox(height: 12),
      if (e.nbMail > 0 && e.enHtml)
        _ApercuHtml(e.html)
      else if (e.nbMail > 0)
        Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kJBord, width: 1.5)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(padding: const EdgeInsets.symmetric(vertical: 12), decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kV, width: 3))), child: Center(child: SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: 24))),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: titre(17)),
                const SizedBox(height: 8),
                Text(c, style: texte(13.5, c: const Color(0xFF4A4F4A))),
                const SizedBox(height: 12),
                Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(10)), child: Text(e.boutonC.text.trim().isEmpty ? 'Ouvrir' : e.boutonC.text.trim(), style: titre(13.5))),
                const SizedBox(height: 10),
                Text('Se désinscrire', style: texte(11, c: kG2).copyWith(decoration: TextDecoration.underline)),
              ]),
            ),
          ]),
        ),
      const SizedBox(height: 12),
      const JInfo('Seuls les clients qui ont accepté les offres reçoivent ce message. Rien ne part sans ta confirmation.'),
    ]);
  }
}

/// Aperçu du mail HTML, tel que le client le reçoit
class _ApercuHtml extends StatefulWidget {
  final String html;
  const _ApercuHtml(this.html);
  @override
  State<_ApercuHtml> createState() => _ApercuHtmlState();
}

class _ApercuHtmlState extends State<_ApercuHtml> {
  WebViewController? wc;
  String vu = '';
  @override
  Widget build(BuildContext context) {
    final cadre = BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kJBord, width: 1.5));
    if (widget.html.trim().isEmpty) {
      return Container(height: 160, alignment: Alignment.center, decoration: cadre, child: Text('Ton mail HTML s’affichera ici.', style: texte(13.5, c: kG, w: FontWeight.w600)));
    }
    if (kIsWeb) return Container(padding: const EdgeInsets.all(14), decoration: cadre, child: Text('Aperçu disponible dans l’appli Android.', style: texte(13, c: kG)));
    wc ??= WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..setBackgroundColor(Colors.white);
    if (vu != widget.html) {
      vu = widget.html;
      wc!.loadHtmlString(widget.html.replaceFirst(RegExp(r'</body>', caseSensitive: false), '<p style="font:12px Arial;color:#888;text-align:center">Se désinscrire (ajouté automatiquement)</p></body>'));
    }
    return Container(height: 520, decoration: cadre, clipBehavior: Clip.antiAlias, child: WebViewWidget(controller: wc!));
  }
}

class _Programmes extends StatelessWidget {
  final bool large;
  const _Programmes({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Mg.e, L = e.programmes;
    if (L.isEmpty) return e.chargeListes ? const Center(child: ChargementM()) : const JEtat(vide: 'Aucun envoi programmé.');
    return RefreshIndicator(
      color: kN,
      onRefresh: e.chargerListes,
      child: ListView(children: [
        for (final p in L)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: JC(
              child: Row(children: [
                JIcone(p['_type'] == 'notif' ? Icons.notifications_active_outlined : Icons.mail_outline_rounded),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${p['titre'] ?? p['objet'] ?? ''}', style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                        p['_type'] == 'notif'
                            ? 'Notification · ${jDateHeure(DateTime.fromMillisecondsSinceEpoch(((p['quand'] as num?) ?? 0).toInt()).toIso8601String())}'
                            : 'Mail · ${p['envoyes'] ?? 0} envoyés, ${p['restants'] ?? 0} à venir${p['commenceLe'] != null ? ' · dès le ${jDateHeure('${p['commenceLe']}')}' : ''}',
                        style: texte(12.5, c: kG, w: FontWeight.w600)),
                  ]),
                ),
                if (p['statut'] == 'pause') ...[const JStatut('En pause', kJOrFond, kJOrTexte), const SizedBox(width: 6)],
                if (p['_type'] == 'mail') ...[
                  JBouton(p['statut'] == 'pause' ? 'Reprendre' : 'Pause', () async {
                    final r = await Api.post('$_A/mail/auto/${p['id']}', {'action': p['statut'] == 'pause' ? 'reprendre' : 'pause'});
                    if (context.mounted && !r.ok) message(context, r.erreur);
                    e.chargerListes();
                  }, haut: 32),
                  const SizedBox(width: 6),
                ],
                JBouton('Annuler', () async {
                  if (!await jConfirmer(context, 'Annuler cet envoi ?', 'Ce qui n’est pas encore parti ne partira pas.', oui: 'Annuler l’envoi')) return;
                  final r = p['_type'] == 'notif' ? await Api.supprimer('$_A/push/annonces/${p['id']}') : await Api.post('$_A/mail/auto/${p['id']}', {'action': 'annuler'});
                  if (context.mounted) message(context, r.ok ? 'Envoi annulé.' : r.erreur);
                  e.chargerListes();
                }, haut: 32, style: JStyle.rouge),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Résultats (suivi du mailing, maquette validée le 01/01/2027) : pour chaque mail, ouvert, cliqué, compte créé, désinscrit ;
/// en touchant un mail : les chiffres, la liste destinataire par destinataire (filtres) et les derniers événements.
const _kR = Color(0xFFC2341F);
const _jours = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
String _hm(DateTime l) => '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
String _le(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return '';
  final l = d.toLocal();
  return '${l.day} ${jMoisCourt(l)} à ${_hm(l)}';
}
String _leJour(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return '';
  final l = d.toLocal();
  return '${_jours[l.weekday - 1]} ${l.day} ${jMoisCourt(l)} · ${_hm(l)}';
}
List<Map> _dest(Map c) => ((c['recipients'] as List?) ?? []).whereType<Map>().toList();
int _pc(int n, int t) => t == 0 ? 0 : (n * 100 / t).round();

class _Resultats extends StatelessWidget {
  final bool large;
  const _Resultats({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Mg.e;
    final sel = e.resultat == null ? null : e.resultats.where((c) => c['id'] == e.resultat).firstOrNull;
    if (sel != null) return _ResultatMail(c: sel, large: large);
    final items = <(String, String, String, List<(String, int?)>, Map?)>[];
    for (final c in e.resultats.take(30)) {
      final r = _dest(c);
      if (r.isEmpty) continue;
      int n(bool Function(Map) f) => _pc(r.where(f).length, r.length);
      items.add(('${c['subject'] ?? ''}', 'Mail · ${r.length}', '${c['at'] ?? ''}', [('Ouvert', n((x) => x['opened'] == true)), ('Cliqué', n((x) => x['clicked'] == true)), ('Inscrit', n((x) => x['signup'] == true)), ('Désinscrit', n((x) => x['unsub'] == true))], c));
    }
    for (final a in e.annonces.where((a) => a['etat'] != 'planifie')) {
      final q = DateTime.fromMillisecondsSinceEpoch(((a['quand'] as num?) ?? 0).toInt()).toIso8601String();
      items.add(('${a['titre'] ?? ''}', 'Notification · ${a['envoyes'] ?? 0} téléphone${((a['envoyes'] as num?) ?? 0) > 1 ? 's' : ''}', q, [('Ouvert', null), ('Cliqué', null)], null));
    }
    items.sort((a, b) => b.$3.compareTo(a.$3));
    if (items.isEmpty) return e.chargeListes ? const Center(child: ChargementM()) : const JEtat(vide: 'Pas encore de résultats.');
    final cartes = [
      for (final i in items)
        JC(
          onTap: i.$5 == null
              ? null
              : () {
                  e.resultat = i.$5!['id'];
                  e.filtreR = 0;
                  e.maj();
                },
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: Text(i.$1, style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis)), Text(jDate(i.$3), style: texte(12, c: kG, w: FontWeight.w700))]),
            Row(children: [
              Expanded(child: Text(i.$2, style: texte(12.5, c: kG, w: FontWeight.w600))),
              if (i.$5 != null) Text('Voir le détail ›', style: titre(12.5).copyWith(decoration: TextDecoration.underline)),
            ]),
            for (final b in i.$4) _Barre(b.$1, b.$2, rouge: b.$1 == 'Désinscrit'),
          ]),
        ),
    ];
    return RefreshIndicator(
      color: kN,
      onRefresh: e.chargerListes,
      child: large
          ? GridView.extent(maxCrossAxisExtent: 520, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.9, children: cartes)
          : ListView.separated(itemCount: cartes.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (_, i) => cartes[i]),
    );
  }
}

class _Barre extends StatelessWidget {
  final String lib;
  final int? p;
  final bool rouge;
  const _Barre(this.lib, this.p, {this.rouge = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          SizedBox(width: 84, child: Text(lib, style: texte(13, c: kG, w: FontWeight.w700))),
          Expanded(
            child: LayoutBuilder(
              builder: (_, b) => Container(
                height: 10,
                alignment: Alignment.centerLeft,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(99)),
                child: Container(width: b.maxWidth * ((p ?? 0).clamp(0, 100) / 100), color: rouge ? const Color(0xFFF1A79C) : kV),
              ),
            ),
          ),
          SizedBox(width: 48, child: Text(p == null ? '—' : '$p %', textAlign: TextAlign.right, style: titre(13))),
        ]),
      );
}

class _ResultatMail extends StatelessWidget {
  final Map c;
  final bool large;
  const _ResultatMail({required this.c, required this.large});

  static String _init(String n) {
    final m = n.replaceAll(RegExp(r"\b(de|des|du|la|le|les|l|d|et)\b", caseSensitive: false), ' ').split(RegExp(r"[\s'’-]+")).where((x) => x.isNotEmpty).toList();
    if (m.isEmpty) return '?';
    return (m.length == 1 ? m[0].substring(0, m[0].length.clamp(1, 2)) : '${m[0][0]}${m[1][0]}').toUpperCase();
  }

  Widget _kpi(String n, String t, {bool vert = false, bool rouge = false}) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: vert ? kV : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: rouge ? _kR : kN, width: 2)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n, style: titre(26, c: rouge ? _kR : kN)),
            Text(t, style: texte(12.5, c: vert ? kN : kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );

  Widget _tag(String t, {Color fond = Colors.white, Color bord = kN, Color c = kN}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(99), border: Border.all(color: bord, width: 1.5)),
        child: Text(t, style: titre(11.5, c: c)),
      );

  Widget _ligne(Map r) {
    final nom = '${r['name'] ?? ''}'.trim().isEmpty ? '${r['email']}' : '${r['name']}';
    final ville = '${r['ville'] ?? ''}';
    final opens = (r['opens'] as num?)?.toInt() ?? 0;
    String s;
    Widget tag;
    if (r['signup'] == true) {
      s = 'compte créé le ${_le(r['signupAt'])}${r['appli'] == true ? ' · appli installée' : ''}';
      tag = _tag('Compte créé', fond: kV);
    } else if (r['unsub'] == true) {
      s = 'désinscrit le ${_le(r['unsubAt'])}';
      tag = _tag('Désinscrite', bord: _kR, c: _kR);
    } else if (r['bounced'] == true) {
      s = 'adresse en échec';
      tag = _tag('En échec', bord: _kR, c: _kR);
    } else if (r['opened'] == true) {
      final q = '${r['lastOpen'] ?? ''}'.isEmpty ? r['firstClick'] : r['lastOpen'];
      s = opens > 1 ? 'lu $opens fois, dernier le ${_le(q)}' : 'lu le ${_le(q)}';
      if (r['clicked'] == true) s += ' · a cliqué';
      tag = _tag(r['clicked'] == true ? 'Lu · cliqué' : 'Lu', fond: kD);
    } else {
      s = 'pas encore ouvert';
      tag = _tag('Pas lu', bord: const Color(0xFFB8C0B3), c: kG);
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: kT, width: 1.5))),
      child: Row(children: [
        Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kV, width: 2)), child: Text(_init(nom), style: titre(13))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(nom, style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(ville.isEmpty ? s : '$ville · $s', style: texte(12.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
        const SizedBox(width: 8),
        tag,
      ]),
    );
  }

  Widget _evt(String ic, String t, String s, {bool rouge = false}) => Container(
        margin: const EdgeInsets.only(bottom: 10, right: 3),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: rouge ? _kR : kN, width: 2), boxShadow: [BoxShadow(color: rouge ? _kR : kN, offset: const Offset(3, 3))]),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 34, height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: rouge ? Colors.white : kV, borderRadius: BorderRadius.circular(10), border: Border.all(color: rouge ? _kR : kN, width: 2)), child: Text(ic, style: const TextStyle(fontSize: 16))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: titre(15)), const SizedBox(height: 2), Text(s, style: texte(13, c: kG, w: FontWeight.w600))])),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final e = Mg.e;
    final r = _dest(c), t = r.length;
    final sujet = '${c['subject'] ?? ''}';
    final lus = r.where((x) => x['opened'] == true).toList(), clics = r.where((x) => x['clicked'] == true).length;
    final ins = r.where((x) => x['signup'] == true).toList(), des = r.where((x) => x['unsub'] == true).toList();
    final nonLus = r.where((x) => x['opened'] != true).toList();
    final assos = r.where((x) => '${x['ville'] ?? ''}'.isNotEmpty).length;
    final filtres = [('Toutes', r), ('Compte créé', ins), ('Lu', lus), ('Pas lu', nonLus), ('Désinscrites', des)];
    final liste = filtres[e.filtreR.clamp(0, 4)].$2;
    int rang(Map x) => x['signup'] == true ? 0 : (x['unsub'] == true ? 1 : (x['clicked'] == true ? 2 : (x['opened'] == true ? 3 : 4)));
    liste.sort((a, b) {
      final k = rang(a).compareTo(rang(b));
      return k != 0 ? k : '${b['lastOpen'] ?? ''}'.compareTo('${a['lastOpen'] ?? ''}');
    });
    // Derniers événements : comptes créés, désinscriptions, lectures
    final ev = <(String, Widget)>[];
    for (final x in r) {
      final nom = '${x['name'] ?? ''}'.trim().isEmpty ? '${x['email']}' : '${x['name']}';
      if (x['signup'] == true) ev.add(('${x['signupAt']}', _evt('🎉', sujet.contains('association') ? 'Nouveau compte association' : 'Nouveau compte', '$nom vient de créer son compte depuis le mailing.${sujet.contains('association') ? ' Remise 15 % appliquée.' : (sujet.contains('10 %') ? ' Remise 10 % appliquée.' : '')}')));
      if (x['unsub'] == true) ev.add(('${x['unsubAt']}', _evt('✋', 'Désinscription', '$nom ne recevra plus de mailing.', rouge: true)));
      if (x['opened'] == true && '${x['lastOpen'] ?? ''}'.isNotEmpty) {
        final n = (x['opens'] as num?)?.toInt() ?? 1;
        ev.add(('${x['lastOpen']}', _evt('👀', 'Mailing lu', '$nom a ouvert « ${sujet.length > 14 ? '${sujet.substring(0, 12).trimRight()}…' : sujet} »${n > 1 ? ' (${n}e fois)' : ''}.')));
      }
    }
    ev.sort((a, b) => b.$1.compareTo(a.$1));
    final direct = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('TU ES PRÉVENU EN DIRECT', style: titre(13, c: kG).copyWith(letterSpacing: 1))),
      if (ev.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('Rien pour l’instant : les lectures, les comptes créés et les désinscriptions arrivent ici et dans la cloche.', style: texte(13, c: kG))),
      for (final x in ev.take(3)) x.$2,
      Padding(padding: const EdgeInsets.only(top: 2), child: Text('Une association qui se désinscrit est retirée toute seule des prochains envois. Elle reste dans Contacts avec la mention « désinscrite ».', style: texte(13, c: kG, w: FontWeight.w600))),
    ]);
    final entete = JC(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(sujet, style: titre(18))),
          const SizedBox(width: 10),
          Text(_leJour('${c['at'] ?? ''}'), style: texte(13, c: kG, w: FontWeight.w600)),
        ]),
        Text('Mail · $t ${assos == t && t > 0 && sujet.contains('association') ? 'association${t > 1 ? 's' : ''}' : 'destinataire${t > 1 ? 's' : ''}'}', style: texte(13, c: kG, w: FontWeight.w600)),
        const SizedBox(height: 14),
        if (large)
          Row(children: [_kpi('${lus.length}', 'l’ont ouvert'), const SizedBox(width: 10), _kpi('$clics', 'ont cliqué'), const SizedBox(width: 10), _kpi('${ins.length}', 'comptes créés', vert: true), const SizedBox(width: 10), _kpi('${des.length}', 'désinscrites', rouge: true)])
        else ...[
          Row(children: [_kpi('${lus.length}', 'l’ont ouvert'), const SizedBox(width: 10), _kpi('$clics', 'ont cliqué')]),
          const SizedBox(height: 10),
          Row(children: [_kpi('${ins.length}', 'comptes créés', vert: true), const SizedBox(width: 10), _kpi('${des.length}', 'désinscrites', rouge: true)]),
        ],
        const SizedBox(height: 6),
        _Barre('Ouvert', _pc(lus.length, t)),
        _Barre('Cliqué', _pc(clics, t)),
        _Barre('Inscrit', _pc(ins.length, t)),
        _Barre('Désinscrit', _pc(des.length, t), rouge: true),
      ]),
    );
    final detail = JC(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(spacing: 6, runSpacing: 8, children: [
            for (var i = 0; i < filtres.length; i++)
              PuceM('${filtres[i].$1} ${filtres[i].$2.length}', on: e.filtreR == i, petit: true, onTap: () {
                e.filtreR = i;
                e.maj();
              }),
          ]),
        ),
        if (liste.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Text('Personne ici pour l’instant.', style: texte(13.5, c: kG))),
        for (final x in liste.take(600)) _ligne(x),
        if (liste.length > 600) Padding(padding: const EdgeInsets.only(top: 8), child: Text('… et ${liste.length - 600} autres', style: texte(12.5, c: kG))),
      ]),
    );
    final retour = Align(
      alignment: Alignment.centerLeft,
      child: BoutonM('‹ Tous les résultats', () {
        e.resultat = null;
        e.maj();
      }, haut: 38),
    );
    return RefreshIndicator(
      color: kN,
      onRefresh: e.chargerListes,
      child: large
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 16, right: 4), children: [retour, const SizedBox(height: 12), entete, const SizedBox(height: 14), detail])),
              const SizedBox(width: 18),
              SizedBox(width: 380, child: ListView(padding: const EdgeInsets.only(top: 50, bottom: 16), children: [direct])),
            ])
          : ListView(padding: const EdgeInsets.only(bottom: 16), children: [retour, const SizedBox(height: 12), entete, const SizedBox(height: 14), direct, const SizedBox(height: 14), detail]),
    );
  }
}

class EnTeteMailing extends StatelessWidget {
  const EnTeteMailing({super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        const TraitVert(h: 22),
        const SizedBox(width: 10),
        Flexible(child: Text('Mailing et notifications', style: titre(23), maxLines: 1, overflow: TextOverflow.ellipsis)),
        const Spacer(),
        JBouton('Nouvel envoi', Mg.e.nouveau, ic: Icons.add_rounded, style: JStyle.vert, haut: 42),
        const SizedBox(width: 12),
      ]);
}


/// Onglet Contacts (maquette 2.2-Z, 26/12/2026) : les associations trouvées sur les annuaires des communes, et les contacts ajoutés
class _Contacts extends StatefulWidget {
  const _Contacts();
  @override
  State<_Contacts> createState() => _ContactsState();
}

class _ContactsState extends State<_Contacts> {
  int vue = 1; // 0 = Tous, 1 = Associations, 2 = France
  String depC = '85'; // '' = toute la région (2.2-Z2)
  bool charge = true;
  String? err;
  List<Map> assos = [], contacts = [];
  final rechC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => charge = true);
    final r = await Future.wait([Api.get('$_A/mailing/associations'), Api.get('$_A/mailing/contacts')]);
    if (!mounted) return;
    charge = false;
    if (!r[0].ok) err = r[0].erreur;
    if (r[0].ok && r[0].json is Map) assos = (((r[0].json as Map)['associations'] as List?) ?? []).whereType<Map>().toList();
    if (r[1].ok && r[1].json is Map) contacts = (((r[1].json as Map)['contacts'] as List?) ?? []).whereType<Map>().toList();
    setState(() {});
  }

  Widget _puce(String t, bool on, VoidCallback onTap) => PuceM(t, on: on, onTap: onTap, petit: true);

  Widget _kpi(String n, String t) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 2)),
          child: Column(children: [Text(n, style: titre(20)), Text(t, style: texte(11, c: kG), textAlign: TextAlign.center)]),
        ),
      );

  void _fiche(Map a) => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${a['nom']}', style: titre(19)),
              const SizedBox(height: 4),
              Text('${a['cat']} · ${a['ville']} ${a['cp']}', style: texte(13, c: kG)),
              const SizedBox(height: 12),
              SelectableText('${a['email']}', style: texte(14.5, w: FontWeight.w700)),
              if ('${a['tel']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: SelectableText('${a['tel']}', style: texte(14.5))),
              if ('${a['site']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: SelectableText('${a['site']}', style: texte(13.5, c: kVt))),
              if (a['desinscrit'] == true) const Padding(padding: EdgeInsets.only(top: 10), child: JInfo('Cette association s’est désinscrite : elle ne reçoit plus aucun mailing.', or: true, ic: Icons.block)),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                JBouton('Modifier', () {
                  Navigator.of(ctx).pop();
                  _modifier(a);
                }, ic: Icons.edit_outlined),
                if ('${a['tel']}'.isNotEmpty) JBouton('Appeler', () => launchUrl(Uri.parse('tel:${'${a['tel']}'.replaceAll(RegExp(r'[^0-9+]'), '')}')), ic: Icons.call_outlined),
                JBouton(a['archive'] == true ? 'Remettre dans la liste' : 'Archiver', () async {
                  final r = await Api.post('$_A/mailing/associations/${a['id']}', {'archive': a['archive'] != true});
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (!mounted) return;
                  if (!r.ok) return message(context, r.erreur);
                  message(context, a['archive'] == true ? 'Association remise dans la liste.' : 'Association archivée : elle ne recevra plus les mailings.');
                  _charger();
                }, ic: a['archive'] == true ? Icons.unarchive_outlined : Icons.archive_outlined),
              ]),
            ]),
          ),
        ),
      );

  void _modifier(Map a) {
    final c = {for (final k in ['nom', 'email', 'tel', 'site', 'ville', 'cp']) k: TextEditingController(text: '${a[k] ?? ''}')};
    String cat = '${a['cat']}';
    const lib = {'nom': 'Nom', 'email': 'E-mail', 'tel': 'Téléphone', 'site': 'Site', 'ville': 'Commune', 'cp': 'Code postal'};
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, st) => Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Modifier l’association', style: titre(19)),
              const SizedBox(height: 10),
              for (final k in c.keys) ...[JLib(lib[k]!), JChamp(c[k]!), const SizedBox(height: 8)],
              const JLib('Catégorie'),
              Wrap(spacing: 7, runSpacing: 7, children: [
                for (final x in Mg.catsA) _puce(x, cat == x, () => st(() => cat = x)),
              ]),
              const SizedBox(height: 16),
              JBouton('Enregistrer', () async {
                final r = await Api.post('$_A/mailing/associations/${a['id']}', {'modif': {for (final k in c.keys) k: c[k]!.text, 'cat': cat}});
                if (!r.ok) {
                  if (ctx.mounted) message(ctx, r.erreur);
                  return;
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) message(context, 'Association modifiée.');
                _charger();
              }, style: JStyle.vert, haut: 50, plein: true),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (charge && assos.isEmpty && contacts.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Center(child: ChargementM(legende: 'Je charge les contacts…')));
    if (err != null && assos.isEmpty) return JEtat(erreur: err, reessayer: _charger);
    final q = rechC.text.trim().toLowerCase();
    const typ = {'particulier': 'Particulier', 'pro': 'Pro', 'association': 'Association', 'administration': 'Mairie'};
    final cts = contacts.map((c) => {...c, 'cat': typ[c['type']] ?? '', 'contact': true}).toList();
    final assosD = depC.isEmpty ? assos : assos.where((a) => '${a['dep']}' == depC).toList();
    final l = vue == 1 ? assosD : (vue == 2 ? cts.where((c) => c['groupe'] == 'france').toList() : [...cts, ...assos]);
    final f = q.isEmpty ? l : l.where((a) => '${a['nom']} ${a['email']} ${a['ville']} ${a['cp']}'.toLowerCase().contains(q)).toList();
    final actives = assosD.where((a) => a['archive'] != true && a['desinscrit'] != true);
    return ListView(children: [
      Wrap(spacing: 7, runSpacing: 7, children: [
        _puce('Tous', vue == 0, () => setState(() => vue = 0)),
        _puce('Associations', vue == 1, () => setState(() => vue = 1)),
        _puce('France', vue == 2, () => setState(() => vue = 2)),
      ]),
      const SizedBox(height: 12),
      if (vue == 1) ...[
        Wrap(spacing: 7, runSpacing: 7, children: [
          _puce('Toute la région', depC.isEmpty, () => setState(() => depC = '')),
          for (final d in Mg.depsA) _puce(d.$2, depC == d.$1, () => setState(() => depC = d.$1)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _kpi(nombre(actives.length), 'avec e-mail'),
          const SizedBox(width: 8),
          _kpi(nombre(actives.where((a) => '${a['tel']}'.isNotEmpty).length), 'avec téléphone'),
          const SizedBox(width: 8),
          _kpi(nombre(assosD.where((a) => a['desinscrit'] == true).length), 'désinscrites'),
        ]),
        const SizedBox(height: 12),
      ],
      JChamp(rechC, aide: 'Chercher un nom, une commune, un e-mail…', onChanged: (_) => setState(() {})),
      const SizedBox(height: 10),
      for (final a in f.take(300))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: a['contact'] == true ? null : () => _fiche(a),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(color: a['archive'] == true ? const Color(0xFFF3F5F1) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kJBord, width: 1.5)),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${a['nom']}'.isEmpty ? '${a['email']}' : '${a['nom']}', style: titre(14), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text([if ('${a['ville']}'.isNotEmpty) '${a['ville']}', '${a['email']}', if (a['archive'] == true) 'archivée'].join(' · '), style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                ])),
                if ('${a['cat']}'.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                    decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 1.5)),
                    child: Text('${a['cat']}', style: titre(11)),
                  ),
              ]),
            ),
          ),
        ),
      if (f.length > 300) Padding(padding: const EdgeInsets.all(8), child: Text('${nombre(f.length - 300)} de plus : affinez la recherche.', style: texte(12.5, c: kG), textAlign: TextAlign.center)),
      if (f.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text('Aucun contact.', style: texte(13.5, c: kG), textAlign: TextAlign.center)),
    ]);
  }
}
