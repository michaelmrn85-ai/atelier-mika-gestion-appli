import 'facturation.dart';
import 'promos.dart';
import 'mailing.dart';
import 'trafic.dart';
import 'compta.dart';
import 'formavis.dart';
import 'studio.dart';
import 'parametres.dart';
import 'package:flutter/material.dart' hide showDialog, showModalBottomSheet;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
import 'rachat_ecran.dart';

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
    Nav.chat = Ch.e.voirChat;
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

  int _pastilleG(Groupe g) => g.pages.fold<int>(0, (t, k) => t + (_pastille(k) ?? 0));
  int? _pastille(String cle) => switch (cle) { 'productionv2' => Chiffres.prod, 'mail' => Chiffres.mails, 'chatrdv' => Chiffres.chats, 'fournisseurs' => Chiffres.fournisseurs, 'rachat' => Chiffres.rachat, 'formavis' => Chiffres.avisAValider.length, _ => null };


  Widget _page(String cle, {bool large = true}) => switch (cle) {
        'accueil' => const Accueil(),
        'boutique' || 'reglages' => TuilesGroupe(groupeDe(cle)),
        'prisecommande' => PriseCommande(large: large),
        'productionv2' => Production(large: large),
        'clientsv2' => Clients(large: large),
        'clientdiffere' => ClientDiffere(large: large),
        'produitsv2' => Produits(large: large),
        'facturation' => Facturation(large: large),
        'devislist' => DevisEcran(large: large),
        'factures' => FactureEcran(large: large),
        'mail' => MailEcran(large: large),
        'chatrdv' => ChatRdv(large: large),
        'promosv2' => Promos(large: large),
        'mailingnotif' => Mailing(large: large),
        'trafserv' => Trafic(large: large),
        'fournisseurs' => FournisseursEcran(large: large),
        'rachat' => RachatEcran(large: large),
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
              canPop: cle == 'productionv2' && !cloche,
              onPopInvokedWithResult: (pop, _) {
                if (pop) return;
                if (cloche) return setState(() => cloche = false);
                Nav.aller('productionv2');
              },
              child: large ? _grand(cle) : _petit(cle),
            ),
          ),
        );
      });

  // ——— Chromebook / tablette à l'horizontale ———
  Widget _grand(String cle) => _grandBrut(cle);

  Widget _grandBrut(String cle) => Scaffold(
        backgroundColor: kFond,
        body: Stack(children: [
          Row(children: [
            _barreNoire(cle),
            // Bulles flottantes comme la Gestion web : chat (noire) et outils (verte), en bas à droite
            Expanded(child: Flottants(basGrand: const {'facturation', 'prisecommande', 'productionv2', 'clientsv2', 'produitsv2', 'devislist', 'factures', 'mail', 'promosv2', 'mailingnotif', 'trafserv', 'compta', 'formavis', 'parametres', 'studio'}.contains(cle) ? 82 : 24, ouvrirChatComplet: () {
                Nav.aller('chat');
              }, child: KeyedSubtree(key: zoneF, child: Column(children: [_haut(cle, large: true), OngletsGroupe(cle), Expanded(child: _page(cle))])))),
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

  /// 2.2-X : menu de gauche modernisé (carte bord noir + ombre verte pour la rubrique ouverte, bouton Nouvelle commande,
  /// « Aller à un menu », menu repliable aux icônes, gardé d'une session à l'autre)
  static final replie = ValueNotifier<bool>(false);
  static bool _replieLu = false;

  Widget _barreNoire(String cle) {
    if (!_replieLu) {
      _replieLu = true;
      SharedPreferences.getInstance().then((p) => replie.value = p.getBool('menu_replie') ?? false);
    }
    return ValueListenableBuilder<bool>(valueListenable: replie, builder: (_, r, __) => r ? _rail(cle) : _menuOuvert(cle));
  }

  void _basculer() {
    replie.value = !replie.value;
    SharedPreferences.getInstance().then((p) => p.setBool('menu_replie', replie.value));
  }

  Widget _menuOuvert(String cle) {
    // Maquette 2.2-Z6 v2 : 8 rubriques, sans groupes
    final gc = groupeDe(cle).cle;
    final items = <Widget>[for (final g in groupes) _LigneMenu(r: Rubrique(g.cle, g.nom, g.ic, '', ''), on: g.cle == gc, web: false, n: _pastilleG(g), onTap: () => Nav.aller(entreeDe(g)))];
    return Container(
      width: 268,
      decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: kMenuBord, width: 1.5))),
      padding: EdgeInsets.fromLTRB(14, MediaQuery.of(context).padding.top + 14, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 0, 12),
          child: Row(children: [
            Flexible(child: SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: 21)),
            const SizedBox(width: 8),
            Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(6)), child: Text('GESTION', style: etiquette(10, c: kN))),
            const Spacer(),
            _petitCarre(Icons.chevron_left_rounded, _basculer, 'Replier le menu'),
          ]),
        ),
        const SizedBox(height: 6),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(right: 4, bottom: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: items))),
        const SizedBox(height: 8),
        const RadioBarre(),
      ]),
    );
  }

  Widget _rail(String cle) {
    final items = <Widget>[];
    final gc = groupeDe(cle).cle;
    for (final g in groupes) {
      final r = Rubrique(g.cle, g.nom, g.ic, '', '');
      final on = g.cle == gc, n = _pastilleG(g);
      items.add(Tooltip(
        message: r.nom,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Nav.aller(entreeDe(g)),
          child: Container(
            width: 48,
            height: 44,
            margin: const EdgeInsets.only(bottom: 3),
            alignment: Alignment.center,
            decoration: ligneM(on, r: 13),
            child: Stack(clipBehavior: Clip.none, children: [
              CarreM(ic: r.ic, on: on, taille: 32),
              if (n > 0) Positioned(top: -7, right: -9, child: _bulle(n)),
            ]),
          ),
        ),
      ));
    }
    return Container(
      width: 76,
      decoration: const BoxDecoration(color: Colors.white, border: Border(right: BorderSide(color: kMenuBord, width: 1.5))),
      padding: EdgeInsets.fromLTRB(10, MediaQuery.of(context).padding.top + 14, 10, 10),
      child: Column(children: [
        GestureDetector(
          onTap: _basculer,
          child: Tooltip(message: 'Ouvrir le menu', child: Container(width: 40, height: 40, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(12)), child: SvgPicture.asset('assets/logo/m-vert.svg', height: 18))),
        ),
        const SizedBox(height: 10),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.only(right: 3, bottom: 6), child: Column(children: items))),
        const SizedBox(height: 6),
        const BoutonLecture(taille: 38),
      ]),
    );
  }

  Widget _bulle(int n) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        constraints: const BoxConstraints(minWidth: 19, minHeight: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 2)),
        child: Text(n > 99 ? '99+' : '$n', style: titre(10)),
      );

  Widget _petitCarre(IconData ic, VoidCallback onTap, String aide) => Tooltip(
        message: aide,
        child: GestureDetector(
          onTap: onTap,
          child: Container(width: 30, height: 30, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9), border: Border.all(color: kMenuBord, width: 1.5)), child: Icon(ic, size: 19, color: kN)),
        ),
      );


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
        Flexible(flex: large ? 1 : 6, fit: FlexFit.tight, child: Row(children: [Flexible(child: Text(!large ? (_courts[cle] ?? r.nom) : r.nom, style: titre(large ? 23 : 22), maxLines: 1, overflow: TextOverflow.ellipsis)), if (large && cle == 'prisecommande') ListenableBuilder(listenable: Pc.e, builder: (_, __) => Pc.e.editId == null ? const SizedBox() : Container(margin: const EdgeInsets.only(left: 12), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(99)), child: Text('modification du devis ${Pc.e.editRef}', style: texte(13, w: FontWeight.w700)))), if (large && cle != 'prisecommande') ...[const SizedBox(width: 14), Text(jourLong(DateTime.now()), style: texte(13, c: kG, w: FontWeight.w600))],])),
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
  static const _bas = ['productionv2', 'prisecommande', 'mail', 'chatrdv'];

  // Gestion 2027 (maquette 3.0, téléphone) : la barre du bas reste aussi sous Production, Commande, Mail et RDV
  Widget _petit(String cle) => const {'prisecommande', 'productionv2', 'mail', 'chatrdv'}.contains(cle)
      // 30/12/2026 : les bulles Chat et Outils reviennent sur ces écrans du téléphone (au-dessus de la barre du bas)
      ? Scaffold(backgroundColor: kFond, body: Flottants(basMobile: 72, ouvrirChatComplet: () => Nav.aller('chat'), child: _page(cle, large: false)), bottomNavigationBar: _barreBas(cle))
      : const {'clientsv2', 'produitsv2', 'devislist', 'factures'}.contains(cle) ? Flottants(basMobile: 74, ouvrirChatComplet: () => Nav.aller('chat'), child: _page(cle, large: false)) : Scaffold(
        backgroundColor: kFond,
        body: Flottants(basMobile: _courts.containsKey(cle) ? 72 : 0, ouvrirChatComplet: () {
                Nav.aller('chat');
              }, child: Column(children: [_haut(cle, large: false), OngletsGroupe(cle), Expanded(child: _page(cle, large: false))])),
        bottomNavigationBar: _barreBas(cle),
      );

  Widget _barreBas(String cle) => Column(mainAxisSize: MainAxisSize.min, children: [
          const RadioMini(),
          Container(
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
            padding: EdgeInsets.fromLTRB(6, 6, 6, 6 + MediaQuery.of(context).padding.bottom),
            child: Row(children: [
              for (final k in _bas) Expanded(child: _ongletBas(groupeDe(k).ic, const {'productionv2': 'Prod.', 'prisecommande': 'Commande', 'chatrdv': 'RDV'}[k] ?? rubrique(k).nom, groupeDe(cle).cle == groupeDe(k).cle, _pastilleG(groupeDe(k)), () => Nav.aller(k))),
              Expanded(child: _ongletBas(Icons.more_horiz, 'Plus', !_bas.any((k) => groupeDe(k).cle == groupeDe(cle).cle), 0, _plus)),
            ]),
          ),
        ]);

  Widget _ongletBas(IconData ic, String t, bool on, int n, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              AnimatedContainer(duration: const Duration(milliseconds: 180), width: 52, height: 30, decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(99)), child: Icon(ic, size: 21, color: on ? kN : kG)),
              if (n > 0) Positioned(top: -5, right: 2, child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.5), borderRadius: BorderRadius.circular(99)), child: Pastille(n))),
            ]),
            const SizedBox(height: 3),
            Text(t, style: texte(10.5, c: on ? kN : kG, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      );

  /// « Plus » (téléphone) : les 4 autres rubriques, chacune avec ses pages
  void _plus() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: kBord, borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 12),
              for (final g in groupes.where((g) => !_bas.any((k) => groupeDe(k).cle == g.cle)))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBord, width: 1.5)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.pop(c);
                        Nav.aller(entreeDe(g));
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          CarreM(ic: g.ic, on: false, taille: 38),
                          const SizedBox(width: 12),
                          Expanded(child: Text(g.nom, style: titre(16))),
                          if (_pastilleG(g) > 0) Pastille(_pastilleG(g)),
                          const Icon(Icons.chevron_right_rounded, color: kG),
                        ]),
                      ),
                    ),
                  ),
                ),
              // Pages de la Prise de commande et des rubriques réunies : accès direct
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final k in const ['prisecommande', 'factures', 'clientdiffere', 'formavis'])
                  ActionChip(
                    label: Text(nomOnglet[k] ?? rubrique(k).nom, style: texte(12.5, w: FontWeight.w700)),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: kBord, width: 1.5),
                    shape: const StadiumBorder(),
                    onPressed: () {
                      Navigator.pop(c);
                      Nav.aller(k);
                    },
                  ),
              ]),

              const SizedBox(height: 4),
              const RadioMini(),
            ]),
          ),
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
  @override
  Widget build(BuildContext context) {
    final on = widget.on, web = widget.web, r = widget.r;
    // 2.2-X : la rubrique ouverte = carte blanche, bord noir, ombre verte, icône sur carré vert. Aucun survol (écran tactile).
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          margin: EdgeInsets.only(bottom: on ? 5 : 1, top: on ? 3 : 0, right: 3),
          padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
          decoration: ligneM(on, r: 13),
          child: Row(children: [
            CarreM(ic: r.ic, on: on, taille: 32),
            const SizedBox(width: 10),
            Expanded(child: Text(r.nom, style: texte(13.5, c: web ? const Color(0xFF8F9A89) : (on ? kN : const Color(0xFF2B3129)), w: on ? FontWeight.w800 : FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (widget.n > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                constraints: const BoxConstraints(minWidth: 22, minHeight: 20),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)),
                child: Text(widget.n > 99 ? '99+' : '${widget.n}', style: titre(11)),
              )
            else if (web)
              const Icon(Icons.north_east_rounded, size: 12, color: Color(0xFFA9B2A3)),
          ]),
        ),
      ),
    );
  }
}


