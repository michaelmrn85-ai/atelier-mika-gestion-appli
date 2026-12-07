import 'package:flutter/material.dart';
import 'theme.dart';

/// Produits V2 : fiches vides (Impression de documents, Support com', Éphémère), prêtes à être remplies.
/// Rien n'est lu du catalogue actuel (le référencement change pour 2027) et rien n'est enregistré : les prix saisis ne vivent que dans l'écran.
/// Popup : P. achat HT, taux de marge et P. vente TTC se saisissent, le reste se calcule au centime (TTC de référence, HT = TTC / 1,2).
class ProduitsV2 extends StatefulWidget {
  const ProduitsV2({super.key});
  @override
  State<ProduitsV2> createState() => _ProduitsV2State();
}

const _plages = ['1 à 9 ex.', '10 à 99 ex.', '100 à 499 ex.', '500 à 999 ex.', '1000 ex. et +'];
double _r2(double n) => (n * 100).roundToDouble() / 100;
double? _num(String s) => double.tryParse(s.replaceAll(',', '.').replaceAll(RegExp(r'[^\d.\-]'), ''));
String _eur(double? n) => n == null ? '—' : '${_r2(n).toStringAsFixed(2).replaceAll('.', ',')} €';
String _saisie(double? n, {int d = 2}) => n == null ? '' : (d == 1 ? ((n * 10).round() / 10).toString() : _r2(n).toStringAsFixed(2)).replaceAll('.', ',').replaceAll(RegExp(r',0$'), '');
double? _depuisMarge(double? pa, double? m) => pa == null || m == null || m < 0 || m >= 100 ? null : _r2(_r2(pa / (1 - m / 100)) * 1.2);
double? _margeDe(double? pa, double? ttc) {
  if (pa == null || ttc == null) return null;
  final ht = _r2(ttc / 1.2);
  return ht > 0 ? (ht - pa) / ht * 100 : null;
}

class _Lig {
  String nom;
  double? pa, m, ttc;
  bool actif;
  _Lig({this.nom = '', this.pa, this.m, this.ttc, this.actif = true});
}

class _ProduitsV2State extends State<ProduitsV2> {
  String fiche = 'impression', format = 'A5 / A4', filtre = 'tous', msg = '';
  String? selK; // tablette : palier choisi (clé de la liste)
  int selI = 0;
  final Map<String, List<_Lig?>> d = {};
  List<_Lig?> _l(String k) => d.putIfAbsent(k, () => []);

  Widget _chip(String t, bool on, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(right: 8, bottom: 6),
      child: ChoiceChip(label: Text(t, style: texte(13, c: on ? kV : kN, w: FontWeight.w700)), selected: on, selectedColor: kN, backgroundColor: Colors.white, showCheckmark: false, onSelected: (_) => f()));

