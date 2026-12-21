import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';

/// Paramétrage › Nettoyage (maquette AF validée le 21/12/2026) : même réglages que la Gestion web, lus en direct sur le serveur.
/// Chaque nuit à 3 h, les fichiers des commandes remises depuis plus de N semaines partent ; la commande, le devis et la facture restent.
class NettoyageEcran extends StatefulWidget {
  const NettoyageEcran({super.key});
  @override
  State<NettoyageEcran> createState() => _NettoyageState();
}

String _taille(num o) {
  final g = o / 1073741824;
  if (g >= 1) return '${g.toStringAsFixed(1).replaceAll('.', ',')} Go';
  final m = (o / 1048576).round();
  return '${o > 0 && m == 0 ? 1 : m} Mo';
}

String _duree(int j) => j % 7 == 0 ? '${j ~/ 7} sem.' : '$j j';

class _NettoyageState extends State<NettoyageEcran> {
  Map<String, dynamic>? v;
  String msg = '';
  bool enCours = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/api/nettoyage');
    if (!mounted) return;
    setState(() {
      if (r.ok && r.json is Map) {
        v = Map<String, dynamic>.from(r.json);
        msg = '';
      } else {
        msg = 'Le nettoyage ne se charge pas : ${r.erreur}';
      }
    });
  }

  Future<void> _regler(Map<String, dynamic> o) async {
    final r = await Api.post('/api/nettoyage/reglages', o);
    if (!mounted) return;
    setState(() {
      if (r.ok && r.json is Map) {
        v = Map<String, dynamic>.from(r.json);
        msg = 'Enregistré ✓';
      } else {
        msg = 'Enregistrement impossible : ${r.erreur}';
      }
    });
  }

  Future<void> _maintenant() async {
    final n = Map<String, dynamic>.from(v!['cetteNuit'] ?? {});
    final parts = <String>[];
    final c = (n['commandes'] ?? 0) as num, l = (n['live'] ?? 0) as num, d = (n['devis'] ?? 0) as num;
    if (c > 0) parts.add('$c commande${c > 1 ? 's' : ''}');
    if (l > 0) parts.add('$l demande${l > 1 ? 's' : ''} en live');
    if (d > 0) parts.add('$d devis');
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Nettoyer maintenant ?', style: titre(18)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Les fichiers de ${parts.join(', ')} vont être supprimés : ${_taille((n['octets'] ?? 0) as num)} libérés.', style: texte(14, w: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('La commande, le devis, la facture et l’historique restent. Les fichiers supprimés ne reviennent pas.', style: texte(13, c: kG)),
        ]),
        actions: [
          bt27('Annuler', () => Navigator.pop(x, false)),
          bt27('Oui, nettoyer', () => Navigator.pop(x, true), vert: true),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => enCours = true);
    final r = await Api.post('/api/nettoyage/maintenant', {'confirmer': true});
    if (!mounted) return;
    setState(() {
      enCours = false;
      if (r.ok && r.json is Map) {
        v = Map<String, dynamic>.from(r.json);
        final res = Map<String, dynamic>.from(r.json['resultat'] ?? {});
        msg = '${_taille((res['octets'] ?? 0) as num)} libérés ✓';
      } else {
        msg = 'Nettoyage impossible : ${r.erreur}';
      }
    });
  }

  Widget _inter(bool on) => GestureDetector(
        onTap: () => _regler({'actif': !on}),
        child: Container(
          width: 46,
          height: 26,
          padding: const EdgeInsets.all(3),
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(color: on ? kN : const Color(0xFFCFD6C8), borderRadius: BorderRadius.circular(99)),
          child: Container(width: 20, height: 20, decoration: BoxDecoration(color: on ? kV : kN, shape: BoxShape.circle)),
        ),
      );

  Widget _choix(String k) {
    final R = Map<String, dynamic>.from(v!['reglages']);
    final liste = ((v!['choix'] ?? [14]) as List).map((e) => (e as num).toInt()).toList();
    final val = (R[k] as num).toInt();
    return PopupMenuButton<int>(
      initialValue: val,
      color: Colors.white,
      onSelected: (j) => _regler({k: j}),
      itemBuilder: (_) => [for (final j in liste) PopupMenuItem(value: j, child: Text(j % 7 == 0 ? '${j ~/ 7} semaine${j > 7 ? 's' : ''}' : '$j jours', style: texte(14, w: FontWeight.w700)))],
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Text(_duree(val), style: texte(13, w: FontWeight.w700)), const Icon(Icons.arrow_drop_down, size: 18, color: kN)]),
      ),
    );
  }

  Widget _lig(String t, Widget fin, {bool premier = false, bool gras = false}) => Container(
        padding: EdgeInsets.fromLTRB(0, premier ? 0 : 9, 0, 9),
        decoration: BoxDecoration(border: premier ? null : const Border(top: BorderSide(color: Color(0xFFEEF1EA)))),
        child: Row(children: [Expanded(child: Text(t, style: gras ? texte(15, w: FontWeight.w800) : texte(13))), fin]),
      );

  Widget _jauge(Map D) {
    final tot = ((D['total'] ?? 0) as num) == 0 ? 1.0 : (D['total'] as num).toDouble();
    int f(String k) => (((D[k] ?? 0) as num) / tot * 1000).round();
    final a = f('enCours'), b = f('aNettoyer'), c = f('reste'), vide = (1000 - a - b - c).clamp(0, 1000);
    Widget seg(int n, Color col) => n <= 0 ? const SizedBox.shrink() : Expanded(flex: n, child: Container(color: col));
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(height: 10, child: Row(children: [seg(a, kN), seg(b, kV), seg(c, const Color(0xFFB9C2B4)), seg(vide, const Color(0xFFEEF1EA))])),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kFond27,
      appBar: const BarreHaut('Nettoyage', sous: 'Paramétrage', retour: true),
      body: v == null
          ? Center(child: Padding(padding: const EdgeInsets.all(20), child: msg.isEmpty ? const CircularProgressIndicator(color: kN) : Text(msg, style: texte(14, c: kG), textAlign: TextAlign.center)))
          : RefreshIndicator(
              color: kN,
              onRefresh: _charger,
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 40), children: _corps()),
            ),
    );
  }

  List<Widget> _corps() {
    final R = Map<String, dynamic>.from(v!['reglages']);
    final D = Map<String, dynamic>.from(v!['disque']);
    final N = Map<String, dynamic>.from(v!['cetteNuit']);
    final total = (D['total'] ?? 0) as num;
    final octets = (N['octets'] ?? 0) as num;
    final rien = ((N['liste'] ?? []) as List).isEmpty;
    return [
      carte27(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(_taille((D['utilise'] ?? 0) as num), style: titre(24)),
            const SizedBox(width: 6),
            Text(total > 0 ? 'sur ${(total / 1073741824).round()} Go' : '', style: texte(12.5, c: kG)),
          ]),
          const SizedBox(height: 8),
          _jauge(D),
          const SizedBox(height: 6),
          rien
              ? Text('Rien à nettoyer cette nuit', style: texte(12.5, c: kG))
              : Text.rich(TextSpan(children: [
                  TextSpan(text: _taille(octets), style: texte(12.5, c: kVt, w: FontWeight.w700)),
                  TextSpan(text: R['actif'] == true ? ' seront libérés cette nuit' : ' à nettoyer (nettoyage de la nuit arrêté)', style: texte(12.5, c: kG)),
                ])),
        ]),
        pad: const EdgeInsets.all(12),
        bas: 9,
      ),
      carte27(
        Column(children: [
          _lig('Nettoyer chaque nuit', _inter(R['actif'] == true), premier: true, gras: true),
          _lig('Commandes remises depuis', _choix('joursCommandes')),
          _lig('Live terminées depuis', _choix('joursLive')),
          _lig('Devis refusés depuis', _choix('joursDevis')),
        ]),
        pad: const EdgeInsets.all(12),
        bas: 9,
      ),
      carte27(
        Text.rich(TextSpan(style: texte(12.5, c: kG), children: [
          const TextSpan(text: 'Seuls les '),
          TextSpan(text: 'fichiers', style: texte(12.5, w: FontWeight.w800, c: kG)),
          const TextSpan(text: ' partent. La commande, le devis, la facture et l’historique restent.'),
        ])),
        pad: const EdgeInsets.all(12),
        bas: 9,
      ),
      GestureDetector(
        onTap: rien || enCours ? null : _maintenant,
        child: Opacity(
          opacity: rien ? .45 : 1,
          child: Container(
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)),
            child: enCours ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kN)) : Text('Nettoyer maintenant', style: titre(14)),
          ),
        ),
      ),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(msg, textAlign: TextAlign.center, style: texte(13, w: FontWeight.w700))),
    ];
  }
}