/// 2.2-X : « Aller à un menu » (Ctrl K)
class _AllerA extends StatefulWidget {
  const _AllerA();
  @override
  State<_AllerA> createState() => _AllerAState();
}

class _AllerAState extends State<_AllerA> {
  String q = '';
  int sel = 0;
  static String _n(String t) => t.toLowerCase().replaceAll(RegExp('[éèêë]'), 'e').replaceAll(RegExp('[àâ]'), 'a').replaceAll(RegExp('[îï]'), 'i').replaceAll(RegExp('[ôö]'), 'o').replaceAll(RegExp('[ùû]'), 'u').replaceAll('ç', 'c');
  List<Rubrique> get l => rubriques.where((r) => q.isEmpty || _n('${r.nom} ${r.groupe}').contains(_n(q))).toList();
  @override
  Widget build(BuildContext context) {
    final res = l;
    if (sel >= res.length) sel = 0;
    return Dialog(
      backgroundColor: Colors.white,
      alignment: const Alignment(0, -.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: kN, width: 2)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () => setState(() => sel = (sel + 1).clamp(0, res.length - 1)),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () => setState(() => sel = (sel - 1).clamp(0, res.length - 1)),
              },
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() {
                  q = v;
                  sel = 0;
                }),
                onSubmitted: (_) => res.isEmpty ? null : Navigator.pop(context, res[sel].cle),
                style: texte(15),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded, color: kN),
                  hintText: 'Aller à un menu…',
                  isDense: true,
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (var i = 0; i < res.length; i++)
                  GestureDetector(
                    onTap: () => Navigator.pop(context, res[i].cle),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 4, right: 3),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: ligneM(i == sel),
                      child: Row(children: [
                        CarreM(ic: res[i].ic, on: i == sel, taille: 34),
                        const SizedBox(width: 10),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(res[i].nom, style: titre(14)), if (res[i].groupe.isNotEmpty) Text(res[i].groupe, style: texte(11.5, c: kG))])),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Onglets de la rubrique (maquette 2.2-Z6 v2) : soulignés sous le bandeau, une ancienne page par onglet
