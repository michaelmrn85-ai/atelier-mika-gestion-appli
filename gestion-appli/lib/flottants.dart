// Boutons ronds flottants de l'appli Gestion (maquettes validées le 11/12/2026) :
//  • Chat (noir, pastille verte = messages non lus) : conversations, fil, « Vu à », trois petits points, réponses rapides
//  • Outils (vert, remplace la calculatrice) : calculatrice, image → PDF, PDF → image, fond perdu
// La fenêtre s'ouvre au-dessus de l'écran ; un nouvel appui sur le bouton (devenu ✕) la referme.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'assistant_texte.dart';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdfrx/pdfrx.dart';
import 'api.dart';
import 'etiquette_a6.dart';
import 'notif_appli.dart';
import 'theme.dart';

class Flottants extends StatefulWidget {
  final Widget child;
  final double basMobile;
  final VoidCallback? ouvrirChatComplet;
  final bool sansBoutons;
  final double basGrand; // Chromebook : hauteur des bulles (plus haut quand une barre d'actions est en bas)
  const Flottants({super.key, required this.child, this.basMobile = 70, this.ouvrirChatComplet, this.sansBoutons = false, this.basGrand = 24});
  /// Bas du menu de gauche (Chromebook) : ouvre « chat » ou « outils »
  static final ValueNotifier<String?> demande = ValueNotifier(null);
  /// Conversations non lues du chat, pour la pastille du bouton « Atelier Live »
  static final ValueNotifier<int> nbChat = ValueNotifier(0);
  @override
  State<Flottants> createState() => _FlottantsState();
}

class _FlottantsState extends State<Flottants> {
  String ouvert = '';
  List<Map> convs = [];
  Timer? t;

  @override
  void initState() {
    super.initState();
    _liste();
    t = Timer.periodic(const Duration(seconds: 30), (_) => _liste());
    Flottants.demande.addListener(_demande);
  }

  void _demande() {
    final q = Flottants.demande.value;
    if (q == null) return;
    Flottants.demande.value = null;
    _basculer(q);
  }

  @override
  void dispose() {
    Flottants.demande.removeListener(_demande);
    t?.cancel();
    super.dispose();
  }

  Future<void> _liste() async {
    final r = await Api.get('/api/chat-atelier');
    if (!mounted || !r.ok || r.json is! Map) return;
    setState(() => convs = [for (final c in (r.json['conversations'] as List? ?? [])) if (c is Map) c]);
    Flottants.nbChat.value = nonLus;
  }

  int get nonLus => convs.where((c) => c['statut'] != 'clos' && ((c['nonLus'] ?? 0) as num) > 0).length;

  void _basculer(String q) => setState(() {
        ouvert = ouvert == q ? '' : q;
        if (ouvert == 'chat') _liste();
      });

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context), large = mq.size.width >= 700;
    final basBoutons = large ? widget.basGrand : widget.basMobile + mq.padding.bottom + 14;
    final boutons = [
      _rond(
        fond: Colors.white,
        bord: kBordBouton,
        icone: ouvert == 'chat' ? const Icon(Icons.close_rounded, color: kN, size: 24) : const Icon(Icons.chat_bubble_outline_rounded, color: kN, size: 22),
        pastille: ouvert != 'chat' && nonLus > 0 ? (nonLus > 9 ? '9+' : '$nonLus') : null,
        aide: ouvert == 'chat' ? 'Fermer le chat' : 'Chat',
        tap: () => _basculer('chat'),
      ),
      SizedBox(width: large ? 0 : 10, height: large ? 12 : 0),
      _rond(
        fond: kV,
        bord: null,
        icone: ouvert == 'outils' ? const Icon(Icons.close_rounded, color: kN, size: 24) : const Icon(Icons.build_outlined, color: kN, size: 21),
        aide: ouvert == 'outils' ? 'Fermer les outils' : 'Outils',
        tap: () => _basculer('outils'),
      ),
    ];
    final fenetre = ouvert == 'chat'
        ? ChatFenetreGestion(
            convs: convs,
            recharger: _liste,
            fermer: () => _basculer('chat'),
            complet: () {
              _basculer('chat');
              widget.ouvrirChatComplet?.call();
            })
        : const OutilsFenetre();
    return Stack(children: [
      Positioned.fill(child: widget.child),
      if (ouvert.isNotEmpty) ...[
        Positioned.fill(child: GestureDetector(onTap: () => _basculer(ouvert), child: const ColoredBox(color: Color(0x470D0F0D)))),
        if (large && widget.sansBoutons)
          Positioned(
            left: 240,
            bottom: 24,
            child: SizedBox(width: (mq.size.width - 264).clamp(320, 880).toDouble(), height: (mq.size.height - 48).clamp(400, 700).toDouble(), child: _cadre(fenetre)),
          )
        else if (large)
          Positioned(
            right: 100,
            bottom: 24,
            child: SizedBox(width: (mq.size.width - 124).clamp(320, 880).toDouble(), height: (mq.size.height - 48).clamp(400, 700).toDouble(), child: _cadre(fenetre)),
          )
        else
          Positioned(left: 10, right: 10, top: mq.padding.top + 10, bottom: basBoutons + 54 + 12, child: _cadre(fenetre)),
      ],
      if (!widget.sansBoutons) Positioned(right: large ? 24 : 14, bottom: basBoutons, child: large ? Column(mainAxisSize: MainAxisSize.min, children: boutons) : Row(mainAxisSize: MainAxisSize.min, children: boutons)),
    ]);
  }

  Widget _cadre(Widget w) => Material(color: Colors.white, elevation: 14, shadowColor: const Color(0x55000000), borderRadius: BorderRadius.circular(22), clipBehavior: Clip.antiAlias, child: w);

  Widget _rond({required Color fond, Color? bord, required Widget icone, String? pastille, required String aide, required VoidCallback tap}) => Tooltip(
        message: aide,
        child: GestureDetector(
          onTap: tap,
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 50,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: fond, shape: BoxShape.circle, border: bord == null ? null : Border.all(color: bord, width: 1.5), boxShadow: const [BoxShadow(color: Color(0x260D0F0D), blurRadius: 14, offset: Offset(0, 6))]),
              child: icone,
            ),
            if (pastille != null)
              Positioned(
                top: -3,
                right: -3,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 22),
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(11), border: Border.all(color: Colors.white, width: 2)),
                  child: Text(pastille, style: titre(10.5)),
                ),
              ),
          ]),
        ),
      );
}

