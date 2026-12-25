import 'package:flutter/material.dart';
import 'theme.dart';

/// Briques communes des 6 menus de la maquette 2.0-J (Promos, Mailing et notifications, Trafic et serveur,
/// Comptabilité, Formulaires et avis, Paramétrage) : onglets en pastilles, cartes, interrupteur, étapes, chiffres.

const kJBord = Color(0xFFE1E7DC);
const kJRouge = Color(0xFFB3261E);
const kJOrFond = Color(0xFFFFF4D6);
const kJOrTexte = Color(0xFF7A5200);

/// Bouton « Nouvelle … » du haut (Chromebook) : chaque page s'y inscrit
class JHaut {
  static final actions = <String, VoidCallback>{};
  static final recherche = ValueNotifier<String>('');
}

/// Onglets en pastilles (noir + vert quand choisi), avec pastille de nombre
class JOnglets extends StatelessWidget {
  final List<(String, int)> l;
  final int sel;
  final ValueChanged<int> onTap;
  final bool large;
  const JOnglets(this.l, this.sel, this.onTap, {super.key, this.large = true});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Colors.white,
        padding: EdgeInsets.symmetric(horizontal: large ? 24 : 12, vertical: large ? 10 : 8),
        decoration: null,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (var i = 0; i < l.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              // 2.2-Y : onglet ouvert = cadre du menu (bord noir, ombre verte)
              GestureDetector(
                onTap: () => onTap(i),
                child: Container(
                  margin: const EdgeInsets.only(right: 2, bottom: 2),
                  padding: EdgeInsets.symmetric(horizontal: large ? 14 : 11, vertical: large ? 7 : 6),
                  decoration: i == sel
                      ? BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kV, offset: Offset(2, 2))])
                      : BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11), border: Border.all(color: kBord, width: 1.5)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(l[i].$1, style: texte(large ? 13 : 12.5, c: i == sel ? kN : const Color(0xFF3E453B), w: i == sel ? FontWeight.w800 : FontWeight.w700)),
                    if (l[i].$2 > 0) ...[const SizedBox(width: 7), Pastille(l[i].$2)],
                  ]),
                ),
              ),
            ],
          ]),
        ),
      );
}

/// Cadre d'une page 2.0-J : onglets, contenu, phrase d'aide en bas (Chromebook) ou gros bouton (téléphone)
class JPage extends StatelessWidget {
  final bool large;
  final Widget? onglets;
  final Widget corps;
  final String? aide;
  final Widget? basTel;
  final bool defile;
  const JPage({super.key, required this.large, this.onglets, required this.corps, this.aide, this.basTel, this.defile = false});
  @override
  Widget build(BuildContext context) => Container(
        color: kFond,
        child: Column(children: [
          if (onglets != null) Container(decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kJBord, width: 1.5))), child: onglets),
          Expanded(child: Padding(padding: large ? const EdgeInsets.fromLTRB(24, 16, 96, 16) : const EdgeInsets.fromLTRB(12, 12, 12, 12), child: corps)),
          if (large && aide != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kJBord, width: 1.5))),
              child: Text(aide!, style: texte(12.5, c: kG, w: FontWeight.w600)),
            ),
          if (!large && basTel != null)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kJBord, width: 1.5))),
              child: basTel,
            ),
        ]),
      );
}

/// Grande carte : bord noir, ombre verte décalée (Chromebook) ; bord gris (téléphone)
class JCarte extends StatelessWidget {
  final String? titre;
  final Widget child;
  final bool large;
  final EdgeInsets? pad;
  final Widget? droite;
  const JCarte({super.key, this.titre, required this.child, this.large = true, this.pad, this.droite});
  @override
  Widget build(BuildContext context) => Container(
        padding: pad ?? (large ? const EdgeInsets.fromLTRB(18, 16, 18, 16) : const EdgeInsets.fromLTRB(14, 12, 14, 12)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(large ? 22 : 16),
          border: Border.all(color: large ? const Color(0xFFCFF5B4) : kJBord, width: large ? 3 : 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (titre != null) ...[JTitre(titre!, droite: droite), const SizedBox(height: 10)],
          child,
        ]),
      );
}

