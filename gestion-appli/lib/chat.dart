part of 'prisecommande.dart';

/// Chat et rendez-vous (maquette 2.0-I validée) : la page « Chat et rendez-vous » de la Gestion web, en mode appli.
/// Conversations du site et de l'appli (fil, fichiers, « Ajouter à la commande », « Vu à », trois petits points),
/// rendez-vous (demandes à confirmer, calendrier du mois, nouveau rendez-vous, déplacer, annuler).
/// Mêmes adresses que la Gestion web (chat-live.js) : /api/chat-atelier et /caisse/api/rdv-demandes.

const _rdvT = {'tel': 'par téléphone', 'atelier': 'à l’atelier', 'exterieur': 'en extérieur'};
const _rdvTc = {'tel': 'Par téléphone', 'atelier': 'À l’atelier', 'exterieur': 'En extérieur'};
const _jl = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
const _pastels = [Color(0xFFE6F9D8), Color(0xFFFFF1C9), Color(0xFFDDEBFF), Color(0xFFFFE1E1), Color(0xFFEAE2FF), Color(0xFFD9F5EF)];
final _heures = [for (var h = 8; h < 20; h++) for (final m in [0, 15, 30, 45]) '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}'];

String _nrm(Object? s) => _sans('${s ?? ''}').replaceAll(RegExp(r'[^a-z0-9@.]'), '');
String _hfr(Object? h) => '${h ?? ''}'.replaceAll(':', 'h').replaceAll(RegExp(r'h00$'), 'h');
String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime? _dj(Object? s) => DateTime.tryParse('${s ?? ''}T12:00:00');
String _jCourt(Object? s) {
  final d = _dj(s);
  return d == null ? '$s' : '${_jl[d.weekday - 1].substring(0, 3)} ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

String _jlong(Object? s) {
  final d = _dj(s);
  return d == null ? '$s' : '${_jl[d.weekday - 1]} ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

String _hm(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  return d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String _quandC(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (d == null) return '';
  final a = DateTime.now();
  if (_iso(d) == _iso(a)) return _hm(v);
  if (_iso(d) == _iso(a.subtract(const Duration(days: 1)))) return 'Hier';
  return '${d.day} ${_moisL[d.month - 1].substring(0, 4).replaceAll(RegExp(r'[ée]$'), 'é')}.';
}

String _iniC(String n) {
  final m = n.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (m.isEmpty || n.trim() == 'Visiteur du site') return '?';
  return (m.length == 1 ? m[0].substring(0, math.min(2, m[0].length)) : '${m[0][0]}${m[1][0]}').toUpperCase();
}

class Ch extends ChangeNotifier {
  static final e = Ch();
  List<Map> L = [], R = [];
  Map? conv;
  String onglet = 'conv', q = '', msg = '';
  String? selRdv, jour;
  DateTime mois = DateTime(DateTime.now().year, DateTime.now().month);
  bool pret = false, nouveau = false;
  Timer? _t;
  int _tours = 0;

  void maj() => notifyListeners();
  String auj() => _iso(DateTime.now());
  String nom(Map c) => '${c['nom'] ?? ''}'.trim().isNotEmpty ? '${c['nom']}' : ('${c['contact'] ?? ''}'.trim().isNotEmpty ? '${c['contact']}' : 'Visiteur du site');
  List<Map> get actifs => R.where((r) => !const ['refuse', 'annule'].contains(r['statut'])).toList();
  Map? rdvDe(Map? c) {
    if (c == null) return null;
    final k = _nrm(c['contact']), n = _nrm(c['nom']);
    for (final r in actifs.where((r) => '${r['date']}'.compareTo(auj()) >= 0)) {
      if ((k.isNotEmpty && (_nrm(r['email']) == k || (_v(r['telephone']) && _nrm(r['telephone']) == k))) || (n.isNotEmpty && _nrm(r['nom']) == n)) return r;
    }
    return null;
  }

  Map? convDe(Map r) {
    for (final c in L) {
      final k = _nrm(c['contact']);
      if ((k.isNotEmpty && (_nrm(r['email']) == k || (_v(r['telephone']) && _nrm(r['telephone']) == k))) || (_nrm(c['nom']).isNotEmpty && _nrm(c['nom']) == _nrm(r['nom']))) return c;
    }
    return null;
  }

  int get nConv => L.where((c) => c['statut'] != 'clos' && ((c['nonLus'] as num?) ?? 0) > 0).length;
  int get nRdv => R.where((r) => r['statut'] == 'demande').length;

  List<Map> convs() {
    final m = _sans(q.trim());
    return L.where((c) => onglet == 'clos' ? c['statut'] == 'clos' : c['statut'] != 'clos').where((c) => m.isEmpty || _sans([c['nom'], c['contact'], _m(c['dernier'])['texte']].join(' ')).contains(m)).toList();
  }

  List<Map> rdvs() {
    final m = _sans(q.trim());
    final V = R.where((r) => r['statut'] == 'demande' || (!const ['refuse', 'annule'].contains(r['statut']) && '${r['date']}'.compareTo(auj()) >= 0)).where((r) => m.isEmpty || _sans([r['nom'], r['email'], r['telephone'], r['objet']].join(' ')).contains(m)).toList();
    V.sort((a, b) {
      final x = (a['statut'] == 'demande' ? 0 : 1) - (b['statut'] == 'demande' ? 0 : 1);
      return x != 0 ? x : '${a['date']}${a['heure']}'.compareTo('${b['date']}${b['heure']}');
    });
    return V;
  }

  /// Rendez-vous de la colonne de droite : ceux du jour choisi, sinon les prochains
  List<Map> aVenir() {
    final V = actifs.where((r) => jour != null ? r['date'] == jour : '${r['date']}'.compareTo(auj()) >= 0).toList();
    V.sort((a, b) => '${a['date']}${a['heure']}'.compareTo('${b['date']}${b['heure']}'));
    return V;
  }

  void demarrer() {
    if (!pret) charger();
    _t ??= Timer.periodic(const Duration(seconds: 3), (_) => _tic());
  }

  void arreter() {
    _t?.cancel();
    _t = null;
  }

  Future<void> _tic() async {
    _tours++;
    if (conv != null) {
      final r = await Api.get('/api/chat-atelier/${Uri.encodeComponent('${conv!['id']}')}');
      if (r.ok && r.json is Map && conv != null && r.json['id'] == conv!['id']) {
        conv = r.json as Map;
        notifyListeners();
      }
    }
    if (_tours % 10 == 0) charger();
  }

  Future<void> charger() async {
    final a = await Api.get('/api/chat-atelier');
    final b = await Api.get('/caisse/api/rdv-demandes');
    if (a.ok) L = [for (final c in _l(_m(a.json)['conversations'])) _m(c)];
    if (b.ok) R = [for (final r in (b.json is List ? b.json as List : _l(_m(b.json)['demandes']))) _m(r)];
    msg = a.ok ? '' : a.erreur;
    pret = true;
    notifyListeners();
  }

  Future<void> ouvrir(String id) async {
    final r = await Api.get('/api/chat-atelier/${Uri.encodeComponent(id)}');
    if (r.ok && r.json is Map) {
      conv = r.json as Map;
      selRdv = null;
      msg = '';
    } else {
      msg = r.erreur;
    }
    notifyListeners();
    charger();
  }

  Future<bool> post(String u, Map<String, dynamic> c, {bool conversation = false}) async {
    final r = await Api.post(u, c);
    if (!r.ok) {
      msg = r.erreur;
      notifyListeners();
      return false;
    }
    if (conversation && r.json is Map) conv = r.json as Map;
    msg = '';
    await charger();
    return true;
  }

  Future<bool> statutRdv(Map r, String st) => post('/caisse/api/rdv-demandes/${Uri.encodeComponent('${r['id']}')}', {'statut': st});
  Future<bool> repondre(String m) => post('/api/chat-atelier/${Uri.encodeComponent('${conv!['id']}')}/reponse', {'message': m}, conversation: true);
}

/// En-tête du Chromebook : titre, recherche, « Nouveau rendez-vous »
class EnTeteChat extends StatelessWidget {
  const EnTeteChat({super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        const TraitVert(h: 22),
        const SizedBox(width: 10),
        Text('Chat et rendez-vous', style: titre(23)),
        const Spacer(),
        SizedBox(width: 300, height: 42, child: _ChampRech(hint: 'Nom, e-mail, message…', onChanged: (v) {
          Ch.e.q = v;
          Ch.e.maj();
        })),
        const SizedBox(width: 10),
        _BoutonV('Nouveau rendez-vous', () {
          Ch.e.nouveau = true;
          Ch.e.maj();
        }, ic: Icons.add_rounded, haut: 42),
        const SizedBox(width: 12),
      ]);
}

class _ChampRech extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const _ChampRech({required this.hint, required this.onChanged});
  @override
  Widget build(BuildContext context) => TextField(
        onChanged: onChanged,
        style: texte(13.5, w: FontWeight.w600),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: texte(13.5, c: kG2, w: FontWeight.w600),
          prefixIcon: const Icon(Icons.search_rounded, color: kG2, size: 19),
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBord, width: 1.5)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
        ),
      );
}

