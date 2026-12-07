import 'package:flutter/material.dart';
import 'theme.dart';

/// Devis et encaissement V2 (maquette P07) : vide, prêt à être rempli. Aucun produit n'est lu (le référencement change pour 2027), rien n'est enregistré.
/// Trois onglets : Devis ; Encaisser (le client paie maintenant, facture déjà payée) ; À encaisser (facture faite, paiement plus tard).
/// TTC de référence, HT = TTC / 1,2. PAS BRANCHÉ.
class DevisV2 extends StatefulWidget {
  const DevisV2({super.key});
  @override
  State<DevisV2> createState() => _DevisV2State();
}

double _r2(double n) => (n * 100).roundToDouble() / 100;
String _eur(double n) => '${_r2(n).toStringAsFixed(2).replaceAll('.', ',')} €';

class _Ligne {
  final String ref;
  int qte = 1;
  double prix = 0;
  _Ligne(this.ref);
}

class _DevisV2State extends State<DevisV2> {
  final List<_Ligne> lignes = [];
  String onglet = 'devis', msg = '', moyen = 'Carte';
  double remise = 0;
  int libres = 0;

  double get total => _r2(lignes.fold(0.0, (s, l) => s + l.prix * l.qte));
  double get net => _r2((total - remise).clamp(0, double.infinity).toDouble());

  static const _bord = Color(0xFFDFE4DB);

