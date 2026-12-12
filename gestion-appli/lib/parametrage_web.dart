import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';

/// Paramétrage : les mêmes rubriques que la Gestion web, lues en direct sur le serveur (aucune copie dans l'appli).
/// Horaires et retraits · Signatures · Site et appli (annonces) · Thèmes · Événement.
class PanneauParam extends StatefulWidget {
  final String cle;
  const PanneauParam(this.cle, {super.key});
  @override
  State<PanneauParam> createState() => _PanneauState();
}

class _PanneauState extends State<PanneauParam> {
  dynamic data;
  String? err;
  bool charge = false;

  static const _jours = ['Dimanche', 'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];
  static const _ordre = [1, 2, 3, 4, 5, 6, 0];

  @override
  void initState() {
    super.initState();
    _charger();
  }

  String get _chemin => switch (widget.cle) {
        'horaires' => '/caisse/api/horaires',
        'signatures' => '/caisse/api/signatures',
        'annonces' => '/api/appli/admin/annonces',
        'themes' => '/api/site/admin/themes',
        _ => '/api/appli/admin/evenement',
      };

  Future<void> _charger() async {
    final r = await Api.get(_chemin);
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r.ok) {
        data = r.json;
        err = null;
      } else {
        data = null;
        err = r.erreur;
      }
    });
  }

  static String _t(dynamic v) => v == null ? '' : '$v';
  static Map _m(dynamic v) => v is Map ? v : const {};
  static List _l(dynamic v) => v is List ? v : const [];
  static String _h(num m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toInt().toString().padLeft(2, '0')}';

  Widget _lig(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: Text(a, style: texte(13, w: FontWeight.w700))),
          Expanded(flex: 3, child: Text(b.isEmpty ? '—' : b, textAlign: TextAlign.right, style: texte(13, c: kG))),
        ]),
      );

  List<Widget> _horaires() {
    final h = _m(data), sem = _m(h['semaine']);
    final fer = _l(h['fermetures']);
    return [
      titre27('Horaires de la semaine'),
      carte27(Column(children: [
        for (final d in _ordre)
          _lig(_jours[d], () {
            final pl = _l(sem['$d']);
            return pl.isEmpty ? 'Fermé' : pl.map((r) => r is List && r.length >= 2 ? '${_h(r[0] as num)} – ${_h(r[1] as num)}' : '').where((e) => e.isNotEmpty).join(' · ');
          }()),
      ])),
      titre27('Fermetures prévues'),
      carte27(fer.isEmpty
          ? Text('Aucune fermeture prévue.', style: texte(13, c: kG))
          : Column(children: [
              for (final f in fer)
                _lig(_t(_m(f)['debut']) == _t(_m(f)['fin']) ? _t(_m(f)['debut']) : '${_t(_m(f)['debut'])} → ${_t(_m(f)['fin'])}', _t(_m(f)['motif'])),
            ])),
      Text('Les horaires se modifient dans la Gestion web : ils alimentent le site, l’appli, les créneaux de retrait et les mails.', style: texte(11.5, c: kG)),
    ];
  }

  List<Widget> _signatures() {
    final l = _l(_m(data)['signatures']);
    return [
      titre27('Signatures des mails'),
      carte27(l.isEmpty
          ? Text('Aucune signature.', style: texte(13, c: kG))
          : Column(children: [for (final s in l) _lig(_t(_m(s)['nom']).isEmpty ? _t(_m(s)['id']) : _t(_m(s)['nom']), _t(_m(s)['adresse']).isEmpty ? _t(_m(s)['email']) : _t(_m(s)['adresse']))])),
      Text('Les signatures se modifient dans la Gestion web.', style: texte(11.5, c: kG)),
    ];
  }

  List<Widget> _annonces() {
    final j = _m(data), l = _l(j['annonces']);
    return [
      titre27('Ligne d’annonce de l’appli'),
      carte27(l.isEmpty
          ? Text('Aucune annonce.', style: texte(13, c: kG))
          : Column(children: [
              for (final a in l)
                _lig(_t(_m(a)['id']) == _t(j['enCours']) ? 'En ligne' : [_t(_m(a)['du']), _t(_m(a)['au'])].where((e) => e.isNotEmpty).join(' → '), _t(_m(a)['texte'])),
            ])),
      Text('Les annonces se créent et se programment dans la Gestion web.', style: texte(11.5, c: kG)),
    ];
  }

  List<Widget> _themes() {
    final j = _m(data), l = _l(j['themes']);
    return [
      titre27('Thèmes de saison'),
      carte27(l.isEmpty
          ? Text('Aucun thème.', style: texte(13, c: kG))
          : Column(children: [
              for (final t in l)
                _lig('${_t(_m(t)['cle']) == _t(j['enCours']) ? 'En ligne · ' : ''}${_t(_m(t)['nom'])}', _t(_m(t)['message'])),
            ])),
      Text('Les thèmes se règlent dans la Gestion web.', style: texte(11.5, c: kG)),
    ];
  }

  List<Widget> _evenement() {
    final e = _m(_m(data)['evenement']);
    final cles = ['titre', 'nom', 'texte', 'message', 'du', 'au', 'debut', 'fin', 'lien'];
    final lignes = [for (final k in cles) if (_t(e[k]).isNotEmpty) _lig(k[0].toUpperCase() + k.substring(1), _t(e[k]))];
    return [
      titre27('Événement'),
      carte27(lignes.isEmpty ? Text('Aucun événement en cours.', style: texte(13, c: kG)) : Column(children: lignes)),
      Text('L’événement se règle dans la Gestion web.', style: texte(11.5, c: kG)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!charge) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: kN)));
    if (err != null) return Padding(padding: const EdgeInsets.all(14), child: Text(err!, style: texte(13, c: Colors.red)));
    final c = switch (widget.cle) {
      'horaires' => _horaires(),
      'signatures' => _signatures(),
      'annonces' => _annonces(),
      'themes' => _themes(),
      _ => _evenement(),
    };
    return RefreshIndicator(color: kN, onRefresh: _charger, child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 90), children: c));
  }
}
