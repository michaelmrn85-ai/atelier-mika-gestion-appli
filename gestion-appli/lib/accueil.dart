import 'dart:async';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'data.dart';
import 'alerte.dart';

/// Page de départ : le chiffre d'affaires du jour (ventes encaissées aujourd'hui, TTC), hier, le mois, les modes de paiement, ce qui attend.
class Accueil extends StatefulWidget {
  const Accueil({super.key});
  @override
  State<Accueil> createState() => _AccueilState();
}

class _AccueilState extends State<Accueil> {
  Map d = {};
  int visiteurs = 0;
  List<double> serie = [];
  bool charge = false;
  String? err;
  Timer? t;

  static const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
  static const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
  @override
  void initState() {
    super.initState();
    _charger();
    t = Timer.periodic(const Duration(seconds: 30), (_) => _charger());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/finance/accueil');
    final v = await Api.get('/api/trafic/live');
    final st = await Api.get('/api/stats/resume?jours=7');
    if (!mounted) return;
    if (st.ok && st.json is Map && st.json['serie'] is List) serie = [for (final x in st.json['serie'] as List) if (x is Map) _num(x['visiteurs'])];
    if (v.ok && v.json is Map && v.json['enLigne'] is List) visiteurs = (v.json['enLigne'] as List).length;
    if (r.ok && r.json is Map && r.json['aujourdhui'] is Map) {
      setState(() {
        d = r.json as Map;
        charge = true;
        err = null;
      });
    } else {
      setState(() {
        charge = true;
        err = r.erreur;
      });
    }
  }

  static double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v'.replaceAll(',', '.')) ?? 0;
  static String _eur(double n) {
    final s = (n.abs()).toStringAsFixed(2).replaceAll('.', ',');
    final p = s.split(',');
    final e = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ');
    return '${n < 0 ? '-' : ''}$e,${p[1]} €';
  }

  Map _m(dynamic v) => v is Map ? v : {};

  static const _bord = Color(0xFFDFE4DB);

