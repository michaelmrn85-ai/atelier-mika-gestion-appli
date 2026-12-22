import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'trafic_direct.dart';
import 'theme.dart';
import 'journal_envois.dart';
import 'api.dart';
import 'chat.dart';
import 'data.dart';
import 'viewer.dart';
import 'alerte.dart';
import 'assistant_texte.dart';
import 'rendez_vous.dart';
import 'prise_commande.dart';

// ------------------------------------------------------------------ outils communs

int _occupes = 0;

/// Rond qui tourne pendant une action (suppression, archivage…) ; un seul rond même si plusieurs actions s'enchaînent.
Future<T> _avecRond<T>(Future<T> Function() f) async {
  if (_occupes++ == 0) {
    final ctx = cleNav.currentContext;
    if (ctx != null) {
      showDialog(
        context: ctx,
        barrierDismissible: false,
        barrierColor: Colors.black45,
        useRootNavigator: true,
        builder: (_) => PopScope(canPop: false, child: Center(child: Container(width: 76, height: 76, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kT, width: 1.5)), child: const Padding(padding: EdgeInsets.all(22), child: CircularProgressIndicator(color: kN, strokeWidth: 4))))),
      );
    }
  }
  try {
    return await f();
  } finally {
    if (--_occupes == 0) {
      final ctx = cleNav.currentContext;
      if (ctx != null) Navigator.of(ctx, rootNavigator: true).pop();
    }
  }
}

String _t(dynamic v) => v == null ? '' : '$v';
num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
List _l(dynamic v) => v is List ? v : const [];
Map _m(dynamic v) => v is Map ? v : const {};

String _jour(dynamic iso) {
  final d = DateTime.tryParse(_t(iso))?.toLocal();
  if (d == null) return '';
  final n = DateTime.now();
  final h = '${d.hour}h${d.minute.toString().padLeft(2, '0')}';
  if (d.year == n.year && d.month == n.month && d.day == n.day) return h;
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

String _nomDe(dynamic a) {
  final s = _t(a).replaceAll(RegExp(r'<[^>]*>'), '').replaceAll('"', '').trim();
  return s.isEmpty ? _t(a).replaceAll(RegExp(r'[<>]'), '') : s;
}

String _sansHtml(String h) => h
    .replaceAll(RegExp(r'<style[\s\S]*?</style>|<head[\s\S]*?</head>', caseSensitive: false), '')
    .replaceAll(RegExp(r'<br\s*/?>|</p>|</div>|</tr>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]*>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&#39;', "'")
    .replaceAll('&quot;', '"')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

Widget _chip(String t, bool on, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(color: on ? kN : Colors.white, border: on ? null : Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: texte(13.5, c: on ? kV : kN, w: FontWeight.w700)),
        ),
      ),
    );

Widget _carte({required Widget gauche, String? badge, Color? badgeFond, Color? badgeTexte, VoidCallback? onTap, bool fort = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border.all(color: fort ? kV : kT, width: fort ? 2 : 1.5), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Expanded(child: gauche),
            if (badge != null) ...[const SizedBox(width: 8), Pastille(badge, fond: badgeFond ?? kD, texteC: badgeTexte ?? const Color(0xFF2D5A0C))],
            if (onTap != null) const Icon(Icons.chevron_right, color: kG),
          ]),
        ),
      ),
    );

Widget _titreLigne(String a, String b, {bool gras = false}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(a, style: texte(15, w: gras ? FontWeight.w800 : FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
      if (b.isNotEmpty) Text(b, style: texte(12.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
    ]);

Widget _vide(String t) => Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(t, textAlign: TextAlign.center, style: texte(14, c: kG))));

Widget _erreur(String? e) => e == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(e, style: texte(13, c: const Color(0xFFB91C1C))));

Widget _champ(TextEditingController c, String l, {int lignes = 1, TextInputType? type}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _ia(l, c, type: type, f: TextField(
        controller: c,
        minLines: lignes,
        maxLines: lignes == 1 ? 1 : 12,
        keyboardType: type,
        decoration: InputDecoration(labelText: l, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
      )),
    );

Widget _ia(String l, TextEditingController c, {required Widget f, TextInputType? type}) => champTexteLibre(l, type: type) ? ChampIA(controller: c, champ: l, child: f) : f;

// ------------------------------------------------------------------ MAIL

const _dossiers = [('inbox', 'Reçus'), ('sent', 'Envoyés'), ('archive', 'Archive'), ('junk', 'Spam'), ('trash', 'Corbeille')];
String _nomDossier(String b) => _dossiers.firstWhere((d) => d.$1 == b, orElse: () => (b, b)).$2;

Future<bool> _actionMail(String box, List uids, String action, {String? vers, bool? lu}) async {
  final r = await Api.post('/caisse/api/inbox/action', {'box': box, 'uids': uids, 'action': action, if (vers != null) 'to': vers, if (lu != null) 'value': lu});
  return r.ok;
}

Widget _fondGlisse(bool gauche) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 22),
      alignment: gauche ? Alignment.centerLeft : Alignment.centerRight,
      decoration: BoxDecoration(color: gauche ? kV : const Color(0xFFDC2626), borderRadius: BorderRadius.circular(16)),
      child: Icon(gauche ? Icons.archive_outlined : Icons.delete_outline, color: gauche ? kN : Colors.white, size: 26),
    );

class MailEcran extends StatefulWidget {
  const MailEcran({super.key});
  @override
  State<MailEcran> createState() => _MailState();
}

class _MailState extends State<MailEcran> {
  String box = 'inbox';
  String filtre = 'tous';
  String q = '';
  dynamic sel;
  List messages = [];
  Map<String, String> clients = {};
  int nonLus = 0;
  bool charge = false;
  String? err;

  static const _boites = [('inbox', 'Reçus'), ('sent', 'Envoyés'), ('junk', 'Spam'), ('trash', 'Corbeille')];
  bool chercher = false;
  static const _filtres = [('tous', 'Tous'), ('non', 'Non lus'), ('clients', 'Clients'), ('commandes', 'Commandes')];
  static const _bordC = Color(0xFFDFE4DB);

  @override
  void initState() {
    super.initState();
    _charger();
    _chargerClients();
  }