// ---------------------------------------------------------------- en-têtes communs
Widget _barreTitre(String t, {List<Widget> actions = const [], VoidCallback? retour}) => Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EA), width: 1.5))),
      child: Row(children: [
        if (retour != null) ...[_petitRond(Icons.chevron_left_rounded, retour), const SizedBox(width: 8)],
        Container(width: 5, height: 18, margin: const EdgeInsets.only(right: 9), transform: Matrix4.skewX(-0.28), color: kV),
        Expanded(child: Text(t, style: titre(17), overflow: TextOverflow.ellipsis)),
        ...actions,
      ]),
    );

Widget _petitRond(IconData i, VoidCallback tap) => GestureDetector(
      onTap: tap,
      child: Container(width: 32, height: 32, margin: const EdgeInsets.only(left: 6), decoration: const BoxDecoration(color: Color(0xFFF1F4EE), shape: BoxShape.circle), child: Icon(i, size: 19, color: kN)),
    );

String _heure(String v) {
  final d = DateTime.tryParse(v)?.toLocal();
  return d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

String _quand(String v) {
  final d = DateTime.tryParse(v)?.toLocal();
  if (d == null) return '';
  final a = DateTime.now();
  if (d.year == a.year && d.month == a.month && d.day == a.day) return _heure(v);
  final h = a.subtract(const Duration(days: 1));
  if (d.year == h.year && d.month == h.month && d.day == h.day) return 'Hier';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

// ================================================================ CHAT
class ChatFenetreGestion extends StatefulWidget {
  final List<Map> convs;
  final Future<void> Function() recharger;
  final VoidCallback fermer, complet;
  const ChatFenetreGestion({super.key, required this.convs, required this.recharger, required this.fermer, required this.complet});
  @override
  State<ChatFenetreGestion> createState() => _ChatFenetreGestionState();
}

class _ChatFenetreGestionState extends State<ChatFenetreGestion> {
  bool archives = false;
  Map? conv;
  String? err;
  Timer? t;
  final rep = TextEditingController();
  final defile = ScrollController();
  DateTime _ecritLe = DateTime(2000);
  bool envoi = false;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 3), (_) => _rafraichir());
    rep.addListener(_ecrit);
  }

  @override
  void dispose() {
    t?.cancel();
    rep.removeListener(_ecrit);
    rep.dispose();
    defile.dispose();
    super.dispose();
  }

  String _id() => '${conv?['id'] ?? ''}';

  Future<void> _ouvrir(String id) async {
    final r = await Api.get('/api/chat-atelier/${Uri.encodeComponent(id)}');
    if (!mounted) return;
    setState(() {
      if (r.ok && r.json is Map) {
        conv = r.json as Map;
        err = null;
      } else {
        err = r.erreur;
      }
    });
    widget.recharger();
    _enBas();
  }

  Future<void> _rafraichir() async {
    if (conv == null) return;
    final r = await Api.get('/api/chat-atelier/${Uri.encodeComponent(_id())}');
    if (!mounted || !r.ok || r.json is! Map || conv == null || r.json['id'] != conv!['id']) return;
    final avant = (conv!['messages'] as List? ?? []).length;
    setState(() => conv = r.json as Map);
    if ((conv!['messages'] as List? ?? []).length != avant || conv!['clientEcrit'] == true) _enBas();
  }

  void _enBas() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (defile.hasClients) defile.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      });

  void _ecrit() {
    if (conv == null) return;
    if (rep.text.trim().isEmpty) {
      _ecritLe = DateTime(2000);
      Api.post('/api/chat-atelier/${Uri.encodeComponent(_id())}/ecrit', {'stop': true});
      return;
    }
    if (DateTime.now().difference(_ecritLe) < const Duration(seconds: 3)) return;
    _ecritLe = DateTime.now();
    Api.post('/api/chat-atelier/${Uri.encodeComponent(_id())}/ecrit', {});
  }

  Future<void> _envoyer() async {
    final m = rep.text.trim();
    if (m.isEmpty || conv == null || envoi) return;
    setState(() => envoi = true);
    final r = await Api.post('/api/chat-atelier/${Uri.encodeComponent(_id())}/reponse', {'message': m});
    if (!mounted) return;
    setState(() {
      envoi = false;
      if (r.ok && r.json is Map) {
        conv = r.json as Map;
        rep.clear();
        err = null;
      } else {
        err = r.erreur;
      }
    });
    widget.recharger();
    _enBas();
  }

  Future<void> _joindre() async {
    if (conv == null) return;
    final f = await FilePicker.platform.pickFiles(withData: false);
    final p = f?.files.firstOrNull?.path;
    if (p == null) return;
    final o = await File(p).readAsBytes();
    if (o.length > 15 * 1024 * 1024) return setState(() => err = 'Fichier trop lourd (15 Mo maximum).');
    setState(() => envoi = true);
    final r = await Api.postLong('/api/chat-atelier/${Uri.encodeComponent(_id())}/reponse-fichier-base64', {'nom': f!.files.first.name, 'base64': base64Encode(o), 'message': rep.text.trim()});
    if (!mounted) return;
    setState(() {
      envoi = false;
      if (r.ok && r.json is Map) {
        conv = r.json as Map;
        rep.clear();
        err = null;
      } else {
        err = r.erreur;
      }
    });
    _enBas();
  }

  static const rapides = {
    'Votre commande est prête': 'Bonjour, votre commande est prête ! Vous pouvez venir la récupérer à l’atelier.',
    'Horaires': 'L’atelier est ouvert du lundi au vendredi de 9 h à 18 h (le mardi jusqu’à 17 h).',
    'Envoyer le BAT': 'Voici votre BAT : merci de le vérifier et de me confirmer que tout est bon pour lancer l’impression.',
  };

  String _nom(Map c) => '${c['nom'] ?? ''}'.trim().isNotEmpty ? '${c['nom']}' : ('${c['contact'] ?? ''}'.trim().isNotEmpty ? '${c['contact']}' : 'Visiteur');

  Widget _av(String n) => Container(width: 38, height: 38, alignment: Alignment.center, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle), child: Text(n.isEmpty ? '?' : n[0].toUpperCase(), style: titre(15, c: kV)));

  Widget _liste(bool large) {
    final enC = widget.convs.where((c) => c['statut'] != 'clos').toList(), arc = widget.convs.where((c) => c['statut'] == 'clos').toList();
    final l = archives ? arc : enC;
    return Container(
      color: const Color(0xFFFAFBF8),
      child: Column(children: [
        Container(
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(99)),
          child: Row(children: [
            for (final o in [(false, 'En cours · ${enC.length}'), (true, 'Archivées')])
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => archives = o.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: archives == o.$1 ? kV : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                    child: Text(o.$2, style: texte(12.5, c: kN, w: FontWeight.w700)),
                  ),
                ),
              ),
          ]),
        ),
        Expanded(
          child: l.isEmpty
              ? Center(child: Text(archives ? 'Aucune conversation archivée.' : 'Aucune conversation en cours.', style: texte(13, c: kG)))
              : ListView(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), children: [
                  for (final c in l)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _ouvrir('${c['id']}'),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                            color: conv != null && conv!['id'] == c['id'] ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: conv != null && conv!['id'] == c['id'] ? const [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))] : null),
                        child: Row(children: [
                          _av(_nom(c)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(_nom(c), style: titre(14), maxLines: 1, overflow: TextOverflow.ellipsis),
                              c['clientEcrit'] == true && c['statut'] != 'clos'
                                  ? Text('écrit…', style: texte(12, c: kVf, w: FontWeight.w700))
                                  : Text('${(c['dernier'] is Map ? c['dernier']['texte'] : null) ?? c['motifLibelle'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(12, c: kG)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(_quand('${c['maj'] ?? ''}'), style: texte(11.5, c: kG)),
                            if (((c['nonLus'] ?? 0) as num) > 0)
                              Container(
                                  margin: const EdgeInsets.only(top: 4),
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                                  decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)),
                                  child: Text('${c['nonLus']}', style: titre(11))),
                          ]),
                        ]),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }

  Widget _fil(bool large) {
    final c = conv!, msgs = [for (final m in (c['messages'] as List? ?? [])) if (m is Map) m];
    final d = msgs.isEmpty ? null : msgs.last;
    final vu = d != null && d['de'] == 'atelier' && '${c['vuClientLe'] ?? ''}'.isNotEmpty && '${c['vuClientLe']}'.compareTo('${d['date'] ?? ''}') >= 0 ? 'Vu à ${_heure('${c['vuClientLe']}')}' : '';
    final pres = c['clientPresent'] == true, prenom = _nom(c).split(' ').first;
    final items = <Widget>[
      if (c['clientEcrit'] == true) ...[
        const Align(alignment: Alignment.centerLeft, child: _TroisPoints()),
        Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('$prenom écrit…', style: texte(11.5, c: kG))),
      ],
      if (vu.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [const Icon(Icons.done_all, size: 15, color: kVf), const SizedBox(width: 3), Text(vu, style: texte(11.5, c: kVf, w: FontWeight.w700))]),
        ),
      for (final m in msgs.reversed)
        Align(
          alignment: m['de'] == 'atelier' ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            constraints: BoxConstraints(maxWidth: large ? 420 : MediaQuery.of(context).size.width * 0.7),
            padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
            decoration: BoxDecoration(
                color: m['de'] == 'atelier' ? kV : Colors.white,
                border: m['de'] == 'atelier' ? null : Border.all(color: kT, width: 1.5),
                borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(m['de'] == 'atelier' ? 16 : 5),
                    bottomRight: Radius.circular(m['de'] == 'atelier' ? 5 : 16))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if ('${m['texte'] ?? ''}'.isNotEmpty) Text('${m['texte']}', style: texte(13.5, c: kN).copyWith(height: 1.4)),
              if (m['fichier'] is Map)
                GestureDetector(
                  onTap: () async {
                    final o = await Api.octets('/api/chat-atelier/${Uri.encodeComponent(_id())}/fichier/${Uri.encodeComponent('${m['fichier']['id']}')}');
                    if (o != null) await Api.ouvrirOctets(o, '${m['fichier']['nom'] ?? 'fichier'}');
                  },
                  child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('📎 ${m['fichier']['nom'] ?? 'Fichier joint'}', style: texte(13, c: kN, w: FontWeight.w700))),
                ),
            ]),
          ),
        ),
    ];
    return Column(children: [
      Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEF1EA), width: 1.5))),
        child: Row(children: [
          if (!large) ...[_petitRond(Icons.chevron_left_rounded, () => setState(() => conv = null)), const SizedBox(width: 8)],
          _av(_nom(c)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_nom(c), style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(pres ? '● Sur le site${'${c['commande'] ?? ''}'.isNotEmpty ? ' · ${c['commande']}' : ''}' : 'Hors ligne', style: texte(11.5, c: pres ? kVf : kG, w: FontWeight.w600)),
            ]),
          ),
          if (large)
            _puce(c['statut'] == 'clos' ? 'Rouvrir' : 'Archiver', () async {
              await Api.post('/api/chat-atelier/${Uri.encodeComponent(_id())}/statut', {'statut': c['statut'] == 'clos' ? 'ouvert' : 'clos'});
              await _ouvrir(_id());
            }),
        ]),
      ),
      Expanded(child: ColoredBox(color: const Color(0xFFFAFBF8), child: ListView(reverse: true, controller: defile, padding: const EdgeInsets.fromLTRB(14, 12, 14, 4), children: items))),
      if (err != null) Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 0), child: Text(err!, style: texte(12.5, c: const Color(0xFFB3261E), w: FontWeight.w700))),
      SizedBox(
        height: 38,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(10, 8, 10, 0), children: [
          for (final e in rapides.entries)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GestureDetector(
                onTap: () {
                  rep.text = rep.text.trim().isEmpty ? e.value : '${rep.text.trim()}\n${e.value}';
                  rep.selection = TextSelection.collapsed(offset: rep.text.length);
                  if (e.key == 'Envoyer le BAT') _joindre();
                },
                child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0xFFF1F4EE), borderRadius: BorderRadius.circular(99)),
                    child: Text(e.key, style: texte(11.5, w: FontWeight.w700))),
              ),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        child: Row(children: [
          GestureDetector(
              onTap: _joindre,
              child: Container(width: 40, height: 40, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kMenuBord, width: 1.5)), child: const Icon(Icons.attach_file, size: 18, color: kN))),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 42),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(border: Border.all(color: const Color(0xFFDFE4DA), width: 1.5), borderRadius: BorderRadius.circular(21)),
              child: ChampIA(
                controller: rep,
                champ: 'Réponse au client',
                ecran: 'Messages',
                child: Padding(
                  padding: const EdgeInsets.only(right: 30),
                  child: TextField(
                    controller: rep,
                    minLines: 1,
                    maxLines: 4,
                    style: texte(14),
                    decoration: InputDecoration(border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 11), hintText: 'Votre réponse…', hintStyle: texte(14, c: kG)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _envoyer,
            child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: kV, shape: BoxShape.circle),
                child: envoi ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kN)) : const Icon(Icons.send_rounded, size: 18, color: kN)),
          ),
        ]),
      ),
    ]);
  }

  Widget _puce(String t, VoidCallback tap) => GestureDetector(
        onTap: tap,
        child: Container(
            margin: const EdgeInsets.only(left: 6),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(border: Border.all(color: const Color(0xFFDFE4DA), width: 1.5), borderRadius: BorderRadius.circular(99)),
            child: Text(t, style: texte(12, w: FontWeight.w700))),
      );

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.of(context).size.width >= 700;
    final tete = _barreTitre('Chat', actions: [
      Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(99)),
          child: Text('● En ligne', style: texte(12, c: kVf, w: FontWeight.w700))),
      _petitRond(Icons.open_in_full_rounded, widget.complet),
      _petitRond(Icons.close_rounded, widget.fermer),
    ]);
    if (large) {
      return Column(children: [
        tete,
        Expanded(
            child: Row(children: [
          SizedBox(width: 280, child: _liste(true)),
          const VerticalDivider(width: 1.5, thickness: 1.5, color: Color(0xFFEEF1EA)),
          Expanded(child: conv == null ? Center(child: Text(err ?? 'Choisissez une conversation.', style: texte(13, c: kG))) : _fil(true)),
        ])),
      ]);
    }
    return conv == null ? Column(children: [tete, Expanded(child: _liste(false))]) : _fil(false);
  }
}