  Future<void> _ouvrir(String k, int i, String titre, String lib, {required bool libre, bool eph = false}) async {
    final ex = i < _l(k).length ? _l(k)[i] : null;
    final l = _Lig(nom: ex?.nom ?? '', pa: ex?.pa, m: ex?.m, ttc: ex?.ttc, actif: ex?.actif ?? true);
    final res = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, backgroundColor: Colors.white, shape: const RoundedRectangleBorder(side: BorderSide(color: kN, width: 2), borderRadius: BorderRadius.vertical(top: Radius.circular(22))), builder: (_) => _Popup(l, titre, lib, libre, eph));
    if (res == true) {
      setState(() {
        final L = _l(k);
        while (L.length <= i) {
          L.add(null);
        }
        L[i] = l;
        msg = 'Prix gardé dans cet écran seulement : rien n’est enregistré, ni sur le site ni dans l’appli.';
      });
    }
  }

  Widget _ligne(String lib, _Lig? l, VoidCallback f, {Widget? statut}) => GestureDetector(
      onTap: f,
      child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT))),
          child: Row(children: [
            Expanded(flex: 3, child: Text(lib, style: texte(13.5, w: FontWeight.w700))),
            if (statut != null) statut,
            Expanded(flex: 2, child: Text(_eur(l?.pa), textAlign: TextAlign.right, style: texte(13))),
            Expanded(flex: 2, child: Text(l?.m == null ? '—' : '${_saisie(l!.m, d: 1)} %', textAlign: TextAlign.right, style: texte(13))),
            Expanded(flex: 2, child: Text(_eur(l?.ttc), textAlign: TextAlign.right, style: texte(13.5, w: FontWeight.w800))),
          ])));

  Widget _tete(String a) => Container(
      padding: const EdgeInsets.only(bottom: 6),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT, width: 1.5))),
      child: Row(children: [
        Expanded(flex: 3, child: Text(a, style: texte(11.5, c: kG, w: FontWeight.w700))),
        Expanded(flex: 2, child: Text('Achat HT', textAlign: TextAlign.right, style: texte(11.5, c: kG, w: FontWeight.w700))),
        Expanded(flex: 2, child: Text('Marge', textAlign: TextAlign.right, style: texte(11.5, c: kG, w: FontWeight.w700))),
        Expanded(flex: 2, child: Text('Vente TTC', textAlign: TextAlign.right, style: texte(11.5, c: kG, w: FontWeight.w700))),
      ]));

  Widget _carte(List<Widget> c) => Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kT)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: c));

  static String _plageRef(String p) => p.replaceAll(' ex. et +', '+').replaceAll(' ex.', '').replaceAll(' à ', '-');

  Widget _rangee(String ref, String reste, _Lig? l, VoidCallback f, {bool dernier = false}) => GestureDetector(
      onTap: f,
      child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(border: dernier ? null : const Border(bottom: BorderSide(color: Color(0xFFDFE4DB)))),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text.rich(TextSpan(style: texte(13.5), children: [TextSpan(text: ref, style: texte(13.5, w: FontWeight.w800)), TextSpan(text: ' · $reste')])),
            Text(_eur(l?.ttc), style: texte(13.5, w: l?.ttc == null ? FontWeight.w500 : FontWeight.w800)),
          ])));

  Widget _palier(String mode, String titreTxt) {
    final k = 'I|$mode|$format';
    final code = mode == 'N&B' ? 'NB' : 'CO';
    final suf = format == 'A3' ? '-A3' : '';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(0, 2, 0, 8), child: Text(titreTxt.toUpperCase(), style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3))),
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          for (var i = 0; i < _plages.length; i++)
            _rangee('IMP-$code-${_plageRef(_plages[i])}$suf', _plages[i].replaceAll(' ex. et +', ' et +').replaceAll(' ex.', ''), i < _l(k).length ? _l(k)[i] : null,
                () => _ouvrir(k, i, 'IMP-$code-${_plageRef(_plages[i])}$suf', mode == 'N&B' ? 'Noir et blanc' : 'Couleur', libre: false), dernier: i == _plages.length - 1),
        ]),
      ),
    ]);
  }

  Widget _liste(String k, String titreTxt, String bouton, bool eph) {
    final L = [for (var i = 0; i < _l(k).length; i++) if (_l(k)[i] != null && (!eph || filtre == 'tous' || (filtre == 'actifs') == _l(k)[i]!.actif)) i];
    return _carte([
      Row(children: [
        Expanded(child: Text(titreTxt, style: titre(16))),
        GestureDetector(onTap: () => _ouvrir(k, _l(k).length, '', '', libre: true, eph: eph), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(10)), child: Text(bouton, style: texte(13, w: FontWeight.w800)))),
      ]),
      const SizedBox(height: 8),
      if (L.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text('Aucune ligne pour l’instant.', style: texte(13, c: kG))) else ...[
        _tete(eph ? 'Produit' : 'Lot'),
        for (final i in L)
          _ligne(_l(k)[i]!.nom.isEmpty ? '(sans nom)' : _l(k)[i]!.nom, _l(k)[i], () => _ouvrir(k, i, '', '', libre: true, eph: eph)),
      ],
    ]);
  }

  /// Version tablette (maquette T05) : tableaux des paliers à gauche, éditeur de prix à droite
  Widget _tablette() {
    Widget tete() => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: const BoxDecoration(color: kN, borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
          child: Row(children: [
            for (final e in [('Référence', 14), ('Palier', 10), ('P. vente TTC', 10)]) Expanded(flex: e.$2, child: Text(e.$1, style: texte(12, c: Colors.white, w: FontWeight.w700).copyWith(letterSpacing: .4))),
          ]),
        );
    Widget tableau(String mode, String titreTxt) {
      final k = 'I|$mode|$format';
      final code = mode == 'N&B' ? 'NB' : 'CO';
      final suf = format == 'A3' ? '-A3' : '';
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(titreTxt.toUpperCase(), style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3))),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(14)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            tete(),
            for (var i = 0; i < _plages.length; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() {
                  selK = k;
                  selI = i;
                  msg = '';
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  decoration: BoxDecoration(color: selK == k && selI == i ? const Color(0xFFF1FAEA) : Colors.white, border: const Border(bottom: BorderSide(color: Color(0xFFDFE4DB)))),
                  child: Row(children: [
                    Expanded(flex: 14, child: Text('IMP-$code-${_plageRef(_plages[i])}$suf', style: texte(13.5, w: FontWeight.w800))),
                    Expanded(flex: 10, child: Text(_plages[i].replaceAll(' ex. et +', ' et +').replaceAll(' ex.', ''), style: texte(13.5))),
                    Expanded(flex: 10, child: Text(_eur(i < _l(k).length ? _l(k)[i]?.ttc : null), style: texte(13.5, w: FontWeight.w700))),
                  ]),
                ),
              ),
          ]),
        ),
      ]);
    }

    Widget editeur() {
      if (selK == null) {
        return Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
            child: Text('Choisis un palier dans le tableau.', textAlign: TextAlign.center, style: texte(13.5, c: kG, w: FontWeight.w600)));
      }
      final parts = selK!.split('|');
      final code = parts[1] == 'N&B' ? 'NB' : 'CO';
      final suf = parts[2] == 'A3' ? '-A3' : '';
      final ex = selI < _l(selK!).length ? _l(selK!)[selI] : null;
      return _EditeurPrix(
        key: ValueKey('$selK-$selI'),
        l: _Lig(pa: ex?.pa, m: ex?.m, ttc: ex?.ttc),
        ref: 'IMP-$code-${_plageRef(_plages[selI])}$suf',
        lib: parts[1] == 'N&B' ? 'Noir et blanc' : 'Couleur',
        onValide: (l) => setState(() {
          final L = _l(selK!);
          while (L.length <= selI) {
            L.add(null);
          }
          L[selI] = l;
          msg = 'Prix gardé dans cet écran seulement : rien n’est enregistré, ni sur le site ni dans l’appli.';
        }),
      );
    }

    return Scaffold(
      backgroundColor: kFond,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Produits V2', style: titre(25)),
                Container(width: 48, height: 4, margin: const EdgeInsets.fromLTRB(0, 7, 0, 5), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2))),
                Text('Fiches de prix : achat HT, marge, vente TTC', style: texte(13, c: kG)),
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
              child: Row(children: [
                for (final f in const [['impression', 'Impression de documents'], ['supports', 'Support com’'], ['ephemere', 'Éphémère']])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        fiche = f[0];
                        msg = '';
                      }),
                      child: Container(height: 36, alignment: Alignment.center, margin: EdgeInsets.only(right: f[0] == 'ephemere' ? 0 : 2), decoration: BoxDecoration(color: fiche == f[0] ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)), child: Text(f[1], style: texte(13, c: fiche == f[0] ? Colors.white : kG, w: fiche == f[0] ? FontWeight.w800 : FontWeight.w600))),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: fiche == 'impression'
                  ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: ListView(padding: EdgeInsets.zero, children: [
                          Wrap(children: [for (final f in const ['A5 / A4', 'A3']) _chip(f, format == f, () => setState(() {
                                    format = f;
                                    selK = null;
                                  }))]),
                          tableau('N&B', 'Impression noir et blanc'),
                          const SizedBox(height: 10),
                          tableau('Couleur', 'Impression couleur'),
                        ]),
                      ),
                      const SizedBox(width: 14),
                      SizedBox(width: 330, child: ListView(padding: EdgeInsets.zero, children: [editeur(), if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(msg, style: texte(13, w: FontWeight.w700)))])),
                    ])
                  : Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: ListView(padding: EdgeInsets.zero, children: [
                          if (fiche == 'supports') ...[
                            Text('Fiche vide. Un lot = une ligne.', style: texte(13, c: kG)),
                            const SizedBox(height: 10),
                            _liste('S|lots', 'Lots', '+ Ajouter un lot', false),
                          ] else ...[
                            Text('Actif ou non sur l’appli et le site. Fiche vide.', style: texte(13, c: kG)),
                            const SizedBox(height: 10),
                            Wrap(children: [for (final f in const [['tous', 'Tous'], ['actifs', 'Actifs'], ['inactifs', 'Non actifs']]) _chip(f[1], filtre == f[0], () => setState(() => filtre = f[0]))]),
                            _liste('E|eph', 'Produits éphémères', '+ Ajouter un produit', true),
                          ],
                          if (msg.isNotEmpty) Text(msg, style: texte(13, w: FontWeight.w700)),
                        ]),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery.of(context).size.width >= 700 ? _tablette() : _phone();

  Widget _phone() => Scaffold(
        backgroundColor: kFond,
        appBar: BarreHaut('Produits', sous: 'Fiches de prix', actions: [
          Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.notifications_none, color: Colors.white, size: 24),
            Positioned(right: -1, top: -1, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2)))),
          ]),
        ]),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              for (final f in const [['impression', 'Documents'], ['supports', 'Support com’'], ['ephemere', 'Éphémère']])
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      fiche = f[0];
                      msg = '';
                    }),
                    child: Container(height: 36, alignment: Alignment.center, margin: EdgeInsets.only(right: f[0] == 'ephemere' ? 0 : 2), decoration: BoxDecoration(color: fiche == f[0] ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)), child: Text(f[1], style: texte(13, c: fiche == f[0] ? Colors.white : kG, w: fiche == f[0] ? FontWeight.w800 : FontWeight.w600))),
                  ),
                ),
            ]),
          ),
          if (fiche == 'impression') ...[
            Wrap(children: [for (final f in const ['A5 / A4', 'A3']) _chip(f, format == f, () => setState(() => format = f))]),
            const SizedBox(height: 4),
            _palier('N&B', 'Impression noir et blanc'),
            _palier('Couleur', 'Impression couleur'),
          ] else if (fiche == 'supports') ...[
            Text('Fiche vide. Un lot = une ligne.', style: texte(13, c: kG)),
            const SizedBox(height: 10),
            _liste('S|lots', 'Lots', '+ Ajouter un lot', false),
          ] else ...[
            Text('Actif ou non sur l’appli et le site. Fiche vide.', style: texte(13, c: kG)),
            const SizedBox(height: 10),
            Wrap(children: [for (final f in const [['tous', 'Tous'], ['actifs', 'Actifs'], ['inactifs', 'Non actifs']]) _chip(f[1], filtre == f[0], () => setState(() => filtre = f[0]))]),
            _liste('E|eph', 'Produits éphémères', '+ Ajouter un produit', true),
          ],
          if (msg.isNotEmpty) Text(msg, style: texte(13, w: FontWeight.w700)),
        ]),
      );
}

