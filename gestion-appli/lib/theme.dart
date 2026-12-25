import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

/// Gestion 2.0 — charte 2027 (maquette 2.0-A v3 validée le 22/12/2026)
const kV = Color(0xFF79FF22); // vert
const kN = Color(0xFF0D0F0D); // noir
const kG = Color(0xFF5B6358); // gris texte
const kG2 = Color(0xFF7B8476); // gris clair
const kBord = Color(0xFFDFE4DB);
const kFond = Color(0xFFF4F6F2);
const kGrisBtn = Color(0xFFF1F3EE);
const kPale = Color(0xFFE9FFD9);
const kNonLu = Color(0xFFF3FFEA);
const kRail = Color(0xFF1B201B);
// 2.2-L : menu clair
const kMenu = Color(0xFFF6F8F3);
const kMenuBord = Color(0xFFE3E8DE);
const kMenuTexte = Color(0xFF3E453B);
const kMenuIcone = Color(0xFF7C8676);
const kBordBouton = Color(0xFFCDD5C7);
const kOmbreVerte = [BoxShadow(color: Color(0xFF5CC814), offset: Offset(0, 2)), BoxShadow(color: Color(0x595FD10F), blurRadius: 12, offset: Offset(0, 4))];
const kRailBord = Color(0xFF2E352E);
const kRailTexte = Color(0xFFD9E0D4);
const kRailIcone = Color(0xFF8F9A89);
const kVt = Color(0xFF2F7A0C);
const kT = Color(0xFFE3E8DF); // traits
const kD = Color(0xFFF1FFE5); // vert très doux
const kVf = Color(0xFF2F9E0A); // vert foncé (texte)

/// Largeur à partir de laquelle on montre la barre noire à gauche (Chromebook, tablette à l'horizontale)
const kLarge = 900.0;

TextStyle titre(double s, {Color c = kN, FontWeight w = FontWeight.w800}) => GoogleFonts.outfit(fontSize: s, fontWeight: w, color: c, height: 1.15);
TextStyle texte(double s, {Color c = kN, FontWeight w = FontWeight.w500}) => GoogleFonts.inter(fontSize: s, fontWeight: w, color: c, height: 1.35);

/// Petite étiquette en majuscules espacées (AUJOURD'HUI, CHIFFRE D'AFFAIRES…)
TextStyle etiquette(double s, {Color c = kG}) => GoogleFonts.inter(fontSize: s, fontWeight: FontWeight.w800, color: c, letterSpacing: s * 0.12, height: 1.2);


/// 2.2-Y : le cadre du menu partout (bord noir 2 px + ombre décalée). vert = action principale (fond vert, ombre noire).
const kRouge2 = Color(0xFFB5302B);
BoxDecoration cadreM({bool vert = false, double r = 13, bool rouge = false, Color? fond}) => BoxDecoration(
      color: fond ?? (vert ? kV : Colors.white),
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: rouge ? const Color(0xFFD9534F) : kN, width: 2),
      boxShadow: [BoxShadow(color: rouge ? const Color(0xFFF6C9C6) : (vert ? kN : kV), offset: const Offset(3, 3))],
    );
/// Ligne de liste ouverte / choisie (mail, adresse, client, résultat de recherche)
BoxDecoration ligneM(bool on, {double r = 14}) => on
    ? BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(r), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kV, offset: Offset(3, 3))])
    : BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(r), border: Border.all(color: Colors.transparent, width: 2));
/// Pastille carrée d'une ligne (icône ou initiales) : gris clair, vert vif quand la ligne est ouverte
class CarreM extends StatelessWidget {
  final IconData? ic;
  final String? t;
  final bool on;
  final double taille;
  const CarreM({super.key, this.ic, this.t, this.on = false, this.taille = 38});
  @override
  Widget build(BuildContext context) => Container(
        width: taille,
        height: taille,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: on ? kV : kFond, borderRadius: BorderRadius.circular(taille * .31)),
        child: ic != null ? Icon(ic, size: taille * .47, color: kN) : Text(t ?? '', style: titre(taille * .34)),
      );
}

WidgetStateProperty<OutlinedBorder> _forme(bool vert, {bool sansBord = false}) => WidgetStateProperty.resolveWith((st) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(13), side: sansBord ? BorderSide.none : BorderSide(color: st.contains(WidgetState.disabled) ? const Color(0x660D0F0D) : kN, width: 2)));