class _TroisPoints extends StatefulWidget {
  const _TroisPoints();
  @override
  State<_TroisPoints> createState() => _TroisPointsState();
}

class _TroisPointsState extends State<_TroisPoints> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: kT, width: 1.5),
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16), bottomRight: Radius.circular(16), bottomLeft: Radius.circular(5))),
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
            for (var k = 0; k < 3; k++) ...[
              if (k > 0) const SizedBox(width: 5),
              Builder(builder: (_) {
                final t = (a.value - k * 0.13) % 1.0;
                final h = t < 0.3 ? t / 0.3 : (t < 0.6 ? 1 - (t - 0.3) / 0.3 : 0.0);
                return Transform.translate(
                    offset: Offset(0, -5 * h), child: Container(width: 7, height: 7, decoration: BoxDecoration(color: Color.lerp(kT, kG, h), shape: BoxShape.circle)));
              }),
            ],
          ]),
        ),
      );
}

// ================================================================ OUTILS
const _outils = [
  ('calc', Icons.calculate_outlined, 'Calculatrice', 'TVA, remise, calculs'),
  ('img2pdf', Icons.picture_as_pdf_outlined, 'Image → PDF', 'Photos en un seul PDF'),
  ('pdf2img', Icons.image_outlined, 'PDF → image', 'Chaque page en JPG'),
  ('fond', Icons.crop_free_rounded, 'Fond perdu', 'Ajoute 3 mm autour'),
  ('etq', Icons.inventory_2_outlined, 'Étiquette A6', 'Transporteur en 10 × 15'),
  ('notif', Icons.notifications_active_outlined, 'Notif appli', 'Prévenir ceux qui ont l’appli'),
];