  Widget _carte(Widget c, {VoidCallback? onTap, EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 14, vertical: 12)}) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: pad,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _bord, width: 1.5)),
          child: c,
        ),
      );

  Widget _petit(String l, String v, int onglet) => Expanded(
        child: _carte(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l, style: texte(11.5, c: kG, w: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(v, style: titre(24)),
          ]),
          pad: const EdgeInsets.all(12),
          onTap: () => Alertes.onglet.value = onglet,
        ),
      );

  Widget _badge(String t, Color fond, Color texteC, {Color? bord}) => Container(
        constraints: const BoxConstraints(minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(99), border: bord == null ? null : Border.all(color: bord)),
        child: Text(t, style: texte(11.5, c: texteC, w: FontWeight.w700)),
      );

  Widget _ligne(String pastille, String titreL, String detail, Widget fin, int onglet, {bool noir = true}) => _carte(
        Row(children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: noir ? kN : const Color(0xFFF1FAEA), shape: BoxShape.circle, border: noir ? null : Border.all(color: kN, width: 1.5)),
            child: Text(pastille, style: titre(pastille.length > 1 && !noir ? 16 : 17, c: noir ? kV : kN)),
          ),
          const SizedBox(width: 10),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titreL, style: texte(14, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(detail, style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          const SizedBox(width: 8),
          fin,
        ]),
        onTap: () => Alertes.onglet.value = onglet,
      );

  /// Version tablette (maquette T00) : bandeau, titre + recherche, 3 chiffres, « À traiter » et « Trafic du jour »
  Widget _tablette(String jour, double ca, List aFaire, List chats, bool rien) {
    Widget rang(String t, Widget fin, int onglet) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Alertes.onglet.value = onglet,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _bord))),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(child: Text(t, style: texte(13.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 8),
              fin,
            ]),
          ),
        );
    Widget etiquette(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(t.toUpperCase(), style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)));
    return Scaffold(
      backgroundColor: kFond,
      body: !charge
          ? const Center(child: CircularProgressIndicator(color: kN))
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (aFaire.isNotEmpty) ...[
                    GestureDetector(
                      onTap: () => Alertes.onglet.value = 3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)),
                        child: Text('Nouvelle commande ${aFaire.first.appli ? 'de l’appli' : 'du site'} · ${aFaire.first.ref}', style: texte(13, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Aujourd’hui', style: titre(25)),
                      Container(width: 48, height: 4, margin: const EdgeInsets.fromLTRB(0, 7, 0, 5), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2))),
                      Text('$jour · page de départ', style: texte(13, c: kG)),
                    ]),
                    Row(children: [
                      GestureDetector(
                        onTap: () => Alertes.onglet.value = 3,
                        child: Container(
                          width: 200,
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5)),
                          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Text('Rechercher', style: texte(13.5, c: kG)),
                            const Icon(Icons.search, size: 18, color: kG),
                          ]),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Stack(clipBehavior: Clip.none, children: [
                        const Icon(Icons.notifications_none, size: 24, color: kN),
                        if (rien == false)
                          Positioned(right: -2, top: -2, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kFond, width: 2)))),
                      ]),
                    ]),
                  ]),
                  const SizedBox(height: 14),
                  IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(
                      flex: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                        decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Ventes encaissées aujourd’hui · TTC', style: texte(12.5, c: const Color(0xFFC9D2C4), w: FontWeight.w600)),
                          Text(_eur(ca), style: titre(38, c: kV)),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(flex: 10, child: Row(children: [_petit('Commandes à faire', '${aFaire.length}', 3)])),
                    const SizedBox(width: 14),
                    Expanded(flex: 10, child: Row(children: [_petit('Messages non lus', '${chats.length}', 7)])),
                  ])),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: _carte(
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            etiquette('À traiter'),
                            Expanded(
                              child: ListView(padding: EdgeInsets.zero, children: [
                                if (rien) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Rien à traiter pour l’instant.', style: texte(13.5, c: kG, w: FontWeight.w600))),
                                for (final c in aFaire.take(8)) rang('${c.ref} · ${c.nom}', _badge('Nouveau', kV, kN), 3),
                                for (final c in chats) rang('Message · ${c.nom}', _badge('${c.nonLus}', kN, Colors.white), 7),
                              ]),
                            ),
                          ]),
                          pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _carte(
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            etiquette('Trafic du jour'),
                            const SizedBox(height: 6),
                            Text('$visiteurs visiteur${visiteurs > 1 ? 's' : ''} en ce moment · 7 derniers jours', style: texte(12.5, c: kG)),
                            const SizedBox(height: 8),
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(color: const Color(0xFFFAFCF8), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFB9C2B4), width: 1.5)),
                                child: serie.length < 2
                                    ? Center(child: Text('Courbe des visites', style: texte(13, c: kG)))
                                    : Padding(padding: const EdgeInsets.all(10), child: CustomPaint(painter: _Courbe(serie), size: Size.infinite)),
                              ),
                            ),
                          ]),
                          pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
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
    final n = DateTime.now();
    final jour = '${_jours[n.weekday - 1][0].toUpperCase()}${_jours[n.weekday - 1].substring(1)} ${n.day} ${_mois[n.month - 1]}';
    final auj = _m(d['aujourdhui']), ca = _num(auj['ca']);
    final aFaire = Donnees.commandes.where((c) => c.aTraiter).toList();
    final chats = Donnees.chats.where((c) => c.nonLus > 0).toList();
    final rien = aFaire.isEmpty && chats.isEmpty;
    if (MediaQuery.of(context).size.width >= 700) return _tablette(jour, ca, aFaire, chats, rien);
    return Scaffold(
      backgroundColor: kFond,
      appBar: BarreHaut('Aujourd’hui', sous: jour),
      body: !charge
          ? const Center(child: CircularProgressIndicator(color: kN))
          : Column(children: [
              if (aFaire.isNotEmpty)
                GestureDetector(
                  onTap: () => Alertes.onglet.value = 3,
                  child: Container(
                    width: double.infinity,
                    color: kV,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Expanded(child: Text('Nouvelle commande ${aFaire.first.appli ? 'de l’appli' : 'du site'} · ${aFaire.first.ref}', style: texte(12.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
                      Text('Ouvrir ›', style: texte(12.5, w: FontWeight.w700)),
                    ]),
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  color: kN,
                  onRefresh: _charger,
                  child: ListView(padding: const EdgeInsets.all(14), children: [
                    if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err!, style: texte(13.5, c: const Color(0xFFDC2626), w: FontWeight.w700))),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                      decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Ventes encaissées aujourd’hui · TTC', style: texte(12, c: const Color(0xFFC9D2C4), w: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(_eur(ca), style: titre(34, c: kV)),
                        const SizedBox(height: 2),
                        Text('Comptoir, site et appli', style: texte(12.5, c: const Color(0xFFC9D2C4))),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      _petit('Commandes à faire', '${aFaire.length}', 3),
                      const SizedBox(width: 10),
                      _petit('Messages', '${chats.length}', 7),
                    ]),
                    const SizedBox(height: 14),
                    Text('À TRAITER MAINTENANT', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
                    const SizedBox(height: 8),
                    if (rien) _carte(Text('Rien à traiter pour l’instant.', style: texte(13.5, c: kG, w: FontWeight.w600))),
                    for (final c in aFaire.take(8)) ...[
                      _ligne('BC', 'Commande à lancer', '${c.ref} · ${c.nom}', _badge('Nouveau', kV, kN), 3),
                      const SizedBox(height: 8),
                    ],
                    for (final c in chats) ...[
                      _ligne('CH', 'Nouveau message', c.nom, _badge('${c.nonLus}', kN, Colors.white), 7, noir: false),
                      const SizedBox(height: 8),
                    ],
                  ]),
                ),
              ),
            ]),
    );
  }
}

/// Courbe simple des visiteurs (tablette)
class _Courbe extends CustomPainter {
  final List<double> v;
  _Courbe(this.v);
  @override
  void paint(Canvas c, Size t) {
    final mx = v.reduce((a, b) => a > b ? a : b);
    final haut = mx <= 0 ? 1.0 : mx;
    final p = Path();
    for (var i = 0; i < v.length; i++) {
      final x = t.width * i / (v.length - 1);
      final y = t.height - (t.height - 4) * (v[i] / haut) - 2;
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    c.drawPath(p, Paint()..color = kN..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_Courbe o) => o.v != v;
}
