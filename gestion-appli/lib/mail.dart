part of 'prisecommande.dart';

// ————————————————————————————————————————————————————————————————
// Mail (maquette 2.0-H validée) : la boîte mail de la Gestion web, en mode appli.
// Mêmes routes que la Gestion web : /caisse/api/inbox/*, /caisse/api/mail/send, /caisse/api/mails-journal.
// Rien ne part sans « Envoyer », après l'étape « Vérifier avant d'envoyer ».
// ————————————————————————————————————————————————————————————————

const _mlApi = '/caisse/api/inbox';
const _mlCoul = [Color(0xFFD9F7C4), Color(0xFFFFE9A8), Color(0xFFCFE8FF), Color(0xFFFFD6D6), Color(0xFFE6DCFF), Color(0xFFCDF3EA)];
const _mlDossiers = [('inbox', 'Reçus'), ('sent', 'Envoyés'), ('junk', 'Spam'), ('trash', 'Corbeille'), ('journal', 'Journal des envois')];
final _mlMin = RegExp(r'^[^\s@<>,;]+@[^\s@<>,;]+\.[^\s@<>,;]{2,}$');

String _mlNom(Object? a) {
  final s = '${a ?? ''}';
  final n = s.replaceAll(RegExp(r'<[^>]*>'), '').replaceAll(RegExp(r'^["\s]+|["\s]+$'), '');
  return n.isNotEmpty ? n : s.replaceAll(RegExp('[<>]'), '');
}

String _mlIni(Object? a) {
  const petits = {'de', 'des', 'du', 'la', 'le', 'les', 'et', 'l', 'd'};
  final n = _mlNom(a).replaceAll(RegExp(r'[^A-Za-zÀ-ÿ0-9 ]'), ' ').trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty && !petits.contains(x.toLowerCase())).toList();
  if (n.isEmpty) return '?';
  const sa = {'É': 'E', 'È': 'E', 'Ê': 'E', 'À': 'A', 'Â': 'A', 'Î': 'I', 'Ô': 'O', 'Ç': 'C'};
  return (n[0][0] + (n.length > 1 ? n[1][0] : (n[0].length > 1 ? n[0][1] : ''))).toUpperCase().split('').map((c) => sa[c] ?? c).join();
}

Color _mlCouleur(Object? t) {
  var h = 0;
  for (final c in _mlNom(t).codeUnits) {
    h = (h * 31 + c) & 0x7FFFFFFF;
  }
  return _mlCoul[h % _mlCoul.length];
}

// 2.2-Z4 (maquette validée le 27/12/2026) : une couleur par type d'expéditeur
const mlTypes = {'client': (Color(0xFFC9F7A8), 'Client'), 'banque': (Color(0xFFCFE6FF), 'Banque et paiements'), 'four': (Color(0xFFFFE2C2), 'Fournisseur'), 'asso': (Color(0xFFE7DBFF), 'Association'), 'autre': (Color(0xFFECEFE8), 'Autre')};
String _mlAdr(Object? a) {
  final s = '${a ?? ''}', m = RegExp(r'<([^>]+)>').firstMatch(s);
  return (m?.group(1) ?? s).trim().toLowerCase();
}

