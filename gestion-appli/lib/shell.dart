import 'promos.dart';
import 'mailing.dart';
import 'trafic.dart';
import 'compta.dart';
import 'formavis.dart';
import 'studio.dart';
import 'parametres.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';
import 'accueil.dart';
import 'api.dart';
import 'donnees.dart';
import 'menu.dart';
import 'notifs.dart';
import 'push.dart';
import 'radio.dart';
import 'theme.dart';
import 'flottants.dart';
import 'prisecommande.dart';
import 'fournisseurs_ecran.dart';

/// Cadre de la Gestion 2.0 (maquette 2.0-A v3) : barre noire à gauche (grand écran) ou menu du bas (téléphone),
/// barre du haut blanche avec la cloche des notifications et le rond « M ».
class Shell extends StatefulWidget {
  final VoidCallback onDeconnexion;
  const Shell({super.key, required this.onDeconnexion});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  bool cloche = false;
  bool _radio = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Chiffres.demarrer();
    Cloche.demarrer();
    Push.recu.addListener(Cloche.charger);
    Nav.page.addListener(_change);
    installerMailRapide(() => mounted ? context : null);
    Ml.e.veiller();   // nouveaux mails : liste à jour + carte en bas à droite, quel que soit l'écran
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_radio) {
      _radio = true;
      RadioMika.allumageAuto(MediaQuery.of(context).size.width);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      Chiffres.charger();
      Cloche.charger();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Push.recu.removeListener(Cloche.charger);
    Nav.page.removeListener(_change);
    super.dispose();
  }

  void _change() {
    if (!mounted) return;
    setState(() => cloche = false);
  }

  int? _pastille(String cle) => switch (cle) { 'productionv2' => Chiffres.prod, 'mail' => Chiffres.mails, 'chatrdv' => Chiffres.chats, 'fournisseurs' => Chiffres.fournisseurs, _ => null };

  /// Rubriques refaites dans la 2.0 (les autres s'ouvrent dans la Gestion web, en attendant leur tour)
  static const construites = {'fournisseurs', 'accueil', 'prisecommande', 'productionv2', 'clientsv2', 'clientdiffere', 'produitsv2', 'devislist', 'factures', 'mail', 'chatrdv', 'promosv2', 'mailingnotif', 'trafserv', 'compta', 'formavis', 'parametres', 'studio'};

  Widget _page(String cle, {bool large = true}) => switch (cle) {
        'accueil' => const Accueil(),
        'prisecommande' => PriseCommande(large: large),
        'productionv2' => Production(large: large),
        'clientsv2' => Clients(large: large),
        'clientdiffere' => ClientDiffere(large: large),
        'produitsv2' => Produits(large: large),
        'devislist' => DevisEcran(large: large),
        'factures' => FactureEcran(large: large),
        'mail' => MailEcran(large: large),
        'chatrdv' => ChatRdv(large: large),
        'promosv2' => Promos(large: large),
        'mailingnotif' => Mailing(large: large),
        'trafserv' => Trafic(large: large),
        'fournisseurs' => FournisseursEcran(large: large),
        'compta' => Compta(large: large),
        'formavis' => FormAvis(large: large),
        'parametres' => Parametres(large: large),
        'studio' => Studio(large: large),
        _ => PageBientot(rubrique(cle)),
      };

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bx) {
        final large = bx.maxWidth >= kLarge;
        return ValueListenableBuilder<String>(
          valueListenable: Nav.page,
          builder: (_, cle, __) => ValueListenableBuilder<int>(
            valueListenable: Chiffres.tic,
            builder: (_, __, ___) => PopScope(
              canPop: cle == 'accueil' && !cloche,
              onPopInvokedWithResult: (pop, _) {
                if (pop) return;
                if (cloche) return setState(() => cloche = false);
                Nav.aller('accueil');
              },
              child: large ? _grand(cle) : _petit(cle),
            ),
          ),
        );
      });

  // ——— Chromebook / tablette à l'horizontale ———
  Widget _grand(String cle) => Scaffold(
        backgroundColor: kFond,
        body: Stack(children: [
          Row(children: [
            _barreNoire(cle),
            // Bulles flottantes comme la Gestion web : chat (noire) et outils (verte), en bas à droite
            Expanded(child: Flottants(basGrand: const {'prisecommande', 'productionv2', 'clientsv2', 'produitsv2', 'devislist', 'factures', 'mail', 'promosv2', 'mailingnotif', 'trafserv', 'compta', 'formavis', 'parametres', 'studio'}.contains(cle) ? 82 : 24, ouvrirChatComplet: () => Nav.aller('chatrdv'), child: Column(children: [_haut(cle, large: true), Expanded(child: _page(cle))]))),
          ]),
          if (cloche) ...[
            Positioned.fill(child: GestureDetector(onTap: () => setState(() => cloche = false), child: Container(color: const Color(0x470D0F0D)))),
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              width: 430,
              child: Container(
                decoration: const BoxDecoration(border: Border(left: BorderSide(color: kV, width: 3)), boxShadow: [BoxShadow(color: Color(0x2E000000), blurRadius: 40, offset: Offset(-20, 0))]),
                child: VoletNotifs(fermer: () => setState(() => cloche = false)),
              ),
            ),
          ],
        ]),
      );

  Widget _barreNoire(String cle) {
    final items = <Widget>[];
    String? g;
    for (final r in rubriques) {
      if (r.groupe.isNotEmpty && r.groupe != g) {
        g = r.groupe;
        items.add(Padding(padding: const EdgeInsets.fromLTRB(10, 8, 10, 2), child: Text(g.toUpperCase(), style: etiquette(10, c: const Color(0xFF9AA394)))));
      }
      items.add(_ligneMenu(r, r.cle == cle));
    }
    return Container(
      width: 244,
      // 2.2-L : menu clair (charte 2027, sans aplat noir)
      decoration: const BoxDecoration(color: kMenu, border: Border(right: BorderSide(color: kMenuBord, width: 1.5))),
      padding: EdgeInsets.fromLTRB(12, MediaQuery.of(context).padding.top + 12, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
          child: Row(children: [
            Flexible(child: SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: 22)),
            const SizedBox(width: 10),
            Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(6)), child: Text('GESTION', style: etiquette(10, c: kN))),
          ]),
        ),
        Expanded(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items))),
        const SizedBox(height: 8),
        const RadioBarre(),
      ]),
    );
  }

  Widget _ligneMenu(Rubrique r, bool on) {
    final web = !construites.contains(r.cle);
    return _LigneMenu(r: r, on: on, web: web, n: _pastille(r.cle) ?? 0, onTap: () => web ? ouvrirWeb(r.cle) : Nav.aller(r.cle));
  }

  Widget _haut(String cle, {required bool large}) => cle == 'studio' && large ? ListenableBuilder(listenable: St.e, builder: (_, __) => _hautBrut(cle, large: large)) : _hautBrut(cle, large: large);

  Widget _hautBrut(String cle, {required bool large}) {
    final r = rubrique(cle);
    final editeur = cle == 'studio' && large && St.e.edition;
    return Container(
      height: 66 + MediaQuery.of(context).padding.top,
      padding: EdgeInsets.fromLTRB(large ? 24 : 16, MediaQuery.of(context).padding.top, large ? 20 : 12, 0),
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
      child: Row(children: [
        if (large && cle == 'productionv2') const Expanded(child: EnTeteProd()) else if (large && cle == 'clientsv2') const Expanded(child: EnTeteCli()) else if (large && cle == 'produitsv2') const Expanded(child: EnTetePrd()) else if (large && (cle == 'devislist' || cle == 'factures')) Expanded(child: EnTeteDf(cle)) else if (large && cle == 'mail') const Expanded(child: EnTeteMail()) else if (large && cle == 'chatrdv') const Expanded(child: EnTeteChat()) else if (large && cle == 'promosv2') const Expanded(child: EnTetePromos()) else if (large && cle == 'mailingnotif') const Expanded(child: EnTeteMailing()) else if (large && cle == 'parametres') const Expanded(child: EnTeteParam()) else if (large && cle == 'studio') const Expanded(child: EnTeteStudio()) else ...[
        if (!large && _courts.containsKey(cle)) ...[BoutonRond(Icons.arrow_back_rounded, () => Nav.aller('accueil'), taille: 36, aide: 'Retour'), const SizedBox(width: 10)] else ...[const TraitVert(h: 22), const SizedBox(width: 10)],
        Flexible(flex: large ? 1 : 6, fit: large ? FlexFit.loose : FlexFit.tight, child: Text(!large ? (_courts[cle] ?? r.nom) : r.nom, style: titre(large ? 23 : 22), maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (large && cle == 'prisecommande') ListenableBuilder(listenable: Pc.e, builder: (_, __) => Pc.e.editId == null ? const SizedBox() : Container(margin: const EdgeInsets.only(left: 12), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(99)), child: Text('modification du devis ${Pc.e.editRef}', style: texte(13, w: FontWeight.w700)))),
        if (large && cle != 'prisecommande') ...[const SizedBox(width: 14), Text(jourLong(DateTime.now()), style: texte(13, c: kG, w: FontWeight.w600))],
        const Spacer(),
        if (large && cle == 'prisecommande') ...[const SegLieu(), const SizedBox(width: 12)] else if (large) ...[_Recherche(), const SizedBox(width: 12)],
        ],
        if (!editeur) ValueListenableBuilder<int>(
          valueListenable: Cloche.nonLues,
          builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, _ouvrirCloche, actif: cloche, badge: cloche ? 0 : n, aide: 'Notifications'),
        ),
        if (!editeur && (large || !_courts.containsKey(cle))) ...[const SizedBox(width: 8), Avatar(onTap: _compte)],
      ]),
    );
  }

  void _ouvrirCloche() {
    final large = MediaQuery.of(context).size.width >= kLarge;
    if (large) {
      setState(() => cloche = !cloche);
      return;
    }
    ouvrirClocheTel(context);
  }

  void _compte() => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [const Avatar(), const SizedBox(width: 12), Text('Michaël · Atelier Mika', style: titre(18))]),
              const SizedBox(height: 14),
              ListTile(leading: const Icon(Icons.radio_outlined, color: kN), title: Text('Radio', style: texte(15, w: FontWeight.w700)), onTap: () { Navigator.pop(c); ouvrirRadio(context); }),
              ListTile(
                leading: const Icon(Icons.logout, color: kN),
                title: Text('Déconnexion', style: texte(15, w: FontWeight.w700)),
                onTap: () async {
                  Navigator.pop(c);
                  await RadioMika.arreter();
                  await Api.deconnecter();
                  widget.onDeconnexion();
                },
              ),
            ]),
          ),
        ),
      );

  // ——— Téléphone ———
  static const _courts = {'promosv2': 'Promos', 'mailingnotif': 'Mailing', 'trafserv': 'Trafic', 'compta': 'Comptabilité', 'formavis': 'Formulaires et avis', 'parametres': 'Paramétrage', 'studio': 'Studio'};
  static const _bas = ['accueil', 'productionv2', 'mail', 'chatrdv'];

  Widget _petit(String cle) => const {'prisecommande', 'productionv2', 'clientsv2', 'produitsv2', 'devislist', 'factures', 'mail', 'chatrdv'}.contains(cle) ? _page(cle, large: false) : Scaffold(
        backgroundColor: kFond,
        body: Flottants(basMobile: _courts.containsKey(cle) ? 72 : 0, ouvrirChatComplet: () => Nav.aller('chatrdv'), child: Column(children: [_haut(cle, large: false), Expanded(child: _page(cle, large: false))])),
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          const RadioMini(),
          Container(
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
            padding: EdgeInsets.fromLTRB(6, 6, 6, 6 + MediaQuery.of(context).padding.bottom),
            child: Row(children: [
              for (final k in _bas) Expanded(child: _ongletBas(rubrique(k).ic, k == 'chatrdv' ? 'Chat' : rubrique(k).nom, cle == k, _pastille(k) ?? 0, () => Nav.aller(k))),
              Expanded(child: _ongletBas(Icons.more_horiz, 'Plus', !_bas.contains(cle), 0, _plus)),
            ]),
          ),
        ]),
      );

  Widget _ongletBas(IconData ic, String t, bool on, int n, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              AnimatedContainer(duration: const Duration(milliseconds: 180), width: 52, height: 30, decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(99)), child: Icon(ic, size: 21, color: on ? kV : kG)),
              if (n > 0) Positioned(top: -5, right: 2, child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.5), borderRadius: BorderRadius.circular(99)), child: Pastille(n))),
            ]),
            const SizedBox(height: 3),
            Text(t, style: texte(10.5, c: on ? kN : kG, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );

  void _plus() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (c) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.92,
          builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 10, 16, 24), children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: kBord, borderRadius: BorderRadius.circular(9)))),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final r in rubriques.where((r) => !_bas.contains(r.cle)))
                SizedBox(
                  width: (MediaQuery.of(context).size.width - 32 - 20) / 3,
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBord, width: 1.5)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.pop(c);
                        Nav.aller(r.cle);
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
                        child: Column(children: [
                          Container(width: 44, height: 44, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(14)), child: Icon(r.ic, color: kV, size: 21)),
                          const SizedBox(height: 7),
                          Text(r.nom, textAlign: TextAlign.center, maxLines: 2, style: texte(12, w: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
      );
}

class _Recherche extends StatefulWidget {
  @override
  State<_Recherche> createState() => _RechercheState();
}

class _RechercheState extends State<_Recherche> {
  final c = TextEditingController();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        width: 320,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)),
        child: Row(children: [
          const Icon(Icons.search, size: 18, color: kG2),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: c,
              style: texte(13.5),
              decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: 'Chercher une commande, un client…', hintStyle: texte(13.5, c: kG2)),
              onSubmitted: (_) => message(context, 'La recherche arrive avec les écrans Production et Clients de la 2.0.'),
            ),
          ),
        ]),
      );
}

