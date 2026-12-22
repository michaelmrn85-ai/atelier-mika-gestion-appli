import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'assistant_texte.dart';
import 'prise_commande.dart';

const kV = Color(0xFF79FF22);
const kN = Color(0xFF0D0F0D);
const kG = Color(0xFF5B6358);
const kT = Color(0xFFE3E8DF);
const kD = Color(0xFFF1FFE5);
const kVf = Color(0xFF2F9E0A);
const kFond = Color(0xFFF3F6EF);

TextStyle titre(double s, {Color c = kN}) => GoogleFonts.outfit(fontSize: s, fontWeight: FontWeight.w800, color: c, height: 1.15);
TextStyle texte(double s, {Color c = kN, FontWeight w = FontWeight.w400}) => GoogleFonts.inter(fontSize: s, fontWeight: w, color: c, height: 1.35);

ThemeData theme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: ColorScheme.fromSeed(seedColor: kV, primary: kN),
      textTheme: GoogleFonts.interTextTheme(),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              backgroundColor: kN, foregroundColor: kV, minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 22),
              shape: const StadiumBorder(), textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800))),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              foregroundColor: kN, minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 22),
              side: const BorderSide(color: kN, width: 1.5), shape: const StadiumBorder(), textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800))),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
              backgroundColor: kN, foregroundColor: kV, minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 22),
              shape: const StadiumBorder(), elevation: 0, textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w800))),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: kN, textStyle: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w800))),
    );

String euros(num v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} €';

/// En-tête blanc de la charte 2027 (maquette validée le 12/12/2026), identique à l'appli client :
/// page principale = logo noir et vert + filet vert, puis titre avec le slash vert ;
/// page ouverte = « ‹ / Titre » sur une ligne. Les actions (QR, cloche…) sont à droite.
class BarreHaut extends StatelessWidget implements PreferredSizeWidget {
  final String titreTxt;
  final String? sous;
  final bool retour;
  final List<Widget> actions;
  const BarreHaut(this.titreTxt, {super.key, this.sous, this.retour = false, this.actions = const []});
  @override
  Size get preferredSize => Size.fromHeight(sous == null ? 58 : 66);

  @override
  Widget build(BuildContext context) {
    final fleche = retour || (ModalRoute.of(context)?.canPop ?? false);
    final titreAffiche = titreTxt == 'Accueil' ? 'Bonjour' : titreTxt;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark),
      child: Container(
        color: kN,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 12, 10),
            child: Row(children: [
              if (fleche)
                GestureDetector(onTap: () => Navigator.of(context).maybePop(), child: const Padding(padding: EdgeInsets.only(right: 10), child: Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 19)))
              else ...[
                SvgPicture.asset('assets/logo/logo-complet-blanc-vert.svg', height: 21),
                const SizedBox(width: 12),
              ],
              Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titreAffiche, style: titre(17, c: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (sous != null) Text(sous!, style: texte(11.5, c: const Color(0xFFC8CFC5)), maxLines: 1, overflow: TextOverflow.ellipsis),
              ])),
              Row(mainAxisSize: MainAxisSize.min, children: actions),
              if (!fleche && toutGerer[titreTxt] != null) _ToutGererBouton(titreTxt),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Maquette AQ (22/12/2026) : la Gestion web n'existe plus dans le navigateur ; chaque rubrique incomplète de l'appli
/// a « Tout gérer », qui ouvre l'écran complet (avec ses onglets) dans l'appli.
const toutGerer = <String, String>{
  'Clients': 'clientsv2',
  'Formulaires et avis': 'formavis',
  'Mailing et notifications': 'mailingnotif',
  'Produits': 'produitsv2',
  'Promos': 'promosv2',
  'Trafic et serveur': 'trafserv',
  'Comptabilité': 'compta',
  'Paramétrage': 'parametres',
};

class _ToutGererBouton extends StatelessWidget {
  final String t;
  const _ToutGererBouton(this.t);
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => ouvrirToutGerer(context, t),
        child: Container(
          margin: const EdgeInsets.only(left: 8),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)),
          child: Text('Tout gérer ›', style: titre(12.5, c: kN)),
        ),
      );
}

/// Maquette AS (Chromebook, tablette) : « Tout gérer » s'ouvre dans la page, le menu de gauche reste visible
final toutGererLarge = ValueNotifier<String?>(null);