  Future<void> _chargerClients() async {
    final r = await Api.get('/api/clients-v2/admin');
    if (!mounted || !r.ok || r.json is! Map) return;
    final m = <String, String>{};
    for (final c in _l(r.json['clients'])) {
      final e = _t(_m(c)['email']).toLowerCase().trim();
      if (e.isNotEmpty) m[e] = _t(_m(c)['numero']);
    }
    setState(() => clients = m);
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/inbox/list?box=$box&page=1');
    final s = await Api.get('/caisse/api/inbox/status');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r.ok && r.json is Map) {
        messages = _l(r.json['messages']);
        err = null;
      } else {
        err = r.erreur;
      }
      if (s.ok && s.json is Map) nonLus = _n(s.json['unseen']).toInt();
    });
  }

  String _adresse(dynamic a) {
    final t = _t(a);
    final m = RegExp(r'<([^>]+)>').firstMatch(t);
    return (m != null ? m.group(1)! : t).toLowerCase().trim();
  }

  String _ini(String nom) {
    final mots = nom.split(RegExp(r'[\s@.]+')).where((x) => x.isNotEmpty).toList();
    if (mots.isEmpty) return '?';
    if (mots.length == 1) return mots[0].substring(0, mots[0].length > 1 ? 2 : 1).toUpperCase();
    return '${mots[0][0]}${mots[1][0]}'.toUpperCase();
  }

  String? _refCommande(String sujet) => RegExp(r'(CMDWEB\d+|BC WEB-\S+|BC-\S+)', caseSensitive: false).firstMatch(sujet)?.group(1);

  List _visibles() {
    final m = q.trim().toLowerCase();
    return messages.where((x) {
      final d = _m(x);
      final qui = _t(box == 'sent' ? d['to'] : d['from']);
      if (m.isNotEmpty && !('$qui ${_t(d['subject'])}'.toLowerCase().contains(m))) return false;
      switch (filtre) {
        case 'non':
          return d['seen'] == false;
        case 'clients':
          return clients.containsKey(_adresse(qui));
        case 'commandes':
          return _refCommande(_t(d['subject'])) != null || RegExp(r'commande', caseSensitive: false).hasMatch(_t(d['subject']));
      }
      return true;
    }).toList();
  }

  Widget _puce(String t, {Color fond = const Color(0xFFEEF1EA), Color texteC = kG, Color? bord}) => Container(
        constraints: const BoxConstraints(minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(99), border: bord == null ? null : Border.all(color: bord)),
        child: Text(t, style: texte(11.5, c: texteC, w: FontWeight.w700)),
      );

  Widget _rangee(dynamic x, bool derniere, {bool choisi = false}) {
    final d = _m(x);
    final nonLu = d['seen'] == false && box == 'inbox';
    final qui = _nomDe(box == 'sent' ? d['to'] : d['from']);
    final cli = clients[_adresse(box == 'sent' ? d['to'] : d['from'])];
    final ref = _refCommande(_t(d['subject']));
    return Dismissible(
      key: ValueKey('$box-${d['uid']}'),
      direction: box == 'archive' ? DismissDirection.endToStart : DismissDirection.horizontal,
      background: _fondGlisse(true),
      secondaryBackground: _fondGlisse(false),
      confirmDismiss: (dir) async {
        if (box == 'trash' && dir == DismissDirection.endToStart) {
          return await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(title: const Text('Supprimer définitivement ?'), content: const Text('Ce mail sera effacé pour de bon.'), actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
                      ])) ??
              false;
        }
        return true;
      },
      onDismissed: (dir) async {
        final uid = d['uid'];
        setState(() => messages = messages.where((y) => _m(y)['uid'] != uid).toList());
        final ok = await _avecRond(() => _actionMail(box, [uid], dir == DismissDirection.startToEnd ? 'move' : 'delete', vers: dir == DismissDirection.startToEnd ? 'archive' : null));
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Action impossible, réessayez.')));
          _charger();
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (MediaQuery.of(context).size.width >= 700) {
            setState(() => sel = d['uid']);
            return;
          }
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => MailLire(box: box, uid: d['uid']))).then((_) => _charger());
        },
        child: Container(
          color: choisi ? kD : Colors.white,
          padding: EdgeInsets.symmetric(horizontal: choisi ? 8 : 4, vertical: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFF1F3EF), borderRadius: BorderRadius.circular(10)),
              child: Text(_ini(qui), style: titre(12)),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (nonLu) Container(width: 8, height: 8, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2))),
                Expanded(child: Text(box == 'sent' ? 'À $qui' : qui, style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
              Text(_t(d['subject']), style: texte(12.5, c: nonLu ? kN : const Color(0xFF4A4F4A), w: nonLu ? FontWeight.w700 : FontWeight.w400), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (_t(d['preview'] ?? d['snippet']).isNotEmpty) Text(_t(d['preview'] ?? d['snippet']), style: texte(12.5, c: const Color(0xFF4A4F4A)), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (cli != null || ref != null) ...[
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  if (cli != null && cli.isNotEmpty) pill27(cli, 'v'),
                  if (ref != null) pill27('Commande $ref'),
                ]),
              ],
            ])),
            const SizedBox(width: 8),
            Text(_jour(d['date']), style: texte(11.5, c: kG, w: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }

  /// Version tablette (maquette T01) : dossiers · liste · lecture
  Widget _tablette(List L) {
    void ouvrir(String b, String f) {
      setState(() {
        box = b;
        filtre = f;
        sel = null;
        charge = false;
        messages = [];
        err = null;
      });
      _charger();
    }

    final seg = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _bordC, width: 1.5), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        for (final o in [['inbox', nonLus > 0 ? 'Reçus $nonLus' : 'Reçus'], ['sent', 'Envoyés'], ['archive', 'Classés']])
          Expanded(
            child: GestureDetector(
              onTap: () => ouvrir(o[0], 'tous'),
              child: Container(
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: box == o[0] ? kN : Colors.transparent, borderRadius: BorderRadius.circular(9)),
                child: Text(o[1], style: texte(12.5, c: box == o[0] ? Colors.white : kG, w: FontWeight.w700)),
              ),
            ),
          ),
      ]),
    );
    const mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
    const jours = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
    final n0 = DateTime.now();
    return Scaffold(
      backgroundColor: kFond27,
      body: Column(children: [
        EnteteTablette('Mail',
            milieu: Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5), decoration: BoxDecoration(color: kFond27, borderRadius: BorderRadius.circular(99)), child: Text('${jours[n0.weekday - 1]} ${n0.day} ${mois[n0.month - 1]}', style: texte(12, w: FontWeight.w600))),
            droite: Row(children: [
              Container(
                width: 230,
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: kFond27, borderRadius: BorderRadius.circular(11)),
                child: Row(children: [const Icon(Icons.search, size: 18, color: kG), const SizedBox(width: 6), Expanded(child: TextField(onChanged: (v) => setState(() => q = v), style: texte(13), decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: 'Chercher un mail, un client…', hintStyle: texte(12.5, c: kG))))]),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const JournalEnvois())),
                child: Container(height: 38, padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(11)), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.outbox_outlined, size: 17, color: kV), const SizedBox(width: 5), Text('Journal des envois', style: titre(13, c: kV))])),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MailEcrire())).then((_) => _charger()),
                child: Container(height: 38, padding: const EdgeInsets.symmetric(horizontal: 14), alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(11)), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.edit_outlined, size: 17, color: kN), const SizedBox(width: 5), Text('Écrire', style: titre(13.5))])),
              ),
            ])),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                width: 330,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _bordC, width: 1.5)),
                child: Column(children: [
                  seg,
                  const SizedBox(height: 6),
                  Expanded(
                    child: RefreshIndicator(
                      color: kN,
                      onRefresh: _charger,
                      child: ListView(padding: EdgeInsets.zero, children: [
                        _erreur(err),
                        if (!charge) const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(color: kN))),
                        if (charge && L.isEmpty && err == null) _vide(messages.isEmpty ? 'Aucun message.' : 'Aucun message ne correspond.'),
                        for (var i = 0; i < L.length; i++)
                          Container(
                            margin: const EdgeInsets.only(bottom: 2),
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: _m(L[i])['uid'] == sel ? Border.all(color: const Color(0xFF79C043), width: 1.5) : const Border(bottom: BorderSide(color: _bordC))),
                            child: _rangee(L[i], i == L.length - 1, choisi: _m(L[i])['uid'] == sel),
                          ),
                      ]),
                    ),
                  ),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _bordC, width: 1.5)),
                  child: sel == null
                      ? Center(child: Text('Choisis un message dans la liste.', style: texte(13.5, c: kG, w: FontWeight.w600)))
                      : MailLire(
                          key: ValueKey('$box-$sel'),
                          box: box,
                          uid: sel,
                          integre: true,
                          apres: () {
                            setState(() => sel = null);
                            _charger();
                          }),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L = _visibles();
    if (MediaQuery.of(context).size.width >= 700) return _tablette(L);
    final nomBoite = _boites.firstWhere((b) => b.$1 == box, orElse: () => _boites.first).$2;
    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Mail', sous: '$nomBoite${nonLus > 0 ? ' · $nonLus non lu${nonLus > 1 ? 's' : ''}' : ''}', actions: [
        BoutonRond(Icons.outbox_outlined, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const JournalEnvois()))),   // maquette AJ : journal des envois
        BoutonRond(chercher ? Icons.close : Icons.search, () => setState(() {
              chercher = !chercher;
              if (!chercher) q = '';
            })),
      ]),
      body: Stack(fit: StackFit.expand, children: [
        RefreshIndicator(
          color: kN,
          onRefresh: _charger,
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 150), children: [
            if (chercher) ...[
              Container(
                height: 42,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _bordC, width: 1.5)),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  const Icon(Icons.search, color: Color(0xFF8A9284), size: 19),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(autofocus: true, onChanged: (v) => setState(() => q = v), style: texte(13.5), decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: 'Rechercher un mail, un client', hintStyle: texte(13.5, c: const Color(0xFF8A9284), w: FontWeight.w500)))),
                ]),
              ),
              const SizedBox(height: 10),
            ],
            Onglets27([for (final b in _boites) b.$2], _boites.indexWhere((b) => b.$1 == box), (i) {
              final b = _boites[i].$1;
              if (box == b) return;
              setState(() {
                box = b;
                charge = false;
                messages = [];
                err = null;
              });
              _charger();
            }, nombres: [nonLus, 0, 0, 0]),
            const SizedBox(height: 10),
            _erreur(err),
            if (!charge) const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(color: kN))),
            if (charge && L.isEmpty && err == null) _vide(messages.isEmpty ? 'Aucun message.' : 'Aucun message ne correspond.'),
            if (L.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _bordC, width: 1.5)),
                child: Column(children: [
                  for (var i = 0; i < L.length; i++) ...[
                    _rangee(L[i], i == L.length - 1),
                    if (i < L.length - 1) const Divider(height: 1, thickness: 1, color: kT),
                  ],
                ]),
              ),
          ]),
        ),
        Positioned(
          right: 14,
          bottom: 82,
          child: GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MailEcrire())).then((_) => _charger()),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 6))]),
              child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.edit_outlined, size: 19, color: kN), const SizedBox(width: 6), Text('Écrire', style: titre(14))]),
            ),
          ),
        ),
      ]),
    );
  }
}

class MailLire extends StatefulWidget {
  final String box;
  final dynamic uid;
  final bool integre;
  final VoidCallback? apres;
  const MailLire({super.key, required this.box, required this.uid, this.integre = false, this.apres});
  @override
  State<MailLire> createState() => _MailLireState();
}

class _MailLireState extends State<MailLire> {
  Map? m;
  String? err;
  WebViewController? wc;
  bool histo = false;
  Map? client;