  Widget _onglet(String t, String k) {
    final on = onglet == k;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          onglet = k;
          msg = '';
        }),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)),
          child: Text(t, style: texte(13, c: on ? Colors.white : kG, w: on ? FontWeight.w800 : FontWeight.w600)),
        ),
      ),
    );
  }

  Widget _carte(Widget child, {EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 14, vertical: 12)}) => Container(
        width: double.infinity,
        padding: pad,
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _bord, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  Widget _btn(String t, VoidCallback f, {bool plein = false, int flex = 10, double h = 50}) => Expanded(
        flex: flex,
        child: GestureDetector(
          onTap: f,
          child: Container(height: h, alignment: Alignment.center, decoration: BoxDecoration(color: plein ? kV : Colors.white, borderRadius: BorderRadius.circular(14), border: plein ? null : Border.all(color: kN, width: 1.5)), child: Text(t, style: titre(15))),
        ),
      );

  Widget _ligneProduit(_Ligne l, int i) {
    final libre = l.ref.startsWith('LIB');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(border: i == lignes.length - 1 ? null : const Border(bottom: BorderSide(color: _bord))),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(libre ? 'Ligne libre' : l.ref, style: texte(14, w: FontWeight.w800)),
          Text(libre ? l.ref : '${l.ref} · ${_eur(l.prix)} TTC', style: texte(12, c: kG)),
        ])),
        if (libre)
          SizedBox(
            width: 90,
            child: TextField(
              onChanged: (v) => setState(() => l.prix = _r2(double.tryParse(v.replaceAll(',', '.')) ?? 0)),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.right,
              style: texte(14, w: FontWeight.w800),
              decoration: InputDecoration(isDense: true, hintText: '0,00 €', border: InputBorder.none, suffixText: ' €', hintStyle: texte(14, c: kG)),
            ),
          )
        else
          Row(mainAxisSize: MainAxisSize.min, children: [
            GestureDetector(onTap: () => setState(() => l.qte > 1 ? l.qte-- : lignes.removeAt(i)), child: Padding(padding: const EdgeInsets.all(6), child: Text('−', style: texte(16, w: FontWeight.w800)))),
            Text('${l.qte}', style: texte(14, w: FontWeight.w700)),
            GestureDetector(onTap: () => setState(() => l.qte++), child: Padding(padding: const EdgeInsets.all(6), child: Text('+', style: texte(16, w: FontWeight.w800)))),
          ]),
        if (libre) GestureDetector(onTap: () => setState(() => lignes.removeAt(i)), child: const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.close, size: 18, color: kG))),
      ]),
    );
  }

  Widget _total(String a, Widget b, {bool dernier = false}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(border: dernier ? null : const Border(bottom: BorderSide(color: _bord))),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(a, style: texte(13.5)), b]),
      );

  Widget _saisie() {
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 0), children: [
          _carte(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('CLIENT', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.2)),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(child: Text('Aucun client choisi', style: titre(15))),
              GestureDetector(
                onTap: () => setState(() => msg = 'Les clients V2 sont vides : le choix du client arrive avec la liste des clients.'),
                child: Container(constraints: const BoxConstraints(minHeight: 22), padding: const EdgeInsets.symmetric(horizontal: 9), alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(99)), child: Text('Changer', style: texte(11.5, c: kG, w: FontWeight.w700))),
              ),
            ]),
          ])),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => setState(() => msg = 'Les produits V2 sont vides : ils arrivent avec le référencement 2027.'),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Rechercher un produit', style: texte(14, c: kG)), const Icon(Icons.search, color: kG, size: 18)]),
            ),
          ),
          const SizedBox(height: 12),
          if (lignes.isNotEmpty) ...[
            _carte(Column(children: [for (var i = 0; i < lignes.length; i++) _ligneProduit(lignes[i], i)]), pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 6)),
            const SizedBox(height: 12),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () => setState(() {
                libres++;
                lignes.add(_Ligne('LIB${libres.toString().padLeft(4, '0')}'));
              }),
              child: Container(height: 40, padding: const EdgeInsets.symmetric(horizontal: 18), alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text('+ Ligne libre', style: texte(14, w: FontWeight.w800))),
            ),
          ),
          if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(msg, style: texte(13, w: FontWeight.w700))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(children: [
          _carte(
            Column(children: [
              _total(
                  'Remise',
                  SizedBox(
                    width: 90,
                    child: TextField(
                      onChanged: (v) => setState(() => remise = _r2(double.tryParse(v.replaceAll(',', '.')) ?? 0)),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textAlign: TextAlign.right,
                      style: texte(13.5),
                      decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: '0,00 €', hintStyle: texte(13.5)),
                    ),
                  )),
              _total('Total HT', Text(_eur(net / 1.2), style: texte(13.5))),
              Padding(padding: const EdgeInsets.only(top: 8), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [Text('Total TTC', style: titre(15)), Text(_eur(net), style: titre(26))])),
            ]),
            pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          ),
          const SizedBox(height: 12),
          Row(children: [
            _btn('Faire le devis', () => setState(() {
                  onglet = 'devis';
                  msg = 'Devis non créé : cet écran n’est pas branché. Rien n’a été enregistré.';
                })),
            const SizedBox(width: 10),
            _btn('Encaisser', () => setState(() {
                  onglet = 'encaisser';
                  msg = 'Non encaissé : cet écran n’est pas branché. Aucune facture générée.';
                }), plein: true, flex: 12),
          ]),
        ]),
      ),
    ]);
  }

  Widget _liste() => ListView(padding: const EdgeInsets.all(14), children: [
        Text('Les factures déjà faites qui attendent leur paiement. Une facture passe en rouge quand le délai est dépassé, et un mail part automatiquement au client.', style: texte(13, c: kG)),
        const SizedBox(height: 14),
        _carte(Text('Aucune facture à encaisser.', style: texte(14, c: kG))),
      ]);

  /// Version tablette (maquette T03) : saisie à gauche, totaux et paiement à droite
  Widget _tablette() {
    Widget cel(String t, {bool gras = false}) => Text(t, style: texte(13.5, w: gras ? FontWeight.w800 : FontWeight.w400), maxLines: 1, overflow: TextOverflow.ellipsis);
    Widget onglets = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [_onglet('Devis', 'devis'), const SizedBox(width: 2), _onglet('Encaissement direct', 'encaisser'), const SizedBox(width: 2), _onglet('Factures à encaisser', 'liste')]),
    );
    final tete = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(color: kN, borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      child: Row(children: [
        for (final e in [('Produit', 30), ('Qté', 6), ('PU TTC', 10), ('Total', 10)]) ...[
          Expanded(flex: e.$2, child: Text(e.$1, style: texte(12, c: Colors.white, w: FontWeight.w700).copyWith(letterSpacing: .4))),
          if (e.$1 != 'Total') const SizedBox(width: 12),
        ],
      ]),
    );
    Widget rang(_Ligne l, int i) {
      final libre = l.ref.startsWith('LIB');
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: _bord))),
        child: Row(children: [
          Expanded(
              flex: 30,
              child: Row(children: [
                Expanded(child: Text.rich(TextSpan(style: texte(13.5), children: [TextSpan(text: l.ref, style: texte(13.5, w: FontWeight.w800)), TextSpan(text: libre ? ' · ligne libre' : '')]), maxLines: 1, overflow: TextOverflow.ellipsis)),
                GestureDetector(onTap: () => setState(() => lignes.removeAt(i)), child: const Icon(Icons.close, size: 16, color: kG)),
              ])),
          const SizedBox(width: 12),
          Expanded(
              flex: 6,
              child: Row(children: [
                GestureDetector(onTap: () => setState(() => l.qte > 1 ? l.qte-- : null), child: Text('−', style: texte(15, w: FontWeight.w800))),
                const SizedBox(width: 4),
                Text('${l.qte}', style: texte(13.5)),
                const SizedBox(width: 4),
                GestureDetector(onTap: () => setState(() => l.qte++), child: Text('+', style: texte(15, w: FontWeight.w800))),
              ])),
          const SizedBox(width: 12),
          Expanded(
              flex: 10,
              child: TextField(
                onChanged: (v) => setState(() => l.prix = _r2(double.tryParse(v.replaceAll(',', '.')) ?? 0)),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: texte(13.5),
                decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: '0,00 €', hintStyle: texte(13.5, c: kG)),
              )),
          const SizedBox(width: 12),
          Expanded(flex: 10, child: cel(_eur(l.prix * l.qte))),
        ]),
      );
    }

    final gauche = ListView(padding: EdgeInsets.zero, children: [
      _carte(Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Expanded(child: Text('Aucun client choisi', style: titre(15))),
        GestureDetector(
          onTap: () => setState(() => msg = 'Les clients V2 sont vides : le choix du client arrive avec la liste des clients.'),
          child: Container(constraints: const BoxConstraints(minHeight: 22), padding: const EdgeInsets.symmetric(horizontal: 9), alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(99)), child: Text('Changer client', style: texte(11.5, c: kG, w: FontWeight.w700))),
        ),
      ])),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => msg = 'Les produits V2 sont vides : ils arrivent avec le référencement 2027.'),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFCFD6C8), width: 1.5), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Rechercher un produit', style: texte(14, c: kG)), const Icon(Icons.search, color: kG, size: 18)]),
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () => setState(() {
            libres++;
            lignes.add(_Ligne('LIB${libres.toString().padLeft(4, '0')}'));
          }),
          child: Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 18), alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text('+ Ligne libre', style: texte(14, w: FontWeight.w800))),
        ),
      ]),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(border: Border.all(color: _bord, width: 1.5), borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          tete,
          if (lignes.isEmpty) Container(width: double.infinity, color: Colors.white, padding: const EdgeInsets.all(16), child: Text('Aucune ligne : cherche un produit ou ajoute une ligne libre.', style: texte(13.5, c: kG)))
          else
            for (var i = 0; i < lignes.length; i++) rang(lignes[i], i),
        ]),
      ),
    ]);
    final droite = ListView(padding: EdgeInsets.zero, children: [
      _carte(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('TOTAL', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
          _total(
              'Remise',
              SizedBox(
                width: 90,
                child: TextField(
                  onChanged: (v) => setState(() => remise = _r2(double.tryParse(v.replaceAll(',', '.')) ?? 0)),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.right,
                  style: texte(13.5),
                  decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: '0,00 €', hintStyle: texte(13.5)),
                ),
              )),
          _total('Total HT', Text(_eur(net / 1.2), style: texte(13.5))),
          Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [Text('Total TTC', style: titre(16)), Text(_eur(net), style: titre(28))])),
          Text('MOYEN DE PAIEMENT', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in ['Carte', 'Espèces', 'Chèque', 'Virement'])
              GestureDetector(
                onTap: () => setState(() => moyen = p),
                child: Container(height: 38, padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.center, decoration: BoxDecoration(color: moyen == p ? kV : Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kN, width: 1.5)), child: Text(p, style: texte(13, w: FontWeight.w700))),
              ),
          ]),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => setState(() {
              onglet = 'encaisser';
              msg = 'Non encaissé : cet écran n’est pas branché. Aucune facture générée.';
            }),
            child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)), child: Text('Encaisser et facturer', style: texte(14, w: FontWeight.w800))),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => setState(() {
              onglet = 'devis';
              msg = 'Devis non créé : cet écran n’est pas branché. Rien n’a été enregistré.';
            }),
            child: Container(height: 46, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)), child: Text('Faire le devis', style: texte(14, w: FontWeight.w800))),
          ),
          if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(msg, style: texte(13, w: FontWeight.w700))),
        ]),
        pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    ]);
    return Scaffold(
      backgroundColor: kFond,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Devis et encaissement V2', style: titre(25)),
                Container(width: 48, height: 4, margin: const EdgeInsets.fromLTRB(0, 7, 0, 5), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2))),
                Text('Comptoir : recherche, lignes, total, devis ou encaissement', style: texte(13, c: kG)),
              ]),
              Stack(clipBehavior: Clip.none, children: [
                const Icon(Icons.notifications_none, size: 24, color: kN),
                Positioned(right: -2, top: -2, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kFond, width: 2)))),
              ]),
            ]),
            const SizedBox(height: 14),
            onglets,
            const SizedBox(height: 14),
            Expanded(
              child: onglet == 'liste'
                  ? _liste()
                  : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: 15, child: gauche), const SizedBox(width: 14), Expanded(flex: 10, child: droite)]),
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
        appBar: BarreHaut('Devis et encaissement', actions: [
          Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.notifications_none, color: Colors.white, size: 24),
            Positioned(right: -1, top: -1, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2)))),
          ]),
        ]),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [_onglet('Devis', 'devis'), const SizedBox(width: 2), _onglet('Encaisser', 'encaisser'), const SizedBox(width: 2), _onglet('À encaisser', 'liste')]),
            ),
          ),
          Expanded(child: onglet == 'liste' ? _liste() : _saisie()),
        ]),
      );
}
