import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';

/// Mail › Journal des envois (maquette AJ validée le 21/12/2026) : tous les mails partis du site et de la Gestion
/// (devis, factures, livraison, BAT, relances, mailings…), avec le résultat ; un échec se renvoie d'un toucher.
class JournalEnvois extends StatefulWidget {
  final bool echecs;
  const JournalEnvois({super.key, this.echecs = false});
  @override
  State<JournalEnvois> createState() => _JournalState();
}

String _genre(String t) => const {'Facture': 'v', 'Commande': 'v', 'Livraison': 'o', 'Relance': 'o', 'Devis': 'n', 'BAT': 'n', 'Mailing': 'n'}[t] ?? 'g';

String _heure(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final h = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  final auj = DateTime.now();
  final ec = DateTime(auj.year, auj.month, auj.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  return ec == 0 ? h : ec == 1 ? 'Hier $h' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} $h';
}

class _JournalState extends State<JournalEnvois> {
  Map? v;
  String msg = '';
  String filtre = '';
  bool envoi = false;

  @override
  void initState() {
    super.initState();
    if (widget.echecs) filtre = 'echecs';
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/mails-journal?n=600');
    if (!mounted) return;
    setState(() {
      if (r.ok && r.json is Map) {
        v = r.json as Map;
      } else {
        msg = 'Le journal ne se charge pas : ${r.erreur}';
      }
    });
  }

  bool _echec(Map l) => l['resultat'] == 'echec' && l['renvoye'] == null;
  bool _rouge(Map l) => _echec(l) || (l['type'] == 'Mailing' && (l['echecs'] ?? 0) > 0);

  Future<void> _renvoyer(Map l) async {
    String adresse = '';
    if (RegExp('adresse refusée|n’existe pas|pleine', caseSensitive: false).hasMatch('${l['raison'] ?? ''}')) {
      final c = TextEditingController(text: '${l['adresse'] ?? ''}');
      final r = await showDialog<String>(
          context: context,
          builder: (x) => AlertDialog(
                title: const Text('Renvoyer à quelle adresse ?'),
                content: TextField(controller: c, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(helperText: 'Laisse l’adresse si elle est juste')),
                actions: [TextButton(onPressed: () => Navigator.pop(x), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(x, c.text.trim()), child: const Text('Renvoyer'))],
              ));
      if (r == null) return;
      adresse = r == '${l['adresse'] ?? ''}' ? '' : r;
    }
    setState(() => envoi = true);
    final r = await Api.post('/caisse/api/mails-journal/${l['id']}/renvoyer', {'adresse': adresse});
    if (!mounted) return;
    setState(() {
      envoi = false;
      msg = r.ok ? 'Mail renvoyé : « ${l['sujet']} ».' : 'Renvoi impossible : ${r.erreur}';
    });
    _charger();
  }

  Future<void> _essai() async {
    setState(() => envoi = true);
    final r = await Api.post('/caisse/api/mails-journal/essai', {});
    if (!mounted) return;
    setState(() {
      envoi = false;
      msg = r.ok ? 'Mail d’essai parti vers ${r.json is Map ? r.json['a'] : 'l’atelier'} : regarde s’il arrive en boîte de réception ou dans les spams.' : 'L’essai n’est pas parti : ${r.erreur}';
    });
    _charger();
  }

