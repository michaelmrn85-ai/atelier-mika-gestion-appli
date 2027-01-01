import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
export 'formulaire.dart' show showDialog, showModalBottomSheet, ouvrirPage, Brouillons, CarteBrouillons, FormAvecResume, PageF, DansZone, CadreResume, LigneR, NoteVerte, TitreSection, TraitF, CarteF, zoneF, kTrait, kTrait2, kGris2, kFondPage;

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
      boxShadow: [BoxShadow(color: rouge ? const Color(0xFFF6C9C6) : kN, offset: const Offset(3, 3))],  // 01/01/2027 : ombre noire partout (charte)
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


/// 2.2-Z5 (maquette validée le 27/12/2026) : LE bouton de toute la Gestion.
/// vert = action principale (fond vert, bord noir, ombre noire décalée) ; blanc = secondaire (bord noir, ombre noire) ; rouge = supprimer.
/// Il s'enfonce quand on appuie (l'ombre disparaît, le bouton glisse de 3 px).
class BoutonM extends StatefulWidget {
  final String t;
  final VoidCallback? onTap;
  final IconData? ic;
  final bool vert;
  final bool rouge;
  final double haut;
  final bool plein;
  final bool occupe;
  final double? taille;
  /// discret : bord gris, sans ombre (Annuler, ‹ Modifier)
  final bool leger;
  const BoutonM(this.t, this.onTap, {super.key, this.ic, this.vert = false, this.rouge = false, this.haut = 44, this.plein = false, this.occupe = false, this.taille, this.leger = false});
  @override
  State<BoutonM> createState() => _BoutonMState();
}

class _BoutonMState extends State<BoutonM> {
  bool _bas = false;
  @override
  Widget build(BuildContext context) {
    final w = widget, off = w.onTap == null && !w.occupe;
    final txt = w.rouge ? kRouge2 : w.leger ? const Color(0xFF3B423A) : kN;
    // Maquette Formulaires v4 (01/01/2027) : petits boutons partout — 32 px (36 px pour les grands), bord 1 px, ombre 2 px, rayon 8
    final h = w.haut >= 46 ? 36.0 : 32.0;
    final rr = BorderRadius.circular(8);
    final ombre = w.rouge ? const Color(0xFFC2341F) : kN;
    final b = AnimatedContainer(
      duration: const Duration(milliseconds: 70),
      margin: EdgeInsets.only(left: _bas ? 2 : 0, top: _bas ? 2 : 0, right: _bas ? 0 : 2, bottom: _bas ? 0 : 2),
      decoration: BoxDecoration(
        color: w.vert ? (off ? const Color(0x8079FF22) : kV) : Colors.white,
        borderRadius: rr,
        border: Border.all(color: off ? const Color(0x660D0F0D) : (w.rouge ? const Color(0xFFC2341F) : w.leger ? const Color(0xFFC9CFC5) : kN), width: 1),
        boxShadow: off || _bas || w.leger ? null : [BoxShadow(color: ombre, offset: const Offset(2, 2))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: rr,
        child: InkWell(
          borderRadius: rr,
          onTap: w.occupe ? null : w.onTap,
          onHighlightChanged: (v) { if (mounted && !off) setState(() => _bas = v); },
          child: SizedBox(
            height: h - 2,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: w.t.isEmpty ? 7 : 13),
              child: Row(mainAxisSize: w.plein ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (w.occupe) SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: txt)) else if (w.ic != null) Icon(w.ic, size: 15, color: off ? txt.withValues(alpha: .5) : txt),
                if ((w.occupe || w.ic != null) && w.t.isNotEmpty) const SizedBox(width: 6),
                if (w.t.isNotEmpty) Flexible(child: Text(w.t, style: texte(13, w: w.vert ? FontWeight.w700 : FontWeight.w600, c: off ? txt.withValues(alpha: .5) : txt), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          ),
        ),
      ),
    );
    return w.plein ? SizedBox(width: double.infinity, child: b) : b;
  }
}

/// 2.2-Z4b : champ « nu » (sans cadre) pour écrire un mail, une note… le thème ne lui remet pas de bord
InputDecoration champNu({String? hint, TextStyle? hintStyle}) => InputDecoration(
      isCollapsed: true,
      filled: false,
      hintText: hint,
      hintStyle: hintStyle,
      contentPadding: EdgeInsets.zero,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
    );

/// 2.2-Z5 : fond des FilledButton / OutlinedButton restants, dessiné comme BoutonM
Widget Function(BuildContext, Set<WidgetState>, Widget?) _fondBouton(bool vert) => (ctx, st, child) {
      final off = st.contains(WidgetState.disabled), bas = st.contains(WidgetState.pressed);
      return Container(
        decoration: BoxDecoration(
          color: vert ? (off ? const Color(0x8079FF22) : kV) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: off ? const Color(0x660D0F0D) : kN, width: 1),
          boxShadow: off || bas ? null : const [BoxShadow(color: kN, offset: Offset(2, 2))],
        ),
        child: child,
      );
    };