/// Ouvre une rubrique dans la Gestion web (navigateur)
Future<void> ouvrirWeb(String cle) => launchUrl(Uri.parse('$base/gestion/#$cle'), mode: LaunchMode.externalApplication);

/// Rubrique pas encore refaite dans l'appli 2.0 : on le dit clairement, et on l'ouvre dans la Gestion web
class PageBientot extends StatelessWidget {
  final Rubrique r;
  const PageBientot(this.r, {super.key});
  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 72, height: 72, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(22)), child: Icon(r.ic, color: kV, size: 34)),
              const SizedBox(height: 16),
              Text(r.nom, textAlign: TextAlign.center, style: titre(24)),
              const SizedBox(height: 6),
              Text(r.description, textAlign: TextAlign.center, style: texte(14.5, c: kG)),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
                child: Text('Cette rubrique est en cours de reconstruction dans l’appli Gestion 2.0, écran par écran. En attendant, elle marche dans la Gestion web.', textAlign: TextAlign.center, style: texte(14)),
              ),
              const SizedBox(height: 16),
              BoutonVert('Ouvrir dans la Gestion web →', () => ouvrirWeb(r.cle)),
            ]),
          ),
        ),
      );
}


/// Une rubrique du menu de gauche. Survol (23/12, choix validé) : fond gris foncé, fin contour vert, texte blanc ;
/// la rubrique ouverte garde son vert plein.
class _LigneMenu extends StatefulWidget {
  final Rubrique r;
  final bool on, web;
  final int n;
  final VoidCallback onTap;
  const _LigneMenu({required this.r, required this.on, required this.web, required this.n, required this.onTap});
  @override
  State<_LigneMenu> createState() => _LigneMenuState();
}