ThemeData theme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: kFond,
      colorScheme: ColorScheme.fromSeed(seedColor: kV, primary: kN, secondary: kV, surface: Colors.white),
      textTheme: GoogleFonts.interTextTheme(),
      splashFactory: InkSparkle.splashFactory,
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: kN),
      // 2.2-Y : boutons au style du menu (bord noir, ombre décalée simulée par l'élévation 0 + bord)
      filledButtonTheme: FilledButtonThemeData(style: ButtonStyle(backgroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.disabled) ? const Color(0x8079FF22) : kV), foregroundColor: const WidgetStatePropertyAll(kN), shape: _forme(true), textStyle: WidgetStatePropertyAll(titre(14)))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: ButtonStyle(foregroundColor: const WidgetStatePropertyAll(kN), backgroundColor: const WidgetStatePropertyAll(Colors.white), shape: _forme(false), side: WidgetStateProperty.resolveWith((st) => BorderSide(color: st.contains(WidgetState.disabled) ? const Color(0x660D0F0D) : kN, width: 2)), textStyle: WidgetStatePropertyAll(titre(14)))),
      textButtonTheme: TextButtonThemeData(style: ButtonStyle(foregroundColor: const WidgetStatePropertyAll(kN), shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), textStyle: WidgetStatePropertyAll(texte(14, w: FontWeight.w700)))),
      inputDecorationTheme: InputDecorationTheme(
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)),
      ),
      sliderTheme: const SliderThemeData(activeTrackColor: kV, inactiveTrackColor: Color(0xFF3A423A), thumbColor: kV, trackHeight: 4, overlayShape: RoundSliderOverlayShape(overlayRadius: 12), thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7)),
    );

/// Trait vert penché devant les titres
class TraitVert extends StatelessWidget {
  final double h;
  const TraitVert({super.key, this.h = 20});
  @override
  Widget build(BuildContext context) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.skewX(-0.32),
        child: Container(width: h * 0.27, height: h, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2))),
      );
}

/// Titre de section : trait vert + MAJUSCULES espacées
class Section extends StatelessWidget {
  final String t;
  const Section(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [const TraitVert(h: 15), const SizedBox(width: 9), Text(t.toUpperCase(), style: etiquette(12, c: kN))]);
}

/// Pastille de nombre (verte, texte noir)
class Pastille extends StatelessWidget {
  final int n;
  final bool inverse;
  const Pastille(this.n, {super.key, this.inverse = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        constraints: const BoxConstraints(minWidth: 20),
        decoration: BoxDecoration(color: inverse ? kN : kV, borderRadius: BorderRadius.circular(99)),
        child: Text(n > 99 ? '99+' : '$n', textAlign: TextAlign.center, style: titre(11, c: inverse ? kV : kN)),
      );
}

/// Gros bouton vert (texte noir)
class BoutonVert extends StatelessWidget {
  final String t;
  final VoidCallback? onTap;
  const BoutonVert(this.t, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: 52,
        child: Container(
          margin: const EdgeInsets.only(right: 3, bottom: 3),
          decoration: onTap == null ? BoxDecoration(color: const Color(0x8079FF22), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0x660D0F0D), width: 2)) : cadreM(vert: true, r: 15),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(15),
            child: InkWell(borderRadius: BorderRadius.circular(15), onTap: onTap, child: Center(child: Text(t, style: titre(16)))),
          ),
        ),
      );
}

/// Bouton rond gris (cloche, recherche, fermer)
class BoutonRond extends StatelessWidget {
  final IconData ic;
  final VoidCallback? onTap;
  final bool actif;
  final double taille;
  final int badge;
  final String? aide;
  const BoutonRond(this.ic, this.onTap, {super.key, this.actif = false, this.taille = 42, this.badge = 0, this.aide});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: aide ?? '',
        child: SizedBox(
          width: taille + 6,
          height: taille + 6,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            // 2.2-Y : carré arrondi ; allumé = vert, bord noir, ombre noire
            Container(
              decoration: actif ? cadreM(vert: true, r: taille * .31) : BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(taille * .31), border: Border.all(color: kMenuBord, width: 1.5)),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(taille * .31),
                child: InkWell(borderRadius: BorderRadius.circular(taille * .31), onTap: onTap, child: SizedBox(width: taille - 3, height: taille - 3, child: Icon(ic, size: taille * 0.46, color: kN))),
              ),
            ),
            if (badge > 0)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                  decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 2)),
                  child: Center(child: Text(badge > 99 ? '99+' : '$badge', style: titre(10.5))),
                ),
              ),
          ]),
        ),
      );
}

/// Rond noir « M »
class Avatar extends StatelessWidget {
  final double taille;
  final VoidCallback? onTap;
  const Avatar({super.key, this.taille = 42, this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: kN,
        shape: const CircleBorder(),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: taille, height: taille, child: Center(child: Text('M', style: titre(taille * 0.4, c: kV))))),
      );
}