class JTitre extends StatelessWidget {
  final String t;
  final Widget? droite;
  final double taille;
  const JTitre(this.t, {super.key, this.droite, this.taille = 18});
  @override
  Widget build(BuildContext context) => Row(children: [
        TraitVert(h: taille),
        const SizedBox(width: 9),
        Expanded(child: Text(t, style: titre(taille), maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (droite != null) droite!,
      ]);
}

/// Petite carte d'une liste ; choisie : bord noir + trait vert à gauche
class JC extends StatelessWidget {
  final Widget child;
  final bool sel;
  final VoidCallback? onTap;
  const JC({super.key, required this.child, this.sel = false, this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: sel ? kN : kJBord, width: sel ? 2 : 1.5),
              boxShadow: sel ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null,
            ),
            // Carte cliquable : une flèche à droite le montre
            child: onTap == null ? child : Row(children: [Expanded(child: child), const SizedBox(width: 6), Icon(Icons.chevron_right_rounded, size: 20, color: sel ? kN : kG)]),
          ),
        ),
      );
}

enum JStyle { blanc, vert, noir, rouge }

/// Bouton arrondi (36 de haut par défaut)
class JBouton extends StatelessWidget {
  final String t;
  final VoidCallback? onTap;
  final IconData? ic;
  final JStyle style;
  final double haut;
  final bool occupe;
  final bool plein;
  const JBouton(this.t, this.onTap, {super.key, this.ic, this.style = JStyle.blanc, this.haut = 36, this.occupe = false, this.plein = false});
  @override
  Widget build(BuildContext context) {
    // 2.2-Y : style du menu. Vert = action principale (bord noir, ombre noire) ; blanc = bord noir, ombre verte ; rouge = suppression
    final off = onTap == null && !occupe;
    final rouge = style == JStyle.rouge, vert = style == JStyle.vert;
    final txt = rouge ? kRouge2 : kN;
    final rr = BorderRadius.circular(haut >= 46 ? 15 : 13);
    final b = Container(
      margin: const EdgeInsets.only(right: 3, bottom: 3),
      decoration: BoxDecoration(
        color: vert ? (off ? const Color(0x8079FF22) : kV) : Colors.white,
        borderRadius: rr,
        border: Border.all(color: off ? const Color(0x660D0F0D) : (rouge ? const Color(0xFFD9534F) : kN), width: 2),
        boxShadow: off ? null : [BoxShadow(color: rouge ? const Color(0xFFF6C9C6) : (vert ? kN : kV), offset: const Offset(3, 3))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: rr,
        child: InkWell(
          borderRadius: rr,
          onTap: occupe ? null : onTap,
          child: SizedBox(
            height: haut - 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Row(mainAxisSize: plein ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (occupe) SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: txt)) else if (ic != null) Icon(ic, size: haut >= 46 ? 19 : 16, color: off ? txt.withValues(alpha: .5) : txt),
                if (occupe || ic != null) const SizedBox(width: 7),
                Flexible(child: Text(t, style: titre(haut >= 46 ? 15.5 : 13, c: off ? txt.withValues(alpha: .5) : txt), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          ),
        ),
      ),
    );
    return plein ? SizedBox(width: double.infinity, child: b) : b;
  }
}

/// Interrupteur de la maquette : noir + rond vert quand il est activé
class JInter extends StatelessWidget {
  final bool on;
  final ValueChanged<bool>? onChanged;
  const JInter(this.on, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!on),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 42,
          height: 24,
          padding: const EdgeInsets.all(3),
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(color: on ? kN : const Color(0xFFD7DDD2), borderRadius: BorderRadius.circular(99)),
          child: Container(width: 18, height: 18, decoration: BoxDecoration(color: on ? kV : Colors.white, shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 2, offset: Offset(0, 1))])),
        ),
      );
}

