import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'dart:async';
import 'data.dart';
import 'alerte.dart';
import 'assistant_texte.dart';
import 'flottants.dart';

String _ini(String n) {
  final m = n.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (m.isEmpty) return '?';
  return (m.length == 1 ? (m.first.length > 1 ? m.first.substring(0, 2) : m.first) : m.first[0] + m[1][0]).toUpperCase();
}

class ChatListe extends StatelessWidget {
  final Future<void> Function() recharger;
  final bool avecBarre;
  const ChatListe({super.key, required this.recharger, this.avecBarre = true});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: avecBarre ? const BarreHaut('Chat') : null,
        body: RefreshIndicator(
          color: kN,
          onRefresh: recharger,
          child: ListView(padding: const EdgeInsets.all(14), children: [
            if (Donnees.chats.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text('Aucune conversation.', style: texte(14, c: kG)))),
            for (final c in Donnees.chats)
              Dismissible(
                key: ValueKey('chat-${c.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  alignment: Alignment.centerRight,
                  decoration: BoxDecoration(color: const Color(0xFFDC2626), borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.delete_outline, color: Colors.white, size: 26),
                ),
                confirmDismiss: (_) => confirmerSuppression(context),
                onDismissed: (_) async {
                  Donnees.chats.remove(c);
                  final r = await Api.supprimer('/api/chat-atelier/${c.id}');
                  if (!r.ok && context.mounted) message(context, r.erreur);
                  await recharger();
                },
                child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => Conversation(c)));
                    await recharger();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: Colors.white, border: Border.all(color: c.nonLus > 0 ? kN : const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(14)),
                    child: Row(children: [
                      Container(width: 40, height: 40, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFF1FAEA), border: Border.all(color: kN, width: 1.5)), child: Text(_ini(c.nom), style: titre(18))),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.nom, style: texte(14, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (c.motif.isNotEmpty) Text(c.motif, style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ])),
                      if (c.nonLus > 0) Container(constraints: const BoxConstraints(minHeight: 22), padding: const EdgeInsets.symmetric(horizontal: 9), alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(99)), child: Text('${c.nonLus}', style: texte(11.5, c: Colors.white, w: FontWeight.w700))),
                    ]),
                  ),
                ),
              )),
          ]),
        ),
      );
}

Future<bool> confirmerSuppression(BuildContext context) async =>
    await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: const Text('Supprimer la conversation ?'), content: const Text('Les messages seront effacés pour de bon.'), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
            ])) ??
    false;

class Conversation extends StatefulWidget {
  final Conv c;
  const Conversation(this.c, {super.key});
  @override
  State<Conversation> createState() => _ConvState();
}

class _ConvState extends State<Conversation> {
  List msgs = [];
  Map conv = {};
  DateTime _ecritLe = DateTime(2000);
  final rep = TextEditingController();
  final _sc = ScrollController();
  bool envoi = false;
  Timer? _t;
  // Fichiers du chat (maquette chat du 21/12/2026) : miniatures des images, fichier prêt à envoyer
  final _mini = <String, Uint8List>{};
  final _charge = <String>{};
  String? _pjChemin, _pjNom;

  @override
  void initState() {
    super.initState();
    Alertes.convOuverte = widget.c.id;
    Alertes.tic.addListener(_charger);
    _t = Timer.periodic(const Duration(seconds: 3), (_) => _charger());
    rep.addListener(_ecrit);
    _charger();
  }