class _Popup extends StatefulWidget {
  final _Lig l;
  final String titreProd, lib;
  final bool libre, eph;
  const _Popup(this.l, this.titreProd, this.lib, this.libre, this.eph);
  @override
  State<_Popup> createState() => _PopupState();
}

class _PopupState extends State<_Popup> {
  late final nom = TextEditingController(text: widget.l.nom);
  late final pa = TextEditingController(text: _saisie(widget.l.pa));
  late final m = TextEditingController(text: _saisie(widget.l.m, d: 1));
  late final ttc = TextEditingController(text: _saisie(widget.l.ttc));
  String err = '';

  void _recalc(String qui) {
    final l = widget.l;
    if (qui == 'pa') {
      l.pa = _num(pa.text);
      if (l.m != null) { l.ttc = _depuisMarge(l.pa, l.m); ttc.text = _saisie(l.ttc); } else if (l.ttc != null) { l.m = _margeDe(l.pa, l.ttc); m.text = _saisie(l.m, d: 1); }
    } else if (qui == 'm') {
      l.m = _num(m.text);
      if (l.pa != null) { l.ttc = _depuisMarge(l.pa, l.m); ttc.text = _saisie(l.ttc); }
    } else {
      l.ttc = _num(ttc.text);
      if (l.pa != null) { l.m = _margeDe(l.pa, l.ttc); m.text = _saisie(l.m, d: 1); }
    }
    setState(() {});
  }