  Widget _ligne(Map l) {
    final mailing = l['type'] == 'Mailing';
    final rouge = _rouge(l);
    final res = mailing
        ? ((l['echecs'] ?? 0) > 0 ? Text('${l['echecs']} échec${l['echecs'] > 1 ? 's' : ''}', style: texte(11.5, c: const Color(0xFFC62828), w: FontWeight.w700)) : Text('✓ Envoyé', style: texte(11.5, c: kVt, w: FontWeight.w700)))
        : l['renvoye'] != null
            ? Text('↻ Renvoyé', style: texte(11.5, c: kG, w: FontWeight.w700))
            : l['resultat'] == 'ok'
                ? Text('✓ Envoyé', style: texte(11.5, c: kVt, w: FontWeight.w700))
                : Text('✕ Échec', style: texte(11.5, c: const Color(0xFFC62828), w: FontWeight.w700));
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
      decoration: BoxDecoration(color: rouge ? const Color(0xFFFFF4F4) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: rouge ? const Color(0xFFF3C4C4) : kBord, width: 1.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [pill27('${l['type']}', _genre('${l['type']}')), const SizedBox(width: 8), Text(_heure('${l['le']}'), style: texte(11, c: kG)), const Spacer(), res]),
        const SizedBox(height: 4),
        Text(mailing ? '${l['sujet']} · ${l['nb']} destinataire${(l['nb'] ?? 1) > 1 ? 's' : ''}' : '${l['sujet']}', style: texte(13, w: FontWeight.w700)),
        Text(mailing ? '${l['ok'] ?? 0} / ${l['nb']} envoyés' : '${l['dest'] ?? ''}', style: texte(11.5, c: kG)),
        if ((rouge || mailing && (l['echecs'] ?? 0) > 0) && '${l['raison'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text('${l['raison']}', style: texte(11.5, c: const Color(0xFFC62828)))),
        if (_echec(l) && l['renvoyable'] == true)
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: GestureDetector(
              onTap: envoi ? null : () => _renvoyer(l),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(10)), child: Text('Renvoyer', style: titre(12.5))),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lignes = ((v?['lignes'] as List?) ?? const []).whereType<Map>().toList();
    final j = (v?['jour'] as Map?) ?? const {};
    final nbEchecs = lignes.where(_rouge).length;
    final types = <String>{for (final l in lignes) '${l['type']}'};
    const noms = {'Devis': 'Devis', 'Facture': 'Factures', 'Livraison': 'Livraison', 'BAT': 'BAT', 'Relance': 'Relances', 'Mailing': 'Mailings', 'Compte': 'Compte client', 'Avis': 'Avis', 'Commande': 'Commandes', 'Mail': 'Mails écrits'};
    final filtres = <(String, String)>[('', 'Tous'), for (final e in noms.entries) if (types.contains(e.key)) (e.key, e.value), ('echecs', 'Échecs ($nbEchecs)')];
    final choisis = lignes.where((l) => filtre == 'echecs' ? _rouge(l) : filtre.isEmpty || l['type'] == filtre);
    final vis = [...choisis.where(_echec), ...choisis.where((l) => !_echec(l))];   // les échecs à traiter en haut, le reste dans l'ordre des dates
    final ess = v?['essai'] as Map?;
    final env = (j['envoyes'] ?? 0) as num;
    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Journal des envois', sous: v == null ? 'Mails partis du site et de la Gestion' : '$env aujourd’hui · ${j['echecs'] ?? 0} échec${(j['echecs'] ?? 0) > 1 ? 's' : ''}'),
      body: RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 40), children: [
          if (v == null)
            carte27(Text(msg.isEmpty ? 'Chargement…' : msg, style: texte(13, c: kG)))
          else ...[
            Onglets27([for (final f in filtres) f.$2], filtres.indexWhere((f) => f.$1 == filtre).clamp(0, filtres.length - 1), (i) => setState(() => filtre = filtres[i].$1), rouges: {filtres.length - 1}),
            const SizedBox(height: 10),
            if (msg.isNotEmpty) carte27(Text(msg, style: texte(12.5, w: FontWeight.w700))),
            if (vis.isEmpty) carte27(Text(lignes.isEmpty ? 'Aucun mail noté pour l’instant : chaque mail envoyé par le site ou la Gestion apparaîtra ici.' : 'Aucun mail pour ce filtre.', style: texte(13, c: kG))),
            for (final l in vis.take(200)) _ligne(l),
            const SizedBox(height: 6),
            carte27(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GestureDetector(
                onTap: envoi ? null : _essai,
                child: Container(height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(12)), child: Text(envoi ? 'Envoi…' : '✉ M’envoyer un mail d’essai', style: titre(13.5, c: kV))),
              ),
              const SizedBox(height: 6),
              Text('Envoie un mail à l’adresse de l’atelier par le même chemin que les mails clients.', style: texte(11.5, c: kG)),
              if (ess != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(ess['ok'] == true ? '✓ Dernier essai : parti à ${_heure('${ess['le']}')}' : '✕ Dernier essai : ${ess['raison'] ?? 'échec'}', style: texte(12, c: ess['ok'] == true ? kVt : const Color(0xFFC62828), w: FontWeight.w700))),
            ])),
          ],
        ]),
      ),
    );
  }
}