/// Confirmation : petite barre verte en forme de bouton, en bas au centre, qui s'efface toute seule après 3 secondes.
/// Les messages d'erreur (« impossible », « erreur »…) gardent le même format, en noir pour se voir.
/// Contexte de l'appli (posé au démarrage) : pour afficher la barre verte depuis n'importe quel écran
BuildContext? Function()? contexteGlobal;
/// Calque de l'appli (posé au démarrage) : le contexte du Navigator est AU-DESSUS de son calque, Overlay.maybeOf ne le trouvait pas
/// (d'où l'écran figé sans le M pendant une suppression de mail, retour de Michaël le 25/12/2026)
OverlayState? Function()? calqueGlobal;
OverlayState? _calque(BuildContext? c) => calqueGlobal?.call() ?? (c == null ? null : Overlay.maybeOf(c, rootOverlay: true));
void annoncer(String t) {
  final c = contexteGlobal?.call();
  if (c != null && t.isNotEmpty) message(c, t);
}

/// Logo M qui tourne au milieu de l'écran pendant une action (supprimer, déplacer…) : attente('Suppression…') puis attente(null)
OverlayEntry? _attente;
void attente(String? legende) {
  _attente?.remove();
  _attente = null;
  if (legende == null) return;
  final ov = _calque(contexteGlobal?.call());
  if (ov == null) return;
  _attente = OverlayEntry(builder: (_) => Positioned.fill(
        child: ColoredBox(
          color: const Color(0x590D0F0D),
          child: Center(
            child: Material(
              color: Colors.white,
              elevation: 8,
              borderRadius: BorderRadius.circular(18),
              child: Padding(padding: const EdgeInsets.fromLTRB(34, 26, 34, 22), child: ChargementM(legende: legende)),
            ),
          ),
        ),
      ));
  ov.insert(_attente!);
}

OverlayEntry? _bulle;
Timer? _bulleT;
void message(BuildContext context, String t) {
  final ov = Overlay.maybeOf(context, rootOverlay: true) ?? calqueGlobal?.call();
  if (ov == null) return;
  _bulleT?.cancel();
  _bulle?.remove();
  final ko = RegExp(r'impossible|erreur|échec|refus|introuvable|invalide|manque|indisponible|ne répond', caseSensitive: false).hasMatch(t);
  final e = OverlayEntry(builder: (_) => Positioned(
        left: 0,
        right: 0,
        bottom: 26,
        child: IgnorePointer(
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 180),
              builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: c)),
              child: Material(
                color: ko ? kN : kV,
                elevation: 4,
                shape: StadiumBorder(side: BorderSide(color: kN, width: ko ? 0 : 1.5)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 9, 18, 9),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(ko ? Icons.error_outline_rounded : Icons.check_rounded, size: 18, color: ko ? kV : kN),
                      const SizedBox(width: 8),
                      Flexible(child: Text(t, style: texte(13.5, c: ko ? Colors.white : kN, w: FontWeight.w800), maxLines: 2, overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
  _bulle = e;
  ov.insert(e);
  _bulleT = Timer(const Duration(seconds: 3), () {
    if (identical(_bulle, e)) _bulle = null;
    e.remove();
  });
}

String euros(num? v) {
  if (v == null) return '—';
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(2).split('.');
  final ent = s[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '\u202F');
  return '${neg ? '−' : ''}$ent,${s[1]} €';
}

String nombre(num? v) => v == null ? '—' : v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '\u202F');

const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
String jourLong(DateTime d) => '${_jours[d.weekday - 1]} ${d.day} ${_mois[d.month - 1]}';
String jourSeul(DateTime d) => _jours[d.weekday - 1];
String moisSeul(DateTime d) => _mois[d.month - 1];

/// Chargement à la charte : le M d'Atelier Mika au centre d'un cercle vert qui tourne
class ChargementM extends StatelessWidget {
  final double taille;
  final String? legende;
  const ChargementM({super.key, this.taille = 64, this.legende});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: taille,
          height: taille,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox(width: taille, height: taille, child: CircularProgressIndicator(strokeWidth: taille * 0.06, color: kV, backgroundColor: const Color(0xFFE3E8DF), strokeCap: StrokeCap.round)),
            SvgPicture.asset('assets/logo/m-noir-vert.svg', width: taille * 0.58),
          ]),
        ),
        if (legende != null) ...[const SizedBox(height: 10), Text(legende!, textAlign: TextAlign.center, style: texte(13.5, c: kG, w: FontWeight.w600))],
      ]);
}