  @override
  void dispose() {
    _t?.cancel();
    Alertes.tic.removeListener(_charger);
    if (Alertes.convOuverte == widget.c.id) Alertes.convOuverte = null;
    _sc.dispose();
    rep.removeListener(_ecrit);
    rep.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    final r = await Api.get('/api/chat-atelier/${widget.c.id}');
    if (!mounted) return;
    if (r.ok && r.json is Map && r.json['messages'] is List) {
      final nouveaux = r.json['messages'] as List;
      final plus = nouveaux.length != msgs.length || (r.json['clientEcrit'] == true && conv['clientEcrit'] != true);
      setState(() {
        msgs = nouveaux;
        conv = Map.from(r.json as Map);
      });
      if (plus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_sc.hasClients) _sc.animateTo(_sc.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        });
      }
    }
  }

  /// Prévient le client (« L'atelier écrit… ») pendant la frappe
  void _ecrit() {
    if (rep.text.trim().isEmpty) {
      _ecritLe = DateTime(2000);
      return;
    }
    if (DateTime.now().difference(_ecritLe) < const Duration(seconds: 3)) return;
    _ecritLe = DateTime.now();
    Api.post('/api/chat-atelier/${widget.c.id}/ecrit', {});
  }

  Future<void> _envoyer() async {
    final t = rep.text.trim();
    if (_pjChemin != null) return _envoyerFichier(t);
    if (t.isEmpty) return;
    setState(() => envoi = true);
    final r = await Api.post('/api/chat-atelier/${widget.c.id}/reponse', {'message': t});
    if (!mounted) return;
    if (r.ok) {
      rep.clear();
      await _charger();
    } else {
      message(context, r.erreur);
    }
    setState(() => envoi = false);
  }

  String _url(Map f) => '/api/chat-atelier/${widget.c.id}/fichier/${Uri.encodeComponent('${f['id']}')}';
  bool _estImage(Map f) => '${f['type'] ?? ''}'.startsWith('image/') || RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch('${f['id'] ?? ''}');
  String _poids(num o) => o >= 1048576 ? '${(o / 1048576).toStringAsFixed(1).replaceAll('.', ',')} Mo' : '${(o / 1024).round().clamp(1, 1023)} Ko';
  Future<Uint8List?> _octets(Map f) async {
    final id = '${f['id']}';
    if (_mini[id] != null) return _mini[id];
    final b = await Api.octets(_url(f));
    if (b != null && mounted) setState(() => _mini[id] = b);
    return b;
  }

  void _chargerMini(Map f) {
    final id = '${f['id']}';
    if (_mini.containsKey(id) || _charge.contains(id)) return;
    _charge.add(id);
    _octets(f).whenComplete(() => _charge.remove(id));
  }

  Future<void> _ouvrir(Map f) async {
    final b = await _octets(f);
    if (!mounted) return;
    if (b == null) return message(context, 'Le fichier n’est pas disponible pour le moment.');
    final e = await Api.ouvrirOctets(b, '${f['nom'] ?? 'fichier'}');
    if (e != null && mounted) message(context, e);
  }

  // « Agrandir » : l'image en plein écran, avec le zoom aux doigts
  Future<void> _agrandir(Map f) async {
    final b = await _octets(f);
    if (b == null || !mounted) return;
    await showDialog(
        context: context,
        barrierColor: const Color(0xE60D0F0D),
        builder: (c) => GestureDetector(onTap: () => Navigator.pop(c), child: InteractiveViewer(maxScale: 6, child: Center(child: Image.memory(b)))));
  }

  Widget _petitBouton(String t, VoidCallback f, bool moi) => GestureDetector(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.only(right: 8, top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: moi ? kN : Colors.white, borderRadius: BorderRadius.circular(9), border: Border.all(color: moi ? kV : kN, width: 1.5)),
          child: Text(t, style: texte(12, c: moi ? kV : kN, w: FontWeight.w700)),
        ),
      );

  // Image en miniature, PDF en étiquette (format · pages · poids), puis « Agrandir » / « Ouvrir » et « Enregistrer »
  Widget _piece(Map f, bool moi) {
    if (_estImage(f)) {
      final b = _mini['${f['id']}'];
      if (b == null) _chargerMini(f);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        GestureDetector(
          onTap: () => _agrandir(f),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(width: 190, height: 127, color: moi ? const Color(0x26FFFFFF) : const Color(0xFFF1F3EF), child: b == null ? Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: moi ? kV : kN))) : Image.memory(b, fit: BoxFit.cover)),
          ),
        ),
        if (!moi) Wrap(children: [_petitBouton('Agrandir', () => _agrandir(f), moi), _petitBouton('Enregistrer', () => _ouvrir(f), moi)]),
      ]);
    }
    final det = [if ('${f['format'] ?? ''}'.isNotEmpty) '${f['format']}', if (f['pages'] is num) '${f['pages']} page${(f['pages'] as num) > 1 ? 's' : ''}', if (f['taille'] is num) _poids(f['taille'] as num)].join(' · ');
    final ext = '${f['nom'] ?? ''}'.split('.').last.toUpperCase();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        onTap: () => _ouvrir(f),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(color: moi ? const Color(0x1AFFFFFF) : const Color(0xFFF4F6F2), borderRadius: BorderRadius.circular(10)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(6)), child: Text(ext.length > 4 ? 'PJ' : ext, style: titre(10, c: kN))),
            const SizedBox(width: 10),
            Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('${f['nom'] ?? 'Fichier'}', style: texte(13, c: moi ? Colors.white : kN, w: FontWeight.w700), overflow: TextOverflow.ellipsis),
                if (det.isNotEmpty) Text(det, style: texte(11.5, c: moi ? const Color(0xB3FFFFFF) : kG)),
              ]),
            ),
          ]),
        ),
      ),
      if (!moi) Wrap(children: [_petitBouton('Ouvrir', () => _ouvrir(f), moi), _petitBouton('Enregistrer', () => _ouvrir(f), moi)]),
    ]);
  }

  // Trombone : prendre une photo, choisir dans la galerie ou choisir un fichier ; le fichier s'affiche « prêt à envoyer » au-dessus de la réponse
  Future<void> _choixJoindre() async {
    if (envoi) return;
    Widget opt(IconData ic, String t, String st, String k) => InkWell(
          onTap: () => Navigator.pop(context, k),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
            child: Row(children: [
              Container(width: 42, height: 42, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(12)), child: Icon(ic, color: kV, size: 21)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: texte(15, w: FontWeight.w700)), Text(st, style: texte(12, c: kG))])),
            ]),
          ),
        );
    final k = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 42, height: 5, decoration: BoxDecoration(color: const Color(0xFFD5DBD0), borderRadius: BorderRadius.circular(9)))),
            const SizedBox(height: 12),
            Text('Envoyer au client', style: titre(17)),
            const SizedBox(height: 6),
            opt(Icons.photo_camera_outlined, 'Prendre une photo', 'Avec l’appareil photo', 'photo'),
            const Divider(height: 1, color: Color(0xFFEEF1EA)),
            opt(Icons.image_outlined, 'Choisir dans la galerie', 'Une image du téléphone', 'galerie'),
            const Divider(height: 1, color: Color(0xFFEEF1EA)),
            opt(Icons.description_outlined, 'Choisir un fichier', 'PDF, JPG, PNG · 25 Mo max', 'fichier'),
          ]),
        ),
      ),
    );
    if (k == null || !mounted) return;
    String? chemin, nom;
    if (k == 'photo' || k == 'galerie') {
      final x = await ImagePicker().pickImage(source: k == 'photo' ? ImageSource.camera : ImageSource.gallery, maxWidth: 2400, imageQuality: 85);
      if (x == null) return;
      chemin = x.path;
      nom = k == 'photo' ? 'photo-atelier-${DateTime.now().millisecondsSinceEpoch}.jpg' : x.name;
    } else {
      final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp']);
      if (r == null || r.files.isEmpty || r.files.first.path == null) return;
      chemin = r.files.first.path!;
      nom = r.files.first.name;
    }
    if (!RegExp(r'\.(pdf|jpe?g|png|webp)$', caseSensitive: false).hasMatch(nom)) return message(context, 'Fichier non accepté : JPG, PNG, WEBP ou PDF.');
    if (await File(chemin).length() > 25 * 1024 * 1024) {
      if (mounted) message(context, 'Fichier trop lourd : 25 Mo au maximum.');
      return;
    }
    setState(() {
      _pjChemin = chemin;
      _pjNom = nom;
    });
  }

  Future<void> _envoyerFichier(String t) async {
    setState(() => envoi = true);
    final o = await File(_pjChemin!).readAsBytes();
    final r = await Api.postLong('/api/chat-atelier/${widget.c.id}/reponse-fichier-base64', {'nom': _pjNom, 'base64': base64Encode(o), 'message': t});
    if (!mounted) return;
    if (r.ok) {
      rep.clear();
      _pjChemin = null;
      _pjNom = null;
      await _charger();
    } else {
      message(context, r.erreur);
    }
    setState(() => envoi = false);
  }

  Widget _pieceEnAttente() {
    final img = RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(_pjNom ?? '');
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(color: const Color(0xFFF6FFF0), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF79C043), width: 1.5)),
      child: Row(children: [
        ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: img
                ? Image.file(File(_pjChemin!), width: 40, height: 40, fit: BoxFit.cover)
                : Container(width: 40, height: 40, color: kN, alignment: Alignment.center, child: Text('PDF', style: titre(10, c: kV)))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_pjNom ?? '', style: texte(13, w: FontWeight.w700), overflow: TextOverflow.ellipsis), Text('Prêt à envoyer', style: texte(12, c: kG))])),
        GestureDetector(
          onTap: () => setState(() {
            _pjChemin = null;
            _pjNom = null;
          }),
          child: Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5)), child: const Icon(Icons.close, size: 16, color: Color(0xFFB3261E))),
        ),
      ]),
    );
  }

  /// « Vu à 04:26 », présence du client et trois petits points quand il écrit
  List<Widget> _etatClient() {
    final m = [for (final x in msgs) if (x is Map) x];
    final d = m.isEmpty ? null : m.last;
    final vuLe = '${conv['vuClientLe'] ?? ''}';
    final vu = d != null && d['de'] == 'atelier' && vuLe.isNotEmpty && vuLe.compareTo('${d['date'] ?? ''}') >= 0 ? 'Vu à ${heureChat(vuLe)}' : '';
    final prenom = widget.c.nom.split(' ').first;
    return [
      if (vu.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [const Icon(Icons.done_all, size: 15, color: kVf), const SizedBox(width: 3), Text(vu, style: texte(11.5, c: kVf, w: FontWeight.w700))]),
        ),
      if (conv['clientEcrit'] == true) ...[
        const Align(alignment: Alignment.centerLeft, child: TroisPointsChat()),
        Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('$prenom écrit…', style: texte(11.5, c: kG))),
      ] else if (conv['clientPresent'] == true)
        Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('$prenom est en ligne', style: texte(11.5, c: kVf, w: FontWeight.w700))),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: BarreHaut(widget.c.nom, retour: true, actions: [
          PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: kN),
              onSelected: (v) async {
                if (v == 'clore') {
                  final r = await Api.post('/api/chat-atelier/${widget.c.id}/statut', {'statut': 'clos'});
                  if (!context.mounted) return;
                  if (r.ok) {
                    Navigator.of(context).pop();
                  } else {
                    message(context, r.erreur);
                  }
                } else if (v == 'supprimer') {
                  if (!await confirmerSuppression(context)) return;
                  final r = await Api.supprimer('/api/chat-atelier/${widget.c.id}');
                  if (!context.mounted) return;
                  if (r.ok) {
                    Donnees.chats.remove(widget.c);
                    Navigator.of(context).pop();
                  } else {
                    message(context, r.erreur);
                  }
                }
              },
              itemBuilder: (_) => [
                    PopupMenuItem(value: 'clore', child: Text('Clore la conversation', style: texte(14.5))),
                    PopupMenuItem(value: 'supprimer', child: Text('Supprimer la conversation', style: texte(14.5, c: const Color(0xFFB3261E)))),
                  ]),
        ]),
        backgroundColor: kFond,
        body: Column(children: [
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
              decoration: BoxDecoration(color: const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(16)),
              child: ListView(controller: _sc, padding: const EdgeInsets.all(12), children: [
                for (final m in msgs)
                  if (m is Map)
                    Align(
                      alignment: m['de'] == 'atelier' ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                        decoration: BoxDecoration(color: m['de'] == 'atelier' ? kN : Colors.white, border: m['de'] == 'atelier' ? null : Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(15)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          if (m['fichier'] is Map) _piece(m['fichier'] as Map, m['de'] == 'atelier'),
                          if ('${m['texte'] ?? ''}'.isNotEmpty) Padding(padding: EdgeInsets.only(top: m['fichier'] is Map ? 6 : 0), child: Text('${m['texte'] ?? ''}', style: texte(13.5, c: m['de'] == 'atelier' ? Colors.white : kN).copyWith(height: 1.4))),
                        ]),
                      ),
                    ),
                ..._etatClient(),
              ]),
            ),
          ),
          if (_pjChemin != null) _pieceEnAttente(),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(children: [
                GestureDetector(
                  onTap: _choixJoindre,
                  child: Container(width: 46, height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: const Icon(Icons.attach_file, color: kN, size: 20)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5)),
                    child: ChampIA(controller: rep, champ: 'Réponse au client', ecran: 'Messages', child: Padding(padding: const EdgeInsets.only(right: 30), child: TextField(controller: rep, minLines: 1, maxLines: 4, style: texte(14), decoration: InputDecoration(border: InputBorder.none, hintText: 'Répondre…', hintStyle: texte(14, c: kG))))),
                  ),
                ),
                const SizedBox(width: 8),
                envoi
                    ? const SizedBox(width: 60, height: 46, child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: kN, strokeWidth: 2.5)))
                    : GestureDetector(onTap: _envoyer, child: Container(height: 46, padding: const EdgeInsets.symmetric(horizontal: 14), alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)), child: Text('Envoyer', style: texte(14, w: FontWeight.w800)))),
              ]),
            ),
          ),
        ]),
      );
}
