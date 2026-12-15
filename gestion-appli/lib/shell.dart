import 'push.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'trafic_direct.dart';
import 'theme.dart';
import 'clients_v2.dart';
import 'devis_v2.dart';
import 'api.dart';
import 'data.dart';
import 'rubriques.dart';
import 'ecrans.dart';
import 'commandes.dart';
import 'alerte.dart';
import 'accueil.dart';
import 'factures.dart';
import 'scan_qr.dart';
import 'flottants.dart';
import 'gestion27.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Coquille de l'appli Gestion 2027 : barre du bas (téléphone) ou menu noir (tablette)
class Shell extends StatefulWidget {
  final VoidCallback onDeconnexion;
  const Shell({super.key, required this.onDeconnexion});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int onglet = 0;
  bool charge = false;
  Timer? t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Alertes.onglet.addListener(_versOnglet);
    WidgetsBinding.instance.addPostFrameCallback((_) => _versOnglet());
    recharger();
    TraficDirect.i.demarrer();
    t = Timer.periodic(const Duration(seconds: 20), (_) => recharger());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState e) {
    if (e == AppLifecycleState.resumed) Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) recharger();   // on laisse le réseau du téléphone se réveiller avant de relire le serveur
    });
  }

  void _versOnglet() {
    final v = Alertes.onglet.value;
    if (v == null || !mounted) return;
    Alertes.onglet.value = null;
    Push.lu(v);
    setState(() => onglet = v);
    recharger();
  }

  @override
  void dispose() {
    Alertes.onglet.removeListener(_versOnglet);
    WidgetsBinding.instance.removeObserver(this);
    t?.cancel();
    TraficDirect.i.arreter();
    super.dispose();
  }

  Future<void> recharger() async {
    final ok = await Donnees.charger();
    if (!mounted) return;
    if (!ok) {
      await Api.deconnecter();
      widget.onDeconnexion();
      return;
    }
    setState(() => charge = true);
  }

  // Charte 2027 (maquette validée le 11/12/2026) : 9 rubriques
  // 0 Accueil · 1 Production · 2 Mail · 3 Chat et RDV · 4 Clients · 5 Formulaires et avis · 6 Produits · 7 Promos · 8 Compta
  // 9 Réglages · 10 Devis et encaissement · 11 Site et appli · 12 Mailing · 13 Trafic web · 14 Facturation
  static const _ic = <int, IconData>{
    0: Icons.home_outlined,
    1: Icons.print_outlined,
    2: Icons.mail_outline,
    3: Icons.chat_bubble_outline,
    4: Icons.people_outline,
    5: Icons.assignment_outlined,
    6: Icons.sell_outlined,
    7: Icons.percent,
    8: Icons.account_balance_wallet_outlined,
    10: Icons.request_quote_outlined,
    12: Icons.campaign_outlined,
    13: Icons.monitor_heart_outlined,
  };
  static const _noms = <int, String>{0: 'Accueil', 1: 'Production', 2: 'Mail', 3: 'Chat et rendez-vous', 4: 'Clients', 5: 'Formulaires et avis', 6: 'Produits', 7: 'Promos', 8: 'Comptabilité', 9: 'Paramétrage', 10: 'Devis et encaissement', 12: 'Mailing et notifications', 13: 'Trafic et serveur'};

  /// Même organisation que le menu de la Gestion web : groupe → rubriques
  static const _groupes = <List<Object>>[['Au quotidien', [10, 1, 2, 3]], ['Clients', [4, 5, 12]], ['Site et appli', [6, 7, 13]], ['Administration', [8, 9]]];

  int _badge(int i) => switch (i) { 1 => Donnees.aTraiter('t'), 2 => Donnees.mailNonLus, 3 => Donnees.messages('t'), _ => 0 };

  void _aller(int i) {
    Push.lu(i);
    setState(() => onglet = i);
    recharger();
  }

  void _scanner() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EcranScan()));

  /// Barre du bas : Accueil · Production · Mail · Chat, RDV · Menu
  Widget _item(int? i, IconData ic, String l, int badge) {
    final on = i == null ? onglet > 3 : onglet == i;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (i == null) {
          _menu();
        } else {
          _aller(i);
        }
      },
      child: Container(
        width: 66,
        height: 62,
        decoration: BoxDecoration(border: Border(top: BorderSide(color: on ? kV : Colors.transparent, width: 3))),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ic, size: 22, color: on ? kN : kG),
            const SizedBox(height: 2),
            Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(10.5, c: on ? kN : kG, w: on ? FontWeight.w800 : FontWeight.w500)),
          ]),
          if (badge > 0) Positioned(top: 4, right: 8, child: Pastille27(badge)),
        ]),
      ),
    );
  }

  /// Feuille « Toutes les rubriques » : 9 tuiles, Réglages, Scanner un QR
  void _menu() => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: kT, borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 10),
              titre27('Toutes les rubriques'),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final g in _groupes) ...[
                      Padding(padding: const EdgeInsets.fromLTRB(2, 12, 0, 6), child: Text((g[0] as String).toUpperCase(), style: texte(10.5, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.4))),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final i in g[1] as List<int>)
                          GestureDetector(
                            onTap: () {
                              Navigator.pop(c);
                              _aller(i);
                            },
                            child: Container(
                              width: (MediaQuery.of(c).size.width - 32 - 16) / 3,
                              height: 84,
                              decoration: BoxDecoration(color: onglet == i ? kD : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: onglet == i ? kV : kBord, width: 1.5)),
                              child: Stack(children: [
                                Center(
                                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                                  Container(width: 36, height: 36, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(11)), child: Icon(_ic[i] ?? Icons.settings_outlined, size: 20, color: kV)),
                                  const SizedBox(height: 5),
                                  Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(_noms[i]!, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: texte(11, w: FontWeight.w700).copyWith(height: 1.1))),
                                ])),
                                if (_badge(i) > 0) Positioned(top: 6, right: 6, child: Pastille27(_badge(i))),
                              ]),
                            ),
                          ),
                      ]),
                    ],
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () {
                  Navigator.pop(c);
                  _aller(13);
                },
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(16), border: Border.all(color: kV, width: 2)),
                  child: Row(children: [
                    Container(width: 38, height: 38, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.monitor_heart_outlined, size: 20, color: kV)),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Trafic web et appli', style: titre(13.5))),
                    ListenableBuilder(listenable: TraficDirect.i, builder: (_, __) => Text('${TraficDirect.i.enLigne} en ligne · LIVE', style: texte(11.5, c: kVt, w: FontWeight.w800))),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: _boutonSheet(Icons.settings_outlined, 'Paramétrage', false, () {
                  Navigator.pop(c);
                  _aller(9);
                })),
                const SizedBox(width: 8),
                Expanded(child: _boutonSheet(Icons.qr_code_scanner, 'Scanner un QR', true, () {
                  Navigator.pop(c);
                  _scanner();
                })),
              ]),
            ]),
          ),
        ),
      );

  Widget _boutonSheet(IconData ic, String t, bool vert, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          height: 46,
          decoration: BoxDecoration(color: vert ? kN : Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: kN, width: 1.5)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(ic, size: 19, color: vert ? kV : kN), const SizedBox(width: 7), Text(t, style: titre(14, c: vert ? kV : kN))]),
        ),
      );

  /// Ligne du menu noir (tablette)
  Widget _ligne(int i, IconData ic, String l, int badge) {
    final on = onglet == i;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _aller(i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 3),
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(ic, size: 20, color: on ? kN : const Color(0xFFC9D2C4)),
          const SizedBox(width: 12),
          Expanded(child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(14, c: on ? kN : const Color(0xFFC9D2C4), w: on ? FontWeight.w800 : FontWeight.w500))),
          if (badge > 0) Pastille27(badge, bord: on ? kV : kN),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const Accueil(),
      Commandes(recharger: recharger),
      const MailEcran(),
      ChatRdvEcran(recharger: recharger),
      const ClientsV2(),
      const FormulairesAvis(),
      const ProduitsEcran(),
      const PromosEcran(),
      const ComptaEcran(),
      Parametrage(onDeconnexion: widget.onDeconnexion),
      const DevisV2(),
      const GestionSiteAppli(),
      const MailingEcran(),
      const TraficEcran(),
      const Factures(),
    ];
    if (onglet < 0 || onglet >= pages.length) onglet = 0;
    final large = MediaQuery.of(context).size.width >= 700;
    if (large) {
      return Scaffold(
        body: Flottants(
            ouvrirChatComplet: () => setState(() => onglet = 3),
            child: Row(children: [
              Container(
                width: 226,
                color: kN,
                child: SafeArea(
                  right: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                        child: SvgPicture.asset('assets/logo/logo-complet-blanc-vert.svg', height: 22),
                      ),
                      Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 16), child: Text('GESTION', style: texte(10.5, c: kV, w: FontWeight.w700).copyWith(letterSpacing: 1.8))),
                      Expanded(
                          child: ListView(padding: EdgeInsets.zero, children: [
                        _ligne(0, _ic[0]!, _noms[0]!, 0),
                        for (final g in _groupes) ...[
                          Padding(padding: const EdgeInsets.fromLTRB(10, 12, 10, 4), child: Text((g[0] as String).toUpperCase(), style: texte(10, c: kV, w: FontWeight.w700).copyWith(letterSpacing: 1.4))),
                          for (final i in g[1] as List<int>) _ligne(i, _ic[i] ?? Icons.settings_outlined, _noms[i]!, _badge(i)),
                        ],
                      ])),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: _scanner,
                        child: Container(
                          height: 44,
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.qr_code_scanner, size: 19, color: kN), const SizedBox(width: 8), Text('Scanner un QR', style: titre(14))]),
                        ),
                      ),
                                    ]),
                  ),
                ),
              ),
              Expanded(child: pages[onglet]),
            ])),
      );
    }
    return Scaffold(
      body: Flottants(basMobile: 0, ouvrirChatComplet: () => setState(() => onglet = 3), child: pages[onglet]),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kT, width: 1.5))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _item(0, Icons.home_outlined, 'Accueil', 0),
              _item(1, Icons.print_outlined, 'Production', _badge(1)),
              _item(2, Icons.mail_outline, 'Mail', _badge(2)),
              _item(3, Icons.chat_bubble_outline, 'Chat, RDV', _badge(3)),
              _item(null, Icons.grid_view_rounded, 'Menu', [for (final i in const [4, 5, 6, 7, 8, 12]) _badge(i)].fold(0, (a, b) => a + b)),
            ]),
          ),
        ),
      ),
    );
  }
}