class _LigneMenuState extends State<_LigneMenu> {
  bool survol = false;
  @override
  Widget build(BuildContext context) {
    final on = widget.on, web = widget.web, r = widget.r, s = survol && !on;
    return Padding(
      padding: const EdgeInsets.only(bottom: 1),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        // survol seulement à la souris : au doigt (écran tactile du Chromebook) la sortie n'arrive pas et deux lignes restaient grisées
        // le pavé tactile du Chromebook n'annonce pas toujours une « souris » : tout survol compte,
        // et un appui au doigt efface le survol (sinon la ligne restait marquée)
        onEnter: (e) => setState(() => survol = true),
        onHover: (e) { if (!survol) setState(() => survol = true); },
        onExit: (_) { if (survol) setState(() => survol = false); },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapCancel: () { if (survol) setState(() => survol = false); },
          onTapUp: (d) { if (d.kind == PointerDeviceKind.touch && survol) setState(() => survol = false); },
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.fromLTRB(4, 6, 10, 6),
            decoration: BoxDecoration(
              // survol : vert pâle arrondi avec bord vert (charte 2027)
              color: on ? Colors.white : s ? const Color(0xFFF1FFE5) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: s ? const Color(0xFFBDF59A) : Colors.transparent, width: 1.5),
              boxShadow: on ? const [BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))] : null,
            ),
            child: Row(children: [
              // la rubrique ouverte : petite barre verte à gauche
              Container(width: 4, height: 20, margin: const EdgeInsets.only(right: 8), decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(4))),
              Icon(r.ic, size: 19, color: on || s ? kN : web ? const Color(0xFFA9B2A3) : kMenuIcone),
              const SizedBox(width: 11),
              Expanded(child: Text(r.nom, style: texte(13, c: on || s ? kN : web ? const Color(0xFF8F9A89) : kMenuTexte, w: on ? FontWeight.w800 : FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (widget.n > 0) Pastille(widget.n) else if (web) const Icon(Icons.north_east_rounded, size: 12, color: Color(0xFFA9B2A3)),
            ]),
          ),
        ),
      ),
    );
  }
}
