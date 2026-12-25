import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'theme.dart';

/// Maquette 2.2-Y : les résultats d'une recherche (adresse, point relais, SIRET, produit) en lignes,
/// chacune avec sa pastille carrée ; un clic remplit la fiche, la ligne choisie prend le cadre du menu.
class PucesVertes extends StatelessWidget {
  final List<({String t, String s})> items;
  final int choisi;
  final ValueChanged<int> onTap;
  final VoidCallback? aLaMain;
  final String aLaMainSous;
  final IconData ic;
  const PucesVertes(this.items, {super.key, this.choisi = -1, required this.onTap, this.aLaMain, this.aLaMainSous = 'adresse introuvable', this.ic = Icons.place_outlined});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 8),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kMenuBord, width: 1.5)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, x) in items.indexed) _ligne(x.t, x.s, ic, on: i == choisi, dernier: i == items.length - 1 && aLaMain == null, onTap: () => onTap(i)),
            if (aLaMain != null) _ligne('Saisir à la main', aLaMainSous, Icons.edit_outlined, dernier: true, onTap: aLaMain!),
          ]),
        ),
      );

  Widget _ligne(String t, String s, IconData ic, {bool on = false, bool dernier = false, required VoidCallback onTap}) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            margin: on ? const EdgeInsets.fromLTRB(0, 3, 3, 6) : EdgeInsets.zero,
            padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
            decoration: on ? ligneM(true) : BoxDecoration(border: dernier ? null : const Border(bottom: BorderSide(color: Color(0xFFF0F2EE), width: 1.5))),
            child: Row(children: [
              CarreM(ic: ic, on: on, taille: 36),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: titre(14), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (s.isNotEmpty) Text(s, style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              if (on) const Icon(Icons.check_rounded, size: 18, color: kN),
            ]),
          ),
        ),
      );
}

/// Bandeau vert « ✓ … » sous une fiche remplie automatiquement
class BandeauOk extends StatelessWidget {
  final String t;
  const BandeauOk(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 2, bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(12), border: Border.all(color: kV, width: 1.5)),
        child: Row(children: [const Icon(Icons.check_rounded, size: 16, color: Color(0xFF2F7A0C)), const SizedBox(width: 8), Expanded(child: Text(t, style: texte(12.5)))]),
      );
}

/// Base Adresse Nationale (data.geopf.fr, sinon api-adresse.data.gouv.fr) : 5 adresses au plus
Future<List<({String rue, String cp, String ville})>> chercherAdresses(String q) async {
  final p = {'q': q, 'limit': '5', 'autocomplete': '1'};
  Future<List> lire(Uri u) async {
    final r = await http.get(u).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) throw Exception('${r.statusCode}');
    return (jsonDecode(utf8.decode(r.bodyBytes))['features'] as List?) ?? [];
  }

  List f;
  try {
    f = await lire(Uri.https('data.geopf.fr', '/geocodage/search/', p));
  } catch (_) {
    f = await lire(Uri.https('api-adresse.data.gouv.fr', '/search/', p));
  }
  final vus = <String>{};
  return [
    for (final x in f)
      if (x is Map && x['properties'] is Map)
        (() {
          final pr = x['properties'] as Map;
          final type = '${pr['type'] ?? ''}';
          return (rue: type == 'municipality' ? '' : '${pr['name'] ?? ''}', cp: '${pr['postcode'] ?? ''}', ville: '${pr['city'] ?? ''}');
        })(),
  ].where((a) => vus.add('${a.rue}|${a.cp}|${a.ville}')).toList();
}

/// Adresse en trois cases (Rue, Code postal, Ville) : on tape le début de la rue, les adresses trouvées
/// s'affichent en boutons verts ; un clic remplit les trois cases. « Saisir à la main » ferme la recherche.
class AdresseRecherche extends StatefulWidget {
  final TextEditingController rue, cp, ville;
  final Widget Function(TextEditingController c, String lib, {ValueChanged<String>? change, TextInputType? clavier}) champ;
  final bool large;
  final VoidCallback? change;
  final String libRue;
  const AdresseRecherche({super.key, required this.rue, required this.cp, required this.ville, required this.champ, this.large = true, this.change, this.libRue = 'Rue'});
  @override
  State<AdresseRecherche> createState() => _AdresseRechercheState();
}

class _AdresseRechercheState extends State<AdresseRecherche> {
  List<({String rue, String cp, String ville})> props = [];
  Timer? attente;
  int tour = 0;
  bool trouvee = false, main = false;
  String msg = '';

  @override
  void dispose() {
    attente?.cancel();
    super.dispose();
  }

  void tape(String v) {
    trouvee = false;
    widget.change?.call();
    attente?.cancel();
    final q = [v.trim(), widget.cp.text.trim(), widget.ville.text.trim()].where((x) => x.isNotEmpty).join(' ');
    if (main || v.trim().length < 4) {
      if (props.isNotEmpty || msg.isNotEmpty) setState(() { props = []; msg = ''; });
      return;
    }
    attente = Timer(const Duration(milliseconds: 350), () async {
      final n = ++tour;
      try {
        final r = await chercherAdresses(q.length > 200 ? q.substring(0, 200) : q);
        if (!mounted || n != tour) return;
        setState(() { props = r; msg = r.isEmpty ? 'Adresse introuvable : complète à la main.' : ''; });
      } catch (_) {
        if (mounted && n == tour) setState(() { props = []; msg = 'Recherche d’adresse indisponible : complète à la main.'; });
      }
    });
  }

  void prendre(int i) {
    final a = props[i];
    if (a.rue.isNotEmpty) widget.rue.text = a.rue;
    widget.cp.text = a.cp;
    widget.ville.text = a.ville;
    setState(() { props = []; trouvee = true; msg = ''; });
    widget.change?.call();
  }

  @override
  Widget build(BuildContext context) {
    final cp = widget.champ(widget.cp, 'Code postal', clavier: TextInputType.number, change: (_) => widget.change?.call());
    final ville = widget.champ(widget.ville, 'Ville', change: (_) => widget.change?.call());
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      widget.champ(widget.rue, widget.libRue, change: tape),
      if (props.isNotEmpty)
        PucesVertes([for (final a in props) (t: a.rue.isEmpty ? a.ville : a.rue, s: '${a.cp} ${a.rue.isEmpty ? '' : a.ville}'.trim())], onTap: prendre, aLaMain: () => setState(() { props = []; main = true; })),
      if (props.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Un clic remplit la rue, le code postal et la ville.', style: texte(12, c: kG))),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(msg, style: texte(12, c: kG))),
      widget.large
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: cp), const SizedBox(width: 10), Expanded(flex: 2, child: ville)])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [cp, ville]),
      if (trouvee) const BandeauOk('Adresse trouvée dans la Base Adresse Nationale'),
    ]);
  }
}

/// « 12 rue X, 85000 Ville » → (rue, cp, ville)
({String rue, String cp, String ville}) couperAdresse(String v) {
  final t = v.replaceAll(RegExp(r'\s+'), ' ').trim();
  final m = RegExp(r'^(.*?)[\s,]*\b(\d{5})\b[\s,]*(.*)$').firstMatch(t);
  if (m == null) return (rue: t, cp: '', ville: '');
  return (rue: m[1]!.trim(), cp: m[2]!, ville: m[3]!.trim());
}

String joindreAdresse(String rue, String cp, String ville) => [rue.trim(), '${cp.trim()} ${ville.trim()}'.trim()].where((x) => x.isNotEmpty).join(', ');