/// « Aujourd'hui », « Hier » ou « 25 décembre » : les titres de jour de la liste
String _mlJour(Object? iso) {
  final d = _mlDate(iso);
  if (d == null) return '';
  final auj = DateTime.now(), j = DateTime(auj.year, auj.month, auj.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  return j == 0 ? 'Aujourd’hui' : j == 1 ? 'Hier' : '${d.day} ${_moisNoms[d.month - 1]}';
}

String _mlHeure(Object? iso) {
  final d = _mlDate(iso);
  return d == null ? '' : '${_p2(d.hour)}:${_p2(d.minute)}';
}

/// « À payer » / « À voir » : relance, retard, rejet…
String? _mlAlerte(Map m) {
  final t = '${m['subject'] ?? ''}';
  if (RegExp(r'retard|impayé|impaye|rappel de paiement|relance|à régler|a regler|échéance|overdue|past due', caseSensitive: false).hasMatch(t)) return 'À payer';
  if (RegExp(r'rejet|refus|échec|echec|failed|bloqué|suspendu|declined', caseSensitive: false).hasMatch(t)) return 'À voir';
  return null;
}

DateTime? _mlDate(Object? iso) => DateTime.tryParse('${iso ?? ''}')?.toLocal();

String _mlQuandLong(Object? iso) {
  final d = _mlDate(iso);
  if (d == null) return '';
  final h = '${_p2(d.hour)}:${_p2(d.minute)}', auj = DateTime.now();
  final j = DateTime(auj.year, auj.month, auj.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  return j == 0 ? 'aujourd’hui à $h' : j == 1 ? 'hier à $h' : 'le ${d.day} ${_moisNoms[d.month - 1]} à $h';
}

String _mlTaille(Object? n) {
  final v = _dfN(n);
  return v > 1048576 ? '${(v / 1048576).toStringAsFixed(1).replaceAll('.', ',')} Mo' : '${math.max(1, (v / 1024).round())} Ko';
}

String _mlExt(String nom) {
  final p = nom.split('.');
  return (p.length > 1 ? p.last : 'PJ').toUpperCase().substring(0, math.min(4, (p.length > 1 ? p.last : 'PJ').length));
}

String _mlEsc(String t) => t.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

String _mlEntites(String t) => t
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', '’')
    .replaceAll('&rsquo;', '’')
    .replaceAll('&eacute;', 'é')
    .replaceAll('&egrave;', 'è')
    .replaceAll('&agrave;', 'à')
    .replaceAll('&ccedil;', 'ç')
    .replaceAll('&euro;', '€')
    .replaceAll('&amp;', '&');

/// Texte d'un mail (pour citer, transférer, l'assistant)
String _mlTexteDe(Map m) {
  final t = '${m['text'] ?? ''}'.trim();
  if (t.isNotEmpty) return t;
  return _mlEntites('${m['html'] ?? ''}'
          .replaceAll(RegExp(r'<style[\s\S]*?</style>|<head[\s\S]*?</head>', caseSensitive: false), '')
          .replaceAll(RegExp(r'<br\s*/?>|</p>|</div>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'<[^>]*>'), ''))
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Message cité : on ne montre que ce que la personne vient d'écrire (l'historique est replié, un bouton l'affiche)
/// Mail transféré (« Forwarded message », « Message transféré ») : le contenu transféré EST le mail, il ne se cache jamais comme une citation
bool _mlTransfere(String x) => RegExp(r'-{3,}\s*(Forwarded message|Message transféré|Mail transféré|Message transfere)|Début du message réexpédié|Begin forwarded message', caseSensitive: false).hasMatch(x);

String _mlCoupeCite(String x) {
  if (_mlTransfere(x)) return x;
  bool vis(String t) => t.replaceAll(RegExp(r'<style[\s\S]*?</style>|<[^>]*>|&nbsp;|\s', caseSensitive: false), '').length >= 3;
  var y = x
      .replaceAll(RegExp(r'<blockquote[\s\S]*?</blockquote>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<div[^>]*class="[^"]*gmail_quote[^"]*"[\s\S]*$', caseSensitive: false), '')
      .replaceAll(RegExp(r'<div[^>]*id="divRplyFwdMsg"[\s\S]*$', caseSensitive: false), '');
  final re = RegExp(r'(Le\s+(?:[a-zéû.]+\s+)?\d{1,2}\s[^\n]{3,220}?\sa écrit\s*:|On\s[^\n]{3,220}?\swrote\s*:|-{3,}\s*(Message d.origine|Original Message)[^<]{0,40})', caseSensitive: false);
  final i = y.indexOf(re);
  if (i > 0 && vis(y.substring(0, i))) y = y.substring(0, i);
  if (!RegExp(r'<[a-z][\s\S]*>', caseSensitive: false).hasMatch(y)) {
    final L = y.split('\n'), k = L.indexWhere((l) => RegExp(r'^\s*>').hasMatch(l));
    if (k > 0 && vis(L.sublist(0, k).join('\n'))) y = L.sublist(0, k).join('\n');
  }
  return vis(y) ? y : x;
}

bool _mlACite(Map m) {
  final o = '${m['html'] ?? ''}'.isNotEmpty ? '${m['html']}' : '${m['text'] ?? ''}';
  return _mlCoupeCite(o).length < o.length - 40;
}

String _mlCitation(Map m) {
  final d = _mlDate(m['date']);
  final quand = d == null ? '' : '${d.day} ${_moisNoms[d.month - 1]} ${d.year} à ${_p2(d.hour)}:${_p2(d.minute)}';
  return 'Le $quand, ${m['from'] ?? ''} a écrit :\n${_mlTexteDe(m).substring(0, math.min(6000, _mlTexteDe(m).length)).split('\n').map((l) => '> $l').join('\n')}';
}

String _mlPrenom(Object? a) {
  final n = _mlNom(a);
  return n.contains('@') ? '' : n.split(RegExp(r'\s+')).first;
}

const _mlModeles = [
  ('devis', 'Devis envoyé', 'Merci pour votre demande. Vous trouverez ci-joint le devis.\nIl est valable 30 jours ; vous pouvez le valider directement en ligne.'),
  ('prete', 'Commande prête', 'Votre commande est prête ! Vous pouvez venir la récupérer à l’atelier, 3 rue de la Fragonnette à Chauché, aux horaires d’ouverture.'),
  ('bat', 'BAT à valider', 'Vous trouverez ci-joint le BAT de votre commande. Merci de le vérifier et de me confirmer que tout est bon pour lancer l’impression.'),
  ('relance', 'Relance facture', 'Sauf erreur de ma part, la facture ci-jointe reste à régler. Vous pouvez la payer par virement ou directement à l’atelier.\nMerci d’avance.'),
];

/// Un morceau du message en cours d'écriture : du texte, ou une photo collée dans le texte
class _MlBloc {
  final _MlRiche? t;
  final FocusNode? f;
  final Uint8List? img;
  final String cid;
  _MlBloc.texte([String s = '']) : t = _MlRiche(s), f = FocusNode(), img = null, cid = '';
  _MlBloc.photo(Uint8List this.img) : t = null, f = null, cid = 'img-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
}

/// Champ de texte qui montre le gras, l'italique et le souligné (repères ** _ __ discrets, comme une messagerie)
class _MlRiche extends TextEditingController {
  _MlRiche(String s) : super(text: s);
  static final _re = RegExp(r'(\*\*[^*\n]+\*\*|__[^_\n]+__|(?<![_\w])_[^_\n]+_(?![_\w])|\[[^\]\n]+\]\([^)\s]+\))');
  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final t = text, enfants = <InlineSpan>[];
    final rep = (style ?? const TextStyle()).copyWith(color: const Color(0xFFB9C1B4), fontWeight: FontWeight.w400, fontStyle: FontStyle.normal, decoration: TextDecoration.none);
    var i = 0;
    for (final m in _re.allMatches(t)) {
      if (m.start > i) enfants.add(TextSpan(text: t.substring(i, m.start), style: style));
      final s = m[0]!;
      if (s.startsWith('**')) {
        enfants.addAll([TextSpan(text: '**', style: rep), TextSpan(text: s.substring(2, s.length - 2), style: style?.copyWith(fontWeight: FontWeight.w800)), TextSpan(text: '**', style: rep)]);
      } else if (s.startsWith('__')) {
        enfants.addAll([TextSpan(text: '__', style: rep), TextSpan(text: s.substring(2, s.length - 2), style: style?.copyWith(decoration: TextDecoration.underline)), TextSpan(text: '__', style: rep)]);
      } else if (s.startsWith('_')) {
        enfants.addAll([TextSpan(text: '_', style: rep), TextSpan(text: s.substring(1, s.length - 1), style: style?.copyWith(fontStyle: FontStyle.italic)), TextSpan(text: '_', style: rep)]);
      } else {
        final k = s.indexOf('](');
        enfants.addAll([TextSpan(text: '[', style: rep), TextSpan(text: s.substring(1, k), style: style?.copyWith(color: kVt, decoration: TextDecoration.underline)), TextSpan(text: s.substring(k), style: rep)]);
      }
      i = m.end;
    }
    if (i < t.length) enfants.add(TextSpan(text: t.substring(i), style: style));
    return TextSpan(style: style, children: enfants);
  }
}

/// Texte avec repères → HTML du mail
String _mlVersHtml(String t) {
  var h = _mlEsc(t);
  h = h.replaceAllMapped(RegExp(r'\[([^\]\n]+)\]\(((?:https?://|mailto:)[^)\s]+)\)'), (m) => '<a href="${m[2]}">${m[1]}</a>');
  h = h.replaceAllMapped(RegExp(r'\*\*([^*\n]+)\*\*'), (m) => '<b>${m[1]}</b>');
  h = h.replaceAllMapped(RegExp(r'__([^_\n]+)__'), (m) => '<u>${m[1]}</u>');
  h = h.replaceAllMapped(RegExp(r'(?<![_\w])_([^_\n]+)_(?![_\w])'), (m) => '<i>${m[1]}</i>');
  return h.replaceAll('\n', '<br>');
}

/// Le groupe « Pros, associations, administrations » (même liste que le Mailing), tout en Cci
class _MlGroupe {
  final List<(String, String, bool)> liste; // adresse, nom, a l'appli
  bool appli = true, sans = true;
  final retires = <String>{};
  _MlGroupe(this.liste);
  List<(String, String, bool)> get choisis => [for (final r in liste) if ((r.$3 ? appli : sans) && !retires.contains(r.$1)) r];
}

/// Un mail en cours d'écriture (Répondre, Transférer, Nouveau message)
class _MlEcr {
  final String titre;
  String qui = '', prenom = '', inReplyTo = '', references = '', sig = '';
  final to = <String>[], cc = <String>[], cci = <String>[];
  bool ccVu = false, cciVu = false, citeOuvert = false, brouillonOk = false, occupe = false, ia = false;
  _MlGroupe? groupe;
  final sujet = TextEditingController();
  final blocs = <_MlBloc>[];
  final pj = <(String, String, Uint8List)>[]; // nom, type, octets
  (String, String, String)? cite; // titre, texte, citation
  _MlEcr(this.titre, {String texte = ''}) {
    blocs.add(_MlBloc.texte(texte));
  }
  bool get nouveau => titre == 'Nouveau message';
  String get texte => [for (final b in blocs) if (b.t != null) b.t!.text].join('\n').trim();
  int get nbPhotos => blocs.where((b) => b.img != null).length;
  _MlBloc get blocActif => blocs.lastWhere((b) => b.f?.hasFocus == true, orElse: () => blocs.lastWhere((b) => b.t != null));
  void liberer() {
    for (final b in blocs) {
      b.t?.dispose();
      b.f?.dispose();
    }
  }
}

class Ml extends ChangeNotifier {
  static final e = Ml();
  String box = 'inbox', requete = '', msg = '';
  bool msgOk = true, occupe = false, imgs = false, citeVu = false, enAttente = false;
  int page = 1;
  Map? liste, cur, journal;
  int? nonLus, ouverture;
  final selec = <int>{};
  DateTime majLe = DateTime.now();
  _MlEcr? ecr;
  Map? fiche;
  List<Map>? sigs;
  String jFiltre = '';
  // 2.2-Z4 : filtre de la liste, suivi des mails envoyés, mail ouvert tout seul (reste « Nouveau »)
  String filtre = 'tous';
  List<Map>? suivi;
  bool auto = false, grand = false;
  final rech = TextEditingController();
  Timer? _veille;
  final _carnet = <String, (String, String)>{}; // adresse → nom, précision
  bool _carnetPret = false;

  void maj() {
    // le badge « Mail » du menu suit les non lus de la boîte
    if (nonLus != null && Chiffres.mails != nonLus) {
      Chiffres.mails = nonLus;
      Chiffres.tic.value++;
    }
    notifyListeners();
  }

  // Confirmation : petite barre verte 3 s (plus de bandeau dans la page)
  void dire(String t, {bool ok = true}) {
    msg = '';
    msgOk = ok;
    annoncer(ok || t.isEmpty ? t : 'Impossible : $t');
    maj();
  }

  List<Map> get msgs => [for (final m in _l(liste?['messages'])) if (m is Map) m];
  bool get envoyes => box == 'sent';
  String depuis() {
    final m = DateTime.now().difference(majLe).inMinutes;
    return m < 1 ? 'à l’instant' : 'il y a $m min';
  }

  /// Le menu s'ouvre : la boîte se charge et se met à jour toute seule (un mail qui arrive s'ajoute en haut)
  void demarrer() {
    if (liste == null && !occupe && box != 'journal') charger();
    veiller();
  }

  /// Veille de la boîte, dès l'ouverture de l'appli (23/12) : on interroge l'état (instantané, le serveur écoute la boîte
  /// en continu) toutes les 8 s ; la liste n'est relue que quand un mail arrive, et la carte « Nouveau mail » s'affiche
  /// en bas à droite, quel que soit l'écran (même carte que la Gestion web, maquette du 14/12).
  int? _ver, _nl;
  void veiller() {
    _veille ??= Timer.periodic(const Duration(seconds: 8), (_) => _veilleTic());
    _veilleTic();
  }

  Future<void> _veilleTic() async {
    final s = await Api.get('$_mlApi/status');
    if (!s.ok) return;
    final j = _m(s.json);
    if (j['configured'] != true) return;
    final ver = (j['version'] as num?)?.toInt(), nl = (j['unseen'] as num?)?.toInt();
    final premier = _nl == null;
    final change = !premier && (ver != _ver || nl != _nl);
    final plus = !premier && nl != null && nl > (_nl ?? 0);
    _ver = ver;
    _nl = nl;
    if (nl != null && nl != nonLus) {
      nonLus = nl;
      maj();
    }
    if (change) await _actuAuto();
    if (plus) _carteNouveau(nl - (_nlAvant ?? nl) > 1 ? nl - (_nlAvant ?? nl) : 1);
    _nlAvant = nl;
  }

  int? _nlAvant;
  OverlayEntry? _carte;
  Timer? _carteT;
  void _fermerCarte() {
    _carteT?.cancel();
    _carte?.remove();
    _carte = null;
  }

  Future<void> _carteNouveau(int k) async {
    final ctx = contexteGlobal?.call();
    if (ctx == null) return;
    final r = await Api.get('/caisse/api/apercu-mail');
    final m = r.ok ? _m(_m(r.json)['mail']) : const {};
    final ov = Overlay.maybeOf(ctx, rootOverlay: true);
    if (ov == null) return;
    _fermerCarte();
    final de = '${m['de'] ?? ''}';
    final ini = RegExp(r'[A-Za-zÀ-ÿ0-9]+').allMatches(de).take(2).map((x) => x.group(0)![0]).join().toUpperCase();
    final d = DateTime.tryParse('${m['date'] ?? ''}')?.toLocal();
    final h = d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final uid = (m['uid'] as num?)?.toInt();
    Future<void> aller(bool rep) async {
      _fermerCarte();
      Nav.aller('mail');
      if (box != 'inbox' || requete.isNotEmpty) choisirBox('inbox');
      if (uid != null) {
        await ouvrir(uid);
        if (rep) repondre();
      }
    }

    var dessus = false;
    _carte = OverlayEntry(builder: (_) => Positioned(
          right: 18,
          bottom: 18,
          child: MouseRegion(
            onEnter: (_) => dessus = true,
            onExit: (_) => dessus = false,
            child: Material(
              color: Colors.white,
              elevation: 10,
              shadowColor: kN.withValues(alpha: .35),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFDFE4DB), width: 1.5)),
              clipBehavior: Clip.antiAlias,
              child: Container(
                width: 380,
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: kV, width: 5))),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Transform(transform: Matrix4.skewX(-.32), child: Container(width: 5, height: 16, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2)))),
                    const SizedBox(width: 9),
                    Expanded(child: Text(k > 1 ? '$k nouveaux mails' : 'Nouveau mail', style: titre(15))),
                    InkWell(onTap: _fermerCarte, child: const Padding(padding: EdgeInsets.all(2), child: Icon(Icons.close_rounded, size: 22, color: kG))),
                  ]),
                  if (m.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(width: 40, height: 40, alignment: Alignment.center, decoration: const BoxDecoration(color: Color(0xFFEEF1EA), shape: BoxShape.circle), child: Text(ini.isEmpty ? '✉' : ini, style: titre(14))),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(de, style: texte(14, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          Text(h, style: texte(12, c: kG)),
                        ]),
                        const SizedBox(height: 2),
                        Text('${m['objet'] ?? ''}', style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text('${m['extrait'] ?? ''}', style: texte(13, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
                      ])),
                    ]),
                  ],
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(child: Material(color: kV, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: kN, width: 2)), child: InkWell(borderRadius: BorderRadius.circular(10), onTap: () => aller(false), child: Padding(padding: const EdgeInsets.all(10), child: Text('Ouvrir', textAlign: TextAlign.center, style: titre(14)))))),
                    if (m.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Expanded(child: Material(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: kN, width: 2)), child: InkWell(borderRadius: BorderRadius.circular(10), onTap: () => aller(true), child: Padding(padding: const EdgeInsets.all(9), child: Text('Répondre', textAlign: TextAlign.center, style: titre(14)))))),
                    ],
                  ]),
                ]),
              ),
            ),
          ),
        ));
    ov.insert(_carte!);
    var reste = 10;
    _carteT = Timer.periodic(const Duration(seconds: 1), (t) {
      if (dessus) return;
      if (--reste <= 0) _fermerCarte();
    });
  }

  Future<void> charger({bool frais = false}) async {
    if (box == 'journal') return chargerJournal();
    majLe = DateTime.now();
    occupe = true;
    maj();
    final r = requete.isNotEmpty ? await Api.get('$_mlApi/search?box=$box&q=${Uri.encodeComponent(requete)}') : await Api.get('$_mlApi/list?box=$box&page=$page${frais ? '&fresh=1' : ''}');
    if (r.ok) {
      liste = _m(r.json);
      msg = '';
    } else {
      liste = null;
      dire(r.erreur, ok: false);
    }
    await _statut();
    if (box == 'sent') await chargerSuivi();
    if (Cli.e.L.isEmpty && !Cli.e.charge) Cli.e.charger().then((_) => maj());
    occupe = false;
    maj();
    // 2.2-Z4 : sur grand écran, le dernier mail s'ouvre tout seul à droite (sans le marquer lu)
    if (grand && cur == null && ecr == null && requete.isEmpty && msgs.isNotEmpty) ouvrir((msgs.first['uid'] as num?)?.toInt() ?? 0, auto: true);
  }

  Future<void> chargerSuivi() async {
    final r = await Api.get('/caisse/api/mail/suivi');
    if (r.ok) suivi = [for (final x in _l(_m(r.json)['envois'])) if (x is Map) x];
  }

  /// L'envoi suivi qui correspond à un mail des Envoyés (même objet, même destinataire, à quelques minutes près)
  Map? suiviDe(Map m) {
    if (!envoyes || suivi == null) return null;
    final t = _mlDate(m['date']), a = _mlAdr(m['to']);
    if (t == null) return null;
    return suivi!.where((x) => '${x['sujet']}' == '${m['subject']}' && '${x['to']}'.toLowerCase().contains(a) && (_mlDate(x['at'])?.difference(t).inMinutes.abs() ?? 99) < 15).firstOrNull;
  }

  /// client, banque, four (fournisseur), asso, autre
  String typeExp(Map m) {
    final qui = envoyes ? m['to'] : m['from'], a = _mlAdr(qui), t = '${_mlNom(qui)} $a ${m['subject'] ?? ''}'.toLowerCase();
    final c = Cli.e.L.where((c) => '${c['email'] ?? ''}'.toLowerCase() == a).firstOrNull;
    if (c != null && '${c['type']}' == 'association') return 'asso';
    if (RegExp(r'\b(asso|association|amicale|club|ape|apel|comité|comite|foyer|fanfare|chorale)\b').hasMatch(t)) return 'asso';
    if (RegExp(r'banque|bank|crédit|credit|mutuel|monetico|paypal|sumup|stripe|qonto|pennylane|paiement|payment|chèque|cheque|urssaf|impots|impôts|dgfip').hasMatch(t)) return 'banque';
    if (c != null) return 'client';
    if (RegExp(r'print|imprim|papeterie|grossiste|pro-laser|prolaser|fournisseur|exaprint|realisaprint|saxoprint|antalis|inapa').hasMatch(t)) return 'four';
    return 'autre';
  }

  List<Map> get filtres => [
        for (final m in msgs)
          if (filtre == 'tous' ||
              (filtre == 'nouveaux' && m['seen'] != true && !envoyes) ||
              (filtre == 'pj' && '${m['pj'] ?? ''}'.isNotEmpty) ||
              (filtre == 'clients' && ['client', 'asso'].contains(typeExp(m))) ||
              (filtre == 'paiements' && typeExp(m) == 'banque') ||
              (filtre == 'fournisseurs' && typeExp(m) == 'four') ||
              (filtre == 'ouv' && _l(suiviDe(m)?['ouv']).isNotEmpty) ||
              (filtre == 'pasouv' && suiviDe(m) != null && _l(suiviDe(m)?['ouv']).isEmpty) ||
              (filtre == 'clic' && _l(suiviDe(m)?['clics']).isNotEmpty))
            m
      ];

  Future<void> marquerLu() async {
    final u = (cur?['uid'] as num?)?.toInt();
    if (u == null || !await agir('seen', {'value': true})) return;
    final l = msgs.where((x) => x['uid'] == u).firstOrNull;
    if (l != null && l['seen'] != true) {
      l['seen'] = true;
      if (nonLus != null && nonLus! > 0) nonLus = nonLus! - 1;
    }
    auto = false;
    maj();
  }

  Future<void> _statut() async {
    final s = await Api.get('$_mlApi/status');
    if (s.ok) nonLus = _m(s.json)['configured'] == true ? (_m(s.json)['unseen'] as num?)?.toInt() : null;
  }

  Future<void> _actuAuto() async {
    if (liste == null || occupe || requete.isNotEmpty || box != 'inbox' || page != 1) return;
    final r = await Api.get('$_mlApi/list?box=inbox&page=1&fresh=1');
    if (!r.ok || box != 'inbox' || requete.isNotEmpty) return;
    String sig(Map? x) => [for (final m in _l(x?['messages'])) if (m is Map) '${m['uid']}${m['seen'] == true ? 's' : 'n'}'].join(',');
    if (sig(_m(r.json)) == sig(liste)) return;
    liste = _m(r.json);
    majLe = DateTime.now();
    await _statut();
    maj();
  }

  void choisirBox(String b) {
    box = b;
    filtre = 'tous';
    page = 1;
    cur = null;
    selec.clear();
    requete = '';
    rech.clear();
    fiche = null;
    _fermerEcr();
    charger();
  }

  void chercher(String q) {
    requete = q.trim();
    page = 1;
    cur = null;
    charger();
  }

  Future<void> ouvrir(int uid, {bool auto = false}) async {
    _fermerEcr();
    imgs = false;
    citeVu = false;
    cur = null;
    fiche = null;
    ouverture = uid;
    maj();
    final r = await Api.get('$_mlApi/message?box=$box&uid=$uid${auto ? '&seen=0' : ''}');
    if (ouverture != uid) return;
    if (r.ok) {
      cur = Map.of(_m(r.json));
      final l = msgs.where((x) => x['uid'] == uid).firstOrNull;
      this.auto = auto && l != null && l['seen'] != true;
      if (!auto && l != null && l['seen'] != true) {
        l['seen'] = true;
        if (nonLus != null && nonLus! > 0) nonLus = nonLus! - 1;
      }
      imgs = box != 'junk';   // 2.2-I : images affichées d'office (mailings, confirmations), sauf dans le Spam
      _imagesLourdes(cur!);
      _chercherClient(cur!);
    } else {
      dire(r.erreur, ok: false);
    }
    ouverture = null;
    maj();
  }

  void fermerMail() {
    cur = null;
    maj();
  }

  // Photos collées trop lourdes pour arriver avec le mail : chargées ensuite, réduites par le serveur
  Future<void> _imagesLourdes(Map m) async {
    final h = '${m['html'] ?? ''}';
    final inl = m['inline'] is Map ? Map.of(m['inline'] as Map) : <dynamic, dynamic>{};
    final ids = RegExp(r'cid:([^"\s)>' "'" r']+)', caseSensitive: false).allMatches(h).map((x) => x.group(1)!).toSet().where((id) => '${inl[id] ?? ''}'.isEmpty).toList();
    if (ids.isEmpty) return;
    var trouve = false;
    await Future.wait(ids.map((id) async {
      final b = await Api.octets('$_mlApi/inline?box=${Uri.encodeComponent(box)}&uid=${m['uid']}&cid=${Uri.encodeComponent(id)}');
      if (b == null || b.isEmpty) return;
      inl[id] = 'data:image/jpeg;base64,${base64Encode(b)}';
      trouve = true;
    }));
    if (!trouve || cur?['uid'] != m['uid']) return;
    cur!['inline'] = inl;
    maj();
  }

  // Images distantes : bloquées, sauf pour un expéditeur déjà autorisé (retenu sur cet appareil)
  static const _imgK = 'ng-mail-images-ok';
  String _imgCle(Map m) => '${m['fromAddr'] ?? m['from'] ?? ''}'.toLowerCase().trim();
  Future<void> afficherImages() async {
    if (cur == null) return;
    imgs = true;
    final p = await SharedPreferences.getInstance(), L = p.getStringList(_imgK) ?? [];
    if (!L.contains(_imgCle(cur!))) await p.setStringList(_imgK, [...L, _imgCle(cur!)].reversed.take(300).toList().reversed.toList());
    maj();
  }

  // La fiche du client qui a écrit (retrouvé par son adresse)
  Future<void> _chercherClient(Map m) async {
    final ad = envoyes ? _mlAdr(m['to']) : '${m['fromAddr'] ?? ''}'.trim().toLowerCase();
    if (ad.isEmpty) return;
    if (Cli.e.L.isEmpty && !Cli.e.charge) await Cli.e.charger();
    final c = Cli.e.L.where((c) => '${c['email'] ?? ''}'.toLowerCase() == ad || _l(c['contacts']).any((k) => k is Map && '${k['email'] ?? ''}'.toLowerCase() == ad)).firstOrNull;
    if (cur?['uid'] != m['uid']) return;
    fiche = c ?? {'_aucun': true};
    maj();
  }

  int nbDevisDe(Map c) {
    final n = '${c['numero'] ?? ''}', nom = _nomClient(c).toLowerCase();
    return Df.e.devis.where((d) => d.client.toLowerCase() == nom || (n.isNotEmpty && d.id.contains(n))).length;
  }

  Future<bool> agir(String action, [Map<String, dynamic>? extra]) async {
    final r = await Api.post('$_mlApi/action', {'action': action, 'box': box, 'uid': cur?['uid'], ...?extra});
    if (!r.ok) dire(r.erreur, ok: false);
    return r.ok;
  }

  void _retirer(Iterable<int> uids) {
    final A = uids.toSet();
    final avant = msgs.length;
    liste?['messages'] = [for (final m in msgs) if (!A.contains((m['uid'] as num?)?.toInt())) m];
    final n = avant - msgs.length;
    if (liste?['total'] is num) liste!['total'] = math.max(0, (liste!['total'] as num).toInt() - n);
  }

  Future<void> nonLu() async {
    final u = (cur?['uid'] as num?)?.toInt();
    if (u == null || !await agir('seen', {'value': false})) return;
    msgs.where((x) => x['uid'] == u).firstOrNull?['seen'] = false;
    nonLus = (nonLus ?? 0) + 1;
    auto = true;   // 2.2-Z4 : le mail reste ouvert, repassé en « Nouveau »
    maj();
  }

  Future<void> deplacer(String vers) async {
    final u = (cur?['uid'] as num?)?.toInt();
    if (u == null) return;
    enAttente = true;
    attente(vers == 'junk' ? 'Déplacement dans Spam…' : 'Retour dans Reçus…');
    maj();
    if (await agir('move', {'to': vers})) {
      _retirer([u]);
      cur = null;
      dire(vers == 'junk' ? 'Mail mis dans Spam.' : 'Mail remis dans Reçus.');
    }
    attente(null);
    enAttente = false;
    maj();
  }

  Future<void> supprimer() async {
    final u = (cur?['uid'] as num?)?.toInt();
    if (u == null) return;
    enAttente = true;
    attente(box == 'trash' ? 'Suppression…' : 'Mise à la corbeille…');
    maj();
    if (await agir('delete')) {
      _retirer([u]);
      cur = null;
      dire(box == 'trash' ? 'Mail supprimé définitivement.' : 'Mail mis à la corbeille.');
    }
    attente(null);
    enAttente = false;
    maj();
  }

  void basculerSel(int uid) {
    selec.contains(uid) ? selec.remove(uid) : selec.add(uid);
    maj();
  }

  Future<void> lot(String action) async {
    final uids = selec.toList();
    if (uids.isEmpty) return;
    enAttente = true;
    final nb = uids.length > 1 ? ' de ${uids.length} mails' : '';
    attente(action == 'delete' ? (box == 'trash' ? 'Suppression$nb…' : 'Mise à la corbeille$nb…') : 'Un instant…');
    maj();
    final r = await Api.post('$_mlApi/action', {'action': action, 'box': box, 'uids': uids, 'value': true});
    attente(null);
    enAttente = false;
    if (!r.ok) return dire(r.erreur, ok: false);
    final f = (_m(r.json)['faits'] as num?)?.toInt() ?? uids.length, pl = f > 1 ? 's' : '';
    if (action == 'delete') {
      if (cur != null && selec.contains(cur!['uid'])) cur = null;
      _retirer(uids);
      annoncer('$f mail$pl ${box == 'trash' ? 'supprimé$pl' : 'mis à la corbeille'}.');
    } else {
      for (final m in msgs) {
        if (selec.contains(m['uid'])) m['seen'] = true;
      }
      annoncer('$f mail$pl marqué$pl comme lu$pl.');
    }
    msgOk = true;
    selec.clear();
    maj();
    _statut().then((_) => maj());
  }

  // ——— Journal des envois
  Future<void> chargerJournal() async {
    occupe = true;
    maj();
    final r = await Api.get('/caisse/api/mails-journal?n=2000');
    occupe = false;
    if (r.ok) {
      journal = _m(r.json);
    } else {
      dire('Le journal ne se charge pas : ${r.erreur}', ok: false);
    }
    maj();
  }

  Future<void> renvoyer(Map l, {String adresse = ''}) async {
    final r = await Api.post('/caisse/api/mails-journal/${Uri.encodeComponent('${l['id']}')}/renvoyer', {'adresse': adresse});
    r.ok ? dire('Mail renvoyé : « ${l['sujet']} ».') : dire('Renvoi impossible : ${r.erreur}', ok: false);
    await chargerJournal();
  }

  Future<void> essai() async {
    final r = await Api.post('/caisse/api/mails-journal/essai', {});
    r.ok ? dire('Mail d’essai parti vers ${_m(r.json)['a'] ?? 'l’adresse de l’atelier'} : regarde s’il arrive en boîte de réception ou dans les spams.') : dire('L’essai n’est pas parti : ${r.erreur}', ok: false);
    await chargerJournal();
  }

  // ——— Écrire
  void _fermerEcr() {
    ecr?.liberer();
    ecr = null;
  }

  Future<void> chargerSigs() async {
    if (sigs != null) return;
    final r = await Api.get('/caisse/api/signatures');
    sigs = [for (final s in _l(_m(r.json)['signatures'])) if (s is Map) s];
    maj();
  }

  Map? sigDe(_MlEcr f) {
    final L = (sigs ?? []).where((x) => x['actif'] != false).toList();
    return L.where((x) => x['id'] == f.sig).firstOrNull ?? L.where((x) => x['defaut'] == true).firstOrNull ?? L.firstOrNull;
  }

  /// 2.2-Z4 : relancer un mail envoyé (Envoyés)
  void relancer() {
    final m = cur;
    if (m == null) return;
    final s = '${m['subject'] ?? ''}', ad = _mlAdr(m['to']);
    _fermerEcr();
    final f = _MlEcr('Relancer', texte: 'Bonjour,\n\nJe me permets de revenir vers vous au sujet de mon précédent message.\n\nBonne journée,')
      ..cite = ('Message envoyé le ${_dfJ(m['date'])}', _mlTexteDe(m), _mlCitation(m));
    if (ad.isNotEmpty) f.to.add(ad);
    f.sujet.text = RegExp(r'^(relance|re)\s*:', caseSensitive: false).hasMatch(s) ? s : 'Relance : $s';
    ecr = f;
    chargerSigs();
    _remplirCarnet();
    maj();
  }

  void repondre({bool tous = false, String rapide = ''}) {
    final m = cur;
    if (m == null) return;
    final q = _mlNom(m['from']), p = _mlPrenom(m['from']), s = '${m['subject'] ?? ''}';
    _fermerEcr();
    final f = _MlEcr('Répondre', texte: 'Bonjour${p.isEmpty ? '' : ' $p'},\n\n${rapide.isEmpty ? '\n' : rapide}\n\nBonne journée,')
      ..qui = q
      ..prenom = p
      ..inReplyTo = '${m['messageId'] ?? ''}'
      ..references = ['${m['references'] ?? ''}', '${m['messageId'] ?? ''}'].where((x) => x.isNotEmpty).join(' ')
      ..cite = ('Message de $q du ${_dfJ(m['date'])}', _mlTexteDe(m), _mlCitation(m));
    final ad = '${m['fromAddr'] ?? ''}';
    if (ad.isNotEmpty) f.to.add(ad);
    f.sujet.text = RegExp(r'^re\s*:', caseSensitive: false).hasMatch(s) ? s : 'RE : $s';
    if (tous) {
      f.cc.addAll(_ccTous(m));
      f.ccVu = f.cc.isNotEmpty;
    }
    ecr = f;
    chargerSigs();
    _remplirCarnet();
    maj();
  }

  void transferer() {
    final m = cur;
    if (m == null) return;
    final s = '${m['subject'] ?? ''}';
    final d = _mlDate(m['date']);
    final t = '---------- Message transféré ----------\nDe : ${m['from'] ?? ''}\nDate : ${d == null ? '' : '${d.day} ${_moisNoms[d.month - 1]} ${d.year} à ${_p2(d.hour)}:${_p2(d.minute)}'}\nObjet : $s\n\n${_mlTexteDe(m)}';
    _fermerEcr();
    final f = _MlEcr('Transférer', texte: 'Bonjour,\n\n\n\nBonne journée,')
      ..cite = ('Message transféré de ${_mlNom(m['from'])} du ${_dfJ(m['date'])}', t, t)
      ..citeOuvert = true;
    f.sujet.text = RegExp(r'^(tr|fwd?)\s*:', caseSensitive: false).hasMatch(s) ? s : 'TR : $s';
    ecr = f;
    chargerSigs();
    _remplirCarnet();
    maj();
  }

  Future<void> nouveau({String a = '', String sujet = ''}) async {
    _fermerEcr();
    cur = null;
    final f = _MlEcr('Nouveau message');
    if (a.isNotEmpty) f.to.add(a);
    f.sujet.text = sujet;
    ecr = f;
    if (a.isEmpty && sujet.isEmpty) await _reprendreBrouillon(f);
    chargerSigs();
    _remplirCarnet();
    maj();
  }

  /// Une photo collée ou choisie va dans le texte, à l'endroit du curseur
  void collerPhoto(Uint8List b) {
    if (ecr != null) _mlInsererPhoto(this, ecr!, b);
  }

  void abandonner() {
    _oublierBrouillon();
    _fermerEcr();
    maj();
  }

  List<String> _ccTous(Map m) {
    List<String> ex(Object? t) => RegExp(r'''[^\s@<>,;"']+@[^\s@<>,;"']+\.[^\s@<>,;"']{2,}''').allMatches('${t ?? ''}').map((x) => x[0]!.toLowerCase()).toList();
    final exp = '${m['fromAddr'] ?? ''}'.toLowerCase();
    return {...ex(m['to']), ...ex(m['cc'])}.where((x) => !x.endsWith('@atelier-mika.fr') && x != exp).toList();
  }

  // Brouillon d'un nouveau message (texte seulement), repris pendant 7 jours
  static const _brK = 'ng-mail-brouillon';
  Timer? _brT;
  void garderBrouillon() {
    final f = ecr;
    if (f == null || !f.nouveau) return;
    _brT?.cancel();
    _brT = Timer(const Duration(milliseconds: 900), () async {
      if (ecr != f) return;
      (await SharedPreferences.getInstance()).setString(_brK, jsonEncode({'to': f.to, 'cc': f.cc, 'cci': f.cci, 'sujet': f.sujet.text, 'texte': f.texte, 'le': DateTime.now().millisecondsSinceEpoch}));
      f.brouillonOk = true;
      maj();
    });
  }

  Future<void> _reprendreBrouillon(_MlEcr f) async {
    try {
      final b = jsonDecode((await SharedPreferences.getInstance()).getString(_brK) ?? 'null');
      if (b is! Map || DateTime.now().millisecondsSinceEpoch - ((b['le'] as num?) ?? 0) > 7 * 864e5) return;
      f.to.addAll([for (final x in _l(b['to'])) '$x']);
      f.cc.addAll([for (final x in _l(b['cc'])) '$x']);
      f.cci.addAll([for (final x in _l(b['cci'])) '$x']);
      f.ccVu = f.cc.isNotEmpty;
      f.cciVu = f.cci.isNotEmpty;
      f.sujet.text = '${b['sujet'] ?? ''}';
      f.blocs.first.t!.text = '${b['texte'] ?? ''}';
      f.brouillonOk = true;
    } catch (_) {}
  }

  Future<void> _oublierBrouillon() async {
    _brT?.cancel();
    (await SharedPreferences.getInstance()).remove(_brK);
  }

  // Les destinataires proposés : clients de la Gestion (et leurs contacts habilités), et les personnes qui ont déjà écrit
  Future<void> _remplirCarnet() async {
    for (final m in msgs) {
      final a = '${m['fromAddr'] ?? RegExp(r'<([^>]+)>').firstMatch('${m['from'] ?? ''}')?[1] ?? ''}'.trim().toLowerCase();
      if (a.contains('@') && !_carnet.containsKey(a)) _carnet[a] = (_mlNom(m['from']) == a ? '' : _mlNom(m['from']), 'a déjà écrit');
    }
    if (_carnetPret) return;
    _carnetPret = true;
    if (Cli.e.L.isEmpty && !Cli.e.charge) await Cli.e.charger();
    for (final c in Cli.e.L) {
      final n = _nomClient(c), t = _libT['${c['type'] ?? ''}'] ?? 'Particulier';
      if ('${c['email'] ?? ''}'.contains('@')) _carnet['${c['email']}'.toLowerCase()] = (n, t);
      for (final k in _l(c['contacts'])) {
        if (k is Map && '${k['email'] ?? ''}'.contains('@') && k['statut'] != 'attente') _carnet['${k['email']}'.toLowerCase()] = (n, 'contact habilité');
      }
    }
  }

  List<(String, String, String)> proposer(String q) {
    final s = _sans(q.trim());
    if (s.length < 2) return [];
    return [for (final x in _carnet.entries) if (_sans('${x.key} ${x.value.$1}').contains(s)) (x.key, x.value.$1, x.value.$2)].take(6).toList();
  }

  String nomCarnet(String a) => _carnet[a.toLowerCase()]?.$1 ?? '';

  Future<void> basculerGroupe() async {
    final f = ecr;
    if (f == null) return;
    if (f.groupe != null) {
      f.groupe = null;
      return maj();
    }
    enAttente = true;
    maj();
    final r = await Api.get('/caisse/api/mailing/audience?groupe=vendee&types=pro,association,administration&objet=${Uri.encodeComponent('Mail groupe ${DateTime.now().millisecondsSinceEpoch}')}');
    enAttente = false;
    if (!r.ok || _m(r.json)['pret'] == false) return dire('Groupe indisponible : ${r.ok ? 'la base de la Gestion n’est pas encore prête.' : r.erreur}', ok: false);
    final vus = <String>{}, L = <(String, String, bool)>[];
    for (final d in _l(_m(r.json)['destinataires'])) {
      if (d is! Map) continue;
      final a = '${d['to'] ?? ''}'.toLowerCase();
      if (d['source'] != 'client' || !const ['pro', 'asso', 'admin', 'association', 'administration'].contains(d['type']) || a.isEmpty || !vus.add(a)) continue;
      L.add((a, '${d['name'] ?? a}', d['appli'] == true));
    }
    L.sort((a, b) => a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));
    f.groupe = _MlGroupe(L);
    maj();
  }

  /// Ce qui manque avant d'envoyer (null = tout est bon)
  String? avantEnvoi(_MlEcr f) {
    final mauvaise = [...f.to, ...f.cc, ...f.cci].where((x) => !_mlMin.hasMatch(x)).firstOrNull;
    if (f.to.isEmpty && f.groupe == null) return 'Ajoute au moins un destinataire dans « À ».';
    if (f.groupe != null && f.groupe!.choisis.isEmpty) return 'Le groupe ne contient aucun destinataire.';
    if (mauvaise != null) return 'Adresse e-mail invalide : $mauvaise';
    if (f.sujet.text.trim().isEmpty) return 'Objet manquant.';
    if (f.texte.isEmpty && f.nbPhotos == 0) return 'Le message est vide.';
    return null;
  }

  Future<bool> envoyer(_MlEcr f) async {
    final g = f.groupe, gL = g?.choisis ?? const [];
    final s = sigDe(f);
    final html = StringBuffer('<!--R-->');
    final images = <Map<String, dynamic>>[];
    for (final b in f.blocs) {
      if (b.t != null) {
        html.write(_mlVersHtml(b.t!.text));
      } else if (b.img != null) {
        html.write('<br><img src="cid:${b.cid}" alt="" style="max-width:100%;border-radius:8px"><br>');
        images.add({'cid': b.cid, 'base64': base64Encode(b.img!)});
      }
    }
    final corps = <String, dynamic>{
      'to': f.to.isEmpty ? '' : f.to.first,
      'toPlus': f.to.skip(1).join(', '),
      'cc': f.cc.join(', '),
      'bcc': [for (final r in gL) r.$1, ...f.cci].join(', '),
      'groupe': g != null,
      'subject': f.sujet.text.trim(),
      'heading': f.nouveau ? 'Nouveau message' : f.titre == 'Répondre' ? 'Réponse' : 'Transfert',
      'paragraphs': [html.toString(), if (f.cite != null) f.cite!.$3],
      'plain': true,
      'signatureId': f.sig == 'aucune' ? 'aucune' : '${s?['id'] ?? ''}',
      'inReplyTo': f.inReplyTo,
      'references': f.references,
      'images': images,
      'attachments': [for (final p in f.pj) {'name': p.$1, 'type': p.$2, 'base64': base64Encode(p.$3)}],
    };
    f.occupe = true;
    maj();
    final r = await Api.postLong('/caisse/api/mail/send', corps);
    f.occupe = false;
    if (!r.ok) {
      dire('Envoi impossible : ${r.erreur}', ok: false);
      return false;
    }
    if (f.nouveau) _oublierBrouillon();
    final n = gL.length;
    dire(g != null ? 'Message envoyé en copie cachée à $n pro${n > 1 ? 's' : ''}, association${n > 1 ? 's' : ''} ou administration${n > 1 ? 's' : ''}.' : 'Message envoyé à ${f.to.join(', ')}.');
    _fermerEcr();
    if (box == 'sent') charger(frais: true);
    maj();
    return true;
  }
}

String _nomClient(Map c) {
  final e = '${c['entreprise'] ?? ''}'.trim();
  return e.isNotEmpty ? e : ['${c['prenom'] ?? ''}', '${c['nom'] ?? ''}'].where((x) => x.trim().isNotEmpty).join(' ');
}
