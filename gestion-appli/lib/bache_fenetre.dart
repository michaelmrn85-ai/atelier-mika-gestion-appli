part of 'prisecommande.dart';

// Maquette 2.2-G (24/12/2026) : produit vendu à la taille (bâche, prix au m²) — une fenêtre s'ouvre dans la Prise de commande :
// taille en cm, finition en dessin, quantité, prix d'achat HT (pour une ou pour toutes), total TTC proposé et modifiable, désignation créée toute seule
bool estAuM2(Map p) => p['bache'] is Map || '${p['ref']}' == 'BAC-0001';

Future<void> fenetreBache(BuildContext context, Pc e, Map p) async {
  final l = await showDialog<Ligne>(context: context, builder: (_) => _FenetreBache(p));
  if (l == null) return;
  e.lignes.add(l);
  e.pq = '';
  e.maj();
  e.majLiv();
}

class _FenetreBache extends StatefulWidget {
  final Map p;
  const _FenetreBache(this.p);
  @override
  State<_FenetreBache> createState() => _FenetreBacheState();
}

class _FenetreBacheState extends State<_FenetreBache> {
  double larg = 0, haut = 0, paSaisi = 0;
  double? ttcSaisi;
  int qte = 1;
  bool paUne = false;
  String? fin;
  String? nomSaisi;
  int cle = 0;

  Map get b => (widget.p['bache'] as Map?) ?? {};
  List<Map> get fins => [for (final f in (b['finitions'] as List? ?? []).whereType<Map>()) if (f['actif'] != false) f];
  double get pm2 => (num.tryParse('${widget.p['ttc']}') ?? 0).toDouble();
  int get lmax => (num.tryParse('${b['largeurMax'] ?? 490}') ?? 490).toInt();
  double get surface => (larg * haut).round() / 10000;
  double get propose => r2(surface * pm2 * qte);
  double get total => ttcSaisi ?? propose;
  String get grammage {
    final t = (b['types'] as List? ?? []).whereType<Map>().firstOrNull;
    return '${t?['grammage'] ?? 510}';
  }
  String get impression => '${widget.p['impression'] ?? '4/0 quadri recto'}'.replaceFirst(RegExp(r'^4/0 '), '');
  String get finNom => '${fins.where((f) => '${f['id']}' == fin).firstOrNull?['nom'] ?? ''}';
  String cm(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString().replaceAll('.', ',');
  String get nomAuto => 'Bâche ${cm(larg)} × ${cm(haut)} cm${finNom.isNotEmpty ? ' · ${finNom[0].toLowerCase()}${finNom.substring(1)}' : ''} · PVC $grammage g, $impression';
  String get nom => nomSaisi ?? nomAuto;
  String? get erreur => larg <= 0 || haut <= 0 ? 'Indique la largeur et la hauteur.' : math.min(larg, haut) > lmax ? 'Largeur d’impression maximale : $lmax cm (un des deux côtés doit faire $lmax cm ou moins).' : null;

  @override
  void initState() {
    super.initState();
    final d = fins.where((f) => f['defaut'] == true).firstOrNull ?? fins.firstOrNull;
    fin = d == null ? null : '${d['id']}';
  }

  String v2(double v) => v > 0 ? v.toStringAsFixed(2).replaceAll('.', ',') : '';

  Widget cadre(String lib, Widget w, {bool fort = false, Color? fond}) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
        decoration: BoxDecoration(color: fond ?? Colors.white, border: Border.all(color: fort ? kN : const Color(0xFFCFD6CA), width: fort ? 2.5 : 1.5), borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [Text(lib, style: texte(12, c: kG, w: FontWeight.w600)), const SizedBox(height: 3), w]),
      );

  Widget champCm(String lib, double v, ValueChanged<double> ch) => cadre(lib, Row(children: [
        Expanded(child: _Champ(valeur: v > 0 ? cm(v) : '', aide: '0', gras: true, clavier: const TextInputType.numberWithOptions(decimal: true), change: (s) => setState(() { ch(_num(s)); ttcSaisi = null; cle++; }))),
        Text(' cm', style: texte(13, c: kG)),
      ]));