  Widget _champ(TextEditingController c, String qui, String suf) => SizedBox(
      width: 130,
      child: TextField(
          controller: c,
          onChanged: (_) => _recalc(qui),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textAlign: TextAlign.right,
          style: texte(15, w: FontWeight.w800),
          decoration: InputDecoration(isDense: true, suffixText: suf, filled: true, fillColor: const Color(0xFFF7FFF0), border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kV, width: 2)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kV, width: 2)))));

  Widget _grille(String lib, Widget champ) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(lib, style: texte(12.5, c: kG, w: FontWeight.w600)), const SizedBox(height: 4), champ]));

  Widget _saisieChamp(TextEditingController c, String qui, String hint) => TextField(
        controller: c,
        onChanged: (_) => _recalc(qui),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: texte(14.5),
        decoration: InputDecoration(isDense: true, hintText: hint, hintStyle: texte(14.5, c: kG), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 1.5))),
      );

  Widget _lecture(String v, String hint) => Container(
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: const Color(0xFFF4F6F2), border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5), borderRadius: BorderRadius.circular(12)),
        child: Text(v.isEmpty ? hint : v, style: texte(14.5, c: v.isEmpty ? kG : kN)),
      );

  Widget _l(String t, Widget v) => Container(padding: const EdgeInsets.symmetric(vertical: 8), decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT))), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Flexible(child: Text(t, style: texte(14.5))), v]));

  @override
  Widget build(BuildContext context) {
    final l = widget.l, ht = l.ttc == null ? null : _r2(l.ttc! / 1.2);
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16, 18, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!widget.libre) ...[
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(widget.titreProd, style: titre(17)),
              Container(constraints: const BoxConstraints(minHeight: 22), padding: const EdgeInsets.symmetric(horizontal: 9), alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFF1FAEA), borderRadius: BorderRadius.circular(99), border: Border.all(color: kV)), child: Text(widget.lib, style: texte(11.5, c: kN, w: FontWeight.w700))),
            ]),
            const SizedBox(height: 9),
            Row(children: [_grille('P. achat HT', _saisieChamp(pa, 'pa', '0,00 €')), const SizedBox(width: 8), _grille('Marge (modifiable)', _saisieChamp(m, 'm', '0,00 %'))]),
            const SizedBox(height: 9),
            Row(children: [
              _grille('Coefficient', _lecture(l.m == null || l.m! >= 100 ? '' : (1 / (1 - l.m! / 100)).toStringAsFixed(2).replaceAll('.', ','), '0,00')),
              const SizedBox(width: 8),
              _grille('P. vente HT', _lecture(ht == null ? '' : _eur(ht), '0,00 €')),
            ]),
            const SizedBox(height: 9),
            Row(children: [_grille('Coef. de vente', _lecture('1,20', '0,00')), const SizedBox(width: 8), _grille('P. vente TTC', _saisieChamp(ttc, 'ttc', '0,00 €'))]),
          ] else ...[
            Row(children: [Expanded(child: Text('Prix du produit', style: titre(19))), IconButton(onPressed: () => Navigator.pop(context, false), icon: const Icon(Icons.close))]),
            TextField(controller: nom, onChanged: (v) => l.nom = v.trim(), decoration: InputDecoration(labelText: widget.eph ? 'Nom du produit éphémère' : 'Nom du lot', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))), style: texte(15)),
            if (widget.eph) SwitchListTile(contentPadding: EdgeInsets.zero, value: l.actif, activeColor: kN, title: Text('Actif sur l’appli et le site', style: texte(14)), onChanged: (v) => setState(() => l.actif = v)),
            _l('P. achat HT', _champ(pa, 'pa', '€')),
            _l('Taux de marge', _champ(m, 'm', '%')),
            _l('Coefficient (achat → vente HT)', Text(l.m == null || l.m! >= 100 ? '—' : (1 / (1 - l.m! / 100)).toStringAsFixed(2).replaceAll('.', ','), style: texte(14.5, w: FontWeight.w800))),
            _l('P. vente HT', Text(_eur(ht), style: texte(14.5, w: FontWeight.w800))),
            _l('Coefficient (HT → TTC)', Text('1,20', style: texte(14.5, w: FontWeight.w800))),
            _l('P. vente TTC', _champ(ttc, 'ttc', '€')),
            const SizedBox(height: 8),
            Text('Les cases au contour vert se modifient. Le reste se calcule, arrondi au centime.', style: texte(12.5, c: kG)),
          ],
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err, style: texte(13, c: const Color(0xFFB3261E)))),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: GestureDetector(
                    onTap: () => Navigator.pop(context, false),
                    child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 1.5)), child: Text('Annuler', style: titre(15))))),
            const SizedBox(width: 10),
            Expanded(
                flex: 2,
                child: GestureDetector(
                    onTap: () {
                      if (widget.libre && l.nom.isEmpty) { setState(() => err = 'Indiquez le nom.'); return; }
                      if (l.ttc == null || l.ttc! <= 0) { setState(() => err = 'Indiquez le prix de vente TTC (ou le prix d’achat et le taux de marge).'); return; }
                      Navigator.pop(context, true);
                    },
                    child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(14)), child: Text('Valider', style: titre(15))))),
          ]),
        ]),
      ),
    );
  }
}


