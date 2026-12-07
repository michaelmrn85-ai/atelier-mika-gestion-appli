import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';

/// Poste de contrôle à distance : état de l'atelier, fermetures exceptionnelles, horaires de la semaine, heures du chat.
/// Mêmes réglages que « Paramètres > Horaires » de la Gestion web (le site et l'appli les lisent tout de suite).
class Atelier extends StatefulWidget {
  const Atelier({super.key});
  @override
  State<Atelier> createState() => _AtelierState();
}

class _AtelierState extends State<Atelier> {
  Map<String, dynamic>? h;
  String? err;
  bool occupe = false;
  static const jours = ['Dimanche', 'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];
  static const ordre = [1, 2, 3, 4, 5, 6, 0];

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/horaires');
    if (!mounted) return;
    setState(() {
      if (r.ok && r.json is Map) {
        h = Map<String, dynamic>.from(r.json as Map);
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  Map get _sem => h!['semaine'] as Map;
  List get _ferm => (h!['fermetures'] as List?) ?? [];
  List _plages(int d) => (_sem['$d'] as List?) ?? [];
  String _hm(num m) => '${m ~/ 60}h${(m % 60) == 0 ? '' : (m % 60).toInt().toString().padLeft(2, '0')}';
  String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _fr(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}' : iso;
  }

  String _etat() {
    final n = DateTime.now(), iso = _iso(n), min = n.hour * 60 + n.minute;
    List plages = _plages(n.weekday % 7);
    for (final f in _ferm) {
      if (f is Map && '${f['debut']}'.compareTo(iso) <= 0 && '${f['fin']}'.compareTo(iso) >= 0) {
        plages = (f['plages'] as List?) ?? [];
        if (plages.isEmpty) return 'Fermé aujourd’hui${'${f['motif']}'.isEmpty ? '' : ' · ${f['motif']}'}';
      }
    }
    for (final p in plages) {
      if (min >= (p[0] as num) && min < (p[1] as num)) return 'Ouvert · ferme à ${_hm(p[1] as num)}';
    }
    if (plages.isEmpty) return 'Fermé aujourd’hui';
    final suite = plages.where((p) => (p[0] as num) > min).toList();
    return suite.isEmpty ? 'Fermé · rouvre le prochain jour ouvré' : 'Fermé · ouvre à ${_hm(suite.first[0] as num)}';
  }

  Future<void> _enregistrer() async {
    setState(() => occupe = true);
    final r = await Api.post('/caisse/api/horaires', h!);
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok && r.json is Map) h = Map<String, dynamic>.from(r.json as Map);
    });
    message(context, r.ok ? 'Enregistré : le site et l’appli le montrent tout de suite.' : r.erreur);
  }

  Future<int?> _heure(int depart) async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: depart ~/ 60, minute: depart % 60), builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: w!));
    return t == null ? null : t.hour * 60 + t.minute;
  }

  Future<void> _plage(int d, int idx) async {
    final p = _plages(d)[idx] as List;
    final a = await _heure((p[0] as num).toInt());
    if (a == null) return;
    final b = await _heure((p[1] as num).toInt());
    if (b == null) return;
    if (b <= a) {
      if (mounted) message(context, 'L’heure de fermeture doit être après l’ouverture.');
      return;
    }
    setState(() => _sem['$d'] = [[a, b]]);
  }

  Future<void> _ajouterFermeture() async {
    final n = DateTime.now();
    final r = await showDateRangePicker(context: context, firstDate: DateTime(n.year, n.month, n.day), lastDate: DateTime(n.year + 2), helpText: 'Jours de fermeture');
    if (r == null || !mounted) return;
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Fermeture exceptionnelle'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Motif (ex. Congés)')),
        actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Ajouter'))],
      ),
    );
    if (ok != true) return;
    setState(() => _ferm.add({'debut': _iso(r.start), 'fin': _iso(r.end), 'motif': c.text.trim(), 'plages': []}));
  }

  Widget _bloc(String t, List<Widget> l) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: titre(16)), const SizedBox(height: 8), ...l]),
        ),
      );

  Widget _btnHeure(String t, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(12)), child: Text(t, style: texte(14, w: FontWeight.w700))),
      );

  @override
  Widget build(BuildContext context) {
    if (h == null) {
      return Scaffold(appBar: const BarreHaut('Atelier à distance', retour: true), body: Center(child: err == null ? const CircularProgressIndicator(color: kN) : Padding(padding: const EdgeInsets.all(24), child: Text(err!, style: texte(14, c: const Color(0xFFDC2626), w: FontWeight.w700)))));
    }
    final chat = (h!['chat'] as Map?) ?? {'debut': 420, 'fin': 1380};
    final ouvert = _etat().startsWith('Ouvert');
    return Scaffold(
      appBar: const BarreHaut('Atelier à distance', retour: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Icon(Icons.circle, size: 14, color: ouvert ? kV : const Color(0xFFDC2626)),
            const SizedBox(width: 10),
            Expanded(child: Text(_etat(), style: titre(17, c: Colors.white))),
          ]),
        ),
        const SizedBox(height: 14),
        _bloc('Fermetures exceptionnelles', [
          if (_ferm.isEmpty) Text('Aucune fermeture prévue.', style: texte(14, c: kG)),
          for (var i = 0; i < _ferm.length; i++)
            Row(children: [
              Expanded(child: Text('${_fr('${_ferm[i]['debut']}')}${_ferm[i]['fin'] != _ferm[i]['debut'] ? ' → ${_fr('${_ferm[i]['fin']}')}' : ''}${'${_ferm[i]['motif']}'.isEmpty ? '' : ' · ${_ferm[i]['motif']}'}', style: texte(14, w: FontWeight.w700))),
              IconButton(onPressed: () => setState(() => _ferm.removeAt(i)), icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626))),
            ]),
          const SizedBox(height: 6),
          BoutonContour('Ajouter une fermeture', _ajouterFermeture),
        ]),
        _bloc('Horaires de la semaine', [
          for (final d in ordre)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 92, child: Text(jours[d], style: texte(14, w: FontWeight.w700))),
                if (_plages(d).length > 1)
                  Expanded(child: Text(_plages(d).map((p) => '${_hm(p[0] as num)}–${_hm(p[1] as num)}').join(' · '), style: texte(14, c: kG)))
                else ...[
                  Switch(activeColor: kN, activeTrackColor: kV, value: _plages(d).isNotEmpty, onChanged: (v) => setState(() => _sem['$d'] = v ? [[540, 1080]] : [])),
                  if (_plages(d).isNotEmpty) _btnHeure('${_hm((_plages(d)[0] as List)[0] as num)} – ${_hm((_plages(d)[0] as List)[1] as num)}', () => _plage(d, 0)) else Text('Fermé', style: texte(14, c: kG)),
                ],
              ]),
            ),
        ]),
        _bloc('Chat en direct', [
          Text('Heures pendant lesquelles les clients peuvent écrire.', style: texte(13, c: kG)),
          const SizedBox(height: 8),
          Row(children: [
            _btnHeure('${_hm(chat['debut'] as num)} – ${_hm(chat['fin'] as num)}', () async {
              final a = await _heure((chat['debut'] as num).toInt());
              if (a == null) return;
              final b = await _heure((chat['fin'] as num).toInt());
              if (b == null || b <= a) return;
              setState(() => h!['chat'] = {'debut': a, 'fin': b});
            }),
          ]),
        ]),
        occupe ? const Center(child: CircularProgressIndicator(color: kN)) : BoutonVert('Enregistrer', _enregistrer),
        const SizedBox(height: 20),
      ]),
    );
  }
}