/// Maquette Formulaires v4 : petit titre gris AU-DESSUS du champ, champ fin (34 px, bord 1 px)
class ChampM extends StatelessWidget {
  final String t;
  final Widget champ;
  final String? aide;
  final bool requis;
  final double bas;
  const ChampM(this.t, this.champ, {super.key, this.aide, this.requis = false, this.bas = 14});
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: bas),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Flexible(child: Text(t, style: texte(12, c: const Color(0xFF5C6459), w: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (requis) Text(' *', style: texte(12, c: const Color(0xFFD23A3A), w: FontWeight.w600)),
            if (aide != null) ...[const SizedBox(width: 10), const Spacer(), Flexible(child: Text(aide!, style: texte(11.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis))],
          ]),
          const SizedBox(height: 5),
          champ,
        ]),
      );
}

/// 2.2-Z5 : choix en cartes (à la place des ronds à cocher et des boutons segmentés)
typedef ChoixCarte = ({String v, String t, String? s, IconData? ic, bool off});
class CartesChoix extends StatelessWidget {
  final List<ChoixCarte> choix;
  final String valeur;
  final ValueChanged<String> onChanged;
  final double min;
  const CartesChoix(this.choix, this.valeur, this.onChanged, {super.key, this.min = 120});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, k) {
        final n = (k.maxWidth / min).floor().clamp(1, choix.length);
        final w = (k.maxWidth - 10 * (n - 1)) / n - 3;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final c in choix)
            SizedBox(
              width: w,
              child: Opacity(
                opacity: c.off ? .5 : 1,
                child: Container(
                  margin: const EdgeInsets.only(right: 3, bottom: 3),
                  decoration: BoxDecoration(
                    color: c.v == valeur ? const Color(0xFFF0FBE6) : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.v == valeur ? kN : const Color(0xFFD3D8CF), width: 1),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: c.off ? null : () => onChanged(c.v),
                      child: Padding(
                        padding: const EdgeInsets.all(9),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          if (c.ic != null) ...[Icon(c.ic, size: 17, color: kN), const SizedBox(height: 4)],
                          Text(c.t, style: texte(13.5, w: FontWeight.w600)),
                          if (c.s != null) Text(c.s!, style: texte(12, c: kG)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]);
      });
}

/// 2.2-Z5 : champ de saisie « charte » (blanc, bord noir 2 px) — pour les écrans qui posent leurs propres bords
OutlineInputBorder bordChamp({Color c = const Color(0xFFD3D8CF), double w = 1, double r = 7}) => OutlineInputBorder(borderRadius: BorderRadius.circular(r), borderSide: BorderSide(color: c, width: w));