class OngletsGroupe extends StatelessWidget {
  final String cle;
  const OngletsGroupe(this.cle, {super.key});
  @override
  Widget build(BuildContext context) {
    final g = groupeDe(cle);
    if (g.pages.length < 2 || g.cle == cle) return const SizedBox();
    final large = MediaQuery.of(context).size.width >= kLarge;
    return Container(
      height: 46,
      color: Colors.white,
      padding: EdgeInsets.symmetric(horizontal: large ? 24 : 12),
      child: Row(children: [
        if (g.tuiles) ...[
          InkWell(onTap: () => Nav.aller(g.cle), borderRadius: BorderRadius.circular(8), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8), child: Text('‹ ${g.nom}', style: texte(14, c: kG, w: FontWeight.w700)))),
          const SizedBox(width: 18),
        ],
        Expanded(
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final k in g.pages)
              InkWell(
                onTap: () => Nav.aller(k),
                child: Container(
                  margin: const EdgeInsets.only(right: 22),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: k == cle ? kV : Colors.transparent, width: 3))),
                  child: Text(nomOnglet[k] ?? rubrique(k).nom, style: texte(14.5, c: k == cle ? kN : kG, w: FontWeight.w700)),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Boutique et Réglages : une page de cartes, une carte = l'ancien écran (maquette 2.2-Z6 v2)
class TuilesGroupe extends StatelessWidget {
  final Groupe g;
  const TuilesGroupe(this.g, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bx) {
        final n = bx.maxWidth >= 1100 ? 4 : bx.maxWidth >= 640 ? 3 : 2;
        final l = (bx.maxWidth - (bx.maxWidth >= 760 ? 48 : 28) - 12 * (n - 1)) / n;
        return SingleChildScrollView(
          padding: EdgeInsets.all(bx.maxWidth >= 760 ? 24 : 14),
          child: Wrap(spacing: 12, runSpacing: 12, children: [
            for (final k in g.pages)
              SizedBox(
                width: l,
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBord, width: 1.5)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Nav.aller(k),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(width: 40, height: 40, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(12)), child: Icon(rubrique(k).ic, color: kV, size: 20)),
                        const SizedBox(height: 10),
                        Text(rubrique(k).nom, style: titre(16)),
                        const SizedBox(height: 2),
                        Text(rubrique(k).description, style: texte(13, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        );
      });
}