  @override
  void initState() {
    super.initState();
    _chercherClient();
    Api.get('/caisse/api/inbox/message?box=${widget.box}&uid=${widget.uid}').then((r) {
      if (!mounted) return;
      setState(() {
        if (r.ok && r.json is Map) {
          m = r.json as Map;
          if (_aHtml) {
            wc = WebViewController()
              ..setJavaScriptMode(JavaScriptMode.unrestricted)
              ..setBackgroundColor(Colors.white)
              ..enableZoom(true)
              ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) { _mesurer(); Future.delayed(const Duration(milliseconds: 1500), _mesurer); }, onNavigationRequest: (q) => q.url.startsWith('about:') || q.url.startsWith('data:') ? NavigationDecision.navigate : NavigationDecision.prevent))
              ..loadHtmlString(_page());
            _imagesLourdes();
          }
        } else {
          err = r.erreur;
        }
      });
    });
  }

  // Photos collées dans le mail trop lourdes pour arriver avec lui (photo de téléphone) : chargées ensuite, réduites par le serveur, puis le mail se recharge
  Future<void> _imagesLourdes() async {
    final h = _t(m?['html']);
    final inl = m?['inline'] is Map ? Map.of(m!['inline'] as Map) : <dynamic, dynamic>{};
    final ids = RegExp(r'cid:([^"\s)>' "'" r']+)', caseSensitive: false).allMatches(h).map((x) => x.group(1)!).toSet().where((id) => '${inl[id] ?? ''}'.isEmpty).toList();
    if (ids.isEmpty) return;
    var trouve = false;
    await Future.wait(ids.map((id) async {
      final b = await Api.octets('/caisse/api/inbox/inline?box=${Uri.encodeComponent(widget.box)}&uid=${widget.uid}&cid=${Uri.encodeComponent(id)}');
      if (b == null || b.isEmpty) return;
      inl[id] = 'data:image/jpeg;base64,${base64Encode(b)}';
      trouve = true;
    }));
    if (!trouve || !mounted || m == null) return;
    m = Map.of(m!)..['inline'] = inl;
    wc?.loadHtmlString(_page());
  }

  // Hauteur du mail : la page entière s'affiche d'un trait (plus de défilement dans le défilement)
  double hauteurMail = 0;
  Future<void> _mesurer() async {
    try {
      final r = await wc?.runJavaScriptReturningResult('(document.documentElement.scrollHeight / window.innerWidth).toString()');
      final ratio = double.tryParse('$r'.replaceAll('"', ''));
      if (ratio == null || !mounted) return;
      final largeur = MediaQuery.of(context).size.width - 32 - 24;
      final h = (ratio * largeur + 24).clamp(200.0, 12000.0);
      if ((h - hauteurMail).abs() > 4) setState(() => hauteurMail = h);
    } catch (_) {}
  }

  // Le mail s'affiche comme sur la Gestion web (mise en page et images), sans script
  bool get _aHtml {
    final h = _t(m?['html']);
    return h.replaceAll(RegExp(r'<style[\s\S]*?</style>|<head[\s\S]*?</head>|<[^>]*>|&nbsp;|\s', caseSensitive: false), '').isNotEmpty || RegExp(r'<img\b', caseSensitive: false).hasMatch(h);
  }

  bool get _aHistorique => RegExp(r'blockquote|gmail_quote|yahoo_quoted', caseSensitive: false).hasMatch(_t(m?['html']));

  String _page() {
    var h = _t(m?['html']);
    final inl = m?['inline'];
    if (inl is Map) {
      h = h.replaceAllMapped(RegExp(r'cid:([^"\s)>' "'" r']+)', caseSensitive: false), (x) => '${inl[x.group(1)] ?? ''}'.isNotEmpty ? '${inl[x.group(1)]}' : x.group(0)!);
    }
    final css = 'body{font:15px/1.5 Arial,Helvetica,sans-serif;color:#1c2119;margin:12px;word-wrap:break-word}img{max-width:100%;height:auto}' + (histo ? '' : 'blockquote,.gmail_quote,.yahoo_quoted{display:none!important}');
    // Mail en tableaux (la plupart des mails de marques) : écran de 620 px, réduit pour tenir en largeur, comme dans une messagerie ; sinon largeur du téléphone
    final enTableaux = RegExp(r'<table', caseSensitive: false).hasMatch(h);
    final vue = enTableaux ? 'width=620, minimum-scale=0.2, maximum-scale=6, user-scalable=yes' : 'width=device-width, initial-scale=1, minimum-scale=0.2, maximum-scale=6, user-scalable=yes';
    return '<!doctype html><html><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="script-src \'none\'"><meta name="viewport" content="$vue"><style>$css</style></head><body>$h</body></html>';
  }

  // Texte seul : on cache les anciens messages cités (lignes « > » et « Le … a écrit : »)
  String get _texte {
    final t = _t(m?['text']).trim();
    final brut = t.isNotEmpty ? t : _sansHtml(_t(m?['html']));
    if (histo) return brut;
    final l = <String>[];
    for (final x in brut.split('\n')) {
      if (RegExp(r'^\s*(Le .{5,120} a écrit\s*:|On .{5,120} wrote\s*:)\s*$').hasMatch(x) || x.trimLeft().startsWith('>')) {
        if (x.trimLeft().startsWith('>')) continue;
        break;
      }
      l.add(x);
    }
    final r = l.join('\n').trim();
    return r.isEmpty ? brut : r;
  }

  Widget _icone(IconData i, String t, VoidCallback f, {Color c = kN}) => GestureDetector(
        onTap: f,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(width: 76, child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 25, color: c), const SizedBox(height: 2), Text(t, style: texte(11.5, c: c == kN ? kG : c))])),
      );

  void _sortir() {
    if (widget.integre) {
      widget.apres?.call();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _faire(String action, {String? vers, bool? lu}) async {
    if (action == 'delete' && widget.box == 'trash') {
      final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(title: const Text('Supprimer définitivement ?'), content: const Text('Ce mail sera effacé pour de bon.'), actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
              ]));
      if (ok != true) return;
    }
    final ok = await _avecRond(() => _actionMail(widget.box, [widget.uid], action, vers: vers, lu: lu));
    if (!mounted) return;
    if (ok) {
      _sortir();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Action impossible, réessayez.')));
    }
  }

  Future<void> _deplacer() async {
    final v = await showModalBottomSheet<String>(
        context: context,
        builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final d in _dossiers.where((d) => d.$1 != widget.box && d.$1 != 'sent')) ListTile(title: Text(d.$2, style: texte(15, w: FontWeight.w700)), onTap: () => Navigator.pop(c, d.$1)),
            ])));
    if (v != null) _faire('move', vers: v);
  }

  void _repondre() {
    final adr = _t(m!['fromAddr']).isNotEmpty ? _t(m!['fromAddr']) : _nomDe(m!['from']);
    final sujet = _t(m!['subject']);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => MailEcrire(a: adr, sujet: sujet.toLowerCase().startsWith('re:') ? sujet : 'Re: $sujet', reponseA: _t(m!['messageId']))));
  }

  void _transferer() {
    final sujet = _t(m!['subject']);
    final corps = '\n\n---------- Message transféré ----------\nDe : ${_nomDe(m!['from'])}\nDate : ${_jour(m!['date'])}\nObjet : $sujet\n\n$_texte';
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => MailEcrire(sujet: RegExp(r'^(tr|fwd?)\s*:', caseSensitive: false).hasMatch(sujet) ? sujet : 'Tr: $sujet', corps: corps)));
  }

  Future<void> _chercherClient() async {
    final r = await Api.get('/api/clients-v2/admin');
    if (!mounted || !r.ok || r.json is! Map) return;
    // on attend que le message soit chargé pour connaître l'adresse de l'expéditeur
    for (var i = 0; i < 40 && m == null && mounted; i++) {
      await Future.delayed(const Duration(milliseconds: 250));
    }
    if (!mounted || m == null) return;
    final t = _t(m!['fromAddr']).isNotEmpty ? _t(m!['fromAddr']) : _t(m!['from']);
    final bm = RegExp(r'<([^>]+)>').firstMatch(t);
    final adr = (bm != null ? bm.group(1)! : t).toLowerCase().trim();
    for (final c in _l(r.json['clients'])) {
      if (_t(_m(c)['email']).toLowerCase().trim() == adr && adr.isNotEmpty) {
        setState(() => client = _m(c));
        return;
      }
    }
  }

  String _ini(String nom) {
    final mots = nom.split(RegExp(r'[\s@.]+')).where((x) => x.isNotEmpty).toList();
    if (mots.isEmpty) return '?';
    if (mots.length == 1) return mots[0].substring(0, mots[0].length > 1 ? 2 : 1).toUpperCase();
    return '${mots[0][0]}${mots[1][0]}'.toUpperCase();
  }

  String _taille(num o) => o >= 1048576 ? '${(o / 1048576).toStringAsFixed(1).replaceAll('.', ',')} Mo' : '${(o / 1024).round()} Ko';

  Widget _bouton(String t, VoidCallback f, {bool plein = false, double h = 44, double taille = 13.5, EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 12)}) => GestureDetector(
        onTap: f,
        child: Container(
          height: h,
          padding: pad,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: plein ? kV : Colors.white, borderRadius: BorderRadius.circular(12), border: plein ? null : Border.all(color: kN, width: 1.5)),
          child: Text(t, style: titre(taille), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );

  void _reponseType(String texteRep) {
    final adr = _t(m!['fromAddr']).isNotEmpty ? _t(m!['fromAddr']) : _nomDe(m!['from']);
    final sujet = _t(m!['subject']);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => MailEcrire(a: adr, sujet: sujet.toLowerCase().startsWith('re:') ? sujet : 'Re: $sujet', reponseA: _t(m!['messageId']), corps: texteRep)));
  }

  Future<void> _appeler(String tel) async {
    final n = tel.replaceAll(RegExp(r'[^0-9+]'), '');
    if (n.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: n));
  }

  @override
  Widget build(BuildContext context) {
    final avecHtml = wc != null;
    const bord = Color(0xFFDFE4DB);
    final qui = _nomDe(m?['from']);
    final pjs = [for (final a in (m?['attachments'] is List ? m!['attachments'] as List : const [])) if (a is Map) a];
    Widget carteBlanche(Widget c) => Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: bord, width: 1.5)), child: c);
    final historique = (avecHtml ? _aHistorique : _texte != (_t(m?['text']).trim().isNotEmpty ? _t(m?['text']).trim() : _sansHtml(_t(m?['html']))) || histo)
        ? TextButton(
            onPressed: () {
              setState(() => histo = !histo);
              wc?.loadHtmlString(_page());
            },
            child: Text(histo ? 'Masquer les anciens messages' : 'Voir les anciens messages', style: texte(13.5, w: FontWeight.w700)))
        : const SizedBox.shrink();
    final menuPlus = PopupMenuButton<String>(
        onSelected: (v) {
          if (v == 'spam') _faire('move', vers: 'junk');
          if (v == 'nonlu') _faire('seen', lu: false);
          if (v == 'deplacer') _deplacer();
          if (v == 'corbeille') _faire('delete');
        },
        itemBuilder: (_) => [
              if (widget.box != 'junk') PopupMenuItem(value: 'spam', child: Text('Signaler comme spam', style: texte(14.5))),
              PopupMenuItem(value: 'nonlu', child: Text('Marquer comme non lu', style: texte(14.5))),
              PopupMenuItem(value: 'deplacer', child: Text('Déplacer vers…', style: texte(14.5))),
              PopupMenuItem(value: 'corbeille', child: Text(widget.box == 'trash' ? 'Supprimer' : 'Mettre à la corbeille', style: texte(14.5, c: const Color(0xFFB3261E)))),
            ],
        child: Container(height: 34, padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text('Plus', style: titre(12.5))));
    final contenu = m == null
        ? <Widget>[Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: err != null ? _vide(err!) : const CircularProgressIndicator(color: kN)))]
        : <Widget>[
            Text(_t(m?['subject']), style: titre(22)),
            const SizedBox(height: 12),
            Row(children: [
              Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFF1FAEA), shape: BoxShape.circle, border: Border.all(color: kN, width: 1.5)),
                  child: Text(_ini(qui), style: titre(16))),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(qui, style: texte(14, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('à Atelier Mika · ${_jour(m?['date'])}', style: texte(12, c: kG)),
              ])),
            ]),
            if (client != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: const Color(0xFFF1FAEA), borderRadius: BorderRadius.circular(16), border: Border.all(color: kN, width: 1.5)),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('CLIENT RECONNU', style: texte(10.5, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.2)),
                      Text('${_t(client!['numero'])} · ${_t(client!['prenom']).isEmpty ? '' : '${_t(client!['prenom'])} '}${_t(client!['nom'])}', style: texte(14, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ])),
                    GestureDetector(
                      onTap: () {
                        _sortir();
                        Alertes.onglet.value = 4;
                      },
                      child: Container(
                          constraints: const BoxConstraints(minHeight: 22),
                          padding: const EdgeInsets.symmetric(horizontal: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(99)),
                          child: Text('Fiche ›', style: texte(11.5, c: Colors.white, w: FontWeight.w700))),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                        child: _bouton('Faire un devis', () {
                          _sortir();
                          Alertes.onglet.value = 1;
                        }, plein: true, h: 38, taille: 12.5, pad: const EdgeInsets.symmetric(horizontal: 8))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _bouton('Commandes', () {
                          _sortir();
                          Alertes.onglet.value = 3;
                        }, h: 38, taille: 12.5, pad: const EdgeInsets.symmetric(horizontal: 8))),
                    if (_t(client!['telephone']).isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _bouton('Appeler', () => _appeler(_t(client!['telephone'])), h: 38, taille: 12.5, pad: const EdgeInsets.symmetric(horizontal: 10)),
                    ],
                  ]),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            carteBlanche(avecHtml ? SizedBox(height: hauteurMail > 0 ? hauteurMail : 420, child: WebViewWidget(controller: wc!)) : SelectableText(_texte, style: texte(14, w: FontWeight.w400).copyWith(height: 1.55))),
            historique,
            if (pjs.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('PIÈCES JOINTES', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
              const SizedBox(height: 8),
              for (final a in pjs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: bord, width: 1.5)),
                    child: Row(children: [
                      Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: const Color(0xFFF1FAEA), borderRadius: BorderRadius.circular(10), border: Border.all(color: kN, width: 1.5)),
                          child: const Icon(Icons.description_outlined, size: 20, color: kN)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${a['name'] ?? 'fichier'}', style: texte(13.5, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text('${_t(a['type']).split('/').last.toUpperCase()} · ${_taille(a['size'] is num ? a['size'] as num : 0)}', style: texte(12, c: kG)),
                      ])),
                      _bouton('Ouvrir', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Visionneuse(chemin: '/caisse/api/inbox/attachment?box=${widget.box}&uid=${widget.uid}&i=${a['i']}', nom: '${a['name'] ?? 'fichier'}', type: '${a['type'] ?? ''}'))), h: 34, taille: 12.5),
                    ]),
                  ),
                ),
            ],
          ];
    return Scaffold(
      backgroundColor: widget.integre ? Colors.white : kFond,
      appBar: widget.integre ? null : const BarreHaut('Mail'),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(14), children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              if (!widget.integre) _bouton('← Boîte', () => Navigator.of(context).pop(), h: 34, taille: 12.5) else const SizedBox.shrink(),
              Row(children: [
                if (widget.box != 'archive') ...[_bouton('Archiver', () => _faire('move', vers: 'archive'), h: 34, taille: 12.5), const SizedBox(width: 8)],
                menuPlus,
              ]),
            ]),
            const SizedBox(height: 12),
            ...contenu,
          ]),
        ),
        if (m != null)
          Container(
            padding: EdgeInsets.fromLTRB(14, 8, 14, 10 + MediaQuery.of(context).padding.bottom),
            color: kFond,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final r in const [
                    ('Devis envoyé', 'Bonjour,\n\nVotre devis vous a été envoyé par e-mail. N’hésitez pas à me dire s’il vous convient.\n\nCordialement,\nMichaël Moreno\nAtelier Mika · 02 59 15 42 75'),
                    ('Fichier à corriger', 'Bonjour,\n\nIl y a un point à corriger dans votre fichier avant l’impression. Pouvez-vous m’envoyer une version corrigée ?\n\nCordialement,\nMichaël Moreno\nAtelier Mika · 02 59 15 42 75'),
                    ('Commande prête', 'Bonjour,\n\nVotre commande est prête. Vous pouvez venir la récupérer à l’atelier.\n\nCordialement,\nMichaël Moreno\nAtelier Mika · 02 59 15 42 75'),
                  ])
                    Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: GestureDetector(
                          onTap: () => _reponseType(r.$2),
                          child: Container(
                              height: 34,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 1.5)),
                              child: Text(r.$1, style: texte(12.5, w: FontWeight.w700))),
                        )),
                ]),
              ),
              const SizedBox(height: 10),
              Row(children: [
                if (widget.box != 'sent') Expanded(flex: 2, child: _bouton('Répondre', _repondre, plein: true, h: 50, taille: 15)),
                if (widget.box != 'sent') const SizedBox(width: 10),
                Expanded(child: _bouton('Transférer', _transferer, h: 50, taille: 15)),
                if (widget.box != 'sent') ...[
                  const SizedBox(width: 10),
                  Expanded(child: _bouton('Créer la commande', () {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    Alertes.onglet.value = 15;
                  }, h: 50, taille: 15)),
                ],
              ]),
            ]),
          ),
      ]),
    );
  }
}