class OutilsFenetre extends StatefulWidget {
  const OutilsFenetre({super.key});
  @override
  State<OutilsFenetre> createState() => _OutilsFenetreState();
}

class _OutilsFenetreState extends State<OutilsFenetre> {
  static String? dernier;
  String? outil = dernier;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.of(context).size.width >= 700;
    Widget panneau(String o) => switch (o) {
          'calc' => const _Calculatrice(),
          'img2pdf' => const _ImagesPdf(),
          'pdf2img' => const _PdfImages(),
          'etq' => EtiquetteA6(large: large),
          'notif' => NotifAppli(large: large),
          _ => const _FondPerdu(),
        };
    if (large) {
      final o = outil ?? 'calc';
      return Column(children: [
        _barreTitre('Outils', actions: [_petitRond(Icons.close_rounded, () => context.findAncestorStateOfType<_FlottantsState>()?._basculer('outils'))]),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              width: 270,
              color: const Color(0xFFFAFBF8),
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                for (final x in _outils) _ligne(x, x.$1 == o),
                Opacity(
                  opacity: 0.7,
                  child: Padding(
                    padding: const EdgeInsets.all(11),
                    child: Row(children: [
                      Container(width: 40, height: 40, decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.add, color: Color(0xFF8A9284))),
                      const SizedBox(width: 11),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Bientôt d’autres outils', style: titre(14.5)), Text('On en ajoute quand tu veux', style: texte(12, c: kG))])),
                    ]),
                  ),
                ),
              ]),
            ),
            const VerticalDivider(width: 1.5, thickness: 1.5, color: Color(0xFFEEF1EA)),
            Expanded(child: KeyedSubtree(key: ValueKey(o), child: panneau(o))),
          ]),
        ),
      ]);
    }
    if (outil == null) {
      return Column(children: [
        _barreTitre('Outils'),
        Expanded(
          child: GridView.count(crossAxisCount: 2, padding: const EdgeInsets.all(14), mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.15, children: [
            for (final x in _outils)
              GestureDetector(
                onTap: () => setState(() => outil = dernier = x.$1),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(18)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(width: 42, height: 42, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(13)), child: Icon(x.$2, color: kV, size: 22)),
                    const Spacer(),
                    Text(x.$3, style: titre(14.5)),
                    const SizedBox(height: 3),
                    Text(x.$4, style: texte(11.5, c: kG)),
                  ]),
                ),
              ),
            Opacity(
              opacity: 0.75,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(18)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFF1F4EE), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.add, color: Color(0xFF8A9284))),
                  const Spacer(),
                  Text('Bientôt', style: titre(14.5)),
                  const SizedBox(height: 3),
                  Text('D’autres outils à venir', style: texte(11.5, c: kG)),
                ]),
              ),
            ),
          ]),
        ),
      ]);
    }
    final x = _outils.firstWhere((e) => e.$1 == outil);
    return Column(children: [
      _barreTitre(x.$3, retour: () => setState(() => outil = null)),
      Expanded(child: panneau(outil!)),
    ]);
  }

  Widget _ligne((String, IconData, String, String) x, bool on) {
    const sous = {'calc': 'Calculs rapides, TVA, remise', 'img2pdf': 'JPG, PNG, HEIC en un seul PDF', 'pdf2img': 'Chaque page en JPG ou PNG', 'fond': 'Ajoute les 3 mm autour du fichier', 'etq': 'Refaite au propre en 10 × 15', 'notif': 'Prévenir tous ceux qui ont l’appli'};
    return GestureDetector(
      onTap: () => setState(() => outil = dernier = x.$1),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: on ? kN : kT, width: 1.5), borderRadius: BorderRadius.circular(12)),
              child: Icon(x.$2, size: 20, color: on ? kN : kN)),
          const SizedBox(width: 11),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(x.$3, style: titre(14.5, c: kN)),
            Text(sous[x.$1]!, style: texte(12, c: on ? const Color(0xFF2F3A2A) : kG)),
          ])),
          if (x.$1 == 'notif')
            Container(
              margin: const EdgeInsets.only(left: 6),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(color: on ? Colors.white : kV, border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(99)),
              child: Text('nouveau', style: titre(10.5)),
            ),
        ]),
      ),
    );
  }
}

