import 'package:flutter/material.dart';
import 'theme.dart';
import 'assistant_texte.dart';
import 'api.dart';

/// Rendez-vous : le calendrier du mois, les rendez-vous du jour choisi, les demandes à confirmer ou refuser, les rendez-vous passés,
/// et la création d'un rendez-vous. Mêmes données que la Gestion web (/caisse/api/rdv-demandes).
class RendezVousEcran extends StatefulWidget {
  const RendezVousEcran({super.key});
  @override
  State<RendezVousEcran> createState() => _RendezVousState();
}

class _RendezVousState extends State<RendezVousEcran> {
  List<Map> rdvs = [];
  bool charge = true;
  String? err;
  String vue = 'cal';
  late DateTime mois;
  late String jour;

  static const _mois = ['Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'];
  static const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
  static const _types = {'tel': 'Par téléphone', 'atelier': 'À l’atelier', 'exterieur': 'En extérieur'};

  static String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static String _s(dynamic v) => v == null ? '' : '$v';
  static bool _enAttente(Map r) => r['statut'] != 'confirme' && r['statut'] != 'refuse';

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    mois = DateTime(n.year, n.month, 1);
    jour = _iso(n);
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/rdv-demandes');
    if (!mounted) return;
    setState(() {
      charge = false;
      if (r.ok && r.json is List) {
        rdvs = (r.json as List).whereType<Map>().toList();
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  Future<void> _statut(Map r, String st) async {
    final x = await Api.post('/caisse/api/rdv-demandes/${Uri.encodeComponent(_s(r['id']))}', {'statut': st});
    if (!mounted) return;
    message(context, x.ok ? (st == 'confirme' ? 'Rendez-vous confirmé.' : 'Rendez-vous refusé.') : x.erreur);
    if (x.ok) _charger();
  }

  List<Map> _du(String iso) {
    final l = rdvs.where((r) => _s(r['date']).startsWith(iso)).toList();
    l.sort((a, b) => _s(a['heure']).compareTo(_s(b['heure'])));
    return l;
  }

  String _jourLong(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return '${_jours[d.weekday - 1]} ${d.day} ${_mois[d.month - 1].toLowerCase()}'.toUpperCase();
  }

  Widget _puce(String t, String v) => GestureDetector(
        onTap: () => setState(() => vue = v),
        child: Container(
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: vue == v ? kV : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: vue == v ? kN : const Color(0xFFCFD6C9), width: 1.5)),
          child: Text(t, style: texte(12.5, w: vue == v ? FontWeight.w800 : FontWeight.w500)),
        ),
      );

  Widget _carte(Map r, {bool actions = false}) {
    final st = _s(r['statut']);
    final lieu = _s(r['lieu']);
    final h = _s(r['heure']).replaceAll(':', ' h ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: st == 'confirme' ? kN : kT, width: 1.5)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${h.isEmpty ? '' : '$h · '}${_s(r['nom'])}', style: texte(14, w: FontWeight.w800))),
          Pastille(st == 'confirme' ? 'Confirmé' : st == 'refuse' ? 'Refusé' : 'À traiter',
              fond: st == 'confirme' ? kD : st == 'refuse' ? const Color(0xFFF1F1F1) : const Color(0xFFFEF3C7), texteC: st == 'confirme' ? const Color(0xFF2D5A0C) : st == 'refuse' ? kG : const Color(0xFF92400E)),
        ]),
        const SizedBox(height: 2),
        Text([_types[_s(r['type'])] ?? '', lieu, _s(r['objet'])].where((e) => e.isNotEmpty).join(' · '), style: texte(12.5, c: kG)),
        if (_s(r['telephone']).isNotEmpty || _s(r['email']).isNotEmpty) Text([_s(r['telephone']), _s(r['email'])].where((e) => e.isNotEmpty).join(' · '), style: texte(12.5, c: kG)),
        if (actions && _enAttente(r)) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(flex: 2, child: BoutonVert('Confirmer', () => _statut(r, 'confirme'))),
            const SizedBox(width: 8),
            Expanded(child: BoutonContour('Refuser', () => _statut(r, 'refuse'))),
          ]),
        ],
      ]),
    );
  }

  Widget _calendrier() {
    final premier = mois;
    final decal = premier.weekday - 1;
    final nb = DateUtils.getDaysInMonth(mois.year, mois.month);
    final aujourdhui = _iso(DateTime.now());
    final cases = <Widget>[for (var i = 0; i < decal; i++) const SizedBox.shrink()];
    for (var d = 1; d <= nb; d++) {
      final iso = _iso(DateTime(mois.year, mois.month, d));
      final a = rdvs.any((r) => _s(r['date']).startsWith(iso) && _s(r['statut']) != 'refuse');
      final choisi = iso == jour, auj = iso == aujourdhui;
      cases.add(GestureDetector(
        onTap: () => setState(() => jour = iso),
        child: Container(
          margin: const EdgeInsets.all(2),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: choisi ? kN : null, shape: BoxShape.circle, border: auj && !choisi ? Border.all(color: kN, width: 1.5) : null),
          child: Stack(alignment: Alignment.center, children: [
            Text('$d', style: texte(13.5, c: choisi ? kV : kN, w: choisi || auj ? FontWeight.w800 : FontWeight.w500)),
            if (a) Positioned(bottom: 3, child: Container(width: 5, height: 5, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 1)))),
          ]),
        ),
      ));
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5)),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(onPressed: () => setState(() => mois = DateTime(mois.year, mois.month - 1, 1)), icon: const Icon(Icons.chevron_left)),
          Text('${_mois[mois.month - 1]} ${mois.year}', style: titre(16)),
          IconButton(onPressed: () => setState(() => mois = DateTime(mois.year, mois.month + 1, 1)), icon: const Icon(Icons.chevron_right)),
        ]),
        Row(children: [for (final j in ['L', 'M', 'M', 'J', 'V', 'S', 'D']) Expanded(child: Center(child: Text(j, style: texte(12, c: kG))))]),
        const SizedBox(height: 4),
        GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), children: cases),
      ]),
    );
  }

  Future<void> _nouveau() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => NouveauRendezVous(dateInitiale: DateTime.tryParse(jour) ?? DateTime.now())));
    if (ok == true) _charger();
  }

  @override
  Widget build(BuildContext context) {
    final demandes = rdvs.where(_enAttente).toList();
    final auj = _iso(DateTime.now());
    final passes = rdvs.where((r) => _s(r['date']).compareTo(auj) < 0).toList().reversed.toList();
    return Scaffold(
      backgroundColor: kFond,
      appBar: const BarreHaut('Rendez-vous'),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Expanded(child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [_puce('Calendrier', 'cal'), _puce(demandes.isEmpty ? 'Demandes' : 'Demandes · ${demandes.length}', 'dem'), _puce('Passés', 'pas')]))),
            GestureDetector(
              onTap: _nouveau,
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 1.5)), child: Text('+ Nouveau', style: texte(12.5, w: FontWeight.w800))),
            ),
          ]),
          const SizedBox(height: 12),
          if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err!, style: texte(13, c: const Color(0xFFB91C1C)))),
          if (charge) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: kN))),
          if (!charge && vue == 'cal') ...[
            _calendrier(),
            const SizedBox(height: 14),
            Text(_jourLong(jour), style: texte(12, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1)),
            const SizedBox(height: 8),
            if (_du(jour).isEmpty) Padding(padding: const EdgeInsets.all(18), child: Center(child: Text('Aucun rendez-vous ce jour-là.', style: texte(14, c: kG)))),
            for (final r in _du(jour)) _carte(r, actions: true),
          ],
          if (!charge && vue == 'dem') ...[
            if (demandes.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text('Aucune demande à traiter.', style: texte(14, c: kG)))),
            for (final r in demandes) _carte(r, actions: true),
          ],
          if (!charge && vue == 'pas') ...[
            if (passes.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text('Aucun rendez-vous passé.', style: texte(14, c: kG)))),
            for (final r in passes) _carte(r),
          ],
        ]),
      ),
    );
  }
}

