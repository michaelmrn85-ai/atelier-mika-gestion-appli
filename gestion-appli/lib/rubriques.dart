import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'bandeau.dart';
import 'testeurs.dart';
import 'atelier.dart';
import 'reglages.dart';
import 'notif.dart';
import 'alerte.dart';

Widget _lien(String t, String s, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: texte(15, w: FontWeight.w700)), if (s.isNotEmpty) Text(s, style: texte(12.5, c: kG))])),
            const Icon(Icons.chevron_right, color: kG),
          ]),
        ),
      ),
    );

void _ouvre(BuildContext c, Widget w) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));

/// Site et appli (maquette P14) : bannière et tendances du moment, communes au site et à l'appli. Visuels et produits PAS BRANCHÉS : rien n'est publié d'ici.
class GestionSiteAppli extends StatefulWidget {
  const GestionSiteAppli({super.key});
  @override
  State<GestionSiteAppli> createState() => _SiteAppliState();
}

class _SiteAppliState extends State<GestionSiteAppli> {
  String cible = 'site', mode = 'fixe', msg = '';

  Widget _seg(List<List<String>> l, String val, void Function(String) f) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: const Color(0xFFE9EDE5), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (var i = 0; i < l.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => f(l[i][0])),
                child: Container(height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: val == l[i][0] ? kN : Colors.transparent, borderRadius: BorderRadius.circular(10)), child: Text(l[i][1], style: texte(13, c: val == l[i][0] ? Colors.white : kG, w: val == l[i][0] ? FontWeight.w800 : FontWeight.w600))),
              ),
            ),
          ],
        ]),
      );

  Widget _vide(String t, {double? h, double taille = 12.5, bool plein = false}) => GestureDetector(
        onTap: () => setState(() => msg = 'Les visuels et les produits mis en avant arrivent avec le nouveau référencement 2027 : rien n’est enregistré d’ici.'),
        child: Container(
          height: h,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFFFAFCF8), border: Border.all(color: const Color(0xFFB9C2B4), width: 2), borderRadius: BorderRadius.circular(12)),
          child: Text(t, textAlign: TextAlign.center, style: texte(taille, c: kG, w: plein ? FontWeight.w600 : FontWeight.w500)),
        ),
      );

  Widget _autre(String t, String sous, Widget ecran) => GestureDetector(
        onTap: () => _ouvre(context, ecran),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: texte(14, w: FontWeight.w800)), Text(sous, style: texte(12.5, c: kG))])),
            const Icon(Icons.chevron_right, color: kG),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kFond,
        appBar: BarreHaut('Site et appli', actions: [
          Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.notifications_none, color: Colors.white, size: 24),
            Positioned(right: -1, top: -1, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2)))),
          ]),
        ]),
        body: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(14), children: [
              _seg(const [['site', 'Site'], ['appli', 'Appli']], cible, (v) => cible = v),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('BANNIÈRE', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.2)),
                  const SizedBox(height: 8),
                  _vide('Visuel', h: 80),
                  const SizedBox(height: 8),
                  _seg(const [['fixe', 'Fixe'], ['carrousel', 'Carrousel']], mode, (v) => mode = v),
                ]),
              ),
              const SizedBox(height: 14),
              Text('TENDANCES DU MOMENT', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
              const SizedBox(height: 8),
              Row(children: [for (var i = 0; i < 4; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: AspectRatio(aspectRatio: 1, child: _vide('+ Produit', taille: 11, plein: true)))]]),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: const Color(0xFFF1FAEA), border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
                child: Text('Ce qui n’existe pas reste invisible sur le site et l’appli. Le livre photo se place en avant ici.', style: texte(12.5).copyWith(height: 1.5)),
              ),
              if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(msg, style: texte(13, w: FontWeight.w700))),
              const SizedBox(height: 16),
              Text('AUTRES RÉGLAGES', style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)),
              const SizedBox(height: 8),
              _autre('Catalogue et prix', 'Produits et prix TTC, communs au site et à l’appli', const Catalogue()),
              _autre('Bandeau d’information', 'Message affiché en haut de l’accueil', const Bandeau()),
              _autre('Atelier à distance', 'Ouvert ou fermé, fermetures, horaires', const Atelier()),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: GestureDetector(
              onTap: () => setState(() => msg = 'Non publié : cet écran n’est pas branché. Rien n’a changé sur le site ni dans l’appli.'),
              child: Container(height: 50, width: double.infinity, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(14)), child: Text('Publier sur le site et l’appli', style: titre(15))),
            ),
          ),
        ]),
      );
}

/// Réglages (maquette P15) : notifications, atelier, compte
class Parametrage extends StatefulWidget {
  final VoidCallback onDeconnexion;
  const Parametrage({super.key, required this.onDeconnexion});
  @override
  State<Parametrage> createState() => _ParametrageState();
}