void ouvrirToutGerer(BuildContext context, String t) => MediaQuery.of(context).size.width >= 700
    ? toutGererLarge.value = t
    : Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => Scaffold(backgroundColor: const Color(0xFFF4F6F2), appBar: BarreHaut('$t · tout gérer', retour: true), body: PageWeb(toutGerer[t]!, key: ValueKey('tg-$t')))));

/// Maquette AS : l'écran complet « Tout gérer » dans la page (menu de gauche visible)
class ToutGererPage extends StatelessWidget {
  final String t;
  const ToutGererPage(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF4F6F2),
        body: Column(children: [
          EnteteTablette('$t · tout gérer',
              droite: GestureDetector(
                onTap: () => toutGererLarge.value = null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(12)),
                  child: Text('‹ Retour à $t', style: titre(13)),
                ),
              )),
          Expanded(child: PageWeb(toutGerer[t]!, key: ValueKey('tg-$t'))),
        ]),
      );
}

class Pastille extends StatelessWidget {
  final String t;
  final Color fond, texteC;
  const Pastille(this.t, {super.key, this.fond = kD, this.texteC = const Color(0xFF2D5A0C)});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(10)),
        child: Text(t, style: texte(12, c: texteC, w: FontWeight.w700)),
      );
}

/// Maquette AS-3 (Chromebook) : sous ce widget, le bouton d'action est vert à texte noir, comme sur la maquette
class BoutonsVertsAS extends InheritedWidget {
  const BoutonsVertsAS({super.key, required super.child});
  static bool dans(BuildContext c) => c.dependOnInheritedWidgetOfExactType<BoutonsVertsAS>() != null;
  @override
  bool updateShouldNotify(BoutonsVertsAS old) => false;
}

class BoutonVert extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const BoutonVert(this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => BoutonsVertsAS.dans(context)
      ? GestureDetector(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: onTap == null ? kT : kV, borderRadius: BorderRadius.circular(14)),
            child: Text(onTap == null ? label : '$label →', style: titre(15, c: onTap == null ? kG : kN)),
          ),
        )
      : GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: onTap == null ? kT : kN, borderRadius: BorderRadius.circular(999)),
          child: Text(label, style: titre(15.5, c: onTap == null ? kG : kV)),
        ),
      );
}

class BoutonNoir extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const BoutonNoir(this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: onTap == null ? kT : kN, borderRadius: BorderRadius.circular(999)),
          child: Text(label, style: titre(15, c: onTap == null ? kG : kV)),
        ),
      );
}

class BoutonContour extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Color couleur;
  const BoutonContour(this.label, this.onTap, {super.key, this.couleur = kN});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(border: Border.all(color: couleur, width: 1.5), borderRadius: BorderRadius.circular(999)),
          child: Text(label, style: texte(15, c: couleur, w: FontWeight.w800)),
        ),
      );
}

Widget champ(String etiquette, TextEditingController c, {bool secret = false, TextInputType? type, int lignes = 1, String? aide}) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(etiquette, style: texte(13, w: FontWeight.w700)),
        const SizedBox(height: 5),
        _avecIA(etiquette, c, secret: secret, type: type, f: TextField(
          controller: c,
          obscureText: secret,
          keyboardType: type,
          minLines: lignes,
          maxLines: secret ? 1 : lignes,
          decoration: InputDecoration(
            hintText: aide,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kT, width: 1.5)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kT, width: 1.5)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 1.5)),
          ),
        )),
      ]),
    );

/// Ajoute le bouton ✦ (assistant d'écriture) aux champs de texte libre ; les champs de montant, code, e-mail, mot de passe… n'en ont pas.
Widget _avecIA(String etiquette, TextEditingController c, {required Widget f, bool secret = false, TextInputType? type}) =>
    champTexteLibre(etiquette, type: type, secret: secret) ? ChampIA(controller: c, champ: etiquette, child: f) : f;

void message(BuildContext c, String t) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t), behavior: SnackBarBehavior.floating));


// ——— Charte 2027 de l'appli Gestion (maquette validée le 11/12/2026) ———
const kBord = Color(0xFFDFE4DB);
const kFond27 = Color(0xFFF4F5F2);
const kVt = Color(0xFF2F7A0C);

