import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';
import 'api.dart';
import 'data.dart';
import 'alerte.dart';
import 'scan_qr.dart';

/// Accueil de l'appli Gestion 2027 (maquette validée le 11/12/2026) :
/// chiffre d'affaires du jour TTC (encaissé), évolution vs le même jour la semaine dernière, barres des 7 derniers jours,
/// semaine et mois (avec objectif), puis « À faire aujourd'hui ». Tablette : en-tête blanc, « Bonjour Michael », 4 indicateurs.
class Accueil extends StatefulWidget {
  const Accueil({super.key});
  @override
  State<Accueil> createState() => _AccueilState();
}

class _AccueilState extends State<Accueil> {
  Map d = {};
  int rdvJour = 0, aValider = 0;
  double objectif = 0;
  bool charge = false;
  String? err;
  Timer? t;

  static const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
  static const _ini = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
  static const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

  // Onglets du Shell (voir shell.dart)
  static const oProduction = 1, oMail = 2, oChat = 3, oCompta = 8, oDevis = 10;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => objectif = p.getDouble('objectif-mois') ?? 0);
    });
    _charger();
    t = Timer.periodic(const Duration(seconds: 30), (_) => _charger());
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  static String _iso(DateTime x) => '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';

  /// Chiffre d'affaires encaissé TTC d'une période, calculé par le serveur comme les déclarations de la Gestion web (documents-v2).
  Future<Map?> _periode(DateTime a, DateTime b) async {
    final r = await Api.get('/api/documents-v2/declarations?debut=${_iso(a)}&fin=${_iso(b)}');
    if (!r.ok || r.json is! Map || r.json['urssaf'] is! Map) return null;
    final u = r.json['urssaf'] as Map;
    final refs = <String>{};
    for (final x in (r.json['lignes'] is List ? r.json['lignes'] as List : const [])) {
      if (x is Map && num27(x['ttc']) > 0 && '${x['ref']}' != '—') refs.add('${x['ref']}');
    }
    return {'ca': num27(u['totalTTC'] ?? u['totalHT']), 'nb': refs.length};
  }

  Future<void> _charger() async {
    final auj0 = DateTime.now();
    final jour = DateTime(auj0.year, auj0.month, auj0.day);
    final lundi = jour.subtract(Duration(days: jour.weekday - 1));
    final debMois = DateTime(jour.year, jour.month, 1);
    final res = await Future.wait<Map?>([
      _periode(jour, jour),
      _periode(lundi, jour),
      _periode(debMois, jour),
      for (var i = 6; i >= 1; i--) _periode(jour.subtract(Duration(days: i)), jour.subtract(Duration(days: i))),
      _periode(jour.subtract(const Duration(days: 7)), jour.subtract(const Duration(days: 7))),
    ]);
    final rv = await Api.get('/caisse/api/rdv-demandes');
    final cs = await Api.get('/caisse/api/compta-saisie');
    if (!mounted) return;
    final auj = _iso(jour);
    if (rv.ok && rv.json is List) rdvJour = (rv.json as List).where((x) => x is Map && '${x['date']}' == auj && x['statut'] != 'refuse').length;
    if (cs.ok && cs.json is Map && cs.json['lignes'] is List) aValider = (cs.json['lignes'] as List).where((x) => x is Map && x['aValider'] == true).length;
    setState(() {
      charge = true;
      if (res[0] != null && res[1] != null && res[2] != null) {
        d = {
          'jour': auj,
          'aujourdhui': res[0],
          'semaine': res[1],
          'mois': res[2],
          'semaineDerniere': res[9] ?? {'ca': 0},
          'jours7': [
            for (var i = 6; i >= 1; i--) {'jour': _iso(jour.subtract(Duration(days: i))), 'ca': (res[9 - i] ?? {'ca': 0})['ca']},
            {'jour': auj, 'ca': res[0]!['ca']},
          ],
        };
        err = null;
      } else {
        // serveur en panne : aucune copie gardée
        d = {};
        err = 'Le serveur ne répond pas.';
      }
    });
  }

  Map _m(dynamic v) => v is Map ? v : {};
  void _aller(int o) => Alertes.onglet.value = o;

  Future<void> _reglerObjectif() async {
    final c = TextEditingController(text: objectif > 0 ? objectif.toStringAsFixed(0) : '');
    final v = await showDialog<double>(
        context: context,
        builder: (x) => AlertDialog(
              title: Text('Objectif du mois (TTC)', style: titre(18)),
              content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(suffixText: '€', hintText: 'Ex. : 6000')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(x), child: const Text('Annuler')),
                TextButton(onPressed: () => Navigator.pop(x, num27(c.text)), child: const Text('Enregistrer')),
              ],
            ));
    if (v == null) return;
    (await SharedPreferences.getInstance()).setDouble('objectif-mois', v);
    if (mounted) setState(() => objectif = v);
  }

  DateTime get _date => DateTime.tryParse('${d['jour'] ?? ''}') ?? DateTime.now();
  double get _ca => num27(_m(d['aujourdhui'])['ca']);
  int get _nb => num27(_m(d['aujourdhui'])['nb']).toInt();
  double get _sem => num27(_m(d['semaine'])['ca']);
  int get _semNb => num27(_m(d['semaine'])['nb']).toInt();
  double get _mo => num27(_m(d['mois'])['ca']);
  int get _moNb => num27(_m(d['mois'])['nb']).toInt();

  /// « ▲ +18 % vs vendredi dernier »
  String? get _evolution {
    final av = num27(_m(d['semaineDerniere'])['ca']);
    final j = _jours[_date.weekday - 1];
    if (av <= 0) return _ca > 0 ? '▲ Nouveau vs $j dernier' : null;
    final p = ((_ca - av) / av * 100).round();
    return '${p >= 0 ? '▲ +' : '▼ '}$p % vs $j dernier';
  }

  // ——— Carte noire du chiffre d'affaires ———
  Widget _carteCA({double barres = 62}) {
    final j7 = [for (final x in (d['jours7'] is List ? d['jours7'] as List : const [])) _m(x)];
    final mx = j7.fold<double>(0, (a, x) => num27(x['ca']) > a ? num27(x['ca']) : a);
    final euros = eur27(_ca).split(',');
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Chiffre d’affaires du jour · TTC', style: texte(12, c: const Color(0xFFB9C2B4), w: FontWeight.w600)),
        const SizedBox(height: 2),
        Text.rich(TextSpan(children: [
          TextSpan(text: euros[0], style: titre(34, c: Colors.white).copyWith(height: 1.05)),
          TextSpan(text: ',${euros[1]}', style: titre(15, c: const Color(0xFFB9C2B4))),
        ])),
        const SizedBox(height: 4),
        Row(children: [
          if (_evolution != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFF1D221D), borderRadius: BorderRadius.circular(99)),
              child: Text(_evolution!, style: texte(11.5, c: kV, w: FontWeight.w700)),
            ),
          const Spacer(),
          Text('$_nb vente${_nb > 1 ? 's' : ''}', style: texte(11.5, c: const Color(0xFFB9C2B4), w: FontWeight.w600)),
        ]),
        if (j7.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: barres,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < j7.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Flexible(
                    child: FractionallySizedBox(
                      heightFactor: mx > 0 ? (num27(j7[i]['ca']) / mx).clamp(0.06, 1.0).toDouble() : 0.06,
                      child: Container(decoration: BoxDecoration(color: i == j7.length - 1 ? kV : const Color(0xFF3A413A), borderRadius: const BorderRadius.vertical(top: Radius.circular(5), bottom: Radius.circular(2)))),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(_ini[(DateTime.tryParse('${j7[i]['jour']}') ?? DateTime.now()).weekday - 1], style: texte(9.5, c: const Color(0xFF8F998A), w: FontWeight.w600)),
                ])),
              ],
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _kpi(String v, String l, {Widget? bas, VoidCallback? onTap}) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBord, width: 1.5)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(v, style: titre(21), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(l, style: texte(11.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (bas != null) ...[const SizedBox(height: 6), bas],
          ]),
        ),
      );

  Widget _jauge() {
    final p = objectif > 0 ? (_mo / objectif).clamp(0.0, 1.0).toDouble() : 0.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: Container(height: 6, color: const Color(0xFFEEF1EA), child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: p, child: Container(color: kV))),
      ),
      const SizedBox(height: 3),
      Text(objectif > 0 ? '${(p * 100).round()} % de l’objectif ${eur27(objectif).replaceAll(',00', '')}' : 'Toucher pour fixer l’objectif', style: texte(10.5, c: kG, w: FontWeight.w600)),
    ]);
  }

  String get _nomMois => _mois[_date.month - 1];
  String get _moisMaj => '${_nomMois[0].toUpperCase()}${_nomMois.substring(1)}';

  Widget _kpis() => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: _kpi(eur27(_sem), 'Semaine · $_semNb vente${_semNb > 1 ? 's' : ''}')),
        const SizedBox(width: 8),
        Expanded(child: _kpi(eur27(_mo), _moisMaj, bas: _jauge(), onTap: _reglerObjectif)),
      ]);

  // ——— À faire aujourd'hui ———
  List<(IconData, String, String, int, int)> get _taches {
    final n = Donnees.aTraiter('t'), m = Donnees.mailNonLus, c = Donnees.messages('t');
    return [
      (Icons.print_outlined, 'Commandes à traiter', n == 0 ? 'Rien en attente' : 'Bons de commande et fichiers à valider', n, oProduction),
      (Icons.mail_outline, 'Mails non lus', m == 0 ? 'Boîte de réception à jour' : 'Boîte de réception', m, oMail),
      (Icons.chat_bubble_outline, 'Conversations à lire', c == 0 ? 'Aucun message en attente' : 'Chat du site et de l’appli', c, oChat),
      (Icons.event_outlined, 'Rendez-vous du jour', rdvJour == 0 ? 'Aucun rendez-vous' : 'Voir l’heure et le client', rdvJour, oChat),
      (Icons.payments_outlined, 'Encaissements à valider', aValider == 0 ? 'Tout est validé' : 'Ventes de l’atelier à contrôler', aValider, oCompta),
    ];
  }

  Widget _aFaire() => Container(
        padding: const EdgeInsets.fromLTRB(13, 4, 13, 4),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBord, width: 1.5)),
        child: Column(children: [
          for (var i = 0; i < _taches.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _aller(_taches[i].$5),
              child: Container(
                padding: EdgeInsets.fromLTRB(0, 9, 0, i == _taches.length - 1 ? 7 : 9),
                decoration: BoxDecoration(border: i == _taches.length - 1 ? null : const Border(bottom: BorderSide(color: Color(0xFFEEF1EA)))),
                child: Row(children: [
                  Container(width: 32, height: 32, decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(10)), child: Icon(_taches[i].$1, size: 18, color: kN)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_taches[i].$2, style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(_taches[i].$3, style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ])),
                  if (_taches[i].$4 > 0) pill27('${_taches[i].$4}', 'v') else const Icon(Icons.check, size: 18, color: kVt),
                ]),
              ),
            ),
        ]),
      );

  String get _dateLongue => '${_jours[_date.weekday - 1]} ${_date.day} $_nomMois';
  int get _nbTaches => _taches.fold(0, (a, x) => a + (x.$4 > 0 ? 1 : 0));

  Widget _chargement() => !charge
      ? const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator(color: kN)))
      : Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(err ?? '', style: texte(13, c: const Color(0xFFA01010), w: FontWeight.w700)));

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).size.width >= 700) return _tablette();
    return Scaffold(
      backgroundColor: kFond27,
      appBar: BarreHaut('Accueil', sous: '${_dateLongue[0].toUpperCase()}${_dateLongue.substring(1)} · atelier ouvert', actions: [
        BoutonRond(Icons.qr_code_scanner, () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EcranScan()))),
      ]),
      body: RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
          if (!charge || err != null) _chargement(),
          if (charge && err == null) ...[
            _carteCA(),
            _kpis(),
            const SizedBox(height: 10),
            titre27('À faire aujourd’hui', lien: _nbTaches > 0 ? '$_nbTaches à voir' : null),
            _aFaire(),
          ],
        ]),
      ),
    );
  }

  // ——— Tablette ———
  Widget _tablette() {
    final panier = _moNb > 0 ? _mo / _moNb : 0.0;
    return Scaffold(
      backgroundColor: kFond27,
      body: Column(children: [
        Container(
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 5))),
          child: SafeArea(
            bottom: false,
            left: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
              child: Row(children: [
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Bonjour Michael', style: titre(24)),
                  Text('${_dateLongue[0].toUpperCase()}${_dateLongue.substring(1)} · ${_nbTaches > 0 ? '$_nbTaches point${_nbTaches > 1 ? 's' : ''} à voir aujourd’hui' : 'tout est à jour'}', style: texte(13, c: kG, w: FontWeight.w500)),
                ])),
                GestureDetector(
                  onTap: () => _aller(oDevis),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)),
                    child: Text('+ Nouveau devis', style: titre(14)),
                  ),
                ),
              ]),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: kN,
            onRefresh: _charger,
            child: ListView(padding: const EdgeInsets.fromLTRB(24, 18, 24, 90), children: [
              if (!charge || err != null) _chargement(),
              if (charge && err == null) ...[
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 5, child: _carteCA(barres: 110)),
                  const SizedBox(width: 14),
                  Expanded(flex: 4, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [titre27('À faire aujourd’hui'), _aFaire()])),
                ]),
                const SizedBox(height: 4),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _kpi(eur27(_sem), 'CA semaine')),
                  const SizedBox(width: 10),
                  Expanded(child: _kpi(eur27(_mo), 'CA $_nomMois', bas: _jauge(), onTap: _reglerObjectif)),
                  const SizedBox(width: 10),
                  Expanded(child: _kpi(eur27(panier), 'Panier moyen')),
                  const SizedBox(width: 10),
                  Expanded(child: _kpi('$_moNb', 'Ventes en $_nomMois')),
                ]),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}