// ---- éléments communs des outils
Widget _pills(String lab, List<(String, String)> opts, String val, void Function(String) choisir) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
      decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(lab, style: texte(12, c: kG, w: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final o in opts)
            GestureDetector(
              onTap: () => choisir(o.$1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: o.$1 == val ? kV : Colors.white, border: Border.all(color: o.$1 == val ? kN : const Color(0xFFDFE4DA), width: 1.5), borderRadius: BorderRadius.circular(99)),
                child: Text(o.$2, style: texte(12.5, c: kN, w: FontWeight.w700)),
              ),
            ),
        ]),
      ]),
    );

Widget _depot(String titreT, String sous, VoidCallback tap) => GestureDetector(
      onTap: tap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xFFF7FFF1), border: Border.all(color: kV, width: 2), borderRadius: BorderRadius.circular(18)),
        child: Column(children: [Text(titreT, style: titre(15)), const SizedBox(height: 3), Text(sous, style: texte(13, w: FontWeight.w600), textAlign: TextAlign.center)]),
      ),
    );

Widget _gros(String t, VoidCallback? tap, {bool vert = true, bool charge = false}) => GestureDetector(
      onTap: charge ? null : tap,
      child: Opacity(
        opacity: tap == null ? 0.45 : 1,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: vert ? kV : Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(99)),
          child: charge ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kN)) : Text(t, style: titre(15)),
        ),
      ),
    );

Widget _msg(String? m, {bool ko = false}) => m == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(top: 10), child: Text(m, style: texte(12.5, c: ko ? const Color(0xFFB3261E) : kVf, w: FontWeight.w700)));

// Rend une page PDF en PNG (largeur en pixels)
Future<Uint8List?> _rendre(PdfPage p, double dpi) async {
  final k = (dpi / 72).clamp(0.5, 7000 / (p.width > p.height ? p.width : p.height));
  final img = await p.render(fullWidth: p.width * k, fullHeight: p.height * k);
  if (img == null) return null;
  final ui.Image u = await img.createImage();
  img.dispose();
  final b = await u.toByteData(format: ui.ImageByteFormat.png);
  u.dispose();
  return b?.buffer.asUint8List();
}

String _base(String n) {
  final b = n.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[^A-Za-z0-9_\- ]'), '_').trim();
  return b.isEmpty ? 'fichier' : b;
}

// ---- Calculatrice
class _Calculatrice extends StatefulWidget {
  const _Calculatrice();
  @override
  State<_Calculatrice> createState() => _CalculatriceState();
}

class _CalculatriceState extends State<_Calculatrice> {
  static String memo = '';
  late final c = TextEditingController(text: memo);
  String res = '';

  double _calc(String txt) {
    final s = txt.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.').replaceAll('×', '*').replaceAll('÷', '/').replaceAll('−', '-');
    var i = 0;
    late double Function() ex;
    double nb() {
      final m = RegExp(r'^\d*\.?\d+|^\d+\.?').firstMatch(s.substring(i));
      if (m == null) throw 0;
      i += m.group(0)!.length;
      var v = double.parse(m.group(0)!);
      while (i < s.length && s[i] == '%') {
        v /= 100;
        i++;
      }
      return v;
    }

    double at() {
      if (i < s.length && s[i] == '-') {
        i++;
        return -at();
      }
      if (i < s.length && s[i] == '+') {
        i++;
        return at();
      }
      if (i < s.length && s[i] == '(') {
        i++;
        var v = ex();
        if (i >= s.length || s[i] != ')') throw 0;
        i++;
        while (i < s.length && s[i] == '%') {
          v /= 100;
          i++;
        }
        return v;
      }
      return nb();
    }

    double te() {
      var v = at();
      while (i < s.length && (s[i] == '*' || s[i] == '/')) {
        final o = s[i++], w = at();
        v = o == '*' ? v * w : v / w;
      }
      return v;
    }

    ex = () {
      var v = te();
      while (i < s.length && (s[i] == '+' || s[i] == '-')) {
        final o = s[i++], w = te();
        v = o == '+' ? v + w : v - w;
      }
      return v;
    };
    final v = ex();
    if (i != s.length || !v.isFinite) throw 0;
    return v;
  }