/// Étapes : ✓ vertes faites, rond noir en cours, gris à venir
class JEtapes extends StatelessWidget {
  final List<String> l;
  final int en; // index en cours
  final ValueChanged<int>? onTap;
  const JEtapes(this.l, this.en, {super.key, this.onTap});
  @override
  Widget build(BuildContext context) {
    final w = <Widget>[];
    for (var i = 0; i < l.length; i++) {
      if (i > 0) w.add(Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 6), color: i <= en ? kV : kJBord)));
      final ok = i < en, on = i == en;
      w.add(InkWell(
        onTap: onTap != null && i < en ? () => onTap!(i) : null,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? kV : on ? kN : Colors.white, border: Border.all(color: ok || on ? kN : const Color(0xFFCFD6C9), width: 1.5)),
            child: ok ? const Icon(Icons.check, size: 13, color: kN) : Text('${i + 1}', style: titre(11, c: on ? kV : const Color(0xFF8A9285))),
          ),
          const SizedBox(width: 6),
          Text(l[i], style: texte(12.5, c: ok ? kVt : on ? kN : const Color(0xFF8A9285), w: FontWeight.w800)),
        ]),
      ));
    }
    return Row(children: w);
  }
}

/// Petite étiquette de statut (En cours, Programmée…)
class JStatut extends StatelessWidget {
  final String t;
  final Color fond, c;
  const JStatut(this.t, this.fond, this.c, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: texte(11, c: c, w: FontWeight.w800)),
      );
  static const vert = (kPale, kVt);
  static const or = (kJOrFond, kJOrTexte);
  static const gris = (kFond, Color(0xFF4A4F4A));
}

/// Valeur mise en avant sur fond vert (−20 %, 7 956 €)
class JValeur extends StatelessWidget {
  final String t;
  final bool gris;
  const JValeur(this.t, {super.key, this.gris = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: gris ? kFond : kV, borderRadius: BorderRadius.circular(10)),
        child: Text(t, style: titre(15)),
      );
}

/// Case chiffre (4 en ce moment, 412 € aujourd'hui)
class JKpi extends StatelessWidget {
  final String v, lib;
  final String? evol;
  final bool baisse;
  final IconData? ic;
  const JKpi(this.v, this.lib, {super.key, this.evol, this.baisse = false, this.ic});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kJBord, width: 1.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [Text(v, style: titre(24)), if (ic != null) ...[const SizedBox(width: 4), Icon(ic, size: 22, color: const Color(0xFFE0A800))]])),
          Text(lib, style: texte(12, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
          if (evol != null) ...[const SizedBox(height: 3), Text(evol!, style: texte(11, c: baisse ? kJRouge : kVt, w: FontWeight.w800))],
        ]),
      );
}

/// Ligne de cases chiffres
class JKpis extends StatelessWidget {
  final List<Widget> l;
  const JKpis(this.l, {super.key});
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < l.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: l[i])],
        ]),
      );
}

/// Libellé vert en majuscules (SUR QUOI, RÉDUCTION…)
class JLib extends StatelessWidget {
  final String t;
  final String? plus;
  const JLib(this.t, {super.key, this.plus});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 6),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: t.toUpperCase(), style: etiquette(11, c: kVt)),
          if (plus != null) TextSpan(text: ' · $plus', style: texte(11.5, c: kG, w: FontWeight.w600)),
        ])),
      );
}

/// Champ de saisie de la maquette
class JChamp extends StatelessWidget {
  final TextEditingController c;
  final String? aide;
  final int lignes;
  final TextInputType? clavier;
  final ValueChanged<String>? onChanged;
  final double taille;
  const JChamp(this.c, {super.key, this.aide, this.lignes = 1, this.clavier, this.onChanged, this.taille = 13.5});
  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        minLines: lignes,
        maxLines: lignes == 1 ? 1 : lignes + 4,
        keyboardType: clavier,
        onChanged: onChanged,
        style: texte(taille),
        decoration: InputDecoration(
          isDense: true,
          hintText: aide,
          hintStyle: texte(taille, c: kG2),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCFD6C9), width: 1.5)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)),
        ),
      );
}

/// Bandeau d'information (vert doux, ou or)
class JInfo extends StatelessWidget {
  final String t;
  final IconData ic;
  final bool or;
  const JInfo(this.t, {super.key, this.ic = Icons.check, this.or = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(color: or ? kJOrFond : kD, borderRadius: BorderRadius.circular(12), border: Border.all(color: or ? const Color(0xFFF3DFA5) : const Color(0xFFCFEEB8), width: 1.5)),
        child: Row(children: [
          Icon(ic, size: 15, color: or ? const Color(0xFF5C4400) : const Color(0xFF2B4A17)),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: texte(12.5, c: or ? const Color(0xFF5C4400) : const Color(0xFF2B4A17), w: FontWeight.w600))),
        ]),
      );
}