class MailEcrire extends StatefulWidget {
  final String a, sujet, reponseA, corps;
  const MailEcrire({super.key, this.a = '', this.sujet = '', this.reponseA = '', this.corps = ''});
  @override
  State<MailEcrire> createState() => _MailEcrireState();
}

class _MailEcrireState extends State<MailEcrire> {
  late final to = TextEditingController(text: widget.a), sujet = TextEditingController(text: widget.sujet), texte_ = TextEditingController(text: widget.corps);
  bool envoi = false, aide = false;
  String? err;
  final List<Map<String, dynamic>> pj = [];
  List<Map> sigs = [];
  String sigId = '';

  @override
  void initState() {
    super.initState();
    _chargerSigs();
  }

  /// Signatures de la Gestion (Paramétrage) : celle par défaut est préchoisie, « Aucune signature » possible
  Future<void> _chargerSigs() async {
    final r = await Api.get('/caisse/api/signatures');
    if (!mounted || !r.ok || r.json is! Map) return;
    final l = ((r.json as Map)['signatures'] is List) ? ((r.json as Map)['signatures'] as List).whereType<Map>().toList() : <Map>[];
    setState(() {
      sigs = l;
      final d = l.where((x) => x['defaut'] == true).toList();
      sigId = d.isNotEmpty ? '${d.first['id']}' : (l.isNotEmpty ? '${l.first['id']}' : '');
    });
  }