  String _fmt(double v, [int d = 6]) {
    var t = v.toStringAsFixed(d);
    if (t.contains('.')) t = t.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    return t.replaceAll('.', ',');
  }

  void _maj() {
    memo = c.text;
    try {
      res = c.text.trim().isEmpty ? '' : '= ${_fmt(_calc(c.text))}';
    } catch (_) {
      res = '';
    }
    setState(() {});
  }

  void _k(String k) {
    try {
      if (k == 'C') {
        c.text = '';
      } else if (k == 'DEL') {
        if (c.text.isNotEmpty) c.text = c.text.substring(0, c.text.length - 1);
      } else if (k == '=') {
        c.text = _fmt(_calc(c.text));
      } else if (k == 'HT') {
        c.text = _fmt(_calc(c.text) / 1.2, 2);
      } else if (k == 'TTC') {
        c.text = _fmt(_calc(c.text) * 1.2, 2);
      } else if (k == 'R10') {
        c.text = _fmt(_calc(c.text) * 0.9, 2);
      } else if (k == 'COPY') {
        Clipboard.setData(ClipboardData(text: res.replaceFirst('= ', '').isNotEmpty ? res.replaceFirst('= ', '') : c.text));
      } else {
        c.text += k;
      }
    } catch (_) {}
    _maj();
  }

  @override
  Widget build(BuildContext context) {
    const T = [
      ['C', 'C', 'op'], ['(', '(', 'op'], [')', ')', 'op'], ['÷', '/', 'op'], //
      ['7', '7', ''], ['8', '8', ''], ['9', '9', ''], ['×', '*', 'op'],
      ['4', '4', ''], ['5', '5', ''], ['6', '6', ''], ['−', '-', 'op'],
      ['1', '1', ''], ['2', '2', ''], ['3', '3', ''], ['+', '+', 'op'],
      ['0', '0', ''], [',', ',', ''], ['⌫', 'DEL', 'op'], ['=', '=', 'eg'],
      ['→ HT', 'HT', 'pt'], ['→ TTC', 'TTC', 'pt'], ['− 10 %', 'R10', 'pt'], ['Copier', 'COPY', 'pt'],
    ];
    return ListView(padding: const EdgeInsets.all(14), children: [
      TextField(
        controller: c,
        onChanged: (_) => _maj(),
        onSubmitted: (_) => _k('='),
        textAlign: TextAlign.right,
        keyboardType: TextInputType.none,
        style: titre(22),
        decoration: InputDecoration(
            hintText: '0', isDense: true, contentPadding: const EdgeInsets.all(12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kN, width: 2)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2))),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 6), child: Text(res, textAlign: TextAlign.right, style: titre(26))),
      GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.6,
        children: [
          for (final t in T)
            GestureDetector(
              onTap: () => _k(t[1]),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: t[2] == 'eg' ? kV : t[2] == 'pt' ? kN : t[2] == 'op' ? const Color(0xFFF1F4EE) : Colors.white,
                    border: Border.all(color: t[2] == 'eg' || t[2] == 'pt' ? kN : const Color(0xFFDFE4DA), width: 1.5),
                    borderRadius: BorderRadius.circular(14)),
                child: Text(t[0], style: titre(t[2] == 'pt' ? 13 : 17, c: t[2] == 'pt' ? Colors.white : kN)),
              ),
            ),
        ],
      ),
    ]);
  }
}

// ---- Image → PDF
class _ImagesPdf extends StatefulWidget {
  const _ImagesPdf();
  @override
  State<_ImagesPdf> createState() => _ImagesPdfState();
}

class _ImagesPdfState extends State<_ImagesPdf> {
  final imgs = <(String, Uint8List)>[];
  String format = 'A4', sens = 'auto';
  String? msg;
  bool ko = false, charge = false;

  Future<void> _ajouter(bool photo) async {
    final p = ImagePicker();
    final l = photo ? [if (await p.pickImage(source: ImageSource.camera, imageQuality: 92) case final x?) x] : await p.pickMultiImage(imageQuality: 92);
    for (final x in l) {
      imgs.add((x.name, await x.readAsBytes()));
    }
    setState(() => msg = null);
  }

  Future<void> _creer() async {
    setState(() {
      charge = true;
      msg = null;
    });
    final r = await Api.postLong('/api/outils/images-pdf', {
      'format': format,
      'sens': sens,
      'images': [for (final x in imgs) {'nom': x.$1, 'base64': base64Encode(x.$2)}]
    });
    if (!mounted) return;
    if (r.ok && r.json is Map && r.json['base64'] != null) {
      await Api.ouvrirOctets(base64Decode('${r.json['base64']}'), '${r.json['nom']}');
      setState(() {
        charge = false;
        ko = false;
        msg = '✓ PDF de ${imgs.length} page${imgs.length > 1 ? 's' : ''} créé';
      });
    } else {
      setState(() {
        charge = false;
        ko = true;
        msg = r.erreur;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(14), children: [
            _depot('Prendre en photo ou choisir', 'JPG, PNG ou HEIC · plusieurs à la fois', () => _ajouter(false)),
            Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(onPressed: () => _ajouter(true), icon: const Icon(Icons.photo_camera_outlined, color: kN, size: 18), label: Text('Prendre une photo', style: texte(12.5, w: FontWeight.w700)))),
            if (imgs.isNotEmpty)
              GridView.count(crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.75, children: [
                for (var k = 0; k < imgs.length; k++)
                  Stack(children: [
                    Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(imgs[k].$2, fit: BoxFit.cover))),
                    Positioned(
                        top: 6,
                        left: 6,
                        child: Container(width: 20, height: 20, alignment: Alignment.center, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle), child: Text('${k + 1}', style: titre(11, c: kV)))),
                    Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                            onTap: () => setState(() => imgs.removeAt(k)),
                            child: Container(width: 24, height: 24, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.close, size: 15)))),
                  ]),
              ]),
            _pills('Format des pages', const [('A4', 'A4'), ('A3', 'A3'), ('img', 'Taille de l’image')], format, (v) => setState(() => format = v)),
            _pills('Sens', const [('auto', 'Automatique'), ('p', 'Portrait'), ('l', 'Paysage')], sens, (v) => setState(() => sens = v)),
            _msg(msg, ko: ko),
          ]),
        ),
        Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: _gros(imgs.isEmpty ? 'Créer le PDF' : 'Créer le PDF · ${imgs.length} page${imgs.length > 1 ? 's' : ''}', imgs.isEmpty ? null : _creer, charge: charge)),
      ]);
}