  Widget carteFin(Map f) {
    final on = '${f['id']}' == fin;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() { fin = '${f['id']}'; nomSaisi = null; cle++; }),
      child: Container(
        width: 150,
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
        decoration: BoxDecoration(boxShadow: on ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null, color: Colors.white, border: Border.all(color: on ? kN : kBord, width: on ? 3 : 1.5), borderRadius: BorderRadius.circular(14), ),
        child: Column(children: [
          SizedBox(width: 120, height: 56, child: CustomPaint(painter: _DessinFin('${f['nom']}', on))),
          const SizedBox(height: 6),
          Text('${f['nom']}', textAlign: TextAlign.center, style: titre(12.5)),
        ]),
      ),
    );
  }

  Widget _vert(String t, VoidCallback f) => Material(
        color: kV,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kBordBouton, width: 1.5)),
        child: InkWell(borderRadius: BorderRadius.circular(14), onTap: f, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13), child: Text(t, style: titre(16)))),
      );

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.of(context).size.width > 760;
    final les = qte > 1 ? 'pour les $qte' : 'pour 1';
    final qteC = cadre('Quantité', _Quantite(qte, (q) => setState(() {
          if (ttcSaisi != null && qte > 0) ttcSaisi = r2(ttcSaisi! / qte * q);
          qte = q;
          cle++;
        })));
    final paC = cadre('Prix d’achat HT', Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: const Color(0xFFEEF1EB), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final o in [(false, qte > 1 ? 'pour les $qte' : 'pour toutes'), (true, 'pour une')])
            InkWell(
              onTap: () => setState(() { paUne = o.$1; cle++; }),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5), decoration: BoxDecoration(color: paUne == o.$1 ? kN : null, borderRadius: BorderRadius.circular(99)), child: Text(o.$2, style: texte(12, c: paUne == o.$1 ? Colors.white : kN, w: FontWeight.w700))),
            ),
        ]),
      ),
      const SizedBox(height: 4),
      Row(children: [Expanded(child: _Champ(key: ValueKey('pa$cle'), valeur: v2(paSaisi), aide: '—', clavier: const TextInputType.numberWithOptions(decimal: true), change: (s) => paSaisi = r2(_num(s)))), Text(' €', style: titre(14))]),
    ]));
    final ttcC = cadre('Total TTC · $les', Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [Expanded(child: _Champ(key: ValueKey('t$cle'), valeur: v2(total), aide: '0,00', gras: true, clavier: const TextInputType.numberWithOptions(decimal: true), fin: (s) => setState(() { final m = r2(_num(s)); ttcSaisi = m > 0 && m != propose ? m : null; }))), Text(' €', style: titre(16))]),
      Text(surface > 0 ? 'proposé : ${surface.toStringAsFixed(2).replaceAll('.', ',')} m² × ${euros(pm2)}${qte > 1 ? ' × $qte' : ''} = ${euros(propose)} · modifiable' : 'proposé d’après la taille · modifiable', style: texte(11.5, c: kG)),
    ]), fort: true);
    final err = erreur;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [Expanded(child: Text('${widget.p['produit'] ?? 'Bâche'} · prix au m²', style: titre(22))), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded))]),
            Text('Bâche PVC $grammage g, impression $impression · prix de vente de la Gestion : ${euros(pm2)} TTC le m²', style: texte(13.5, c: kG)),
            const SizedBox(height: 14),
            Text('Taille d’une bâche', style: texte(13, c: kG, w: FontWeight.w700)),
            const SizedBox(height: 7),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: champCm('Largeur', larg, (v) => larg = v)),
              const SizedBox(width: 10),
              Expanded(child: champCm('Hauteur', haut, (v) => haut = v)),
              if (large) ...[
                const SizedBox(width: 10),
                Expanded(child: cadre('Surface', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${surface.toStringAsFixed(2).replaceAll('.', ',')} m²', style: titre(19)), Text('largeur max. d’impression : $lmax cm', style: texte(11.5, c: kG))]), fond: kFond)),
              ],
            ]),
            if (!large) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Surface : ${surface.toStringAsFixed(2).replaceAll('.', ',')} m² · largeur max. $lmax cm', style: texte(12.5, c: kG))),
            if (fins.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('Finition', style: texte(13, c: kG, w: FontWeight.w700)),
              const SizedBox(height: 7),
              Wrap(spacing: 10, runSpacing: 10, children: [for (final f in fins) carteFin(f)]),
            ],
            const SizedBox(height: 14),
            if (large)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 2, child: qteC), const SizedBox(width: 10), Expanded(flex: 3, child: paC), const SizedBox(width: 10), Expanded(flex: 3, child: ttcC)])
            else ...[
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [qteC, const SizedBox(width: 10), Expanded(child: paC)]),
              const SizedBox(height: 10),
              ttcC,
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
              decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Désignation sur le devis et la facture (créée toute seule, modifiable)', style: texte(12, c: kG)),
                _Champ(key: ValueKey('n$cle'), valeur: nom, gras: true, change: (s) => nomSaisi = corrigerAccent(s)),
              ]),
            ),
            if (err != null && (larg > 0 || haut > 0)) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err, style: texte(13, c: _rouge, w: FontWeight.w700))),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              _BoutonB('Annuler', () => Navigator.pop(context), haut: 48),
              const SizedBox(width: 10),
              Opacity(
                opacity: err == null && total > 0 ? 1 : .45,
                child: _vert('Ajouter à la commande', () {
                  if (err != null || total <= 0) return;
                  final paTot = paUne ? r2(paSaisi * qte) : paSaisi;
                  final l = Ligne(
                    ref: '${widget.p['ref']}',
                    nom: nom.trim().isEmpty ? nomAuto : nom.trim(),
                    cat: 'support',
                    qte: qte,
                    plein: r2(surface * pm2),
                    montant: total,
                    paHtTot: paTot,
                    poids: r2(math.max(0.2, surface * 0.51)),
                    delai: int.tryParse('${widget.p['delai']}') ?? 3,
                  )..recalc();
                  Navigator.pop(context, l);
                }),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

// Dessin de la finition, comme sur le site (parcours-bache.js) : ourlet en pointillé, œillets aux coins ou tous les N cm
class _DessinFin extends CustomPainter {
  final String nom;
  final bool on;
  _DessinFin(this.nom, this.on);
  @override
  void paint(Canvas c, Size s) {
    final n = nom.toLowerCase();
    final r = Rect.fromLTWH(2, 6, s.width - 4, s.height - 12);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = Colors.white);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = on ? kN : const Color(0xFF9AA394)..style = PaintingStyle.stroke..strokeWidth = 2);
    if (n.contains('ourlet')) {
      final i = r.deflate(3.5), p = Paint()..color = const Color(0xFF9AA394)..strokeWidth = 1;
      for (double x = i.left; x < i.right; x += 5) {
        c.drawLine(Offset(x, i.top), Offset(math.min(x + 3, i.right), i.top), p);
        c.drawLine(Offset(x, i.bottom), Offset(math.min(x + 3, i.right), i.bottom), p);
      }
      for (double y = i.top; y < i.bottom; y += 5) {
        c.drawLine(Offset(i.left, y), Offset(i.left, math.min(y + 3, i.bottom)), p);
        c.drawLine(Offset(i.right, y), Offset(i.right, math.min(y + 3, i.bottom)), p);
      }
    }
    final pts = <Offset>[];
    final m = RegExp(r'tous les (\d+)').firstMatch(n);
    final z = r.deflate(6);
    if (n.contains('coins') && m == null) {
      pts.addAll([z.topLeft, z.topRight, z.bottomLeft, z.bottomRight]);
    } else if (m != null) {
      final cmv = int.parse(m.group(1)!), nx = math.max(2, (280 / cmv).round().clamp(2, 10)), ny = math.max(1, (80 / cmv).round().clamp(1, 4));
      for (var i = 0; i <= nx; i++) {
        pts.add(Offset(z.left + z.width * i / nx, z.top));
        pts.add(Offset(z.left + z.width * i / nx, z.bottom));
      }
      for (var j = 1; j < ny; j++) {
        pts.add(Offset(z.left, z.top + z.height * j / ny));
        pts.add(Offset(z.right, z.top + z.height * j / ny));
      }
    }
    for (final o in pts) {
      c.drawCircle(o, 2.6, Paint()..color = const Color(0xFFE9ECE6));
      c.drawCircle(o, 2.6, Paint()..color = kN..style = PaintingStyle.stroke..strokeWidth = 1.3);
    }
  }

  @override
  bool shouldRepaint(_DessinFin o) => o.nom != nom || o.on != on;
}