/// Maquette Formulaires v4 : cadre fin 1 px, rayon 7, halo vert léger quand on écrit
class BordCadre extends InputBorder {
  final double r;
  final bool halo;
  const BordCadre({super.borderSide = const BorderSide(color: Color(0xFFD3D8CF), width: 1), this.r = 7, this.halo = false});
  @override
  bool get isOutline => false;
  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(borderSide.width);
  @override
  BordCadre copyWith({BorderSide? borderSide}) => BordCadre(borderSide: borderSide ?? this.borderSide, r: r, halo: halo);
  @override
  ShapeBorder scale(double t) => BordCadre(borderSide: borderSide.scale(t), r: r * t, halo: halo);
  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(BorderRadius.circular(r).toRRect(rect).deflate(borderSide.width));
  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRRect(BorderRadius.circular(r).toRRect(rect));
  @override
  void paint(Canvas canvas, Rect rect, {double? gapStart, double gapExtent = 0.0, double gapPercentage = 0.0, TextDirection? textDirection}) {
    final rr = BorderRadius.circular(r).toRRect(rect);
    if (halo) canvas.drawRRect(rr.inflate(1.5), Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0x3379FF22));
    canvas.drawRRect(rr.deflate(borderSide.width / 2), borderSide.toPaint());
  }
}


