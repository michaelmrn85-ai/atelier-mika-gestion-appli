import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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

/// Bandeau noir du haut : logo Atelier Mika + GESTION, titre de l'écran dessous ; flèche retour sur les écrans de détail
/// En-tête des maquettes : fond noir, filet vert, emblème « M. », titre Outfit et sous-titre facultatif
class BarreHaut extends StatelessWidget implements PreferredSizeWidget {
  final String titreTxt;
  final String? sous;
  final bool retour;
  final List<Widget> actions;
  const BarreHaut(this.titreTxt, {super.key, this.sous, this.retour = false, this.actions = const []});
  @override
  Size get preferredSize => Size.fromHeight(retour ? 65 : (sous == null ? 69 : 77));

  Widget get _emblem => Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 2)),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: 'M', style: titre(20, c: Colors.white)),
        TextSpan(text: '.', style: titre(20, c: kV)),
      ])));

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: kN, border: Border(bottom: BorderSide(color: kV, width: 5))),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: retour ? 60 : (sous == null ? 64 : 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                if (retour)
                  GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: const Padding(padding: EdgeInsets.only(right: 12), child: Icon(Icons.arrow_back, color: Colors.white, size: 24)))
                else ...[
                  _emblem,
                  const SizedBox(width: 12),
                ],
                Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titreTxt, style: titre(18, c: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (sous != null) Text(sous!, style: texte(12, c: const Color(0xFFC9D2C4), w: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                ])),
                ...actions,
              ]),
            ),
          ),
        ),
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

class BoutonVert extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const BoutonVert(this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: onTap == null ? kT : kV, borderRadius: BorderRadius.circular(999)),
          child: Text(label, style: titre(15.5)),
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
        TextField(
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
        ),
      ]),
    );

void message(BuildContext c, String t) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t), behavior: SnackBarBehavior.floating));
