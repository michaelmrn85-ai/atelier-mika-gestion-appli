import 'package:flutter/material.dart';
import 'donnees.dart';
import 'menu.dart';
import 'theme.dart';

/// Accueil — maquette 2.0-A v3 validée le 22/12/2026 : même contenu que la Gestion web (Bonjour, À faire, CA encaissé, En chiffres, Raccourcis),
/// avec l'écart du chiffre d'affaires par rapport à la même période juste avant.
class Accueil extends StatelessWidget {
  const Accueil({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bx) {
        final large = bx.maxWidth >= 760;
        return ValueListenableBuilder<int>(
          valueListenable: Chiffres.tic,
          builder: (_, __, ___) => RefreshIndicator(
            color: kN,
            onRefresh: Chiffres.charger,
            child: ListView(padding: EdgeInsets.fromLTRB(large ? 24 : 14, large ? 20 : 14, large ? 24 : 14, 24), children: [
              _Bonjour(large: large),
              SizedBox(height: large ? 18 : 14),
              const Section('Chiffre d’affaires encaissé'),
              const SizedBox(height: 10),
              _ca(large),
              SizedBox(height: large ? 18 : 14),
              const Section('En chiffres'),
              const SizedBox(height: 10),
              _grille(large ? 4 : 2, [
                _Chiffre(Icons.mail_outline, Chiffres.mails, Chiffres.mails == 1 ? 'mail non lu' : 'mails non lus', 'mail'),
                _Chiffre(Icons.inventory_2_outlined, Chiffres.produits, 'produits dans la Gestion', 'produitsv2'),
                _Chiffre(Icons.people_outline, Chiffres.clients, 'clients', 'clientsv2'),
                _Chiffre(Icons.assignment_outlined, Chiffres.commandes, 'commandes enregistrées', 'productionv2'),
              ]),
              SizedBox(height: large ? 18 : 14),
              const Section('Raccourcis'),
              const SizedBox(height: 10),
              _grille(large ? 6 : 3, const [
                _Raccourci(Icons.euro_rounded, 'Prise de commande', 'prisecommande'),
                _Raccourci(Icons.calculate_outlined, 'Comptabilité', 'compta'),
                _Raccourci(Icons.campaign_outlined, 'Mailing et notifications', 'mailingnotif'),
                _Raccourci(Icons.sell_outlined, 'Promos', 'promosv2'),
                _Raccourci(Icons.people_outline, 'Clients', 'clientsv2'),
                _Raccourci(Icons.trending_up, 'Trafic web et appli', 'trafserv'),
              ]),
            ]),
          ),
        );
      });

  Widget _grille(int n, List<Widget> l) {
    final lignes = <Widget>[];
    for (var i = 0; i < l.length; i += n) {
      final r = l.sublist(i, (i + n).clamp(0, l.length));
      lignes.add(Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
        child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var k = 0; k < n; k++) ...[if (k > 0) const SizedBox(width: 12), Expanded(child: k < r.length ? r[k] : const SizedBox())]])),
      ));
    }
    return Column(children: lignes);
  }

  Widget _ca(bool large) {
    final j = Chiffres.jRef, s0 = Chiffres.sRef0, m0 = Chiffres.mRef0, m1 = Chiffres.mRef1;
    final a = _CA('Aujourd’hui', Chiffres.caJ, Chiffres.caJ0, j == null ? '' : 'vs ${jourSeul(j)} dernier', large: large);
    final b = _CA(large ? 'Cette semaine' : 'Semaine', Chiffres.caS, Chiffres.caS0, s0 == null ? '' : 'vs semaine dernière, même jour', large: large, court: !large);
    final c = _CA(large ? 'Ce mois-ci' : 'Mois', Chiffres.caM, Chiffres.caM0, m0 == null || m1 == null ? '' : 'vs 1er → ${m1.day} ${moisSeul(m0)}', large: large, court: !large);
    if (large) return _grille(3, [a, b, c]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 10), _grille(2, [b, c])]);
  }
}