class ChatRdv extends StatefulWidget {
  final bool large;
  const ChatRdv({super.key, required this.large});
  @override
  State<ChatRdv> createState() => _ChatRdvState();
}

class _ChatRdvState extends State<ChatRdv> {
  final ch = Ch.e;
  final rep = TextEditingController();
  final defile = ScrollController();
  (String, Uint8List)? fic;
  bool envoi = false, propose = false;
  DateTime _ecritLe = DateTime(2000);
  // formulaire « Proposer un rendez-vous » / « Nouveau rendez-vous »
  final pObjet = TextEditingController(), nNom = TextEditingController(), nTel = TextEditingController(), nObjet = TextEditingController();
  String? pDate, pHeure = '10:00', nDate, nHeure = '10:00';
  String pType = 'atelier', nType = 'atelier';

  @override
  void initState() {
    super.initState();
    ch.addListener(_maj);
    ch.demarrer();
    rep.addListener(_ecrit);
  }

  @override
  void dispose() {
    ch.removeListener(_maj);
    ch.arreter();
    rep.removeListener(_ecrit);
    for (final c in [rep, pObjet, nNom, nTel, nObjet]) {
      c.dispose();
    }
    defile.dispose();
    super.dispose();
  }

  void _maj() {
    if (mounted) setState(() {});
  }

  void _ecrit() {
    final c = ch.conv;
    if (c == null) return;
    final u = '/api/chat-atelier/${Uri.encodeComponent('${c['id']}')}/ecrit';
    if (rep.text.trim().isEmpty) {
      _ecritLe = DateTime(2000);
      Api.post(u, {'stop': true});
      return;
    }
    if (DateTime.now().difference(_ecritLe) < const Duration(seconds: 3)) return;
    _ecritLe = DateTime.now();
    Api.post(u, {});
  }

  // ——————————————————————— actions
  Future<void> _envoyer() async {
    final c = ch.conv;
    final m = rep.text.trim();
    if (c == null || envoi || (m.isEmpty && fic == null)) return;
    setState(() => envoi = true);
    if (fic != null) {
      final r = await Api.postLong('/api/chat-atelier/${Uri.encodeComponent('${c['id']}')}/reponse-fichier-base64', {'nom': fic!.$1, 'base64': base64Encode(fic!.$2), 'message': m});
      if (r.ok && r.json is Map) {
        ch.conv = r.json as Map;
        fic = null;
        rep.clear();
        ch.msg = '';
      } else {
        ch.msg = r.erreur;
      }
      await ch.charger();
    } else if (await ch.repondre(m)) {
      rep.clear();
    }
    if (mounted) setState(() => envoi = false);
  }

  Future<void> _joindre({bool photo = false}) async {
    if (photo) {
      final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 88);
      if (x == null) return;
      final o = await x.readAsBytes();
      return setState(() => fic = (x.name.isEmpty ? 'photo.jpg' : x.name, o));
    }
    final r = await FilePicker.platform.pickFiles(withData: true, type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf']);
    final f = r?.files.firstOrNull;
    if (f == null || f.bytes == null) return;
    if (f.bytes!.length > 25 * 1024 * 1024) return setState(() => ch.msg = 'Fichier trop lourd (25 Mo maximum).');
    setState(() => fic = (f.name, f.bytes!));
  }

  Future<void> _proposer() async {
    final c = ch.conv;
    if (c == null || pDate == null || pHeure == null) return setState(() => ch.msg = 'Choisis le jour et l’heure.');
    final k = '${c['contact'] ?? ''}', o = pObjet.text.trim();
    final ok = await ch.post('/caisse/api/rdv-demandes', {'nom': ch.nom(c), 'email': k.contains('@') ? k : '', 'telephone': k.contains('@') ? '' : k, 'date': pDate, 'heure': pHeure, 'type': pType, 'objet': o});
    if (!ok) return;
    await ch.repondre('Je vous propose un rendez-vous ${_jlong(pDate).toLowerCase()} à ${_hfr(pHeure)} ${_rdvT[pType]}${o.isNotEmpty ? ' ($o)' : ''}. Répondez-moi ici si ce créneau ne vous convient pas.');
    if (!mounted) return;
    setState(() {
      propose = false;
      pObjet.clear();
    });
    if (!widget.large && Navigator.canPop(context)) Navigator.pop(context);
  }