  Future<void> _joindre() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, withData: false);
    if (r == null) return;
    var total = pj.fold<int>(0, (t, x) => t + (x['taille'] as int));
    for (final f in r.files) {
      if (f.path == null) continue;
      final o = await File(f.path!).readAsBytes();
      total += o.length;
      if (total > 20 * 1024 * 1024) {
        setState(() => err = 'Pièces jointes trop volumineuses (20 Mo maximum au total).');
        return;
      }
      final n = f.name.toLowerCase();
      final type = n.endsWith('.pdf') ? 'application/pdf' : n.endsWith('.png') ? 'image/png' : (n.endsWith('.jpg') || n.endsWith('.jpeg')) ? 'image/jpeg' : 'application/octet-stream';
      pj.add({'name': f.name, 'type': type, 'base64': base64Encode(o), 'taille': o.length});
    }
    setState(() => err = null);
  }

  Future<void> _assistant(String mode, {String tone = 'clair', String lang = 'en'}) async {
    if (texte_.text.trim().isEmpty) return setState(() => err = 'Écrivez d’abord quelques mots dans le message.');
    setState(() {
      aide = true;
      err = null;
    });
    final r = await Api.post('/caisse/api/mail/assist', {'text': texte_.text, 'subject': sujet.text, 'mode': mode, 'tone': tone, 'lang': lang});
    if (!mounted) return;
    setState(() {
      aide = false;
      if (r.ok && r.json is Map && '${r.json['text'] ?? ''}'.isNotEmpty) {
        texte_.text = '${r.json['text']}';
      } else {
        err = r.erreur;
      }
    });
  }

  Future<void> _choisir(String titre, Map<String, String> options, void Function(String) fait) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (d) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(14), child: Text(titre, style: texte(15, w: FontWeight.w700))),
          for (final e in options.entries) ListTile(title: Text(e.value), onTap: () => Navigator.pop(d, e.key)),
        ]),
      ),
    );
    if (v != null) fait(v);
  }

  Widget _puce(String l, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ActionChip(label: Text(l), onPressed: aide || envoi ? null : f),
      );

  Future<void> _envoyer() async {
    final adr = to.text.trim();
    if (!RegExp(r'^[^\s@<>,;]+@[^\s@<>,;]+\.[^\s@<>,;]{2,}$').hasMatch(adr)) return setState(() => err = 'Adresse e-mail du destinataire invalide.');
    if (sujet.text.trim().isEmpty) return setState(() => err = 'Objet manquant.');
    if (texte_.text.trim().isEmpty) return setState(() => err = 'Le message est vide.');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Envoyer ce message ?'),
        content: Text('À $adr'),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Envoyer'))],
      ),
    );
    if (ok != true) return;
    setState(() {
      envoi = true;
      err = null;
    });
    final r = await Api.post('/caisse/api/mail/send', {
      'to': adr,
      'subject': sujet.text.trim(),
      'heading': widget.reponseA.isNotEmpty || widget.a.isNotEmpty ? 'Réponse' : 'Nouveau message',
      'paragraphs': texte_.text.trim().split(RegExp(r'\n{2,}')).map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
      'plain': true,
      'signatureId': sigId,
      if (widget.reponseA.isNotEmpty) 'inReplyTo': widget.reponseA,
      'attachments': [for (final x in pj) {'name': x['name'], 'type': x['type'], 'base64': x['base64']}],
    });
    if (!mounted) return;
    if (r.ok) {
      message(context, 'Message envoyé à $adr.');
      Navigator.of(context).pop();
    } else {
      setState(() {
        envoi = false;
        err = r.erreur;
      });
    }
  }

  Widget _ligneChamp(String lib, TextEditingController c, {TextInputType? type, bool derniere = false}) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(border: derniere ? null : const Border(bottom: BorderSide(color: Color(0xFFDFE4DB)))),
        child: Row(children: [
          SizedBox(width: 52, child: Text(lib, style: texte(14, c: kG))),
          Expanded(
              child: _ia(lib, c, type: type, f: TextField(
            controller: c,
            keyboardType: type,
            style: texte(14),
            decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 12)),
          ))),
        ]),
      );

  Widget _btn(String t, VoidCallback? f, {bool plein = false, double h = 50, double taille = 15, int flex = 1}) => Expanded(
        flex: flex,
        child: GestureDetector(
          onTap: f,
          child: Container(
            height: h,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: plein ? (f == null ? const Color(0xFFC9D2C4) : kV) : Colors.white, borderRadius: BorderRadius.circular(14), border: plein ? null : Border.all(color: kN, width: 1.5)),
            child: Text(t, style: titre(taille)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const bord = Color(0xFFDFE4DB);
    return Scaffold(
      backgroundColor: kFond,
      appBar: const BarreHaut('Nouveau mail'),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(14), children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: bord, width: 1.5)),
              child: Column(children: [
                _ligneChamp('À', to, type: TextInputType.emailAddress),
                _ligneChamp('Objet', sujet, derniere: true),
              ]),
            ),
            const SizedBox(height: 12),
            Container(
              constraints: const BoxConstraints(minHeight: 170),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: bord, width: 1.5)),
              child: ChampIA(
                controller: texte_,
                champ: 'Message du mail',
                ecran: 'Mail',
                child: TextField(
                  controller: texte_,
                  minLines: 7,
                  maxLines: 20,
                  style: texte(14).copyWith(height: 1.55),
                  decoration: const InputDecoration(border: InputBorder.none, hintText: 'Votre message'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              GestureDetector(
                onTap: aide || envoi ? null : () => _choisir('Assistant', {'rephrase': 'Reformuler', 'draft': 'Rédiger', 'translate': 'Traduire'}, (v) {
                      if (v == 'rephrase') {
                        _choisir('Reformuler', {'clair': 'Plus clair', 'formel': 'Plus formel', 'chaleureux': 'Plus chaleureux', 'court': 'Plus court'}, (t) => _assistant('rephrase', tone: t));
                      } else if (v == 'translate') {
                        _choisir('Traduire en', {'en': 'Anglais', 'es': 'Espagnol', 'de': 'Allemand', 'it': 'Italien', 'pt': 'Portugais', 'nl': 'Néerlandais', 'fr': 'Français'}, (l) => _assistant('translate', lang: l));
                      } else {
                        _assistant('draft');
                      }
                    }),
                child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: bord, width: 1.5)),
                    child: Text('Assistant', style: titre(12.5))),
              ),
              const Spacer(),
              GestureDetector(
                onTap: aide || envoi ? null : () => _assistant('correct'),
                child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)),
                    child: Text('Corriger', style: titre(12.5))),
              ),
            ]),
            if (aide) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: kN)),
            if (sigs.isNotEmpty) ...[
              const SizedBox(height: 14),
              GestureDetector(
                onTap: envoi ? null : () => _choisir('Signature', {for (final x in sigs) '${x['id']}': '${x['nom']}', 'aucune': 'Aucune signature'}, (v) => setState(() => sigId = v)),
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 1.5)),
                  child: Row(children: [
                    Text('Signature', style: texte(14, c: kG)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(sigId == 'aucune' ? 'Aucune signature' : '${sigs.firstWhere((x) => '${x['id']}' == sigId, orElse: () => {'nom': '—'})['nom']}', style: texte(14, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    const Icon(Icons.expand_more, color: kN),
                  ]),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text('JOINDRE', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              GestureDetector(
                onTap: envoi ? null : _joindre,
                child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.attach_file, size: 16, color: kN), const SizedBox(width: 6), Text('Un fichier', style: texte(12.5, w: FontWeight.w700))])),
              ),
            ]),
            const SizedBox(height: 10),
            for (var i = 0; i < pj.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)),
                child: Row(children: [
                  const Icon(Icons.description_outlined, size: 18, color: kN),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${pj[i]['name']}', style: texte(13, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Text('${((pj[i]['taille'] as int) / 1048576).toStringAsFixed(1).replaceAll('.', ',')} Mo', style: texte(13, c: kG)),
                  GestureDetector(onTap: () => setState(() => pj.removeAt(i)), child: const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.close, size: 18, color: kG))),
                ]),
              ),
            _erreur(err),
          ]),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(14, 8, 14, 10 + MediaQuery.of(context).padding.bottom),
          color: kFond,
          child: envoi
              ? const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(color: kN)))
              : Row(children: [
                  _btn('Annuler', () => Navigator.of(context).pop()),
                  const SizedBox(width: 10),
                  _btn('Envoyer', _envoyer, plein: true, flex: 2),
                ]),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ DEVIS

class DevisEcran extends StatefulWidget {
  const DevisEcran({super.key});
  @override
  State<DevisEcran> createState() => _DevisState();
}

class _DevisState extends State<DevisEcran> {
  List devis = [];
  bool charge = false, valides = false;
  String? err;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/devis-manuel');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r.ok && r.json is Map) {
        devis = _l(r.json['devis']);
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final att = devis.where((d) => _m(d)['statut'] == 'attente').toList(), val = devis.where((d) => _m(d)['statut'] == 'valide').toList();
    final l = valides ? val : att;
    return Scaffold(
      appBar: const BarreHaut('Devis'),
      body: RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [_chip('En attente ${att.length}', !valides, () => setState(() => valides = false)), _chip('Validés ${val.length}', valides, () => setState(() => valides = true))]),
          const SizedBox(height: 12),
          _erreur(err),
          if (!charge) const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(color: kN))),
          if (charge && l.isEmpty && err == null) _vide(valides ? 'Aucun devis validé pour le moment.' : 'Aucun devis en attente.'),
          for (final d in l)
            _carte(
              gauche: _titreLigne(_t(_m(_m(d)['client'])['nom']).isEmpty ? 'Sans client' : _t(_m(_m(d)['client'])['nom']),
                  '${_t(_m(d)['ref'])} · ${_l(_m(d)['lignes']).length} ligne${_l(_m(d)['lignes']).length > 1 ? 's' : ''} · ${euros(_n(_m(_m(d)['totaux'])['ttc']))} TTC'),
              badge: valides ? 'Validé' : 'En attente',
              badgeFond: valides ? kD : const Color(0xFFFEF3C7),
              badgeTexte: valides ? const Color(0xFF2D5A0C) : const Color(0xFF92400E),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DevisDetail(Map<String, dynamic>.from(_m(d))))).then((_) => _charger()),
            ),
        ]),
      ),
    );
  }
}

class DevisDetail extends StatefulWidget {
  final Map<String, dynamic> d;
  const DevisDetail(this.d, {super.key});
  @override
  State<DevisDetail> createState() => _DevisDetailState();
}

class _DevisDetailState extends State<DevisDetail> {
  bool occupe = false;
  Map<String, dynamic> get d => widget.d;

