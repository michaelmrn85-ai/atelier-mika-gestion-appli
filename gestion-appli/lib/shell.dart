import 'dart:async';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'produits_v2.dart';
import 'clients_v2.dart';
import 'devis_v2.dart';
import 'production_v2.dart';
import 'api.dart';
import 'data.dart';
import 'rubriques.dart';
import 'ecrans.dart';
import 'commandes.dart';
import 'alerte.dart';
import 'accueil.dart';
import 'factures.dart';
import 'reglages.dart';
import 'scan_qr.dart';
import 'rendez_vous.dart';
import 'avis_site.dart';
import 'modules_natifs.dart';
import 'promos_natives.dart';
import 'vitrine_native.dart';
import 'compta_native.dart';
import 'push.dart';

/// Barre du bas des maquettes : Accueil · Commandes · Chat · Plus (pastille rouge = à traiter)
class Shell extends StatefulWidget {
  final VoidCallback onDeconnexion;
  const Shell({super.key, required this.onDeconnexion});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int onglet = 10;
  bool charge = false;
  Timer? t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Alertes.onglet.addListener(_versOnglet);
    WidgetsBinding.instance.addPostFrameCallback((_) => _versOnglet());
    recharger();
    t = Timer.periodic(const Duration(seconds: 20), (_) => recharger());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState e) {
    if (e == AppLifecycleState.resumed) {
      recharger();
      Push.enregistrer();
    }
  }

  void _versOnglet() {
    final v = Alertes.onglet.value;
    if (v == null || !mounted) return;
    Alertes.onglet.value = null;
    setState(() => onglet = v);
    recharger();
  }

  @override
  void dispose() {
    Alertes.onglet.removeListener(_versOnglet);
    WidgetsBinding.instance.removeObserver(this);
    t?.cancel();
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

  static const largeur = 78.0;

  Widget _item(int i, IconData ic, String l, int badge, Color bc) {
    final on = onglet == i;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() => onglet = i);
        recharger();
      },
      child: SizedBox(
        width: largeur,
        height: 68,
        child: Stack(alignment: Alignment.center, children: [
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
                width: 40,
                height: 28,
                decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                child: Icon(ic, size: 22, color: on ? kN : kG)),
            const SizedBox(height: 3),
            Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: titre(11, c: on ? kN : kG)),
          ]),
          if (badge > 0)
            Positioned(
                top: 6,
                right: 10,
                child: Container(
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(color: bc, borderRadius: BorderRadius.circular(9)),
                    alignment: Alignment.center,
                    child: Text('$badge', style: texte(11, c: Colors.white, w: FontWeight.w700)))),
        ]),
      ),
    );
  }

  /// Bouton QR : ouvre le lecteur (QR du bon de commande, QR ou code du client)
  Widget _itemQr() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EcranScan())),
      child: SizedBox(
        width: largeur,
        height: 68,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(width: 46, height: 46, decoration: const BoxDecoration(color: kV, shape: BoxShape.circle), child: const Icon(Icons.qr_code_scanner, size: 26, color: kN)),
          const SizedBox(height: 1),
          Text('QR', maxLines: 1, style: texte(11, c: kN, w: FontWeight.w800)),
        ]),
      ),
    );
  }

  Widget _ligneQr() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EcranScan())),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const Icon(Icons.qr_code_scanner, size: 20, color: kN),
          const SizedBox(width: 12),
          Expanded(child: Text('Scanner une commande', maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(14, c: kN, w: FontWeight.w800))),
        ]),
      ),
    );
  }

  /// Ligne du menu latéral (tablette) : maquette T00 à T06
  Widget _ligne(int i, IconData ic, String l, int badge, Color bc) {
    final on = onglet == i;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() => onglet = i);
        recharger();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 3),
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(ic, size: 20, color: on ? kN : const Color(0xFFC9D2C4)),
          const SizedBox(width: 12),
          Expanded(child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: titre(14, c: on ? kN : const Color(0xFFC9D2C4)))),
          if (badge > 0)
            Container(
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(color: bc, borderRadius: BorderRadius.circular(10)),
                alignment: Alignment.center,
                child: Text('$badge', style: texte(11.5, c: Colors.white, w: FontWeight.w700))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rouge = const Color(0xFFDC2626);
    final pages = <Widget>[
      const MailEcran(),
      const DevisEcran(),
      const Factures(),
      Commandes(recharger: recharger),
      const ComptesClients(),
      const GestionSiteAppli(),
      const MailingEcran(),
      ChatRdvEcran(recharger: recharger),
      const TraficEcran(),
      Parametrage(onDeconnexion: widget.onDeconnexion),
      const Accueil(),
      const ProduitsV2(),
      const ClientsV2(),
      const DevisV2(),
      const ProductionV2(),
      const RendezVousEcran(),
      const AvisSiteEcran(),
      const PromosNatives(),
      const FormulairesNatifs(),
      const VitrineNative(),
      const PaiementsNatifs(),
      const ServeurNatif(),
      const ComptabiliteNative(),
    ];
    final menu = <List<Object>>[
      [10, Icons.home_outlined, 'Accueil', 0, kN],
      [11, Icons.sell_outlined, 'Produits', 0, kN],
      [17, Icons.local_offer_outlined, 'Promos', 0, kN],
      [0, Icons.mail_outline, 'Mail', Donnees.mailNonLus, rouge],
      [12, Icons.people_outline, 'Clients', 0, kN],
      [6, Icons.campaign_outlined, 'Mailing', 0, kN],
      [13, Icons.request_quote_outlined, 'Devis et encaissement', 0, kN],
      [3, Icons.print_outlined, 'Production', Donnees.aTraiter('t'), rouge],
      [18, Icons.assignment_outlined, 'Formulaires', 0, kN],
      [15, Icons.event_outlined, 'Rendez-vous', 0, kN],
      [16, Icons.star_outline, 'Avis du site', 0, kN],
      [19, Icons.storefront_outlined, 'Vitrine', 0, kN],
      [20, Icons.payments_outlined, 'Paiements en ligne', 0, kN],
      [7, Icons.chat_bubble_outline, 'Chat live', Donnees.messages('t'), rouge],
      [8, Icons.bar_chart, 'Trafic web et appli', 0, kN],
      [21, Icons.dns_outlined, 'Serveur', 0, kN],
      [9, Icons.settings_outlined, 'Paramétrage', 0, kN],
      [22, Icons.calculate_outlined, 'Comptabilité', 0, kN],
      [2, Icons.description_outlined, 'Facturation', 0, kN],
      [5, Icons.language, 'Site et appli', 0, kN],
      [1, Icons.request_quote_outlined, 'Anciens devis', 0, kN],
      [4, Icons.people_outline, 'Anciens comptes clients', 0, kN],
      [14, Icons.inventory_2_outlined, 'Liste des commandes V2', 0, kN],
    ];
    final large = MediaQuery.of(context).size.width >= 700;
    if (large) {
      return Scaffold(
        body: Row(children: [
          Container(
            width: 226,
            color: kN,
            child: SafeArea(
              right: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                      padding: const EdgeInsets.fromLTRB(6, 4, 6, 16),
                      child: Row(children: [
                        const MarqueGestion(largeur: 42),
                        const SizedBox(width: 10),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Atelier Mika', style: titre(17, c: Colors.white)),
                          Text('GESTION', style: texte(10.5, c: kV, w: FontWeight.w600).copyWith(letterSpacing: 1.5)),
                        ]),
                      ])),
                  _ligneQr(),
                  Expanded(
                      child: ListView(padding: EdgeInsets.zero, children: [
                    for (final m in menu) _ligne(m[0] as int, m[1] as IconData, m[2] as String, m[3] as int, m[4] as Color),
                  ])),
                ]),
              ),
            ),
          ),
          Expanded(child: LayoutBuilder(builder: (context, contraintes) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(size: Size(contraintes.maxWidth, media.size.height)),
              child: pages[onglet],
            );
          })),
        ]),
      );
    }
    return Scaffold(
      body: pages[onglet],
      bottomNavigationBar: SafeArea(
        top: false,
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _item(10, Icons.home_outlined, 'Accueil', 0, rouge),
          _item(3, Icons.print_outlined, 'Production', Donnees.aTraiter('t'), rouge),
          _itemQr(),
          SizedBox(
            width: largeur,
            height: 68,
            child: TextButton(
              onPressed: () async {
                final choix = await showModalBottomSheet<int>(
                  context: context,
                  useSafeArea: true,
                  isScrollControlled: true,
                  builder: (ctx) => FractionallySizedBox(
                    heightFactor: 0.8,
                    child: Column(children: [
                      const BarreHaut('Menus Gestion'),
                      Expanded(child: ListView(children: [
                        for (final m in menu)
                          ListTile(
                            leading: Icon(m[1] as IconData),
                            title: Text(m[2] as String, style: titre(16)),
                            selected: onglet == m[0],
                            selectedTileColor: kD,
                            onTap: () => Navigator.pop(ctx, m[0] as int),
                          ),
                      ])),
                    ]),
                  ),
                );
                if (choix == null || !mounted) return;
                setState(() => onglet = choix);
                recharger();
              },
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.menu, size: 22),
                Text('Menus', style: titre(11)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
