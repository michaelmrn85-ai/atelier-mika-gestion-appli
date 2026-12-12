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
                          Text('${m['texte'] ?? ''}', style: texte(13.5, c: m['de'] == 'atelier' ? Colors.white : kN).copyWith(height: 1.4)),
                          if (m['fichier'] is Map)
                            Container(
                              margin: const EdgeInsets.only(top: 5),
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                              decoration: BoxDecoration(color: const Color(0xFFF1FAEA), borderRadius: BorderRadius.circular(9)),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.attach_file, size: 16, color: kN), const SizedBox(width: 6), Flexible(child: Text('${(m['fichier'] as Map)['nom'] ?? 'Fichier'}', style: texte(12, c: kN, w: FontWeight.w600), overflow: TextOverflow.ellipsis))]),
                            ),
                        ]),
                      ),
                    ),
                ..._etatClient(),
              ]),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(children: [
                GestureDetector(
                  onTap: () => message(context, 'L’envoi de fichiers dans le chat arrive avec une prochaine mise à jour.'),
                  child: Container(width: 46, height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: const Icon(Icons.attach_file, color: kN, size: 20)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5)),
                    child: ChampIA(controller: rep, champ: 'Réponse au client', ecran: 'Messages', child: Padding(padding: const EdgeInsets.only(right: 30), child: TextField(controller: rep, minLines: 1, maxLines: 4, style: texte(14), decoration: InputDecoration(border: InputBorder.none, hintText: 'Votre réponse…', hintStyle: texte(14, c: kG))))),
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