  Future<void> _valider() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        title: const Text('Valider ce devis ?'),
        content: const Text('Il passe en Production, en « Commande Atelier ».'),
        actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Valider'))],
      ),
    );
    if (ok != true) return;
    setState(() => occupe = true);
    final r = await Api.post('/caisse/api/devis-manuel/${Uri.encodeComponent(_t(d['id']))}/valider', {});
    if (!mounted) return;
    setState(() => occupe = false);
    message(context, r.ok ? 'Devis validé : il est dans Production.' : r.erreur);
    if (r.ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = _m(d['totaux']);
    return Scaffold(
      appBar: BarreHaut('Devis ${_t(d['ref'])}', retour: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(_t(_m(d['client'])['nom']).isEmpty ? 'Sans client' : _t(_m(d['client'])['nom']), style: titre(19)),
        const SizedBox(height: 14),
        for (final l in _l(d['lignes']))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text('${_t(_m(l)['designation'])} × ${_t(_m(l)['qte'])}', style: texte(14))),
              Text(euros(_n(_m(l)['qte']) * _n(_m(l)['ttc'])), style: texte(14, w: FontWeight.w700)),
            ]),
          ),
        const Divider(),
        _tot('Total HT', euros(_n(t['ht']))),
        _tot('Total TTC', euros(_n(t['ttc'])), gras: true),
        const SizedBox(height: 20),
        if (d['statut'] == 'attente') (occupe ? const Center(child: CircularProgressIndicator(color: kN)) : BoutonVert('Valider en Commande Atelier', _valider)),
      ]),
    );
  }

  Widget _tot(String a, String b, {bool gras = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(a, style: texte(14, w: gras ? FontWeight.w800 : FontWeight.w400)), Text(b, style: texte(14, w: gras ? FontWeight.w800 : FontWeight.w400))]),
      );
}

// ------------------------------------------------------------------ MAILING

class MailingEcran extends StatefulWidget {
  const MailingEcran({super.key});
  @override
  State<MailingEcran> createState() => _MailingState();
}

class _MailingState extends State<MailingEcran> {
  List camps = [];
  int auj = 0, plafond = 0;
  bool charge = false;
  String? err;
  String onglet = 'camp', msg = '';

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/mail/auto');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r.ok && r.json is Map) {
        camps = _l(r.json['campagnes']);
        auj = _n(r.json['aujourdHui']).toInt();
        plafond = _n(r.json['plafondJour']).toInt();
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  Future<void> _agir(String id, String action) async {
    final r = await Api.post('/caisse/api/mail/auto/${Uri.encodeComponent(id)}', {'action': action});
    if (!mounted) return;
    if (!r.ok) message(context, r.erreur);
    _charger();
  }

  static const _st = {'actif': 'En cours', 'pause': 'En pause', 'termine': 'Terminé', 'annule': 'Annulé'};

  Widget _ong(String t, String k) {
    final on = onglet == k;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          onglet = k;
          msg = '';
        }),
        child: Container(height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)), child: Text(t, style: texte(13, c: on ? Colors.white : kG, w: on ? FontWeight.w800 : FontWeight.w600))),
      ),
    );
  }

  Widget _boite(List<Widget> l) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: l),
      );

  Widget _bouton(String t, VoidCallback f, {bool plein = false}) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: plein ? kV : Colors.white, borderRadius: BorderRadius.circular(12), border: plein ? null : Border.all(color: kN, width: 1.5)), child: Text(t, style: texte(13, w: FontWeight.w800))),
        ),
      );

  Widget _campagnes() {
    final derniere = camps.isEmpty ? null : Map<String, dynamic>.from(_m(camps.first));
    return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 0), children: [
      _boite([
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Écrire aux testeurs', style: titre(15)),
          Container(constraints: const BoxConstraints(minHeight: 22), padding: const EdgeInsets.symmetric(horizontal: 9), alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('Nouveau', style: texte(11.5, c: kN, w: FontWeight.w700))),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(0, 6, 0, 10), child: Text('Mails individuels ou groupés aux testeurs de l’appli, avec un mail visuel.', style: texte(13, c: kG))),
        Row(children: [
          _bouton('Mail individuel', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MailEcrire()))),
          const SizedBox(width: 8),
          _bouton('Mail groupé', () => setState(() => msg = 'Le mail groupé aux testeurs, avec son mail visuel, se prépare dans la Gestion web pour l’instant.'), plein: true),
        ]),
      ]),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(msg, style: texte(13, w: FontWeight.w700))),
      if (charge && err == null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Aujourd’hui : $auj e-mail${auj > 1 ? 's' : ''} envoyé${auj > 1 ? 's' : ''} sur un plafond de $plafond par jour.', style: texte(12.5, c: kG))),
      _erreur(err),
      if (!charge) const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(color: kN))),
      if (charge && err == null) ...[
        if (derniere == null)
          _boite([Text('Dernière campagne', style: titre(15)), const SizedBox(height: 4), Text('Aucune campagne pour l’instant.', style: texte(13, c: kG))])
        else ...[
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('Dernière campagne', style: titre(15))),
          for (final c in camps) _campagne(Map<String, dynamic>.from(_m(c))),
        ],
      ],
    ]);
  }

  Widget _listes() => ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 0), children: [
        _boite([Text('Listes d’envoi', style: titre(15)), const SizedBox(height: 4), Text('Aucune liste pour l’instant. Les listes se préparent dans la Gestion web.', style: texte(13, c: kG))]),
      ]);

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kFond,
        appBar: BarreHaut('Mailing et notifications', actions: [
          Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.notifications_none, color: kN, size: 24),
            Positioned(right: -1, top: -1, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2)))),
          ]),
        ]),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [_ong('Campagnes', 'camp'), const SizedBox(width: 2), _ong('Listes', 'listes')]),
            ),
          ),
          Expanded(child: RefreshIndicator(color: kN, onRefresh: _charger, child: onglet == 'camp' ? _campagnes() : _listes())),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() {
                    onglet = 'camp';
                    msg = 'Une nouvelle campagne se prépare dans la Gestion web pour l’instant.';
                  }),
                  child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(14)), child: Text('+ Nouvelle campagne', style: titre(15, c: Colors.white))),
                ),
              ),
            ]),
          ),
        ]),
      );

  Widget _campagne(Map<String, dynamic> c) {
    final total = _n(c['total']).toInt(), fait = _n(c['envoyes']).toInt() + _n(c['echecs']).toInt() + _n(c['ignores']).toInt();
    final pct = total > 0 ? fait / total : 0.0, st = _t(c['statut']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_t(c['objet']), style: texte(15, w: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
          Pastille(_st[st] ?? st, fond: st == 'termine' ? kD : const Color(0xFFFEF3C7), texteC: st == 'termine' ? const Color(0xFF2D5A0C) : const Color(0xFF92400E)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: pct.toDouble(), minHeight: 8, color: kV, backgroundColor: kT)),
        const SizedBox(height: 6),
        Text('${_t(c['envoyes'])} envoyés sur $total · ${_t(c['restants'])} restants${_n(c['echecs']) > 0 ? ' · ${_t(c['echecs'])} échec(s)' : ''}', style: texte(12.5, c: kG)),
        if (st == 'actif' || st == 'pause') ...[
          const SizedBox(height: 10),
          Row(children: [
            if (st == 'actif') Expanded(child: BoutonContour('Pause', () => _agir(_t(c['id']), 'pause'))),
            if (st == 'pause') Expanded(child: BoutonVert('Reprendre', () => _agir(_t(c['id']), 'reprendre'))),
          ]),
        ],
      ]),
    );
  }
}

// ------------------------------------------------------------------ CHAT, MESSAGERIE, RDV, AVIS

class ChatRdvEcran extends StatefulWidget {
  final Future<void> Function() recharger;
  const ChatRdvEcran({super.key, required this.recharger});
  @override
  State<ChatRdvEcran> createState() => _ChatRdvState();
}

