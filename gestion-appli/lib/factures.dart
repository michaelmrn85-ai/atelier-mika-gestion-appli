import 'dart:async';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';

/// Onglet Factures : factures de la Gestion (payées, à encaisser), recherche, PDF
class Factures extends StatefulWidget {
  final bool integre;
  const Factures({super.key, this.integre = false});
  @override
  State<Factures> createState() => _FacturesState();
}

class _FacturesState extends State<Factures> {
  List<Map> l = [];
  bool charge = false;
  String? err;
  String f = 't', q = '';
  Timer? t;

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

  /// Mêmes sources que la Gestion web (Comptabilité) : factures automatiques + nouveaux documents (factures et avoirs).
  Future<void> _charger() async {
    final a = await Api.get('/caisse/api/facture-auto-liste');
    final d = await Api.get('/api/documents-v2');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (a.ok && d.ok && a.json is Map && d.json is Map) {
        final out = <Map>[];
        for (final x in (a.json['factures'] is List ? a.json['factures'] as List : const [])) {
          if (x is! Map || x['annulee'] == true) continue;
          out.add({
            'numero': x['ref'], 'client': {'nom': x['client']}, 'date': x['date'], 'mode': x['mode'] ?? '',
            'total': x['ttc'], 'reste': x['reste'], 'etat': (x['payee'] == true || x['avoir'] == true) ? 'payée' : 'émise',
            'pdf': '/caisse/api/facture-auto/${Uri.encodeComponent('${x['cle']}')}/pdf',
          });
        }
        final docs = [for (final x in (d.json['documents'] is List ? d.json['documents'] as List : const [])) if (x is Map) x];
        final avoirs = docs.where((x) => x['type'] == 'avoir').toList();
        for (final x in docs) {
          final tt = x['totaux'] is Map ? x['totaux'] as Map : const {};
          final nomC = x['client'] is Map ? (x['client']['nom'] ?? 'Client de passage') : 'Client de passage';
          if (x['type'] == 'facture') {
            if (avoirs.any((v) => v['origineId'] == x['id'])) continue;
            out.add({
              'numero': x['ref'], 'client': {'nom': nomC}, 'date': x['date'], 'mode': '', 'total': tt['ttc'], 'reste': tt['reste'],
              'etat': x['statut'] == 'confirmee' ? 'payée' : 'émise', 'pdf': '/api/documents-v2/${Uri.encodeComponent('${x['id']}')}/pdf',
            });
          } else if (x['type'] == 'avoir') {
            out.add({
              'numero': x['ref'], 'client': {'nom': nomC}, 'date': x['date'], 'mode': 'avoir', 'total': -_n(tt['ttc']).abs(), 'reste': 0,
              'etat': 'payée', 'pdf': '/api/documents-v2/${Uri.encodeComponent('${x['id']}')}/pdf',
            });
          }
        }
        out.sort((p, q) => '${q['date']}'.compareTo('${p['date']}'));
        l = out;
        err = null;
      } else {
        // serveur en panne : aucune copie gardée
        l = [];
        err = a.ok ? d.erreur : a.erreur;
      }
    });
  }

  num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
  String _date(dynamic d) {
    final t = DateTime.tryParse('$d')?.toLocal();
    return t == null ? '' : '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';
  }

  Widget _chip(String t, String k) {
    final on = f == k;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => f = k),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(color: on ? kN : Colors.white, border: on ? null : Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: texte(13.5, c: on ? kV : kN, w: FontWeight.w700)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aEnc = l.where((x) => x['etat'] == 'émise').toList();
    final encours = aEnc.fold<num>(0, (s, x) => s + _n(x['reste']));
    var v = l.where((x) => x['etat'] != 'annulée').toList();
    if (f == 'e') v = v.where((x) => x['etat'] == 'émise').toList();
    if (f == 'p') v = v.where((x) => x['etat'] == 'payée').toList();
    if (q.trim().isNotEmpty) {
      final k = q.trim().toLowerCase();
      v = v.where((x) => '${x['numero']}'.toLowerCase().contains(k) || '${(x['client'] is Map ? x['client']['nom'] : '')}'.toLowerCase().contains(k)).toList();
    }
    v = v.take(60).toList();
    final corps = RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Reste à encaisser', style: texte(13, c: const Color(0xFFAAB3A6))),
              Text(euros(encours), style: titre(30, c: kV)),
              Text('${aEnc.length} facture${aEnc.length > 1 ? 's' : ''} en attente de paiement', style: texte(13, c: const Color(0xFFCFD6CB))),
            ]),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [_chip('Toutes', 't'), _chip('À encaisser ${aEnc.length}', 'e'), _chip('Payées', 'p')])),
          const SizedBox(height: 12),
          Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(26)),
            child: Row(children: [
              const Icon(Icons.search, color: Color(0xFF7A8576), size: 20),
              const SizedBox(width: 10),
              Expanded(child: TextField(onChanged: (t) => setState(() => q = t), decoration: const InputDecoration(border: InputBorder.none, hintText: 'Chercher un client ou un N°'))),
            ]),
          ),
          const SizedBox(height: 14),
          if (!charge) const Center(child: CircularProgressIndicator(color: kN)),
          if (err != null) Text(err!, style: texte(14, c: const Color(0xFFDC2626), w: FontWeight.w700)),
          for (final x in v)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: () async {
                  final e = await Api.ouvrirPdf('${x['pdf']}', '${x['numero']}');
                  if (e != null && context.mounted) message(context, e);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${x['numero']} · ${x['client'] is Map ? (x['client']['nom'] ?? '') : ''}', style: titre(14.5), overflow: TextOverflow.ellipsis),
                      Text('${_date(x['date'])}${(x['mode'] ?? '') != '' ? ' · ${x['mode']}' : ''}', style: texte(12.5, c: kG)),
                    ])),
                    const SizedBox(width: 8),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(euros(_n(x['total'])), style: texte(14, w: FontWeight.w800)),
                      const SizedBox(height: 3),
                      x['etat'] == 'payée' ? const Pastille('Payée') : const Pastille('À encaisser', fond: Color(0xFFFEF3C7), texteC: Color(0xFF92400E)),
                    ]),
                  ]),
                ),
              ),
            ),
          if (charge && v.isEmpty && err == null) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text('Aucune facture.', style: texte(14, c: kG)))),
        ]),
    );
    return widget.integre ? corps : Scaffold(appBar: const BarreHaut('Facturation'), body: corps);
  }
}