/// Choix en deux ou trois parts (En % / Prix fixe TTC)
class JSeg extends StatelessWidget {
  final List<String> l;
  final int sel;
  final ValueChanged<int> onTap;
  const JSeg(this.l, this.sel, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (var i = 0; i < l.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: GestureDetector(
                onTap: () => onTap(i),
                child: Container(
                  margin: const EdgeInsets.only(right: 2, bottom: 2),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: i == sel
                      ? BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kV, offset: Offset(2, 2))])
                      : BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.transparent, width: 2)),
                  child: Text(l[i], textAlign: TextAlign.center, style: texte(13, c: i == sel ? kN : kG, w: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ]),
      );
}

/// Pavé rond noir avec une icône verte
class JIcone extends StatelessWidget {
  final IconData ic;
  final bool doux;
  const JIcone(this.ic, {super.key, this.doux = false});
  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFFBDF59A), width: 1.5)),
        child: Icon(ic, size: 18, color: kN),
      );
}

/// Initiales dans un carré vert doux (GB, ?)
class JInitiales extends StatelessWidget {
  final String nom;
  const JInitiales(this.nom, {super.key});
  static String de(String n) {
    final m = n.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    if (m.isEmpty) return '?';
    return (m.length == 1 ? m[0].substring(0, m[0].length.clamp(0, 2)) : '${m[0][0]}${m[1][0]}').toUpperCase();
  }

  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(11), border: Border.all(color: kMenuBord, width: 1.5)),
        child: Text(de(nom), style: titre(13)),
      );
}

/// Chargement / erreur / vide
class JEtat extends StatelessWidget {
  final String? erreur;
  final String? vide;
  final VoidCallback? reessayer;
  const JEtat({super.key, this.erreur, this.vide, this.reessayer});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: erreur == null && vide == null
              ? const CircularProgressIndicator()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(erreur ?? vide!, textAlign: TextAlign.center, style: texte(14, c: erreur != null ? kJRouge : kG, w: FontWeight.w600)),
                  if (reessayer != null) ...[const SizedBox(height: 12), JBouton('Réessayer', reessayer, ic: Icons.refresh)],
                ]),
        ),
      );
}

/// Ligne « libellé ……… montant » (Clôture du jour)
class JLigne extends StatelessWidget {
  final IconData? ic;
  final String lib, val;
  final bool total, dernier;
  const JLigne(this.lib, this.val, {super.key, this.ic, this.total = false, this.dernier = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(border: dernier || total ? null : const Border(bottom: BorderSide(color: Color(0xFFF0F2EE), width: 1.5))),
        child: Row(children: [
          if (ic != null) ...[Icon(ic, size: 16, color: kN), const SizedBox(width: 8)],
          Expanded(child: Text(lib, style: texte(13.5, w: FontWeight.w600))),
          Text(val, style: titre(total ? 20 : 15)),
        ]),
      );
}

/// Dates en français
String jDate(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return '';
  final l = d.toLocal();
  return '${l.day}/${l.month.toString().padLeft(2, '0')}';
}

String jDateHeure(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return '';
  final l = d.toLocal();
  return '${l.day}/${l.month.toString().padLeft(2, '0')} · ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

const _moisCourts = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
String jMoisCourt(DateTime d) => _moisCourts[d.month - 1];

String jIso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Pourcentage d'évolution « +8 % / sem. dernière »
String? jEvol(num? v, num? avant, String quoi) {
  if (v == null || avant == null || avant == 0) return null;
  final p = ((v - avant) / avant * 100).round();
  return '${p >= 0 ? '+' : '−'}${p.abs()} % / $quoi';
}

/// Question oui / non
Future<bool> jConfirmer(BuildContext context, String titreQ, String texteQ, {String oui = 'Confirmer'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(titreQ, style: titre(20)),
        content: Text(texteQ, style: texte(14.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Annuler', style: texte(14, w: FontWeight.w700))),
          FilledButton(onPressed: () => Navigator.pop(c, true), style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), child: Text(oui, style: titre(14))),
        ],
      ),
    ) ??
    false;