/// Nouveau rendez-vous : nom, téléphone, date, heure, type (téléphone, atelier, extérieur), lieu si extérieur, objet
class NouveauRendezVous extends StatefulWidget {
  final DateTime dateInitiale;
  const NouveauRendezVous({super.key, required this.dateInitiale});
  @override
  State<NouveauRendezVous> createState() => _NouveauState();
}

class _NouveauState extends State<NouveauRendezVous> {
  final nom = TextEditingController(), tel = TextEditingController(), lieu = TextEditingController(), objet = TextEditingController();
  late DateTime date = widget.dateInitiale;
  TimeOfDay heure = const TimeOfDay(hour: 10, minute: 0);
  String type = 'atelier';
  bool envoi = false;
  String? err;

  Future<void> _enregistrer() async {
    if (nom.text.trim().isEmpty) return setState(() => err = 'Indiquez le nom.');
    setState(() {
      envoi = true;
      err = null;
    });
    final r = await Api.post('/caisse/api/rdv-demandes', {
      'nom': nom.text.trim(),
      'telephone': tel.text.trim(),
      'date': _RendezVousState._iso(date),
      'heure': '${heure.hour.toString().padLeft(2, '0')}:${heure.minute.toString().padLeft(2, '0')}',
      'type': type,
      'lieu': type == 'exterieur' ? lieu.text.trim() : '',
      'objet': objet.text.trim(),
    });
    if (!mounted) return;
    if (r.ok) {
      message(context, 'Rendez-vous enregistré.');
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        envoi = false;
        err = r.erreur;
      });
    }
  }

  Widget _champ(String l, TextEditingController c, {TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: champTexteLibre(l, type: type) ? ChampIA(controller: c, champ: l, ecran: 'Rendez-vous', child: TextField(controller: c, keyboardType: type, decoration: InputDecoration(labelText: l, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white))) : TextField(controller: c, keyboardType: type, decoration: InputDecoration(labelText: l, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white)),
      );

  Widget _ligne(String l, String v, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: envoi ? null : f,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 1.5)),
            child: Row(children: [Text(l, style: texte(14, c: kG)), const Spacer(), Text(v, style: texte(14, w: FontWeight.w800)), const Icon(Icons.expand_more, color: kN)]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = _RendezVousState._types;
    return Scaffold(
      backgroundColor: kFond,
      appBar: const BarreHaut('Nouveau rendez-vous', retour: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _champ('Nom', nom),
        _champ('Téléphone', tel, type: TextInputType.phone),
        _ligne('Date', '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}', () async {
          final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now().add(const Duration(days: 730)));
          if (d != null) setState(() => date = d);
        }),
        _ligne('Heure', '${heure.hour} h ${heure.minute.toString().padLeft(2, '0')}', () async {
          final h = await showTimePicker(context: context, initialTime: heure);
          if (h != null) setState(() => heure = h);
        }),
        _ligne('Type', t[type] ?? '', () async {
          final v = await showModalBottomSheet<String>(
            context: context,
            builder: (d) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [for (final e in t.entries) ListTile(title: Text(e.value), onTap: () => Navigator.pop(d, e.key))])),
          );
          if (v != null) setState(() => type = v);
        }),
        if (type == 'exterieur') _champ('Lieu', lieu),
        _champ('Objet', objet),
        if (err != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err!, style: texte(13, c: const Color(0xFFB91C1C)))),
        BoutonVert(envoi ? 'Enregistrement…' : 'Enregistrer le rendez-vous', envoi ? () {} : _enregistrer),
      ]),
    );
  }
}