// ---- PDF → image
class _PdfImages extends StatefulWidget {
  const _PdfImages();
  @override
  State<_PdfImages> createState() => _PdfImagesState();
}

class _PdfImagesState extends State<_PdfImages> {
  String fmt = 'jpg', qualite = '200', nom = '';
  final pages = <Uint8List>[];
  String? msg;
  bool ko = false, charge = false;
  Uint8List? pdf;

  Future<void> _choisir() async {
    final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: false);
    final p = f?.files.firstOrNull?.path;
    if (p == null) return;
    nom = f!.files.first.name;
    pdf = await File(p).readAsBytes();
    await _convertir();
  }

  Future<void> _convertir() async {
    if (pdf == null) return;
    setState(() {
      charge = true;
      msg = null;
      pages.clear();
    });
    try {
      pdfrxFlutterInitialize();
      final doc = await PdfDocument.openData(pdf!);
      for (final pg in doc.pages.take(40)) {
        final png = await _rendre(pg, double.parse(qualite));
        if (png != null) setState(() => pages.add(png));
      }
      await doc.dispose();
      setState(() {
        charge = false;
        ko = false;
        msg = '${pages.length} page${pages.length > 1 ? 's' : ''} · touche une page pour l’ouvrir ou la partager';
      });
    } catch (_) {
      setState(() {
        charge = false;
        ko = true;
        msg = 'PDF illisible.';
      });
    }
  }

  Future<void> _ouvrir(int k) async {
    final n = '${_base(nom)}${pages.length > 1 ? '-page-${k + 1}' : ''}';
    if (fmt == 'png') {
      await Api.ouvrirOctets(pages[k], '$n.png');
      return;
    }
    final r = await Api.postLong('/api/outils/jpg', {'nom': '$n.png', 'base64': base64Encode(pages[k])});
    if (r.ok && r.json is Map && r.json['base64'] != null) {
      await Api.ouvrirOctets(base64Decode('${r.json['base64']}'), '${r.json['nom']}');
    } else if (mounted) {
      setState(() {
        ko = true;
        msg = r.erreur;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(14), children: [
        _depot('Choisir un PDF', nom.isEmpty ? 'Chaque page devient une image' : nom, _choisir),
        _pills('Format', const [('jpg', 'JPG'), ('png', 'PNG')], fmt, (v) => setState(() => fmt = v)),
        _pills('Qualité', const [('100', 'Écran'), ('200', 'Bonne'), ('300', 'Impression (300 dpi)')], qualite, (v) {
          setState(() => qualite = v);
          _convertir();
        }),
        _msg(msg, ko: ko),
        if (charge) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(color: kN))),
        if (pages.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: GridView.count(crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.72, children: [
              for (var k = 0; k < pages.length; k++)
                GestureDetector(
                  onTap: () => _ouvrir(k),
                  child: Stack(children: [
                    Positioned.fill(child: Container(decoration: BoxDecoration(color: const Color(0xFFF1F4EE), borderRadius: BorderRadius.circular(12)), padding: const EdgeInsets.all(4), child: Image.memory(pages[k], fit: BoxFit.contain))),
                    Positioned(
                        top: 6,
                        left: 6,
                        child: Container(width: 20, height: 20, alignment: Alignment.center, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle), child: Text('${k + 1}', style: titre(11, c: kV)))),
                    Positioned(
                        left: 6,
                        right: 6,
                        bottom: 6,
                        child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: kV, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(99)),
                            child: Text('Ouvrir', style: titre(11.5)))),
                  ]),
                ),
            ]),
          ),
      ]);
}

// ---- Fond perdu
class _FondPerdu extends StatefulWidget {
  const _FondPerdu();
  @override
  State<_FondPerdu> createState() => _FondPerduState();
}

class _FondPerduState extends State<_FondPerdu> {
  String mm = '3', mode = 'prolonger', traits = 'avec', nom = '';
  Uint8List? fichier, apercu;
  List<String> rendus = [];
  double wMm = 0, hMm = 0;
  int nbPages = 1;
  String? msg;
  bool ko = false, charge = false;

  Future<void> _choisir() async {
    final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'], withData: false);
    final p = f?.files.firstOrNull?.path;
    if (p == null) return;
    nom = f!.files.first.name;
    fichier = await File(p).readAsBytes();
    setState(() {
      charge = true;
      msg = null;
      rendus = [];
      apercu = null;
    });
    try {
      if (nom.toLowerCase().endsWith('.pdf')) {
        pdfrxFlutterInitialize();
        final doc = await PdfDocument.openData(fichier!);
        nbPages = doc.pages.length > 30 ? 30 : doc.pages.length;
        wMm = doc.pages.first.width * 25.4 / 72;
        hMm = doc.pages.first.height * 25.4 / 72;
        for (final pg in doc.pages.take(30)) {
          final png = await _rendre(pg, 150);
          if (png == null) throw 0;
          rendus.add(base64Encode(png));
          apercu ??= png;
        }
        await doc.dispose();
      } else {
        final c = await ui.instantiateImageCodec(fichier!);
        final fr = await c.getNextFrame();
        wMm = fr.image.width / 300 * 25.4;
        hMm = fr.image.height / 300 * 25.4;
        nbPages = 1;
        apercu = fichier;
      }
      setState(() => charge = false);
    } catch (_) {
      setState(() {
        charge = false;
        ko = true;
        msg = 'Fichier illisible.';
      });
    }
  }