class _ChatRdvState extends State<ChatRdvEcran> {
  String vue = 'chat';
  List msgs = [], rdvs = [];
  Map avis = {};
  bool charge = false;
  String? err;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final a = await Api.get('/api/messages'), b = await Api.get('/caisse/api/rdv-demandes'), c = await Api.get('/api/avis-site/resultats');
    await widget.recharger();
    if (!mounted) return;
    setState(() {
      charge = true;
      if (a.ok && a.json is List) msgs = a.json as List;
      if (b.ok && b.json is List) rdvs = b.json as List;
      if (c.ok && c.json is Map) avis = c.json as Map;
      err = a.ok ? null : a.erreur;
    });
  }

  Future<void> _rdv(String id, String statut) async {
    final r = await Api.post('/caisse/api/rdv-demandes/${Uri.encodeComponent(id)}', {'statut': statut});
    if (!mounted) return;
    if (!r.ok) message(context, r.erreur);
    _charger();
  }

  Future<void> _statutMsg(String id, String statut) async {
    final r = await Api.post('/api/messages/${Uri.encodeComponent(id)}/statut', {'statut': statut});
    if (!mounted) return;
    if (!r.ok) message(context, r.erreur);
    _charger();
  }

  @override
  Widget build(BuildContext context) {
    final nChat = Donnees.messages('t'), nMsg = msgs.where((m) => _m(m)['statut'] == null || _m(m)['statut'] == 'nouveau').length, nRdv = rdvs.where((r) => _m(r)['statut'] == null || _m(r)['statut'] == 'attente' || _m(r)['statut'] == 'nouveau').length;
    Widget onglet(String t, String k) {
      final on = vue == k;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => vue = k),
          child: Container(height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)), child: Text(t, style: texte(13, c: on ? Colors.white : kG, w: on ? FontWeight.w800 : FontWeight.w600))),
        ),
      );
    }

    Widget lien(String t, String k) => GestureDetector(
          onTap: () => setState(() => vue = k),
          child: Padding(padding: const EdgeInsets.only(right: 16), child: Text(t, style: texte(12.5, c: vue == k ? kN : kG, w: vue == k ? FontWeight.w800 : FontWeight.w600).copyWith(decoration: TextDecoration.underline))),
        );

    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Chat et rendez-vous', sous: '${nChat > 0 ? '$nChat conversation${nChat > 1 ? 's' : ''} à lire' : 'Messagerie'} · ${nRdv > 0 ? '$nRdv RDV à traiter' : 'rendez-vous'}', actions: [
        BoutonRond(Icons.add, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NouveauRendezVous(dateInitiale: DateTime.now()))).then((_) => _charger())),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Onglets27(const ['Chat', 'Rendez-vous'], vue == 'rdv' ? 1 : 0, (i) => setState(() => vue = i == 1 ? 'rdv' : 'chat'), nombres: [nChat, nRdv]),
        ),
        Expanded(child: vue == 'chat' ? ChatListe(recharger: widget.recharger, avecBarre: false) : _corps()),
      ]),
    );
  }

  Widget _corps() => RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 90), children: [
          _erreur(err),
          if (!charge) const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(color: kN))),
          if (charge && vue == 'msg') ..._messages(),
          if (charge && vue == 'rdv') ..._rendezvous(),
          if (charge && vue == 'avis') ..._avis(),
        ]),
      );

  List<Widget> _messages() {
    if (msgs.isEmpty) return [_vide('Aucun message du site.')];
    return [
      for (final x in msgs)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(_t(_m(x)['nom']).isEmpty ? 'Client' : _t(_m(x)['nom']), style: texte(15, w: FontWeight.w700))), Text(_jour(_m(x)['date'] ?? _m(x)['creeLe']), style: texte(12, c: kG))]),
            Text('${_t(_m(x)['sujetLibelle'])}${_t(_m(x)['email']).isEmpty ? '' : ' · ${_t(_m(x)['email'])}'}', style: texte(12.5, c: kG)),
            const SizedBox(height: 6),
            Text(_t(_m(x)['message'] ?? _m(x)['texte']), style: texte(14)),
            if (_m(x)['statut'] == null || _m(x)['statut'] == 'nouveau') ...[
              const SizedBox(height: 10),
              BoutonContour('Marquer comme traité', () => _statutMsg(_t(_m(x)['id']), 'traite')),
            ],
          ]),
        ),
    ];
  }

  List<Widget> _rendezvous() {
    if (rdvs.isEmpty) return [_vide('Aucun rendez-vous.')];
    final auj = DateTime.now().toIso8601String().substring(0, 10);
    final duJour = rdvs.where((r) => _t(_m(r)['date']) == auj).toList(), autres = rdvs.where((r) => _t(_m(r)['date']) != auj).toList();
    Widget ligne(dynamic r) {
      final st = _t(_m(r)['statut']);
      final fait = st == 'confirme' || st == 'refuse';
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: const Border(left: BorderSide(color: kV, width: 4), top: BorderSide(color: kBord, width: 1.5), right: BorderSide(color: kBord, width: 1.5), bottom: BorderSide(color: kBord, width: 1.5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(_t(_m(r)['heure']).replaceAll(':', 'h'), style: titre(15)),
            const SizedBox(width: 10),
            Expanded(child: Text(_t(_m(r)['nom']), style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            pill27(st == 'confirme' ? 'Confirmé' : st == 'refuse' ? 'Refusé' : 'À traiter', st == 'confirme' ? 'v' : st == 'refuse' ? 'r' : 'o'),
          ]),
          const SizedBox(height: 3),
          Text([if (_t(_m(r)['date']) != auj) _t(_m(r)['date']), _t(_m(r)['objet']), _t(_m(r)['lieu']), _t(_m(r)['telephone'])].where((e) => e.isNotEmpty).join(' · '), style: texte(12, c: kG)),
          if (!fait) ...[
            const SizedBox(height: 8),
            Row(children: [bt27('Confirmer', () => _rdv(_t(_m(r)['id']), 'confirme'), vert: true), const SizedBox(width: 8), bt27('Refuser', () => _rdv(_t(_m(r)['id']), 'refuse'))]),
          ],
        ]),
      );
    }

    return [
      titre27('Rendez-vous du jour'),
      if (duJour.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 12), child: Text('Aucun rendez-vous aujourd’hui.', style: texte(13, c: kG))),
      for (final r in duJour) ligne(r),
      if (autres.isNotEmpty) ...[const SizedBox(height: 6), titre27('Autres rendez-vous'), for (final r in autres) ligne(r)],
    ];
  }

  List<Widget> _avis() {
    final total = _n(avis['total']).toInt();
    if (total == 0) return [_vide('Aucun avis pour le moment.')];
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$total avis', style: titre(22)),
          if (avis['moyenne'] != null) Text('Moyenne : ${_t(avis['moyenne']).replaceAll('.', ',')} sur 5', style: texte(14, c: kG)),
        ]),
      ),
    ];
  }
}

// ------------------------------------------------------------------ TRAFIC WEB

class TraficEcran extends StatefulWidget {
  const TraficEcran({super.key});
  @override
  State<TraficEcran> createState() => _TraficState();
}

class _TraficState extends State<TraficEcran> {
  List enLigne = [], recents = [], flux = [], serie = [], sources = [], pagesVues = [];
  Map total = {};
  int aujourdhui = 0, nbPanier = 0, jours = 1;
  bool charge = false, voirRecents = false, voirEnLigne = true;
  String canal = 'tout';
  List _f(List l) => canal == 'tout' ? l : l.where((v) => _t(_m(v)['canal']) == canal).toList();
  String? err;
  Timer? t;