class _Bonjour extends StatelessWidget {
  final bool large;
  const _Bonjour({required this.large});
  @override
  Widget build(BuildContext context) {
    final h = DateTime.now().hour;
    final salut = h < 5 || h >= 18 ? 'Bonsoir' : 'Bonjour';
    final cases = [
      _AFaire(Chiffres.mails, 'mail à lire', 'mails à lire', 'Ouvrir', 'mail'),
      _AFaire(Chiffres.devisAtt, 'devis attend le client', 'devis attendent le client', 'Voir', 'devislist'),
      _AFaire(Chiffres.prod, 'commande en production', 'commandes en production', 'Voir', 'productionv2'),
    ];
    final tete = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$salut Michaël', style: titre(large ? 24 : 22, c: kN)),
      const SizedBox(height: 2),
      Text('Voici où en est l’atelier.', style: texte(13.5, c: kG)),
    ]);
    return Container(
      padding: EdgeInsets.all(large ? 16 : 14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
      child: large
          ? Row(children: [
              SizedBox(width: 220, child: tete),
              const SizedBox(width: 12),
              for (var i = 0; i < cases.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: cases[i])],
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [tete, for (final c in cases) Padding(padding: const EdgeInsets.only(top: 8), child: c)]),
    );
  }
}

class _AFaire extends StatelessWidget {
  final int? n;
  final String un, plusieurs, go, cle;
  const _AFaire(this.n, this.un, this.plusieurs, this.go, this.cle);
  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFF6F8F3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kMenuBord, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Nav.aller(cle),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: (n ?? 0) > 0 ? kV : const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(11)),
                child: Center(child: Text(n == null ? '—' : '$n', style: titre(17, c: (n ?? 0) > 0 ? kN : kRailTexte))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(n == 1 ? un : plusieurs, style: texte(13.5, c: kN, w: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text('$go →', style: texte(11.5, c: kVt, w: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _CA extends StatelessWidget {
  final String lib, vs;
  final double? v, avant;
  final bool large, court;
  const _CA(this.lib, this.v, this.avant, this.vs, {required this.large, this.court = false});
  @override
  Widget build(BuildContext context) {
    Widget? ecart;
    if (v != null && avant != null) {
      final d = v! - avant!;
      final monte = d >= 0;
      final pc = avant! > 0 ? (d / avant! * 100).round() : null;
      final signe = monte ? '+' : '−';
      final txt = court ? '${monte ? '▲' : '▼'} ${pc == null ? euros(d) : '$signe${pc.abs()} %'}' : '${monte ? '▲' : '▼'} $signe${euros(d.abs())}${pc == null ? '' : ' · $signe${pc.abs()} %'}';
      ecart = Wrap(spacing: 7, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(color: monte ? kV : kN, borderRadius: BorderRadius.circular(99)),
          child: Text(txt, style: texte(11.5, c: monte ? kN : Colors.white, w: FontWeight.w800)),
        ),
        if (!court && vs.isNotEmpty) Text('$vs (${euros(avant)})', style: texte(11.5, c: kG, w: FontWeight.w600)),
      ]);
    }
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBordBouton, width: 1.5)),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Nav.aller('compta'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lib.toUpperCase(), style: etiquette(10.5)),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(euros(v), style: titre(large ? 28 : 24))),
            if (ecart != null) ...[const SizedBox(height: 6), ecart],
          ]),
        ),
      ),
    );
  }
}

class _Chiffre extends StatelessWidget {
  final IconData ic;
  final int? n;
  final String lib, cle;
  const _Chiffre(this.ic, this.n, this.lib, this.cle);
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBord, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Nav.aller(cle),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Container(width: 38, height: 38, decoration: BoxDecoration(color: kPale, borderRadius: BorderRadius.circular(12)), child: Icon(ic, size: 20, color: kN)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(nombre(n), style: titre(22)),
                  Text(lib, style: texte(12, c: kG, w: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _Raccourci extends StatelessWidget {
  final IconData ic;
  final String lib, cle;
  const _Raccourci(this.ic, this.lib, this.cle);
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBord, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Nav.aller(cle),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
            child: Column(children: [
              Container(width: 46, height: 46, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(15)), child: Icon(ic, size: 22, color: kV)),
              const SizedBox(height: 8),
              Text(lib, textAlign: TextAlign.center, style: texte(12.5, w: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      );
}