ThemeData theme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: kFond,
      colorScheme: ColorScheme.fromSeed(seedColor: kV, primary: kN, secondary: kV, surface: Colors.white),
      textTheme: GoogleFonts.interTextTheme().copyWith(bodyLarge: GoogleFonts.inter(fontSize: 13.5, color: kN), titleMedium: GoogleFonts.inter(fontSize: 13.5, color: kN)),
      splashFactory: InkSparkle.splashFactory,
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: kN),
      // 2.2-Y : boutons au style du menu (bord noir, ombre décalée simulée par l'élévation 0 + bord)
      // 2.2-Z5 : boutons Material restants dessinés comme BoutonM (fond, bord noir, ombre noire, enfoncé)
      filledButtonTheme: FilledButtonThemeData(style: ButtonStyle(backgroundColor: const WidgetStatePropertyAll(Colors.transparent), foregroundColor: const WidgetStatePropertyAll(kN), overlayColor: const WidgetStatePropertyAll(Color(0x140D0F0D)), elevation: const WidgetStatePropertyAll(0), shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), minimumSize: const WidgetStatePropertyAll(Size(0, 32)), padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 13, vertical: 8)), textStyle: WidgetStatePropertyAll(texte(13, w: FontWeight.w700)), backgroundBuilder: _fondBouton(true))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: ButtonStyle(foregroundColor: const WidgetStatePropertyAll(kN), backgroundColor: const WidgetStatePropertyAll(Colors.transparent), side: const WidgetStatePropertyAll(BorderSide.none), shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), minimumSize: const WidgetStatePropertyAll(Size(0, 32)), padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 13, vertical: 8)), textStyle: WidgetStatePropertyAll(texte(13, w: FontWeight.w600)), backgroundBuilder: _fondBouton(false))),
      textButtonTheme: TextButtonThemeData(style: ButtonStyle(foregroundColor: const WidgetStatePropertyAll(kN), shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), textStyle: WidgetStatePropertyAll(texte(13, w: FontWeight.w600).copyWith(decoration: TextDecoration.underline, decorationThickness: 1.2)))),
      // 2.2-Z5 : champs blancs à bord noir (plus de champs gris type formulaire Google) ; titre toujours au-dessus
      // Formulaires 2027 : champs hauts (≈ 76 px avec leur titre), titre dans le champ, texte 17 px, halo vert
      // Maquette Formulaires v4 : champs fins (34 px), texte 13,5 px, bord gris 1 px, vert quand on écrit
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        alignLabelWithHint: true,
        labelStyle: texte(13, c: const Color(0xFF8A9187)),
        floatingLabelStyle: texte(12, c: const Color(0xFF5C6459), w: FontWeight.w500),
        hintStyle: texte(13.5, c: const Color(0xFF9AA197), w: FontWeight.w400),
        prefixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 32),
        suffixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 32),
        border: const BordCadre(),
        enabledBorder: const BordCadre(),
        focusedBorder: const BordCadre(borderSide: BorderSide(color: Color(0xFF4DBF0F), width: 1), halo: true),
        disabledBorder: const BordCadre(borderSide: BorderSide(color: Color(0xFFE6E9E3), width: 1)),
        errorBorder: const BordCadre(borderSide: BorderSide(color: Color(0xFFD23A3A), width: 1)),
        focusedErrorBorder: const BordCadre(borderSide: BorderSide(color: Color(0xFFD23A3A), width: 1), halo: true),
        errorStyle: texte(12, c: const Color(0xFFD23A3A), w: FontWeight.w500),
        suffixStyle: texte(13, c: kG, w: FontWeight.w500),
        prefixIconColor: kG,
      ),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: kN, selectionColor: Color(0x5579FF22)),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? kV : const Color(0xFFE3E8DF)),
        trackOutlineColor: const WidgetStatePropertyAll(kN),
        trackOutlineWidth: const WidgetStatePropertyAll(2),
      ),
      checkboxTheme: CheckboxThemeData(fillColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? kV : Colors.white), checkColor: const WidgetStatePropertyAll(kN), side: const BorderSide(color: kN, width: 2), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5))),
      dropdownMenuTheme: DropdownMenuThemeData(textStyle: texte(14.5, w: FontWeight.w600)),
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
            // carré arrondi à la charte ; allumé = vert
            Container(
              margin: const EdgeInsets.only(right: 3, bottom: 3),
              decoration: cadreM(vert: actif, r: taille * .31),  // 01/01/2027 : blanc, bord noir, ombre noire (charte)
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

/// 01/01/2027 : LA puce de toute la Gestion (filtres, onglets, choix) à la charte 2027 :
/// blanc, bord noir 2 px, ombre noire 3 px, rayon 13 ; choisie = verte. Elle s'enfonce quand on appuie.
class PuceM extends StatefulWidget {
  final String t;
  final String? s;
  final bool on;
  final VoidCallback? onTap;
  final IconData? ic;
  final int n;
  final bool petit;
  final double? haut;
  const PuceM(this.t, {super.key, this.on = false, this.onTap, this.s, this.ic, this.n = 0, this.petit = false, this.haut});
  @override
  State<PuceM> createState() => _PuceMState();
}

class _PuceMState extends State<PuceM> {
  bool _bas = false;
  @override
  Widget build(BuildContext context) {
    final w = widget, rr = BorderRadius.circular(8);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 70),
      margin: EdgeInsets.only(left: _bas ? 2 : 0, top: _bas ? 2 : 0, right: _bas ? 0 : 2, bottom: _bas ? 0 : 2),
      decoration: BoxDecoration(
        color: w.on ? kV : Colors.white,
        borderRadius: rr,
        border: Border.all(color: w.on ? kN : const Color(0xFFD3D8CF), width: 1),
        boxShadow: _bas || !w.on ? null : const [BoxShadow(color: kN, offset: Offset(2, 2))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: rr,
        child: InkWell(
          borderRadius: rr,
          onTap: w.onTap,
          onHighlightChanged: (v) { if (mounted && w.onTap != null) setState(() => _bas = v); },
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: w.haut != null ? w.haut! - 7 : 0),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: w.petit ? 11 : 14, vertical: w.s != null ? 7 : (w.petit ? 6 : 7)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (w.ic != null) ...[Icon(w.ic, size: w.petit ? 15 : 16, color: kN), const SizedBox(width: 6)],
                Flexible(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(w.t, style: texte(w.petit ? 12.5 : 13, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (w.s != null) Text(w.s!, style: texte(11.5, c: w.on ? const Color(0xFF2F3A2A) : kG)),
                  ]),
                ),
                if (w.n > 0) ...[const SizedBox(width: 7), Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: w.on ? Colors.white : kV, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 1.5)), child: Text('${w.n}', style: titre(11)))],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