  @override
  void initState() {
    super.initState();
    _charger();
    t = Timer.periodic(const Duration(seconds: 5), (_) => _charger());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    final r = await Api.get('/api/trafic/live');
    final h = await Api.get('/api/stats/resume?jours=$jours');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (h.ok && h.json is Map) {
        total = _m(h.json['total']);
        serie = _l(h.json['serie']);
        sources = _l(h.json['sources']);
        pagesVues = _l(h.json['pages']);
      }
      if (r.ok && r.json is Map) {
        enLigne = _l(r.json['enLigne']);
        TraficDirect.i.maj(enLigne.length);
        recents = _l(r.json['recents']);
        flux = _l(r.json['flux']);
        aujourdhui = int.tryParse(_t(r.json['aujourdhui'])) ?? 0;
        nbPanier = int.tryParse(_t(r.json['nbPanier'])) ?? 0;
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  Widget _tuile(String n, String l, bool vif) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(border: Border.all(color: vif ? kV : kT, width: vif ? 2 : 1.5), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(n, style: titre(26)),
            Text(l, textAlign: TextAlign.center, style: texte(11.5, c: kG, w: FontWeight.w600)),
          ]),
        ),
      );

  Widget _visiteur(dynamic v, {bool vif = true}) {
    final x = _m(v), client = _m(x['client']);
    final nom = _t(client['nom']).isNotEmpty ? '👤 ${_t(client['nom'])}' : 'Visiteur ${_t(x['id'])}';
    final lieu = [_t(x['appareil']), [_t(x['ville']), _t(x['pays'])].where((e) => e.isNotEmpty).join(', '), _t(x['source']).isEmpty ? '' : 'via ${_t(x['source'])}'].where((e) => e.isNotEmpty).join(' · ');
    final origine = _t(x['canal']) == 'appli' ? 'Appli' : 'Site';
    final etat = x['fini'] == true ? 'Terminé' : x['enCommande'] == true ? 'En commande' : x['panier'] == true ? 'Au panier' : null;
    final ou = _t(x['ecran']).isNotEmpty ? _t(x['ecran']) : _t(x['page']).isEmpty ? 'Sur le site' : _t(x['page']);
    final parcours = [for (final p in _l(x['parcours'])) _t(_m(p)['nom'])].where((e) => e.isNotEmpty).join('  ›  ');
    final now = DateTime.now().millisecondsSinceEpoch;
    final depuis = vif ? 'depuis ${_duree(now - (int.tryParse(_t(x['depuis'])) ?? now))}' : 'parti il y a ${_duree(now - (int.tryParse(_t(x['dernier'])) ?? now))}';
    return _carte(
      fort: vif,
      badge: etat,
      gauche: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(nom, style: texte(15, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)), pill27(origine, origine == 'Appli' ? 'n' : 'g')]),
        if (lieu.isNotEmpty) Text(lieu, style: texte(12.5, c: kG)),
        const SizedBox(height: 4),
        Text(ou, style: texte(14.5, w: FontWeight.w700)),
        if (parcours.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(parcours, style: texte(12.5, c: kG))),
        Text(depuis, style: texte(12, c: kG)),
      ]),
    );
  }

  static String _duree(int ms) {
    final s = (ms < 0 ? 0 : ms) ~/ 1000;
    if (s < 60) return '$s s';
    if (s < 3600) return '${s ~/ 60} min';
    return '${s ~/ 3600} h ${((s % 3600) ~/ 60).toString().padLeft(2, '0')}';
  }

  static String _heure(dynamic ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(int.tryParse('$ms') ?? 0);
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  static const _ico = {'arrivee': '👋', 'panier': '🛒', 'abandon': '🚪', 'fin': '✅'};

  static const _reseaux = ['facebook', 'instagram', 'tiktok', 'linkedin', 'youtube', 'pinterest', 'snapchat', 'x', 'twitter'];

  int _src(bool Function(String) f) {
    var n = 0;
    for (final s in sources) {
      final nom = _t(_m(s)['nom']);
      if (f(nom.toLowerCase())) n += int.tryParse(_t(_m(s)['visites'])) ?? 0;
    }
    return n;
  }

  Widget _onglet(String t, int j) {
    final on = jours == j;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => jours = j);
          _charger();
        },
        child: Container(height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)), child: Text(t, style: texte(13, c: on ? Colors.white : kG, w: on ? FontWeight.w800 : FontWeight.w600))),
      ),
    );
  }

  Widget _stat(String l, String v) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: texte(11.5, c: kG, w: FontWeight.w600)), const SizedBox(height: 2), Text(v, style: titre(24))]),
        ),
      );

  Widget _courbe() {
    final v = [for (final j in serie) (int.tryParse(_t(_m(j)['visiteurs'])) ?? 0).toDouble()];
    return Container(
      height: 120,
      decoration: BoxDecoration(color: const Color(0xFFFAFCF8), border: Border.all(color: const Color(0xFFB9C2B4), width: 2), borderRadius: BorderRadius.circular(16)),
      alignment: Alignment.center,
      child: v.length < 2
          ? Text('Courbe des visites', style: texte(13, c: kG))
          : Padding(padding: const EdgeInsets.all(12), child: CustomPaint(size: Size.infinite, painter: _CourbePeinte(v))),
    );
  }

  Widget _rangeeSource(String nom, int n, bool dernier) => Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(border: dernier ? null : const Border(bottom: BorderSide(color: Color(0xFFDFE4DB)))),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(nom, style: texte(13.5)), Text(n > 0 ? '$n' : '—', style: texte(13.5, w: n > 0 ? FontWeight.w800 : FontWeight.w500))]),
      );

  /// Version tablette (maquette T06) : 4 chiffres, courbe des visites, sources et pages les plus vues
  Widget _tablette(String vis, String vues, String fin, String conv, int google, int direct, int social, int appli) {
    Widget carte(List<Widget> c) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c),
        );
    Widget etiquette(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(t.toUpperCase(), style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)));
    final v = [for (final j in serie) (int.tryParse(_t(_m(j)['visiteurs'])) ?? 0).toDouble()];
    return Scaffold(
      backgroundColor: kFond,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Trafic web', style: titre(25)),
                Container(width: 48, height: 4, margin: const EdgeInsets.fromLTRB(0, 7, 0, 5), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2))),
                Text('Visites du site et de l’appli', style: texte(13, c: kG)),
              ]),
              Stack(clipBehavior: Clip.none, children: [
                const Icon(Icons.notifications_none, size: 24, color: kN),
                Positioned(right: -2, top: -2, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kFond, width: 2)))),
              ]),
            ]),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [_onglet('Aujourd’hui', 1), const SizedBox(width: 2), _onglet('7 jours', 7), const SizedBox(width: 2), _onglet('30 jours', 30)]),
            ),
            const SizedBox(height: 14),
            _erreur(err),
            Row(children: [_stat('Visiteurs', vis), const SizedBox(width: 12), _stat('Pages vues', vues), const SizedBox(width: 12), _stat('Commandes', fin), const SizedBox(width: 12), _stat('Conversion', conv)]),
            const SizedBox(height: 14),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  flex: 16,
                  child: carte([
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      etiquette('Visites'),
                      Text(charge && err == null ? '${enLigne.length} en ce moment sur le site' : '', style: texte(12.5, c: kG, w: FontWeight.w600)),
                    ]),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(color: const Color(0xFFFAFCF8), border: Border.all(color: const Color(0xFFB9C2B4), width: 2), borderRadius: BorderRadius.circular(12)),
                        alignment: Alignment.center,
                        child: v.length < 2 ? Text('Courbe des visites', style: texte(13, c: kG)) : Padding(padding: const EdgeInsets.all(14), child: CustomPaint(size: Size.infinite, painter: _CourbePeinte(v))),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 10,
                  child: carte([
                    Expanded(
                      child: ListView(padding: EdgeInsets.zero, children: [
                        etiquette('Sources'),
                        _rangeeSource('Recherche Google', google, false),
                        _rangeeSource('Accès direct', direct, false),
                        _rangeeSource('Réseaux sociaux', social, false),
                        _rangeeSource('Appli Atelier Mika', appli, true),
                        const SizedBox(height: 10),
                        etiquette('Pages les plus vues'),
                        if (pagesVues.isEmpty) _rangeeSource('Page', 0, true),
                        for (var i = 0; i < pagesVues.length && i < 6; i++) _rangeeSource(_t(_m(pagesVues[i])['page']), int.tryParse(_t(_m(pagesVues[i])['vues'])) ?? 0, i == pagesVues.length - 1 || i == 5),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vis = int.tryParse(_t(total['visiteurs'])) ?? 0, vues = int.tryParse(_t(total['vues'])) ?? 0, fin = int.tryParse(_t(total['fin'])) ?? 0;
    String n(int x) => charge && err == null ? '$x' : '—';
    final conv = vis > 0 ? '${(fin / vis * 100).toStringAsFixed(1).replaceAll('.', ',')} %' : '—';
    final google = _src((s) => s.contains('google')), direct = _src((s) => s.contains('direct')), social = _src((s) => _reseaux.any((r) => s == r || s.contains(r))), appli = _src((s) => s.contains('appli'));
    if (MediaQuery.of(context).size.width >= 700) return _tablette(n(vis), n(vues), n(fin), charge && err == null ? conv : '—', google, direct, social, appli);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: BarreHaut('Trafic et serveur', sous: 'Site et appli client, en direct', actions: [
        Stack(clipBehavior: Clip.none, children: [
          const Icon(Icons.notifications_none, color: kN, size: 24),
          Positioned(right: -1, top: -1, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)))),
        ]),
      ]),
      body: RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.all(14), children: [
          _erreur(err),
          Row(children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: kV, boxShadow: const [BoxShadow(color: Color(0xFFD9FFB8), spreadRadius: 4)])),
            const SizedBox(width: 12),
            Text('EN DIRECT', style: texte(11, c: kVt, w: FontWeight.w800)),
            const Spacer(),
            Text('mise à jour toutes les 5 s', style: texte(11, c: kG)),
          ]),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(99)),
            child: Row(children: [
              for (final c in const [['tout', 'Tout'], ['site', 'Site'], ['appli', 'Appli']])
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => canal = c[0]),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(color: canal == c[0] ? kN : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                      alignment: Alignment.center,
                      child: Text(c[1], style: titre(13, c: canal == c[0] ? kV : kN)),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [_tuile(charge && err == null ? '${_f(enLigne).length}' : '—', 'en ligne', true), const SizedBox(width: 8), _tuile(charge && err == null ? '${_f(enLigne).where((v) => _m(v)['panier'] == true || _m(v)['enCommande'] == true).length}' : '—', 'panier', false), const SizedBox(width: 8), _tuile(charge && err == null ? '$aujourdhui' : '—', 'aujourd’hui', false)]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [_onglet('Aujourd’hui', 1), const SizedBox(width: 2), _onglet('7 jours', 7), const SizedBox(width: 2), _onglet('30 jours', 30)]),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => setState(() => voirEnLigne = !voirEnLigne),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: kV, border: Border.all(color: kN, width: 2))),
                const SizedBox(width: 10),
                Text('En ce moment · site et appli', style: texte(14, w: FontWeight.w800)),
                const Spacer(),
                Text(charge && err == null ? '${_f(enLigne).length}' : '—', style: titre(20)),
              ]),
            ),
          ),
          if (voirEnLigne) ...[
            const SizedBox(height: 10),
            if (_f(enLigne).isEmpty) _vide('Personne pour l’instant. La page se met à jour toute seule.'),
            for (final v in _f(enLigne)) _visiteur(v),
            GestureDetector(
              onTap: () => setState(() => voirRecents = !voirRecents),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('${voirRecents ? '▾' : '▸'} Partis depuis moins de 15 min (${_f(recents).length}) et fil en direct', style: texte(13.5, w: FontWeight.w800))),
            ),
            if (voirRecents) ...[
              if (_f(recents).isEmpty) _vide('Personne.'),
              for (final v in _f(recents)) _visiteur(v, vif: false),
              if (flux.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final f in flux) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('${_heure(_m(f)['t'])}  ${_ico[_t(_m(f)['type'])] ?? '•'} Visiteur ${_t(_m(f)['v'])} ${_t(_m(f)['texte'])}', style: texte(13))),
                  ]),
                ),
            ],
          ],
          const SizedBox(height: 12),
          Row(children: [_stat('Visiteurs', n(vis)), const SizedBox(width: 10), _stat('Pages vues', n(vues))]),
          const SizedBox(height: 10),
          Row(children: [_stat('Commandes', n(fin)), const SizedBox(width: 10), _stat('Conversion', charge && err == null ? conv : '—')]),
          const SizedBox(height: 12),
          _courbe(),
          const SizedBox(height: 14),
          Text('SOURCES', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              _rangeeSource('Recherche Google', google, false),
              _rangeeSource('Accès direct', direct, false),
              _rangeeSource('Réseaux sociaux', social, false),
              _rangeeSource('Appli Atelier Mika', appli, true),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _CourbePeinte extends CustomPainter {
  final List<double> v;
  _CourbePeinte(this.v);
  @override
  void paint(Canvas canvas, Size size) {
    var max = 1.0;
    for (final x in v) {
      if (x > max) max = x;
    }
    final p = Path();
    for (var i = 0; i < v.length; i++) {
      final x = size.width * i / (v.length - 1), y = size.height - size.height * v[i] / max;
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    canvas.drawPath(p, Paint()..color = kVf..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(covariant _CourbePeinte o) => o.v != v;
}
