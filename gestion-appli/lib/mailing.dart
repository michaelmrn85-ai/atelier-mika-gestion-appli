import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
  // Pour qui
  List<Map> dest = [];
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
  // Quand
  bool plusTard = false;
  DateTime quand = DateTime.now().add(const Duration(hours: 1));
  bool envoi = false;
  // Programmés et résultats
  List<Map> annonces = [];
  List<Map> campagnes = [];
  List<Map> resultats = [];
  bool chargeListes = false;

  void maj() => notifyListeners();

  int get avecAppli => dest.where((d) => d['appli'] == true).length;
  int get nbMail => mode == 2 ? 0 : (mode == 0 ? dest.where((d) => d['appli'] != true).length : dest.length);
  bool get notif => mode != 1;

  Future<void> chargerAudience() async {
    chargeAud = true;
    maj();
    final r = await Future.wait([Api.get('$_A/mailing/audience?groupe=vendee'), Api.get('$_A/push/annonces')]);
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
    dest = ((j['destinataires'] as List?) ?? []).whereType<Map>().where((d) => d['source'] != 'France').toList();
    exclus = (j['exclus'] as Map?) ?? const {};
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
    if (jusqua >= 0 && dest.isEmpty && (mode != 2)) return 'Aucun client ne peut recevoir ce message.';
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
          final ong = JOnglets([('Nouvel envoi', 0), ('Programmés', e.programmes.length), ('Résultats', 0)], e.onglet, (i) {
            e.onglet = i;
            e.maj();
            if (i > 0) e.chargerListes();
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
          } else {
            corps = _Resultats(large: large);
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
    if (e.chargeAud && e.dest.isEmpty) return const Padding(padding: EdgeInsets.all(20), child: Center(child: ChargementM(legende: 'Je compte les clients…')));
    if (e.errAud != null) return JEtat(erreur: e.errAud, reessayer: e.chargerAudience);
    final ex = e.exclus;
    final sans = ((ex['sansAccord'] as num?) ?? 0) + ((ex['desinscrits'] as num?) ?? 0) + ((ex['enEchec'] as num?) ?? 0) + ((ex['sansEmail'] as num?) ?? 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      JC(
        sel: true,
        child: Row(children: [
          const JIcone(Icons.groups_outlined),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Clients qui acceptent les offres', style: titre(15)), Text('${e.avecAppli} avec l’appli · ${e.dest.length - e.avecAppli} par mail seulement', style: texte(12.5, c: kG, w: FontWeight.w600))])),
          JValeur(nombre(e.dest.length)),
        ]),
      ),
      const SizedBox(height: 10),
      JInfo('Pas inclus : $sans client${sans > 1 ? 's' : ''} sans accord pour les offres, désinscrits ou avec une adresse en échec. La loi l’impose, la Gestion le fait seule.', ic: Icons.verified_user_outlined),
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

class _Resultats extends StatelessWidget {
  final bool large;
  const _Resultats({required this.large});
  @override
  Widget build(BuildContext context) {
    final e = Mg.e;
    final items = <(String, String, String, int?, int?, String)>[];
    for (final c in e.resultats.take(30)) {
      final r = ((c['recipients'] as List?) ?? []).whereType<Map>().toList();
      if (r.isEmpty) continue;
      final o = r.where((x) => x['opened'] == true).length, k = r.where((x) => x['clicked'] == true).length;
      items.add(('${c['subject'] ?? ''}', 'Mail · ${r.length}', '${c['at'] ?? ''}', (o * 100 / r.length).round(), (k * 100 / r.length).round(), '${c['at'] ?? ''}'));
    }
    for (final a in e.annonces.where((a) => a['etat'] != 'planifie')) {
      final q = DateTime.fromMillisecondsSinceEpoch(((a['quand'] as num?) ?? 0).toInt()).toIso8601String();
      items.add(('${a['titre'] ?? ''}', 'Notification · ${a['envoyes'] ?? 0} téléphone${((a['envoyes'] as num?) ?? 0) > 1 ? 's' : ''}', q, null, null, q));
    }
    items.sort((a, b) => b.$6.compareTo(a.$6));
    if (items.isEmpty) return e.chargeListes ? const Center(child: ChargementM()) : const JEtat(vide: 'Pas encore de résultats.');
    Widget barre(String lib, int? p) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            SizedBox(width: 54, child: Text(lib, style: texte(12, c: kG, w: FontWeight.w700))),
            Expanded(
              child: LayoutBuilder(
                builder: (_, b) => Container(
                  height: 10,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(99)),
                  child: Container(width: b.maxWidth * ((p ?? 0) / 100), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99), border: (p ?? 0) > 0 ? Border.all(color: kMenuBord, width: 1.5) : null)),
                ),
              ),
            ),
            SizedBox(width: 48, child: Text(p == null ? '—' : '$p %', textAlign: TextAlign.right, style: titre(13))),
          ]),
        );
    final cartes = [
      for (final i in items)
        JC(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: Text(i.$1, style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis)), Text(jDate(i.$3), style: texte(12, c: kG, w: FontWeight.w700))]),
            Text(i.$2, style: texte(12.5, c: kG, w: FontWeight.w600)),
            barre('Ouvert', i.$4),
            barre('Cliqué', i.$5),
          ]),
        ),
    ];
    return RefreshIndicator(
      color: kN,
      onRefresh: e.chargerListes,
      child: large
          ? GridView.extent(maxCrossAxisExtent: 520, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 4.2, children: cartes)
          : ListView.separated(itemCount: cartes.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (_, i) => cartes[i]),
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