class _ParametrageState extends State<Parametrage> {
  bool? on;
  bool retard = true, banniere = true;
  String msg = '';

  @override
  void initState() {
    super.initState();
    Notif.actives().then((v) {
      if (mounted) setState(() => on = v);
    });
  }

  Future<void> _notif(bool v) async {
    setState(() => on = v);
    final ok = await Notif.regler(v);
    if (!ok && mounted) message(context, 'Autorisez les notifications dans les réglages du téléphone.');
  }

  Widget _inter(bool v, ValueChanged<bool>? f) => GestureDetector(
        onTap: f == null ? null : () => f(!v),
        child: Container(
          width: 46,
          height: 26,
          padding: const EdgeInsets.all(2),
          alignment: v ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(color: v ? kV : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 2)),
          child: Container(width: 18, height: 18, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle)),
        ),
      );

  Widget _section(String t) => Padding(padding: const EdgeInsets.fromLTRB(0, 2, 0, 8), child: Text(t.toUpperCase(), style: texte(11, c: kG, w: FontWeight.w700).copyWith(letterSpacing: 1.3)));

  Widget _groupe(List<Widget> l) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFDFE4DB), width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(children: l),
      );

  Widget _ligne(String t, {String? sous, Widget? fin, VoidCallback? f, bool dernier = false}) => GestureDetector(
        onTap: f,
        behavior: HitTestBehavior.opaque,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(border: dernier ? null : const Border(bottom: BorderSide(color: Color(0xFFDFE4DB)))),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: texte(14, w: FontWeight.w800)), if (sous != null) Text(sous, style: texte(12, c: kG))])),
            fin ?? const Text('›', style: TextStyle(color: kG, fontSize: 18)),
          ]),
        ),
      );

  void _compte() => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(side: BorderSide(color: kN, width: 2), borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (c) => Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Compte et mot de passe', style: titre(17)),
            const SizedBox(height: 8),
            Text('Le mot de passe se change dans la Gestion web. Ici, tu peux fermer la session de ce téléphone.', style: texte(13, c: kG)),
            const SizedBox(height: 14),
            BoutonContour('Me déconnecter', () async {
              Navigator.pop(c);
              await Api.deconnecter();
              widget.onDeconnexion();
            }),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kFond27,
        appBar: const BarreHaut('Réglages', sous: 'Notifications, rubriques et atelier'),
        body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
          _section('Notifications'),
          _groupe([
            _ligne('Nouvelle commande', fin: _inter(on ?? false, on == null ? null : _notif)),
            _ligne('Nouveau message', fin: _inter(on ?? false, on == null ? null : _notif)),
            _ligne('Facture en retard', sous: 'Pas encore branché', fin: _inter(retard, (v) => setState(() => retard = v))),
            _ligne('Bannière dans l’appli', sous: 'Pas encore branché', fin: _inter(banniere, (v) => setState(() => banniere = v)), dernier: true),
          ]),
          _section('Autres rubriques'),
          _groupe([
            _ligne('Devis et encaissement', f: () => Alertes.onglet.value = 10),
            _ligne('Facturation', f: () => Alertes.onglet.value = 14),
            _ligne('Site et appli', sous: 'Photos, bandeau, horaires', f: () => Alertes.onglet.value = 11),
            _ligne('Mailing', f: () => Alertes.onglet.value = 12),
            _ligne('Trafic web', f: () => Alertes.onglet.value = 13, dernier: true),
          ]),
          _section('Atelier'),
          _groupe([
            _ligne('Imprimante des bons de commande', sous: 'Impression directe du PDF', f: () => setState(() => msg = 'L’impression directe arrive avec le PDF du bon de commande.')),
            _ligne('Serveur', sous: 'État et liaison avec Render', f: () => setState(() => msg = 'Le suivi du serveur se consulte dans la Gestion web pour l’instant.')),
            _ligne('Testeurs Android', sous: 'Inscriptions du formulaire du site', f: () => _ouvre(context, const Testeurs())),
            _ligne('Compte et mot de passe', f: _compte, dernier: true),
          ]),
          if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(msg, style: texte(13, w: FontWeight.w700))),
          Center(child: Text('Gestion de Atelier Mika · 1.3.0 · charte 2027', style: texte(12.5, c: kG))),
        ]),
      );
}

/// Rubrique pas encore construite dans l'appli (déjà disponible dans la Gestion web)
class APrevoir extends StatelessWidget {
  final String titreTxt, phrase;
  const APrevoir(this.titreTxt, this.phrase, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: BarreHaut(titreTxt),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(phrase, textAlign: TextAlign.center, style: texte(15, c: kG)),
              const SizedBox(height: 14),
              Pastille('À construire dans l’appli', fond: kD, texteC: const Color(0xFF2D5A0C)),
            ]),
          ),
        ),
      );
}