/// Bouton rond sombre de l'en-tête (QR, recherche, +), pastille verte facultative
class BoutonRond extends StatelessWidget {
  final IconData ic;
  final VoidCallback? onTap;
  final int badge;
  const BoutonRond(this.ic, this.onTap, {super.key, this.badge = 0});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Stack(clipBehavior: Clip.none, children: [
            Container(width: 32, height: 32, decoration: const BoxDecoration(color: Color(0xFF1F241F), shape: BoxShape.circle), child: Icon(ic, size: 18, color: kV)),
            if (badge > 0) Positioned(top: -2, right: -2, child: Pastille27(badge)),
          ]),
        ),
      );
}

/// Pastille verte à chiffre (barre du bas, menu, en-tête)
class Pastille27 extends StatelessWidget {
  final int n;
  final Color bord;
  const Pastille27(this.n, {super.key, this.bord = Colors.white});
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(9), border: Border.all(color: bord, width: 2)),
        child: Text(n > 99 ? '99+' : '$n', style: titre(10)),
      );
}

/// Titre de section : petit trait vert penché devant, lien facultatif à droite
Widget titre27(String t, {String? lien, VoidCallback? onLien}) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
      child: Row(children: [
        Transform(transform: Matrix4.skewX(-0.28), child: Container(width: 5, height: 16, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(1)))),
        const SizedBox(width: 7),
        Expanded(child: Text(t, style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (lien != null) GestureDetector(onTap: onLien, child: Text(lien, style: texte(12, c: kVt, w: FontWeight.w700))),
      ]),
    );

/// Carte blanche à bord gris arrondi
Widget carte27(Widget c, {VoidCallback? onTap, EdgeInsets pad = const EdgeInsets.fromLTRB(13, 12, 13, 12), double bas = 10}) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        margin: EdgeInsets.only(bottom: bas),
        padding: pad,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBord, width: 1.5)),
        child: c,
      ),
    );

/// Pastille de statut : n = noir/vert, v = vert, g = gris, o = orange, r = rouge
Widget pill27(String t, [String genre = 'g']) {
  final m = {
    'n': [kN, kV],
    'v': [kV, kN],
    'g': [const Color(0xFFF1F3EF), kN],
    'o': [const Color(0xFFFFF1D6), const Color(0xFF8A5A00)],
    'r': [const Color(0xFFFFE3E0), const Color(0xFFA01010)],
  }[genre]!;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: m[0], borderRadius: BorderRadius.circular(99)),
    child: Text(t, maxLines: 1, style: titre(11, c: m[1])),
  );
}

/// Onglets en pilules (l'actif en noir), compteur vert facultatif
class Onglets27 extends StatelessWidget {
  final List<String> noms;
  final List<int> nombres;
  final Set<int> rouges;
  final bool lignes;
  final int actif;
  final ValueChanged<int> onChange;
  const Onglets27(this.noms, this.actif, this.onChange, {super.key, this.nombres = const [], this.rouges = const {}, this.lignes = false});
  @override
  Widget build(BuildContext context) => lignes
      ? Wrap(spacing: 6, runSpacing: 6, children: [for (var i = 0; i < noms.length; i++) IntrinsicWidth(child: SizedBox(height: 34, child: _pilule(i)))])
      : SizedBox(
        height: 34,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: noms.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) => _pilule(i),
        ),
      );

  Widget _pilule(int i) {
            final on = i == actif;
            final n = i < nombres.length ? nombres[i] : 0;
            return GestureDetector(
              onTap: () => onChange(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: on ? kN : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? kN : kBord, width: 1.5)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(noms[i], style: texte(12.5, c: on ? Colors.white : kN, w: FontWeight.w700)),
                  if (n > 0) ...[
                    const SizedBox(width: 5),
                    Container(padding: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: rouges.contains(i) ? const Color(0xFFB3261E) : kV, borderRadius: BorderRadius.circular(99)), child: Text('$n', style: titre(11, c: rouges.contains(i) ? Colors.white : kN))),
                  ],
                ]),
              ),
            );
  }
}

/// Petit bouton d'action (contour noir, ou vert plein)
Widget bt27(String t, VoidCallback? onTap, {bool vert = false}) => GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(color: vert ? kV : Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: vert ? kV : kN, width: 1.5)),
        child: Text(t, style: titre(12)),
      ),
    );

/// Montant en euros avec espaces des milliers : 1 234,50 €
String eur27(num n) {
  final s = n.abs().toStringAsFixed(2).replaceAll('.', ',');
  final p = s.split(',');
  final e = p[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '\u202f');
  return '${n < 0 ? '-' : ''}$e,${p[1]} €';
}

double num27(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v'.replaceAll(',', '.')) ?? 0;
