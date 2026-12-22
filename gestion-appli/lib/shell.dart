import 'package:flutter/services.dart';
import 'push.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
import 'flottants.dart';
import 'gestion27.dart';
import 'prise_commande.dart';

/// Coquille de l'appli Gestion (maquette AD) : barre du bas (téléphone) ou menu blanc de la Gestion web (tablette)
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
    Live.charger();
    final ok = await Donnees.charger();
    if (!mounted) return;
    if (!ok) {
      await Api.deconnecter();
      widget.onDeconnexion();
      return;
    }
    setState(() => charge = true);
  }

  // Maquette AD (validée le 21/12/2026) : les 16 rubriques de la Gestion web, rangées pareil.
  // 0 Accueil · 1 Production · 2 Mail · 3 Chat et RDV · 4 Clients · 5 Formulaires et avis · 6 Produits · 7 Promos · 8 Compta
  // 9 Paramétrage · 10 Devis · 11 Site et appli · 12 Mailing · 13 Trafic · 14 Facture · 15 Prise de commande · 16 Studio
  static const _ic = <int, IconData>{
    0: Icons.home_outlined,
    1: Icons.settings_suggest_outlined,
    2: Icons.mail_outline,
    3: Icons.chat_bubble_outline,
    4: Icons.people_outline,
    5: Icons.star_outline,
    6: Icons.grid_view_outlined,
    7: Icons.percent,
    8: Icons.menu_book_outlined,
    9: Icons.settings_outlined,
    10: Icons.description_outlined,
    12: Icons.campaign_outlined,
    13: Icons.show_chart,
    14: Icons.euro,
    15: Icons.add,
    16: Icons.brush_outlined,
  };
  static const _noms = <int, String>{0: 'Accueil', 1: 'Production', 2: 'Mail', 3: 'Chat et rendez-vous', 4: 'Clients', 5: 'Formulaires et avis', 6: 'Produits', 7: 'Promos', 8: 'Comptabilité', 9: 'Paramétrage', 10: 'Devis', 12: 'Mailing et notifications', 13: 'Trafic et serveur', 14: 'Facture', 15: 'Prise de commande', 16: 'Studio'};
  static const _court = <int, String>{3: 'Chat et RDV', 12: 'Mailing et notifs', 8: 'Compta', 15: 'Prise de co’'};

  /// Même organisation que le menu de la Gestion web : groupe → rubriques
  static const _groupes = <List<Object>>[['Au quotidien', [15, 10, 14, 1, 2, 3]], ['Clients', [4, 5, 12]], ['Site et appli', [6, 7, 16, 13]], ['Administration', [8, 9]]];

  int _badge(int i) => switch (i) { 1 => Donnees.aTraiter('t'), 2 => Donnees.mailNonLus, 3 => Donnees.messages('t'), 15 => Live.nb.value, _ => 0 };

  void _aller(int i) {
    toutGererLarge.value = null;
    Push.lu(i);
    setState(() => onglet = i);
    recharger();
  }

  /// Barre du bas : Accueil · Prise de co’ · Production · Mail · Tout
  Widget _item(int? i, IconData ic, String l, int badge) {
    final on = i == null ? !const [0, 15, 1, 2].contains(onglet) : onglet == i;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => i == null ? _menu() : _aller(i),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(99)),
              child: Icon(ic, size: 21, color: on ? kN : kG),
            ),
            if (badge > 0) Positioned(top: -5, right: 2, child: _pastilleNoire(badge)),
          ]),
          const SizedBox(height: 3),
          Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(10.5, c: on ? kN : kG, w: on ? FontWeight.w700 : FontWeight.w500)),
        ]),
      ),
    );
  }

  Widget _pastilleNoire(int n) => Container(
        constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(9)),
        child: Text(n > 99 ? '99+' : '$n', style: titre(10, c: kV)),
      );

  /// Feuille « Toutes les rubriques » : les 16 rubriques en 4 colonnes, par groupe
  void _menu() => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: const Color(0xFFD5DBD0), borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 10),
              titre27('Toutes les rubriques'),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final g in _groupes) ...[
                      Padding(padding: const EdgeInsets.fromLTRB(2, 8, 0, 6), child: Text(g[0] as String, style: titre(12, c: const Color(0xFF8A9285)))),
                      LayoutBuilder(builder: (_, cs) {
                        final w = (cs.maxWidth - 3 * 7) / 4;
                        return Wrap(spacing: 7, runSpacing: 7, children: [
                          for (final i in g[1] as List<int>)
                            GestureDetector(
                              onTap: () {
                                Navigator.pop(c);
                                _aller(i);
                              },
                              child: Container(
                                width: w,
                                height: 78,
                                decoration: BoxDecoration(color: onglet == i ? kD : kFond27, borderRadius: BorderRadius.circular(14), border: Border.all(color: onglet == i ? kV : kFond27, width: 1.5)),
                                child: Stack(children: [
                                  Center(
                                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(_ic[i] ?? Icons.settings_outlined, size: 22, color: kN),
                                    const SizedBox(height: 5),
                                    Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Text(_court[i] ?? _noms[i]!, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: texte(10.5, w: FontWeight.w600).copyWith(height: 1.15))),
                                  ])),
                                  if (_badge(i) > 0) Positioned(top: 4, right: 5, child: Pastille27(_badge(i), bord: kFond27)),
                                ]),
                              ),
                            ),
                        ]);
                      }),
                    ],
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );

  /// Ligne du menu blanc (tablette), comme le menu de la Gestion web : active en noir avec le trait vert penché
  Widget _ligne(int i, {bool cb = false}) {
    final on = onglet == i;
    final b = _badge(i);
    if (cb) return _ligneCb(i, on, b);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _aller(i),
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: on ? const Color(0xFF151515) : Colors.transparent, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          if (on) ...[Transform(transform: Matrix4.skewX(-0.32), child: Container(width: 4, height: 14, color: kV)), const SizedBox(width: 8)],
          Expanded(child: Text(_noms[i]!, maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(13.5, c: on ? Colors.white : const Color(0xFF151515), w: FontWeight.w600))),
          if (b > 0)
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('$b', style: titre(11))),
        ]),
      ),
    );
  }

  /// Maquette AS-1 (Chromebook) : ligne du menu, active en noir avec le texte vert, pastille verte
  Widget _ligneCb(int i, bool on, int b) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _aller(i),
        child: Container(
          margin: const EdgeInsets.only(bottom: 1),
          height: 31,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: on ? kN : Colors.transparent, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Expanded(child: Text(_noms[i]!, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.outfit(fontSize: 13.5, fontWeight: FontWeight.w600, color: on ? kV : kN))),
            if (b > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('$b', style: titre(11))),
          ]),
        ),
      );

  /// Bas du menu (maquette AS-1) : « 💬 Atelier Live » et le bouton vert des outils
  Widget _basMenu() => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          Expanded(
            child: GestureDetector(
              onTap: () => Flottants.demande.value = 'chat',
              child: Container(
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(99)),
                child: ValueListenableBuilder<int>(
                  valueListenable: Flottants.nbChat,
                  builder: (_, n, __) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: kV),
                    const SizedBox(width: 7),
                    Flexible(child: Text('Atelier Live', maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: texte(13, c: Colors.white, w: FontWeight.w700))),
                    if (n > 0) ...[const SizedBox(width: 6), Container(padding: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('$n', style: titre(11)))],
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Outils',
            child: GestureDetector(
              onTap: () => Flottants.demande.value = 'outils',
              child: Container(width: 42, height: 42, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2)), child: const Icon(Icons.build_outlined, size: 19, color: kN)),
            ),
          ),
        ]),
      );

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
      const PriseCommande(),
      const StudioEcran(),
    ];
    if (onglet < 0 || onglet >= pages.length) onglet = 0;
    final large = MediaQuery.of(context).size.width >= 700;
    final cb = MediaQuery.of(context).size.width >= 1100; // maquette AS-1 : Chromebook
    if (large) {
      // Maquette AS : clavier du Chromebook — Ctrl F cherche un client ou une commande (Production), Échap ferme « Tout gérer »
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
            _aller(1);
            ListeCommandes.chercher.value = false;
    ListeCommandes.chercher.value = true;
          },
          const SingleActivator(LogicalKeyboardKey.escape): () => toutGererLarge.value = null,
        },
        child: Focus(autofocus: true, child: Scaffold(
        body: Flottants(
            sansBoutons: cb,
            ouvrirChatComplet: () => setState(() => onglet = 3),
            child: Row(children: [
              Container(
                width: cb ? 228 : 214,
                decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: kT, width: 1.5))),
                child: SafeArea(
                  right: false,
                  child: Padding(
                    padding: cb ? const EdgeInsets.fromLTRB(14, 18, 14, 14) : const EdgeInsets.fromLTRB(10, 14, 10, 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (cb)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
                          child: Row(children: [
                            Flexible(child: SvgPicture.asset('assets/logo/logo-complet-noir-vert.svg', height: 30, alignment: Alignment.centerLeft)),
                            const SizedBox(width: 8),
                            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(7)), child: Text('GESTION', style: GoogleFonts.outfit(fontSize: 10, fontWeight: FontWeight.w800, color: kV, letterSpacing: 1.6))),
                          ]),
                        )
                      else
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SvgPicture.asset('assets/logo/logo-complet-noir-vert.svg', height: 24),
                          const SizedBox(height: 4),
                          Text('GESTION', style: texte(10.5, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.8)),
                        ]),
                      ),
                      Expanded(
                          child: ListenableBuilder(
                        listenable: Live.nb,
                        builder: (_, __) => ListView(padding: EdgeInsets.zero, children: [
                          _ligne(0, cb: cb),
                          for (final g in _groupes) ...[
                            if (cb)
                              Padding(padding: const EdgeInsets.fromLTRB(10, 12, 10, 4), child: Text((g[0] as String).toUpperCase(), style: texte(9.5, c: const Color(0xFF8A9285), w: FontWeight.w700).copyWith(letterSpacing: 1.6)))
                            else
                              Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 3), child: Text(g[0] as String, style: titre(11.5, c: const Color(0xFF8A9285)))),
                            for (final i in g[1] as List<int>) _ligne(i, cb: cb),
                          ],
                        ]),
                      )),
                      if (cb) _basMenu(),
                    ]),
                  ),
                ),
              ),
              Expanded(child: ValueListenableBuilder<String?>(valueListenable: toutGererLarge, builder: (_, t, __) => t != null ? ToutGererPage(t, key: ValueKey('tgl-$t')) : pages[onglet])),
            ])),
      )));
    }
    return Scaffold(
      body: Flottants(basMobile: 0, ouvrirChatComplet: () => setState(() => onglet = 3), child: pages[onglet]),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kT, width: 1.5))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: ListenableBuilder(
              listenable: Live.nb,
              builder: (_, __) => Row(children: [
                _item(0, Icons.home_outlined, 'Accueil', 0),
                _item(15, Icons.add, 'Prise de co’', _badge(15)),
                _item(1, Icons.settings_suggest_outlined, 'Production', 0),
                _item(2, Icons.mail_outline, 'Mail', _badge(2)),
                _item(null, Icons.menu, 'Tout', [for (final i in const [10, 14, 3, 4, 5, 12, 6, 7, 16, 13, 8, 9]) _badge(i)].fold(0, (a, b) => a + b)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Studio (affiches, posts, bannières à la charte) : la page de la Gestion web, dans l'appli
class StudioEcran extends StatelessWidget {
  const StudioEcran({super.key});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).size.width >= 700) {
      return const Scaffold(backgroundColor: kFond27, body: Column(children: [EnteteTablette('Studio'), Expanded(child: PageWeb('studio'))]));
    }
    return const Scaffold(backgroundColor: kFond27, appBar: BarreHaut('Studio', sous: 'Affiches, posts et bannières à la charte'), body: PageWeb('studio'));
  }
}