  Future<void> _nouveau() async {
    if (nNom.text.trim().isEmpty || nDate == null || nHeure == null) return setState(() => ch.msg = 'Nom, jour et heure sont obligatoires.');
    final ok = await ch.post('/caisse/api/rdv-demandes', {'nom': nNom.text.trim(), 'telephone': nTel.text.trim(), 'email': '', 'date': nDate, 'heure': nHeure, 'type': nType, 'objet': nObjet.text.trim()});
    if (!ok || !mounted) return;
    setState(() {
      ch.nouveau = false;
      for (final c in [nNom, nTel, nObjet]) {
        c.clear();
      }
    });
    message(context, 'Rendez-vous enregistré : le client est rappelé la veille.');
  }

  Future<void> _deplacer(Map r, {bool autre = false}) async {
    String d = '${r['date'] ?? _iso(DateTime.now())}', h = _heures.contains(r['heure']) ? '${r['heure']}' : '10:00';
    final ok = await _fenetre<bool>(context, large: widget.large, corps: (x, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _teteFenetre(x, autre ? 'Proposer un autre créneau' : 'Déplacer le rendez-vous'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${r['nom'] ?? ''} · ${_rdvT[r['type']] ?? ''}', style: texte(14, c: kG, w: FontWeight.w600)),
              const SizedBox(height: 12),
              Row(children: [Expanded(child: _champDate(d, (v) => set(() => d = v))), const SizedBox(width: 8), SizedBox(width: 130, child: _champHeure(h, (v) => set(() => h = v)))]),
              const SizedBox(height: 10),
              const _Info('Le client est prévenu (mail + notification).'),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [_BoutonB('Annuler', () => Navigator.pop(x, false)), const SizedBox(width: 10), _BoutonV(autre ? 'Proposer ce créneau' : 'Valider', () => Navigator.pop(x, true))]),
            ]),
          ),
        ]));
    if (ok != true) return;
    final b = await ch.post('/caisse/api/rdv-demandes/${Uri.encodeComponent('${r['id']}')}', {'date': d, 'heure': h});
    final c = ch.convDe(r);
    if (b && autre && c != null) {
      if (ch.conv?['id'] != c['id']) await ch.ouvrir('${c['id']}');
      await ch.repondre('Je vous propose plutôt ${_jlong(d).toLowerCase()} à ${_hfr(h)}. Dites-moi si ça vous va.');
    }
  }

  Future<void> _annuler(Map r) async {
    if (!await _ouiC('Annuler ce rendez-vous ? Le client est prévenu.')) return;
    await ch.statutRdv(r, 'annule');
  }

  Future<bool> _ouiC(String q) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(content: Text(q, style: texte(15, w: FontWeight.w600)), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: Text('Non', style: texte(14, w: FontWeight.w700))), TextButton(onPressed: () => Navigator.pop(d, true), child: Text('Oui', style: texte(14, w: FontWeight.w800)))]),
      ) ??
      false;

  void _ouvrirChatDe(Map r) {
    final c = ch.convDe(r);
    if (c == null) return message(context, 'Aucune conversation avec ${r['nom'] ?? 'ce client'}.');
    ch.onglet = 'conv';
    ch.ouvrir('${c['id']}');
    if (!widget.large) _pageConv();
  }

  Future<void> _versCommande(Map f) async {
    final r = await Api.get('/api/production-v2/commandes');
    if (!mounted) return;
    final c = ch.conv!, k = _nrm(c['contact']), n = _nrm(c['nom']);
    final L = [for (final x in _l(_m(r.json)['commandes'])) _m(x)];
    L.sort((a, b) => ((_nrm(b['email']) == k && k.isNotEmpty) || _nrm(b['client']) == n ? 1 : 0) - ((_nrm(a['email']) == k && k.isNotEmpty) || _nrm(a['client']) == n ? 1 : 0));
    final id = await _fenetre<String>(context, large: widget.large, corps: (x, set) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _teteFenetre(x, 'Ajouter à quelle commande ?'),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: L.isEmpty
                ? Padding(padding: const EdgeInsets.all(20), child: Text('Aucune commande en Production.', style: texte(14, c: kG)))
                : ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(14, 10, 14, 16), children: [
                    for (final o in L.take(40))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: (_nrm(o['email']) == k && k.isNotEmpty) || _nrm(o['client']) == n ? kD : Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kBord, width: 1.5)),
                          child: ListTile(
                            onTap: () => Navigator.pop(x, '${o['id']}'),
                            title: Text('${Prod.e.NUM[o['id']] ?? o['id']} · ${'${o['client'] ?? ''}'.replaceFirst('[FACTICE] ', '')}', style: titre(14.5)),
                            subtitle: Text('${_l(o['lignes']).isEmpty ? '' : _m(_l(o['lignes']).first)['nom'] ?? ''}', style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: const Icon(Icons.chevron_right_rounded),
                          ),
                        ),
                      ),
                  ]),
          ),
        ]));
    if (id == null) return;
    final ok = await ch.post('/api/chat-atelier/${Uri.encodeComponent('${c['id']}')}/fichier/${Uri.encodeComponent('${f['id']}')}/vers-commande', {'commande': id});
    if (ok) await ch.ouvrir('${c['id']}');
    if (ok && mounted) message(context, 'Fichier ajouté à la commande.');
  }

  // ——————————————————————— petits éléments
  Widget _av(String n, {double t = 44}) => Container(
        width: t,
        height: t,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: _pastels[n.codeUnits.fold<int>(0, (a, b) => a + b) % _pastels.length], borderRadius: BorderRadius.circular(t * .32)),
        child: Text(_iniC(n), style: titre(t * .34)),
      );

  Widget _pill(Map? r, {bool grand = false}) {
    if (r == null) return const SizedBox.shrink();
    final dem = r['statut'] == 'demande';
    final t = dem ? (ch.onglet == 'rdv' ? 'à confirmer' : 'RDV à confirmer') : ch.onglet == 'rdv' ? 'Confirmé' : 'RDV ${'${r['date']}'.length >= 10 ? '${'${r['date']}'.substring(8, 10)}/${'${r['date']}'.substring(5, 7)}' : ''} · ${_hfr(r['heure'])}';
    return Container(padding: EdgeInsets.symmetric(horizontal: grand ? 10 : 8, vertical: 2), decoration: BoxDecoration(color: dem ? kN : kV, borderRadius: BorderRadius.circular(99)), child: Text(t, style: titre(grand ? 12 : 11, c: dem ? kV : kN)));
  }

  Widget _statutPill(Map r) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        decoration: BoxDecoration(color: r['statut'] == 'demande' ? kN : kV, borderRadius: BorderRadius.circular(99)),
        child: Text(r['statut'] == 'demande' ? 'à confirmer' : 'Confirmé', style: titre(11, c: r['statut'] == 'demande' ? kV : kN)),
      );

  Widget _btn(String t, VoidCallback f, {bool vert = false, bool rouge = false, IconData? ic, double h = 34}) => SizedBox(
        height: h,
        child: Material(
          color: vert ? kV : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11), side: BorderSide(color: rouge ? _rouge : kN, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: f,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [if (ic != null) ...[Icon(ic, size: 16, color: kN), const SizedBox(width: 6)], Text(t, style: titre(13, c: rouge ? _rouge : kN))]),
            ),
          ),
        ),
      );

  Widget _champDate(String? d, ValueChanged<String> f) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final x = await showDatePicker(context: context, initialDate: _dj(d) ?? DateTime.now(), firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)), locale: const Locale('fr'));
          if (x != null) f(_iso(x));
        },
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [const Icon(Icons.calendar_today_outlined, size: 16), const SizedBox(width: 8), Expanded(child: Text(d == null ? 'Jour' : _jlong(d), style: texte(14, c: d == null ? kG2 : kN, w: FontWeight.w600), overflow: TextOverflow.ellipsis))]),
        ),
      );

  Widget _liste<T>(T v, List<(T, String)> o, ValueChanged<T> f) => Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(12)),
        child: DropdownButtonHideUnderline(child: DropdownButton<T>(value: v, isExpanded: true, style: texte(14, w: FontWeight.w600), items: [for (final x in o) DropdownMenuItem(value: x.$1, child: Text(x.$2))], onChanged: (x) => x == null ? null : f(x))),
      );

  Widget _champHeure(String? h, ValueChanged<String> f) => _liste<String>(h ?? '10:00', [for (final x in _heures) (x, x)], f);
  Widget _champType(String t, ValueChanged<String> f) => _liste<String>(t, [for (final e in _rdvTc.entries) (e.key, e.value)], f);

  Widget _champ(TextEditingController c, String hint) => SizedBox(
        height: 44,
        child: TextField(
          controller: c,
          style: texte(14, w: FontWeight.w600),
          decoration: InputDecoration(isDense: true, hintText: hint, hintStyle: texte(13.5, c: kG2), filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBordBouton, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kV, width: 2))),
        ),
      );

  Widget _h(String t, {String? droite}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [const TraitVert(h: 16), const SizedBox(width: 8), Expanded(child: Text(t, style: titre(16.5))), if (droite != null) Text(droite, style: texte(12.5, c: kG, w: FontWeight.w600))]),
      );

  // ——————————————————————— colonne gauche : conversations ou rendez-vous
  Widget _ligneConv(Map c, bool large) {
    final on = ch.conv?['id'] == c['id'];
    final n = ch.nom(c), nl = ((c['nonLus'] as num?) ?? 0).toInt(), pres = c['clientPresent'] == true;
    return Material(
      color: on ? kD : Colors.white,
      child: InkWell(
        onTap: () async {
          await ch.ouvrir('${c['id']}');
          if (!large) _pageConv();
        },
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: on ? kV : Colors.transparent, width: 4), bottom: const BorderSide(color: Color(0xFFEEF1EA), width: 1.2))),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(children: [
            _av(n),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (pres) ...[Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kVt, width: 2.2))), const SizedBox(width: 6)],
                  Flexible(child: Text(n, style: titre(15, w: nl > 0 ? FontWeight.w800 : FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ]),
                c['clientEcrit'] == true && c['statut'] != 'clos'
                    ? Text('écrit…', style: texte(13, c: kVf, w: FontWeight.w700))
                    : Text('${_m(c['dernier'])['texte'] ?? c['motifLibelle'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(13, c: nl > 0 ? kN : kG, w: nl > 0 ? FontWeight.w700 : FontWeight.w500)),
                if (ch.rdvDe(c) != null) Padding(padding: const EdgeInsets.only(top: 4), child: _pill(ch.rdvDe(c))),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(_quandC(c['maj']), style: texte(12, c: kG, w: FontWeight.w700)),
              if (nl > 0) Container(margin: const EdgeInsets.only(top: 6), width: 22, height: 22, alignment: Alignment.center, decoration: const BoxDecoration(color: kV, shape: BoxShape.circle), child: Text('$nl', style: titre(11.5))),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _ligneRdv(Map r, bool large) {
    final on = ch.selRdv == '${r['id']}';
    return Material(
      color: on ? kD : Colors.white,
      child: InkWell(
        onTap: () => setState(() {
          ch.selRdv = '${r['id']}';
          ch.conv = null;
          ch.jour = '${r['date']}';
          final d = _dj(r['date']);
          if (d != null) ch.mois = DateTime(d.year, d.month);
        }),
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: on ? kV : Colors.transparent, width: 4), bottom: const BorderSide(color: Color(0xFFEEF1EA), width: 1.2))),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(children: [
            _av('${r['nom'] ?? ''}'),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${r['nom'] ?? ''}', style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${_jCourt(r['date'])} · ${_hfr(r['heure'])} · ${_rdvT[r['type']] ?? ''}', style: texte(13, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                Padding(padding: const EdgeInsets.only(top: 4), child: _statutPill(r)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _colonneListe(bool large) {
    final rdv = ch.onglet == 'rdv';
    final V = rdv ? ch.rdvs() : ch.convs();
    final corps = V.isEmpty
        ? Padding(padding: const EdgeInsets.all(20), child: Text(!ch.pret ? 'Chargement…' : rdv ? 'Aucun rendez-vous à venir.' : ch.onglet == 'clos' ? 'Aucune conversation close.' : 'Aucune conversation en cours.', style: texte(13.5, c: kG)))
        : Column(children: [for (final x in V) rdv ? _ligneRdv(x, large) : _ligneConv(x, large)]);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (large)
          Container(
            color: kN,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(children: [Expanded(child: Text(rdv ? 'Rendez-vous' : ch.onglet == 'clos' ? 'Clos' : 'Conversations', style: titre(16, c: Colors.white))), Text(rdv ? 'à confirmer en premier' : 'site et appli', style: texte(12.5, c: kRailTexte, w: FontWeight.w600))]),
          ),
        corps,
      ]),
    );
  }

  // ——————————————————————— fil de la conversation
  bool _image(Map f) => '${f['type'] ?? ''}'.startsWith('image/') || RegExp(r'\.(jpe?g|png|webp|gif)$', caseSensitive: false).hasMatch('${f['nom'] ?? ''}');
  String _urlFic(Map f) => '/api/chat-atelier/${Uri.encodeComponent('${ch.conv!['id']}')}/fichier/${Uri.encodeComponent('${f['id']}')}';

  Widget _fichier(Map m, bool moi) {
    final f = _m(m['fichier']);
    final ouvrir = () async {
      final o = await Api.octets(_urlFic(f));
      if (o != null) await Api.ouvrirOctets(o, '${f['nom'] ?? 'fichier'}');
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_image(f))
        GestureDetector(
          onTap: ouvrir,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FutureBuilder<Uint8List?>(
              future: _apercus.putIfAbsent('${f['id']}', () => Api.octets(_urlFic(f))),
              builder: (_, s) => s.data == null ? Container(width: 220, height: 150, color: const Color(0xFFF1F3EE), alignment: Alignment.center, child: const Icon(Icons.image_outlined, color: kG)) : Image.memory(s.data!, width: 240, height: 170, fit: BoxFit.cover),
            ),
          ),
        )
      else
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: moi ? const Color(0xFF1F241F) : const Color(0xFFF5F6F3), borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(8)), child: Text('${f['nom'] ?? ''}'.split('.').last.toUpperCase().replaceAll('JPEG', 'JPG'), style: titre(10.5, c: kV))),
            const SizedBox(width: 10),
            Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${f['nom'] ?? 'Fichier'}', style: texte(13.5, c: moi ? Colors.white : kN, w: FontWeight.w800), overflow: TextOverflow.ellipsis), Text([if (_v(f['pages'])) '${f['pages']} page${(f['pages'] as num? ?? 1) > 1 ? 's' : ''}', if (_v(f['taille'])) Pc.poidsF((f['taille'] as num).toInt())].join(' · '), style: texte(12, c: moi ? kRailTexte : kG))])),
          ]),
        ),
      if (!moi)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _btn('Ouvrir', ouvrir, ic: Icons.visibility_outlined),
            if (_v(f['ajouteA'])) Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.check_rounded, size: 16, color: kVt), const SizedBox(width: 4), Text('Dans la commande ${f['ajouteA']}', style: texte(13, c: kVt, w: FontWeight.w800))]) else _btn('Ajouter à la commande', () => _versCommande(f), vert: true),
          ]),
        ),
    ]);
  }

  static final Map<String, Future<Uint8List?>> _apercus = {};

  Widget _carteDemande(Map r, {bool petit = false}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        constraints: const BoxConstraints(maxWidth: 560),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kV, width: 2.5), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(99)), child: Text('Demande de rendez-vous', style: titre(12, c: kV))),
          const SizedBox(height: 8),
          Text.rich(TextSpan(children: [TextSpan(text: '${_jlong(r['date'])} à ${_hfr(r['heure'])}', style: titre(petit ? 17 : 19)), TextSpan(text: ' · ${_rdvT[r['type']] ?? ''}', style: texte(14))])),
          if (_v(r['objet']) || _v(r['telephone'])) Padding(padding: const EdgeInsets.only(top: 4), child: Text([if (_v(r['objet'])) 'Motif : ${r['objet']}', if (_v(r['telephone'])) '${r['telephone']}'].join(' · '), style: texte(13.5, c: kG))),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _BoutonV('Confirmer', () => ch.statutRdv(r, 'confirme'), ic: Icons.check_rounded, haut: 42),
            _BoutonB('Proposer un autre créneau', () => _deplacer(r, autre: true), haut: 42),
            SizedBox(
              height: 42,
              child: OutlinedButton(onPressed: () => ch.statutRdv(r, 'refuse'), style: OutlinedButton.styleFrom(side: const BorderSide(color: _rouge, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: Text('Refuser', style: titre(14.5, c: _rouge))),
            ),
          ]),
        ]),
      );

  Widget _fil(bool large) {
    final c = ch.conv!, msgs = [for (final m in _l(c['messages'])) _m(m)];
    final d = msgs.isEmpty ? null : msgs.last;
    final vu = d != null && d['de'] == 'atelier' && _v(c['vuClientLe']) && '${c['vuClientLe']}'.compareTo('${d['date'] ?? ''}') >= 0 ? 'Vu à ${_hm(c['vuClientLe'])}' : '';
    final r = ch.rdvDe(c);
    final items = <Widget>[
      if (c['clientEcrit'] == true) const Align(alignment: Alignment.centerLeft, child: _Points()),
      if (vu.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [const Icon(Icons.done_all, size: 15, color: kVf), const SizedBox(width: 3), Text(vu, style: texte(12, c: kVf, w: FontWeight.w700))])),
      if (r != null && r['statut'] == 'demande') Align(alignment: Alignment.centerLeft, child: _carteDemande(r, petit: !large)),
      for (final m in msgs.reversed)
        Align(
          alignment: m['de'] == 'atelier' ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            constraints: BoxConstraints(maxWidth: large ? 500 : MediaQuery.of(context).size.width * .78),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: BoxDecoration(color: m['de'] == 'atelier' ? kV : Colors.white, border: m['de'] == 'atelier' ? null : Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (m['fichier'] is Map) ...[_fichier(m, m['de'] == 'atelier'), const SizedBox(height: 8)],
              if ('${m['texte'] ?? ''}'.isNotEmpty) Text('${m['texte']}', style: texte(15, c: kN).copyWith(height: 1.4)),
              const SizedBox(height: 4),
              Text(_hm(m['date']), style: texte(12, c: m['de'] == 'atelier' ? kRailTexte : kG)),
            ]),
          ),
        ),
    ];
    return ListView(reverse: true, controller: defile, padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), children: items);
  }

  Widget _formPropose() => Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Proposer un rendez-vous', style: titre(15)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SizedBox(width: 190, child: _champDate(pDate, (v) => setState(() => pDate = v))),
            SizedBox(width: 120, child: _champHeure(pHeure, (v) => setState(() => pHeure = v))),
            SizedBox(width: 170, child: _champType(pType, (v) => setState(() => pType = v))),
            SizedBox(width: 240, child: _champ(pObjet, 'Motif (facultatif)')),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('Le créneau est réservé, la proposition s’écrit dans le chat.', style: texte(12.5, c: kG))),
            _btn('Annuler', () => setState(() => propose = false)),
            const SizedBox(width: 8),
            _btn('Envoyer la proposition', _proposer, vert: true, ic: Icons.send_outlined),
          ]),
        ]),
      );

  Widget _zoneReponse(bool large) => Container(
        padding: EdgeInsets.fromLTRB(large ? 16 : 10, 10, large ? 16 : 10, large ? 14 : 10 + MediaQuery.of(context).padding.bottom),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFEEF1EA), width: 1.5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (ch.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(ch.msg, style: texte(13, c: _rouge, w: FontWeight.w700))),
          if (fic != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFFF6FFF0), border: Border.all(color: const Color(0xFF79C043), width: 1.5), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                if (RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(fic!.$1)) ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(fic!.$2, width: 44, height: 44, fit: BoxFit.cover)) else Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(8)), child: Text('PDF', style: titre(11, c: kV))),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(fic!.$1, style: texte(13.5, w: FontWeight.w800), overflow: TextOverflow.ellipsis), Text('${Pc.poidsF(fic!.$2.length)} · part avec ta réponse', style: texte(12, c: kG))])),
                IconButton(onPressed: () => setState(() => fic = null), icon: const Icon(Icons.close_rounded, color: _rouge, size: 19)),
              ]),
            ),
          if (large) ...[
            TextField(
              controller: rep,
              minLines: 1,
              maxLines: 5,
              style: texte(15),
              decoration: InputDecoration(hintText: 'Répondre… (joins une photo ou un PDF)', hintStyle: texte(14.5, c: kG2), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kBord, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kV, width: 2))),
            ),
            if (propose) _formPropose(),
            const SizedBox(height: 10),
            Row(children: [
              _btn('Joindre un fichier', _joindre, ic: Icons.attach_file_rounded, h: 40),
              const SizedBox(width: 8),
              _btn('Proposer un rendez-vous', () => setState(() => propose = !propose), ic: Icons.calendar_month_outlined, h: 40),
              const Spacer(),
              _BoutonV('Envoyer', envoi ? null : _envoyer, ic: Icons.send_outlined, haut: 44, occupe: envoi),
            ]),
          ] else
            Row(children: [
              _rondT(Icons.attach_file_rounded, () => showModalBottomSheet(context: context, builder: (s) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Prendre une photo'), onTap: () { Navigator.pop(s); _joindre(photo: true); }), ListTile(leading: const Icon(Icons.attach_file_rounded), title: const Text('Joindre un fichier'), onTap: () { Navigator.pop(s); _joindre(); })])))),
              const SizedBox(width: 6),
              _rondT(Icons.calendar_month_outlined, _feuillePropose),
              const SizedBox(width: 6),
              Expanded(child: TextField(controller: rep, minLines: 1, maxLines: 4, style: texte(15), decoration: InputDecoration(hintText: 'Répondre…', hintStyle: texte(14.5, c: kG2), isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBord, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2))))),
              const SizedBox(width: 6),
              SizedBox(width: 48, child: _BoutonV('', envoi ? null : _envoyer, ic: Icons.send_outlined, haut: 46, occupe: envoi)),
            ]),
        ]),
      );

  Widget _rondT(IconData i, VoidCallback f) => SizedBox(width: 44, height: 44, child: OutlinedButton(onPressed: f, style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, side: const BorderSide(color: kBordBouton, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: Icon(i, size: 20, color: kN)));

  void _feuillePropose() => _fenetre(context, large: false, corps: (x, set) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _h('Proposer un rendez-vous'),
          Row(children: [Expanded(child: _champDate(pDate, (v) => set(() => pDate = v))), const SizedBox(width: 8), SizedBox(width: 120, child: _champHeure(pHeure, (v) => set(() => pHeure = v)))]),
          const SizedBox(height: 8),
          _champType(pType, (v) => set(() => pType = v)),
          const SizedBox(height: 8),
          _champ(pObjet, 'Motif (facultatif)'),
          const SizedBox(height: 8),
          Text('Le créneau est réservé, la proposition s’écrit dans le chat.', style: texte(12.5, c: kG)),
          const SizedBox(height: 12),
          _BoutonV('Envoyer la proposition', _proposer, ic: Icons.send_outlined, plein: true, haut: 52),
        ]),
      ));

  Widget _enteteConv(bool large) {
    final c = ch.conv!, n = ch.nom(c);
    final sous = [if (_v(c['nom']) && _v(c['contact'])) '${c['contact']}', if (_v(c['commande'])) '${c['commande']}', if (c['clientPresent'] == true) '● sur le site'].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EA), width: 1.5))),
      child: Row(children: [
        _av(n, t: 46),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n, style: titre(19), maxLines: 1, overflow: TextOverflow.ellipsis), if (sous.isNotEmpty) Text(sous, style: texte(13, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis)])),
        _btn('Fiche client', () => Nav.aller('clientsv2'), h: 40),
        const SizedBox(width: 8),
        _btn(c['statut'] == 'clos' ? 'Rouvrir' : 'Clore', () async {
          await ch.post('/api/chat-atelier/${Uri.encodeComponent('${c['id']}')}/statut', {'statut': c['statut'] == 'clos' ? 'ouvert' : 'clos'});
          await ch.ouvrir('${c['id']}');
        }, h: 40),
      ]),
    );
  }

  Widget _centre(bool large) {
    final rdv = ch.onglet == 'rdv' && ch.selRdv != null && ch.conv == null ? ch.R.cast<Map?>().firstWhere((r) => '${r!['id']}' == ch.selRdv, orElse: () => null) : null;
    Widget cadre(Widget w) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
          child: w,
        );
    if (rdv != null) {
      return cadre(Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EA), width: 1.5))),
          child: Row(children: [
            _av('${rdv['nom'] ?? ''}', t: 46),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${rdv['nom'] ?? ''}', style: titre(19)), Text([rdv['email'], rdv['telephone']].where(_v).join(' · '), style: texte(13, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis)])),
            if (ch.convDe(rdv) != null) _btn('Ouvrir le chat', () => _ouvrirChatDe(rdv), ic: Icons.chat_bubble_outline_rounded, h: 40),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (rdv['statut'] == 'demande') _carteDemande(rdv) else _carteRdv(rdv, seul: true),
            Text(rdv['statut'] == 'demande' ? 'Confirmer prévient le client (mail + notification) et ajoute le rendez-vous au calendrier. « Proposer un autre créneau » l’écrit dans son chat.' : 'Rappel automatique au client la veille (mail + notification). Si tu déplaces ou annules, il est prévenu.', style: texte(13.5, c: kG)),
          ]),
        ),
      ]));
    }
    if (ch.conv == null) {
      return cadre(Padding(padding: const EdgeInsets.all(40), child: Center(child: Text(ch.onglet == 'rdv' ? 'Choisis un rendez-vous à gauche.' : 'Choisis une conversation à gauche.', style: texte(14, c: kG)))));
    }
    return cadre(Column(children: [_enteteConv(large), Expanded(child: ColoredBox(color: const Color(0xFFFAFBF8), child: _fil(large))), _zoneReponse(large)]));
  }

  // ——————————————————————— calendrier et rendez-vous
  Widget _calendrier() {
    final m = ch.mois, prem = DateTime(m.year, m.month, 1), dec = prem.weekday - 1, nb = DateTime(m.year, m.month + 1, 0).day;
    final jours = {for (final r in ch.actifs) '${r['date']}'};
    final auj = ch.auj();
    final cases = <Widget>[
      for (final l in const ['L', 'M', 'M', 'J', 'V', 'S', 'D']) Center(child: Text(l, style: texte(12, c: kG, w: FontWeight.w800))),
      for (var i = 0; i < dec; i++) Center(child: Text('${DateTime(m.year, m.month, 0).day - dec + i + 1}', style: texte(14, c: const Color(0xFFC5CBC0)))),
      for (var j = 1; j <= nb; j++)
        Builder(builder: (_) {
          final k = _iso(DateTime(m.year, m.month, j)), sel = ch.jour == k, a = k == auj;
          return InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => ch.jour = sel ? null : k),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(color: sel ? kN : null, border: a && !sel ? Border.all(color: kMenuBord, width: 1.5) : null, borderRadius: BorderRadius.circular(10)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('$j', style: texte(14.5, c: sel ? kV : kN, w: a || sel ? FontWeight.w800 : FontWeight.w600)),
                Container(width: 5, height: 5, margin: const EdgeInsets.only(top: 2), decoration: BoxDecoration(color: jours.contains(k) ? (sel ? kV : kVt) : Colors.transparent, shape: BoxShape.circle)),
              ]),
            ),
          );
        }),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const TraitVert(h: 16),
          const SizedBox(width: 8),
          Expanded(child: Text('${_moisL[m.month - 1][0].toUpperCase()}${_moisL[m.month - 1].substring(1)} ${m.year}', style: titre(17))),
          _petitBtn(Icons.chevron_left_rounded, () => setState(() => ch.mois = DateTime(m.year, m.month - 1))),
          const SizedBox(width: 8),
          _petitBtn(Icons.chevron_right_rounded, () => setState(() => ch.mois = DateTime(m.year, m.month + 1))),
        ]),
        const SizedBox(height: 8),
        GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), childAspectRatio: 1.15, mainAxisSpacing: 2, crossAxisSpacing: 2, children: cases),
      ]),
    );
  }

  Widget _petitBtn(IconData i, VoidCallback f) => SizedBox(width: 32, height: 32, child: OutlinedButton(onPressed: f, style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, side: const BorderSide(color: kBord, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))), child: Icon(i, size: 18, color: kN)));

  Widget _carteRdv(Map r, {bool seul = false}) {
    final dem = r['statut'] == 'demande';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: dem ? const Color(0xFFF8FFF2) : Colors.white, border: Border.all(color: dem ? kV : kBord, width: dem ? 2.5 : 1.5), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Flexible(child: Text('${r['nom'] ?? ''}', style: titre(16), overflow: TextOverflow.ellipsis)), const SizedBox(width: 6), _statutPill(r)]),
        Text('${_jCourt(r['date'])} · ${_hfr(r['heure'])} · ${_rdvT[r['type']] ?? ''}', style: texte(14)),
        if (_v(r['objet'])) Text('${r['objet']}', style: texte(13.5, c: kG)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: dem
            ? [_btn('Confirmer', () => ch.statutRdv(r, 'confirme'), vert: true), _btn('Autre créneau', () => _deplacer(r, autre: true))]
            : [if (!seul && ch.convDe(r) != null) _btn('Ouvrir le chat', () => _ouvrirChatDe(r)), _btn('Déplacer', () => _deplacer(r)), _btn('Annuler', () => _annuler(r), rouge: true)]),
      ]),
    );
  }

  Widget _formNouveau() => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFFF8FFF2), border: Border.all(color: kV, width: 2.5), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Nouveau rendez-vous', style: titre(16)),
          const SizedBox(height: 8),
          Row(children: [Expanded(flex: 3, child: _champ(nNom, 'Nom')), const SizedBox(width: 8), Expanded(flex: 2, child: _champ(nTel, 'Téléphone'))]),
          const SizedBox(height: 8),
          Row(children: [Expanded(flex: 3, child: _champDate(nDate ?? ch.jour, (v) => setState(() => nDate = v))), const SizedBox(width: 8), Expanded(flex: 2, child: _champHeure(nHeure, (v) => setState(() => nHeure = v)))]),
          const SizedBox(height: 8),
          _champType(nType, (v) => setState(() => nType = v)),
          const SizedBox(height: 8),
          _champ(nObjet, 'Objet (ex. relecture du bulletin)'),
          const SizedBox(height: 10),
          Row(children: [
            _btn('Enregistrer', () {
              nDate ??= ch.jour;
              _nouveau();
            }, vert: true),
            const SizedBox(width: 8),
            _btn('Annuler', () => setState(() => ch.nouveau = false)),
          ]),
        ]),
      );

  Widget _colonneDroite() {
    final V = ch.aVenir();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _calendrier(),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: _h(ch.jour == null ? 'Rendez-vous à venir' : _jlong(ch.jour))),
            if (ch.jour != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: InkWell(onTap: () => setState(() => ch.jour = null), child: Text('tous les jours', style: texte(12.5, c: kG, w: FontWeight.w700)))),
          ]),
          if (ch.nouveau) _formNouveau(),
          if (V.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('Aucun rendez-vous${ch.jour != null ? ' ce jour-là' : ''}.', style: texte(13.5, c: kG))),
          for (final r in V) _carteRdv(r),
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('Rappel automatique au client la veille (mail + notification). Si tu déplaces ou annules, il est prévenu.', style: texte(12.5, c: kG))),
        ]),
      ),
    ]);
  }

  // ——————————————————————— onglets
  Widget _onglets(bool large) {
    final o = [('conv', 'Conversations', ch.nConv), ('rdv', 'Rendez-vous', ch.nRdv), ('clos', 'Clos', 0)];
    if (!large) {
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          for (final x in o)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() {
                  ch.onglet = x.$1;
                  ch.conv = null;
                  ch.selRdv = null;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(color: ch.onglet == x.$1 ? kV : Colors.transparent, borderRadius: BorderRadius.circular(11)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(child: Text(x.$2, style: texte(13, c: ch.onglet == x.$1 ? Colors.white : kN, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.visible, softWrap: false)),
                    if (x.$3 > 0) ...[const SizedBox(width: 5), Container(padding: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('${x.$3}', style: titre(11)))],
                  ]),
                ),
              ),
            ),
        ]),
      );
    }
    return Row(children: [
      for (final x in o) ...[
        _Onglet(x.$2, n: x.$3, on: ch.onglet == x.$1, onTap: () => setState(() {
          ch.onglet = x.$1;
          ch.conv = null;
          ch.selRdv = null;
        })),
        const SizedBox(width: 8),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => widget.large ? _grand() : _tel();

  Widget _grand() => Column(children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: _onglets(true),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: LayoutBuilder(builder: (_, k) {
              final droite = k.maxWidth > 1100 ? 380.0 : 320.0;
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: k.maxWidth > 1100 ? 330 : 280, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 20), child: _colonneListe(true))),
                const SizedBox(width: 18),
                Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 16, right: 6), child: ch.conv != null ? _centre(true) : Align(alignment: Alignment.topCenter, child: _centre(true)))),
                const SizedBox(width: 18),
                SizedBox(width: droite, child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 100), child: _colonneDroite())),
              ]);
            }),
          ),
        ),
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Text(ch.onglet == 'rdv' ? 'Les rendez-vous demandés sur le site et l’appli arrivent ici, avec la pastille du nombre à confirmer.' : 'Une conversation qui arrive s’ajoute en haut avec la pastille verte. La pastille « RDV » dit qu’un rendez-vous existe avec ce client.', style: texte(12.5, c: kG, w: FontWeight.w600)),
        ),
      ]);

  // ——————————————————————— téléphone
  Widget _tel() {
    final haut = MediaQuery.of(context).padding.top;
    final rdv = ch.onglet == 'rdv';
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(14, haut + 6, 14, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              BoutonRond(Icons.close_rounded, () => Nav.aller('accueil'), taille: 36, aide: 'Quitter'),
              const SizedBox(width: 10),
              Expanded(child: Text('Chat et rendez-vous', style: titre(19))),
              ValueListenableBuilder<int>(valueListenable: Cloche.nonLues, builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, () => ouvrirClocheTel(context), taille: 36, badge: n, aide: 'Notifications')),
            ]),
            if (!rdv) ...[const SizedBox(height: 8), SizedBox(height: 44, child: _ChampRech(hint: 'Nom, e-mail, message…', onChanged: (v) => setState(() => ch.q = v)))],
            const SizedBox(height: 8),
            _onglets(false),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: ch.charger,
            child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
              if (ch.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(ch.msg, style: texte(13, c: _rouge, w: FontWeight.w700))),
              if (rdv) ...[
                _calendrier(),
                const SizedBox(height: 12),
                if (ch.nouveau) _formNouveau(),
                _h(ch.jour == null ? 'Rendez-vous à venir' : _jlong(ch.jour)),
                for (final r in [...ch.rdvs().where((r) => r['statut'] == 'demande' && ch.jour == null), ...ch.aVenir()]) _carteRdv(r),
                if (ch.aVenir().isEmpty && ch.nRdv == 0) Text('Aucun rendez-vous.', style: texte(13.5, c: kG)),
              ] else
                _colonneListe(false),
            ]),
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
          color: Colors.white,
          child: _BoutonV('Nouveau rendez-vous', () => setState(() {
                ch.onglet = 'rdv';
                ch.nouveau = true;
              }), ic: Icons.add_rounded, plein: true, haut: 52),
        ),
      ]),
    );
  }

  void _pageConv() => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ListenableBuilder(
          listenable: ch,
          builder: (cx, __) {
            final c = ch.conv;
            if (c == null) return const Scaffold(body: SizedBox());
            final haut = MediaQuery.of(cx).padding.top;
            final sous = [if (_v(c['nom']) && _v(c['contact'])) '${c['contact']}', if (_v(c['commande'])) '${c['commande']}'].join(' · ');
            return Scaffold(
              backgroundColor: const Color(0xFFFAFBF8),
              body: Column(children: [
                Container(
                  padding: EdgeInsets.fromLTRB(14, haut + 6, 10, 8),
                  decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      BoutonRond(Icons.chevron_left_rounded, () {
                        Navigator.pop(cx);
                        ch.conv = null;
                        ch.maj();
                      }, taille: 36, aide: 'Conversations'),
                      const SizedBox(width: 10),
                      Expanded(child: Text(ch.nom(c), style: titre(19), overflow: TextOverflow.ellipsis)),
                      PopupMenuButton<String>(
                        color: Colors.white,
                        onSelected: (v) async {
                          if (v == 'fiche') {
                            Navigator.pop(cx);
                            Nav.aller('clientsv2');
                          }
                          if (v == 'clos') {
                            await ch.post('/api/chat-atelier/${Uri.encodeComponent('${c['id']}')}/statut', {'statut': c['statut'] == 'clos' ? 'ouvert' : 'clos'});
                            await ch.ouvrir('${c['id']}');
                          }
                        },
                        itemBuilder: (_) => [const PopupMenuItem(value: 'fiche', child: Text('Fiche client')), PopupMenuItem(value: 'clos', child: Text(c['statut'] == 'clos' ? 'Rouvrir' : 'Clore la conversation'))],
                        child: Container(width: 36, height: 36, decoration: const BoxDecoration(color: kGrisBtn, shape: BoxShape.circle), child: const Icon(Icons.more_horiz_rounded, size: 19)),
                      ),
                    ]),
                    if (sous.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(sous, style: texte(12.5, c: kG, w: FontWeight.w600))),
                  ]),
                ),
                Expanded(child: _fil(false)),
                _zoneReponse(false),
              ]),
            );
          },
        ),
      ));
}

class _Points extends StatefulWidget {
  const _Points();
  @override
  State<_Points> createState() => _PointsState();
}

class _PointsState extends State<_Points> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(18)),
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Opacity(opacity: .35 + .65 * (1 - ((a.value * 3 - i) % 3).clamp(0, 1)).abs(), child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: kG, shape: BoxShape.circle))),
            ],
          ]),
        ),
      );
}
