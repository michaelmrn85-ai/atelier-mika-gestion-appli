import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';

/// Avis du site : note moyenne, avis à valider / publiés / masqués. Rien n'apparaît sur le site ni dans l'appli sans ton accord.
/// Mêmes données que la Gestion web (/caisse/api/avis-clients, statuts : a_valider, publie, masque).
class AvisSiteEcran extends StatefulWidget {
  const AvisSiteEcran({super.key});
  @override
  State<AvisSiteEcran> createState() => _AvisSiteState();
}

class _AvisSiteState extends State<AvisSiteEcran> {
  List<Map> avis = [];
  dynamic moyenne;
  bool charge = true;
  String? err;
  String filtre = 'a_valider';

  static String _s(dynamic v) => v == null ? '' : '$v';

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/avis-clients');
    if (!mounted) return;
    setState(() {
      charge = false;
      if (r.ok && r.json is Map) {
        final j = r.json as Map;
        avis = (j['avis'] is List) ? (j['avis'] as List).whereType<Map>().toList() : [];
        moyenne = j['moyenne'];
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  Future<void> _statut(Map a, String st) async {
    final r = await Api.post('/caisse/api/avis-clients/${Uri.encodeComponent(_s(a['id']))}/statut', {'statut': st});
    if (!mounted) return;
    message(context, r.ok ? (st == 'publie' ? 'Avis publié sur le site.' : st == 'masque' ? 'Avis masqué.' : 'Avis retiré du site.') : r.erreur);
    if (r.ok) _charger();
  }

  static String _etoiles(dynamic n) {
    final v = (n is num ? n.toInt() : int.tryParse('$n') ?? 0).clamp(0, 5);
    return '★' * v + '☆' * (5 - v);
  }

  static String _date(dynamic iso) {
    final d = DateTime.tryParse(_s(iso))?.toLocal();
    return d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  int _nb(String st) => avis.where((a) => _s(a['statut']) == st).length;

  Widget _puce(String t, String v) => GestureDetector(
        onTap: () => setState(() => filtre = v),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: filtre == v ? kV : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: filtre == v ? kN : const Color(0xFFCFD6C9), width: 1.5)),
          child: Text(t, style: texte(12.5, w: filtre == v ? FontWeight.w800 : FontWeight.w500)),
        ),
      );

  Widget _carte(Map a) {
    final st = _s(a['statut']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: st == 'a_valider' ? kN : kT, width: 1.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_s(a['nom']).isEmpty ? 'Client' : _s(a['nom']), style: texte(14.5, w: FontWeight.w800))),
          Text(_etoiles(a['note']), style: texte(14, c: kVf)),
        ]),
        const SizedBox(height: 6),
        Text(_s(a['commentaire']).isEmpty ? 'Sans commentaire.' : _s(a['commentaire']), style: texte(13.5, c: kN).copyWith(height: 1.5)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: Text([if (_s(a['commande']).isNotEmpty) 'Commande ${_s(a['commande'])}', _date(a['creeLe'])].where((e) => e.isNotEmpty).join(' · '), style: texte(12, c: kG))),
          Pastille(st == 'publie' ? 'Publié' : st == 'masque' ? 'Masqué' : 'À valider',
              fond: st == 'publie' ? kD : st == 'masque' ? const Color(0xFFF1F1F1) : const Color(0xFFFEF3C7), texteC: st == 'publie' ? const Color(0xFF2D5A0C) : st == 'masque' ? kG : const Color(0xFF92400E)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(flex: 2, child: st == 'publie' ? BoutonContour('Retirer du site', () => _statut(a, 'a_valider')) : BoutonVert('Publier sur le site', () => _statut(a, 'publie'))),
          if (st != 'masque') ...[const SizedBox(width: 8), Expanded(child: BoutonContour('Masquer', () => _statut(a, 'masque')))],
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liste = avis.where((a) => _s(a['statut']) == filtre).toList();
    final m = moyenne == null ? '—' : _s(moyenne).replaceAll('.', ',');
    return Scaffold(
      backgroundColor: kFond,
      appBar: const BarreHaut('Avis du site'),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Text(m, style: titre(30, c: kV)),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(moyenne == null ? '' : _etoiles(double.tryParse(_s(moyenne))?.round() ?? 0), style: texte(15, c: kV)),
                Text('${_nb('publie')} avis publié${_nb('publie') > 1 ? 's' : ''} sur ${avis.length}', style: texte(12.5, c: Colors.white)),
              ])),
            ]),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [_puce('À valider · ${_nb('a_valider')}', 'a_valider'), _puce('Publiés · ${_nb('publie')}', 'publie'), _puce('Masqués · ${_nb('masque')}', 'masque')])),
          const SizedBox(height: 12),
          if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err!, style: texte(13, c: const Color(0xFFB91C1C)))),
          if (charge) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: kN))),
          if (!charge && liste.isEmpty)
            Padding(
                padding: const EdgeInsets.all(30),
                child: Center(child: Text(avis.isEmpty ? 'Aucun avis reçu pour l’instant. Le client est invité à donner son avis après sa première commande.' : 'Aucun avis dans cette liste.', textAlign: TextAlign.center, style: texte(14, c: kG)))),
          for (final a in liste) _carte(a),
        ]),
      ),
    );
  }
}