  double get _b => double.parse(mm);

  Future<Map?> _fabriquer() async {
    setState(() {
      charge = true;
      msg = null;
    });
    final r = await Api.postLong('/api/outils/fond-perdu', {'nom': nom, 'fichier': base64Encode(fichier!), 'rendus': rendus, 'mm': mm, 'mode': mode, 'traits': traits});
    if (!mounted) return null;
    setState(() => charge = false);
    if (r.ok && r.json is Map && r.json['base64'] != null) return r.json as Map;
    setState(() {
      ko = true;
      msg = r.erreur;
    });
    return null;
  }

  Future<void> _telecharger() async {
    final j = await _fabriquer();
    if (j == null) return;
    await Api.ouvrirOctets(base64Decode('${j['base64']}'), '${j['nom']}');
  }

  Future<void> _joindre() async {
    final r = await Api.get('/api/orders');
    if (!mounted) return;
    if (!r.ok || r.json is! List) {
      setState(() {
        ko = true;
        msg = r.erreur;
      });
      return;
    }
    final l = [for (final c in r.json as List) if (c is Map && !RegExp(r'retir|livr|annul|termin', caseSensitive: false).hasMatch('${c['statut'] ?? ''}')) c].take(40).toList();
    final id = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(12), children: [
          Padding(padding: const EdgeInsets.all(8), child: Text('Joindre à quelle commande ?', style: titre(17))),
          for (final c in l)
            ListTile(
              title: Text('${c['numero'] ?? c['codeRetrait'] ?? c['id']} · ${c['nomClient'] ?? c['nom'] ?? c['emailClient'] ?? 'Client'}', style: texte(14, w: FontWeight.w600)),
              subtitle: Text('${c['dateCreation'] ?? ''}'.split('T').first, style: texte(12, c: kG)),
              onTap: () => Navigator.pop(context, '${c['id']}'),
            ),
        ]),
      ),
    );
    if (id == null) return;
    final j = await _fabriquer();
    if (j == null) return;
    final rr = await Api.postLong('/api/orders/${Uri.encodeComponent(id)}/fichier-corrige-base64', {'nom': j['nom'], 'base64': j['base64']});
    if (!mounted) return;
    setState(() {
      ko = !rr.ok;
      msg = rr.ok ? '✓ Fichier joint à la commande (à vérifier dans Production)' : rr.erreur;
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = wMm + 2 * _b, h = hMm + 2 * _b;
    String f(double v) {
      final r = (v * 10).round() / 10;
      return (r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1)).replaceAll('.', ',');
    }

    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(14), children: [
          Text('Dépose le fichier du client : j’ajoute $mm mm autour en prolongeant les bords de l’image, sans rien couper.', style: texte(13, c: kG)),
          const SizedBox(height: 12),
          Container(
            height: 260,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 34),
            decoration: BoxDecoration(color: const Color(0xFFF1F4EE), borderRadius: BorderRadius.circular(16)),
            child: Stack(children: [
              Center(
                child: apercu == null
                    ? _depot('Déposer le fichier', 'PDF, JPG ou PNG', _choisir)
                    : GestureDetector(
                        onTap: _choisir,
                        child: AspectRatio(
                          aspectRatio: w / h,
                          child: Container(
                            decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE0245E), width: 1.5), color: Colors.white),
                            padding: EdgeInsets.all(_b / w * 200),
                            child: Container(decoration: BoxDecoration(border: Border.all(color: kMenuBord, width: 1.5)), child: Image.memory(apercu!, fit: BoxFit.fill)),
                          ),
                        ),
                      ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: -26,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: 14, height: 1.5, color: kN),
                  const SizedBox(width: 5),
                  Text('Format fini', style: texte(11.5, w: FontWeight.w600)),
                  const SizedBox(width: 12),
                  Container(width: 14, height: 1.5, color: const Color(0xFFE0245E)),
                  const SizedBox(width: 5),
                  Text('Zone de coupe + $mm mm', style: texte(11.5, w: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
          if (fichier != null)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                const Icon(Icons.description_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(nom, style: titre(13.5), overflow: TextOverflow.ellipsis)),
                Text('${f(wMm)} × ${f(hMm)} mm · $nbPages page${nbPages > 1 ? 's' : ''}', style: texte(12.5, w: FontWeight.w600)),
              ]),
            ),
          _pills('Fond perdu', const [('2', '2 mm'), ('3', '3 mm'), ('5', '5 mm')], mm, (v) => setState(() => mm = v)),
          _pills('Comment remplir les bords', const [('prolonger', 'Prolonger l’image'), ('miroir', 'Effet miroir'), ('couleur', 'Couleur du bord')], mode, (v) => setState(() => mode = v)),
          _pills('Traits de coupe', const [('avec', 'Avec'), ('sans', 'Sans')], traits, (v) => setState(() => traits = v)),
          if (fichier != null && msg == null) _msg('✓ Résultat : ${f(w)} × ${f(h)} mm, prêt pour l’impression'),
          _msg(msg, ko: ko),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Row(children: [
          Expanded(child: _gros('Joindre à une commande', fichier == null ? null : _joindre, vert: false)),
          const SizedBox(width: 10),
          Expanded(child: _gros('Télécharger le PDF', fichier == null ? null : _telecharger, charge: charge)),
        ]),
      ),
    ]);
  }
}


/// Pour la page Chat : heure « 04:26 » et les trois petits points « le client écrit »
String heureChat(String v) => _heure(v);

class TroisPointsChat extends StatelessWidget {
  const TroisPointsChat({super.key});
  @override
  Widget build(BuildContext context) => const _TroisPoints();
}