/// Éditeur de prix du volet de droite (tablette, maquette T05) : mêmes calculs que la fenêtre du téléphone
class _EditeurPrix extends StatefulWidget {
  final _Lig l;
  final String ref, lib;
  final void Function(_Lig) onValide;
  const _EditeurPrix({super.key, required this.l, required this.ref, required this.lib, required this.onValide});
  @override
  State<_EditeurPrix> createState() => _EditeurPrixState();
}

class _EditeurPrixState extends State<_EditeurPrix> {
  late final pa = TextEditingController(text: _saisie(widget.l.pa));
  late final m = TextEditingController(text: _saisie(widget.l.m, d: 1));
  late final ttc = TextEditingController(text: _saisie(widget.l.ttc));
  String err = '';

  void _recalc(String qui) {
    final l = widget.l;
    if (qui == 'pa') {
      l.pa = _num(pa.text);
      if (l.m != null) {
        l.ttc = _depuisMarge(l.pa, l.m);
        ttc.text = _saisie(l.ttc);
      } else if (l.ttc != null) {
        l.m = _margeDe(l.pa, l.ttc);
        m.text = _saisie(l.m, d: 1);
      }
    } else if (qui == 'm') {
      l.m = _num(m.text);
      if (l.pa != null) {
        l.ttc = _depuisMarge(l.pa, l.m);
        ttc.text = _saisie(l.ttc);
      }
    } else {
      l.ttc = _num(ttc.text);
      if (l.pa != null) {
        l.m = _margeDe(l.pa, l.ttc);
        m.text = _saisie(l.m, d: 1);
      }
    }
    setState(() {});
  }

  Widget _champ(String lib, TextEditingController c, String qui, String hint) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(lib, style: texte(12.5, c: kG, w: FontWeight.w600)),
        const SizedBox(height: 4),
        TextField(
          controller: c,
          onChanged: (_) => _recalc(qui),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: texte(14.5),
          decoration: InputDecoration(isDense: true, hintText: hint, hintStyle: texte(14.5, c: kG), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 1.5))),
        ),
      ]);

  Widget _lecture(String lib, String v, String hint) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(lib, style: texte(12.5, c: kG, w: FontWeight.w600)),
        const SizedBox(height: 4),
        Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(color: const Color(0xFFF4F6F2), border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5), borderRadius: BorderRadius.circular(12)),
          child: Text(v.isEmpty ? hint : v, style: texte(14.5, c: v.isEmpty ? kG : kN)),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final l = widget.l, ht = l.ttc == null ? null : _r2(l.ttc! / 1.2);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(widget.ref, style: titre(18)),
          Container(constraints: const BoxConstraints(minHeight: 22), padding: const EdgeInsets.symmetric(horizontal: 9), alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFF1FAEA), borderRadius: BorderRadius.circular(99), border: Border.all(color: kV)), child: Text(widget.lib, style: texte(11.5, c: kN, w: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        _champ('P. achat HT', pa, 'pa', '0,00 €'),
        const SizedBox(height: 9),
        _champ('Taux de marge (modifiable)', m, 'm', '0,00 %'),
        const SizedBox(height: 9),
        _lecture('Coefficient', l.m == null || l.m! >= 100 ? '' : (1 / (1 - l.m! / 100)).toStringAsFixed(2).replaceAll('.', ','), '0,00'),
        const SizedBox(height: 9),
        _lecture('P. vente HT', ht == null ? '' : _eur(ht), '0,00 €'),
        const SizedBox(height: 9),
        _champ('P. vente TTC (référence)', ttc, 'ttc', '0,00 €'),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: texte(13, c: const Color(0xFFB3261E)))),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () {
            if (l.ttc == null || l.ttc! <= 0) {
              setState(() => err = 'Indiquez le prix de vente TTC (ou le prix d’achat et le taux de marge).');
              return;
            }
            setState(() => err = '');
            widget.onValide(l);
          },
          child: Container(height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)), child: Text('Valider le prix', style: texte(14, w: FontWeight.w800))),
        ),
      ]),
    );
  }
}
