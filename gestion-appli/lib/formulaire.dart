// Maquette « Formulaires v4 » (validée le 01/01/2027) : plus de fenêtre pop-up.
// - chaque formulaire s'ouvre en PLEINE PAGE à la place du contenu (le menu de gauche reste visible) ;
// - barre du haut : « Module › Titre », étapes Saisie → Aperçu, brouillon, petits boutons ;
// - un seul cadre fin pour le formulaire, résumé en direct à droite ;
// - brouillon enregistré tout seul, « Garder en brouillon », reprise à la réouverture ;
// - aperçu (pleine page aussi) avant envoi / enregistrement : rien ne part avant la confirmation.
// showDialog et showModalBottomSheet de la Gestion remplacent ceux de Flutter.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart' as m;
import 'package:flutter/material.dart' hide showDialog, showModalBottomSheet;
import 'package:shared_preferences/shared_preferences.dart';
import 'menu.dart';
import 'theme.dart';

const kFondPage = Color(0xFFF7F8F5);
const kTrait = Color(0xFFE1E5DD);
const kTrait2 = Color(0xFFEDF0EA);
const kGris2 = Color(0xFF6B7368);

/// Zone de contenu de la Gestion (à droite du menu) : les pages de formulaire s'y posent
final zoneF = GlobalKey(debugLabel: 'zoneF');

Rect _zone(BuildContext c) {
  final ms = MediaQuery.sizeOf(c);
  final ro = zoneF.currentContext?.findRenderObject();
  if (ms.width >= 700 && ro is RenderBox && ro.hasSize && ro.attached) return ro.localToGlobal(Offset.zero) & ro.size;
  return Offset.zero & ms;
}

String _module() {
  final c = Nav.page.value;
  try {
    return nomOnglet[c] ?? rubrique(c).nom;
  } catch (_) {
    return 'Gestion';
  }
}

/// showDialog de la Gestion : même signature que celui de Flutter, mais en pleine page.
Future<T?> showDialog<T>({
  required BuildContext context,
  WidgetBuilder? builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  TraversalEdgeBehavior? traversalEdgeBehavior,
}) =>
    _ouvrir<T>(context, builder!, fermable: barrierDismissible, racine: useRootNavigator, reglages: routeSettings);

/// showModalBottomSheet de la Gestion : les volets avec des champs deviennent des pages, les petits choix une carte.
Future<T?> showModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  String? barrierLabel,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  Color? barrierColor,
  bool isScrollControlled = false,
  double scrollControlDisabledMaxHeightRatio = 9.0 / 16.0,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
  AnimationController? transitionAnimationController,
  Offset? anchorPoint,
  AnimationStyle? sheetAnimationStyle,
}) =>
    _ouvrir<T>(context, builder, fermable: isDismissible, racine: useRootNavigator, reglages: routeSettings, feuille: true, fond: backgroundColor);

Future<T?> _ouvrir<T>(BuildContext context, WidgetBuilder b, {bool fermable = true, bool racine = true, RouteSettings? reglages, bool feuille = false, Color? fond}) => m.showGeneralDialog<T>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      useRootNavigator: racine,
      routeSettings: reglages,
      transitionDuration: const Duration(milliseconds: 130),
      transitionBuilder: (c, a, _, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (c, _, __) => _Hote(b, fermable: fermable, feuille: feuille, fond: fond),
    );

/// Ouvre une page déjà construite (PageF) dans la zone de contenu
Future<T?> ouvrirPage<T>(BuildContext context, WidgetBuilder b) => m.showGeneralDialog<T>(
      context: context,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 110),
      transitionBuilder: (c, a, _, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (c, _, __) => DansZone(b(c)),
    );

class _Hote extends StatelessWidget {
  final WidgetBuilder b;
  final bool fermable, feuille;
  final Color? fond;
  const _Hote(this.b, {required this.fermable, required this.feuille, this.fond});
  @override
  Widget build(BuildContext context) => _habiller(b(context), fermable, feuille, fond);
}

Widget _habiller(Widget w, bool fermable, bool feuille, Color? fond) {
  if (w is AlertDialog) return FenetreF(w, fermable: fermable);
  if (w is StatefulBuilder) return StatefulBuilder(key: w.key, builder: (c, s) => _habiller(w.builder(c, s), fermable, feuille, fond));
  if (w is Dialog) return DansZone(PageF(titre: Text(_module()), corps: w.child ?? const SizedBox(), defile: true, fermer: true));
  return _Autre(w, fermable: fermable, feuille: feuille, fond: fond);
}

/// Pose une page dans la zone de contenu (le menu reste visible ; le toucher ferme la page, brouillon gardé)
class DansZone extends StatelessWidget {
  final Widget child;
  const DansZone(this.child, {super.key});
  @override
  Widget build(BuildContext context) {
    final z = _zone(context);
    return Stack(children: [
      Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => Navigator.maybePop(context))),
      Positioned.fromRect(rect: z, child: Material(color: kFondPage, child: MediaQuery.removePadding(context: context, removeTop: z.top > 0, child: child))),
    ]);
  }
}

/// Fond sombre léger derrière une petite confirmation
class _Voile extends StatelessWidget {
  final Widget child;
  final bool fermable;
  const _Voile(this.child, {required this.fermable});
  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: GestureDetector(onTap: fermable ? () => Navigator.maybePop(context) : null, child: const ColoredBox(color: Color(0x4D0D0F0D)))),
        Positioned.fill(child: child),
      ]);
}

/// Carte sobre (confirmation, petit choix) : 440 px, bord fin, rayon 10
class CarteF extends StatelessWidget {
  final Widget child;
  final double largeur;
  const CarteF(this.child, {super.key, this.largeur = 440});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: largeur, maxHeight: MediaQuery.sizeOf(context).height * .85),
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: kTrait)),
              clipBehavior: Clip.antiAlias,
              elevation: 8,
              shadowColor: const Color(0x330D0F0D),
              child: child,
            ),
          ),
        ),
      );
}

/// Autres contenus (volets, fenêtres maison) : page s'ils ont des champs, sinon carte ou tel quel
class _Autre extends StatefulWidget {
  final Widget w;
  final bool fermable, feuille;
  final Color? fond;
  const _Autre(this.w, {required this.fermable, required this.feuille, this.fond});
  @override
  State<_Autre> createState() => _AutreState();
}

class _AutreState extends State<_Autre> {
  final _k = GlobalKey();
  bool _page = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      var champ = false;
      void v(Element e) {
        if (champ) return;
        if (e.widget is TextField || e.widget is DropdownButton) {
          champ = true;
          return;
        }
        e.visitChildElements(v);
      }

      _k.currentContext?.visitChildElements(v);
      if (champ) setState(() => _page = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KeyedSubtree(key: _k, child: widget.w);
    if (_page) return DansZone(PageF(titre: Text(_module()), corps: c, defile: true, fermer: true));
    if (widget.feuille) return _Voile(CarteF(Theme(data: Theme.of(context).copyWith(canvasColor: Colors.white), child: c), largeur: 520), fermable: widget.fermable);
    return _Voile(c, fermable: widget.fermable);
  }
}

String _texteDe(Widget? w) {
  if (w == null) return '';
  if (w is Text) return w.data ?? w.textSpan?.toPlainText() ?? '';
  if (w is RichText) return w.text.toPlainText();
  if (w is Row) return w.children.map(_texteDe).where((x) => x.isNotEmpty).join(' ');
  if (w is Flexible) return _texteDe(w.child);
  if (w is Padding) return _texteDe(w.child);
  if (w is SizedBox) return _texteDe(w.child);
  return '';
}

String _labelBouton(Widget w) {
  if (w is BoutonM) return w.t;
  if (w is ButtonStyleButton) return _texteDe(w.child);
  return '';
}

// ————————————————————————— Brouillons (SharedPreferences)
class Brouillons {
  static final liste = ValueNotifier<List<Map>>([]);
  static const _cle = 'brouillons27';
  static Future<void> charger() async {
    final p = await SharedPreferences.getInstance();
    try {
      final L = (jsonDecode(p.getString(_cle) ?? '[]') as List).cast<Map>();
      final limite = DateTime.now().subtract(const Duration(days: 60));
      liste.value = L.where((b) => (DateTime.tryParse('${b['le']}') ?? DateTime.now()).isAfter(limite)).toList();
    } catch (_) {
      liste.value = [];
    }
  }

  static Map? de(String titre) {
    for (final b in liste.value) {
      if (b['titre'] == titre) return b;
    }
    return null;
  }

  static Future<void> _ecrire() async => (await SharedPreferences.getInstance()).setString(_cle, jsonEncode(liste.value));
  static Future<void> garder(String titre, List<Map> champs) async {
    final b = {'titre': titre, 'le': DateTime.now().toIso8601String(), 'page': Nav.page.value, 'champs': champs};
    liste.value = [b, ...liste.value.where((x) => x['titre'] != titre)].take(40).toList();
    await _ecrire();
  }

  static Future<void> effacer(String titre) async {
    if (de(titre) == null) return;
    liste.value = liste.value.where((x) => x['titre'] != titre).toList();
    await _ecrire();
  }

  static bool vieux(Map b) => DateTime.now().difference(DateTime.tryParse('${b['le']}') ?? DateTime.now()).inDays > 30;
}

String _heure(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String quandBrouillon(Map b) {
  final d = DateTime.tryParse('${b['le']}')?.toLocal() ?? DateTime.now();
  final n = DateTime.now();
  if (d.year == n.year && d.month == n.month && d.day == n.day) return 'aujourd’hui à ${_heure(d)}';
  if (n.difference(d).inDays < 2 && d.day == n.subtract(const Duration(days: 1)).day) return 'hier à ${_heure(d)}';
  return 'le ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} à ${_heure(d)}';
}

// ————————————————————————— Lecture des champs d'une fenêtre
class _Champ {
  final String label;
  final TextEditingController? ctl;
  final String valeur;
  _Champ(this.label, this.ctl, this.valeur);
}

List<_Champ> _lireChamps(BuildContext? ctx) {
  final out = <_Champ>[];
  if (ctx == null) return out;
  void visiter(Element e, String? lab) {
    final w = e.widget;
    var l = lab;
    if (w is ChampM) l = w.t;
    if (w is TextField) {
      final d = w.decoration;
      final nom = (d?.labelText ?? l ?? d?.hintText ?? '').trim();
      if (w.controller != null && w.obscureText == false && w.enabled != false) out.add(_Champ(nom.isEmpty ? 'Champ ${out.length + 1}' : nom, w.controller, w.controller!.text));
      return;
    }
    if (w is DropdownButton) {
      String v = '';
      for (final it in w.items ?? const <DropdownMenuItem>[]) {
        if (it.value == w.value) v = _texteDe(it.child);
      }
      if (v.isNotEmpty) out.add(_Champ((l ?? w.hint?.toString() ?? 'Choix').trim(), null, v));
      return;
    }
    e.visitChildElements((c) => visiter(c, l));
  }

  (ctx as Element).visitChildElements((c) => visiter(c, null));
  return out;
}

// ————————————————————————— Un formulaire avec son propre résumé (colonne de droite) et son aperçu
class FormAvecResume extends StatelessWidget {
  final Widget form, resume;
  final String? aide, titreResume, note;
  final List<(String, String)> Function()? apercu;
  const FormAvecResume({super.key, required this.form, required this.resume, this.aide, this.titreResume, this.apercu, this.note});
  @override
  Widget build(BuildContext context) => form;
}

// ————————————————————————— La page (maquette v4)
/// Page de formulaire : barre du haut (fil, titre, étapes, brouillon, boutons), cadre fin, résumé à droite.
class PageF extends StatelessWidget {
  final Widget titre;
  final String? fil, aide, etape2;
  final int etape; // 0 : pas d'étapes ; 1 : saisie ; 2 : aperçu
  final Widget? statut, resume, bandeau;
  final List<Widget> boutons;
  final Widget corps;
  final bool defile; // le contenu défile déjà tout seul (ou doit remplir la hauteur)
  final bool fermer; // ajoute « Fermer » si aucun bouton
  final bool cadre;
  const PageF({super.key, required this.titre, required this.corps, this.fil, this.aide, this.etape = 0, this.etape2, this.statut, this.resume, this.bandeau, this.boutons = const [], this.defile = false, this.fermer = false, this.cadre = true});

  @override
  Widget build(BuildContext context) {
    final W = MediaQuery.sizeOf(context).width;
    final large = W >= 700, deux = resume != null && W >= 1100;
    final bts = [
      ...boutons,
      if (boutons.isEmpty && fermer) BoutonM('Fermer', () => Navigator.maybePop(context), leger: true),
    ];
    Widget enCadre(Widget c, {bool plein = false}) => !cadre
        ? c
        : Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kTrait)),
            clipBehavior: Clip.antiAlias,
            padding: EdgeInsets.symmetric(horizontal: large ? 22 : 14, vertical: large ? 18 : 14),
            child: c,
          );
    final gauche = defile
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (bandeau != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: bandeau),
            Expanded(child: enCadre(corps, plein: true)),
          ])
        : SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (bandeau != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: bandeau),
              enCadre(DefaultTextStyle.merge(style: texte(13.5), child: corps)),
              if (resume != null && !deux) ...[const SizedBox(height: 16), resume!],
            ]),
          );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _BarreF(tt: titre, fil: fil ?? _module(), etape: etape, etape2: etape2, statut: statut, boutons: large ? bts : const [], large: large),
      Expanded(
        child: Padding(
          padding: EdgeInsets.fromLTRB(large ? 28 : 12, large ? 22 : 12, large ? 28 : 12, large ? 22 : 12),
          child: deux
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: gauche),
                  const SizedBox(width: 24),
                  SizedBox(width: 360, child: SingleChildScrollView(child: resume!)),
                ])
              : gauche,
        ),
      ),
      if (!large && bts.isNotEmpty)
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kTrait))),
          child: SafeArea(top: false, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (statut != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: statut),
            Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: bts),
          ])),
        ),
    ]);
  }
}

class _BarreF extends StatelessWidget {
  final Widget tt;
  final String fil;
  final int etape;
  final String? etape2;
  final Widget? statut;
  final List<Widget> boutons;
  final bool large;
  const _BarreF({required this.tt, required this.fil, required this.etape, this.etape2, this.statut, required this.boutons, required this.large});
  @override
  Widget build(BuildContext context) => Container(
        height: large ? 56 : 52,
        padding: EdgeInsets.symmetric(horizontal: large ? 28 : 12),
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kTrait))),
        child: Row(children: [
          if (!large) ...[
            InkWell(onTap: () => Navigator.maybePop(context), borderRadius: BorderRadius.circular(8), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.arrow_back_rounded, size: 20, color: kN))),
            const SizedBox(width: 6),
          ],
          if (large && fil.isNotEmpty) ...[
            InkWell(onTap: () => Navigator.maybePop(context), child: Text('$fil ›', style: texte(13, c: kGris2))),
            const SizedBox(width: 10),
          ],
          const TraitVert(h: 17),
          const SizedBox(width: 9),
          Flexible(child: DefaultTextStyle.merge(style: titre(large ? 19 : 17, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis, child: tt)),
          if (etape > 0 && large) ...[const SizedBox(width: 22), _Etapes(etape, etape2 ?? 'Aperçu')],
          const Spacer(),
          if (statut != null && large) ...[Flexible(child: statut!), const SizedBox(width: 14)],
          for (final (i, b) in boutons.indexed) ...[if (i > 0) const SizedBox(width: 10), b],
        ]),
      );
}

class _Etapes extends StatelessWidget {
  final int n;
  final String deux;
  const _Etapes(this.n, this.deux);
  Widget _e(String nb, String t, bool on, bool fait) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: on ? kN : Colors.white, border: Border.all(color: on ? kN : const Color(0xFFC9CFC5))),
          child: fait ? const Icon(Icons.check_rounded, size: 11, color: kGris2) : Text(nb, style: texte(10.5, c: on ? kV : kGris2, w: FontWeight.w600)),
        ),
        const SizedBox(width: 6),
        Text(t, style: texte(12.5, c: on ? kN : const Color(0xFF8A9187), w: on ? FontWeight.w600 : FontWeight.w400)),
      ]);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        _e('1', 'Saisie', n == 1, n == 2),
        Container(width: 22, height: 1, margin: const EdgeInsets.symmetric(horizontal: 8), color: const Color(0xFFC9CFC5)),
        _e('2', deux, n == 2, false),
      ]);
}

/// Cadre de résumé (colonne de droite) : titre avec le trait vert, lignes fines
class CadreResume extends StatelessWidget {
  final String titre;
  final List<Widget> enfants;
  const CadreResume(this.titre, this.enfants, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kTrait)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kTrait2))),
            child: Row(children: [const TraitVert(h: 14), const SizedBox(width: 8), Flexible(child: Text(titre, style: titre14))]),
          ),
          ...enfants,
        ]),
      );
}

final titre14 = titre(14, w: FontWeight.w600);

/// Ligne « libellé … valeur » du résumé
class LigneR extends StatelessWidget {
  final String l, v;
  final bool fort;
  const LigneR(this.l, this.v, {super.key, this.fort = true});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: texte(13, c: kGris2)),
          const SizedBox(width: 14),
          Expanded(child: Text(v, textAlign: TextAlign.right, style: texte(13, w: fort ? FontWeight.w600 : FontWeight.w400))),
        ]),
      );
}

/// Petite note verte sous le résumé
class NoteVerte extends StatelessWidget {
  final String t;
  const NoteVerte(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: const Color(0xFFF3FBEC), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFDDF3C9))),
        child: Text(t, style: texte(12, c: const Color(0xFF4A7A22)).copyWith(height: 1.45)),
      );
}

/// Titre de section en petites capitales (CLIENT, DATE ET HEURE…)
class TitreSection extends StatelessWidget {
  final String t;
  const TitreSection(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(t.toUpperCase(), style: titre(11.5, c: const Color(0xFF3B423A), w: FontWeight.w600).copyWith(letterSpacing: .3)));
}

/// Séparateur fin entre deux sections d'un cadre
class TraitF extends StatelessWidget {
  final double v;
  const TraitF({super.key, this.v = 18});
  @override
  Widget build(BuildContext context) => Container(height: 1, color: kTrait2, margin: EdgeInsets.symmetric(vertical: v));
}

// ————————————————————————— Les fenêtres AlertDialog de la Gestion, redessinées
class FenetreF extends StatefulWidget {
  final AlertDialog a;
  final bool fermable;
  const FenetreF(this.a, {super.key, this.fermable = true});
  @override
  State<FenetreF> createState() => _FenetreFState();
}

class _FenetreFState extends State<FenetreF> {
  final _corps = GlobalKey();
  Timer? _t;
  List<Map>? _depart;
  List<_Champ> _champs = [];
  DateTime? _garde;
  Map? _ancien; // brouillon trouvé à l'ouverture
  bool _repris = false;
  bool _fini = false; // validée ou annulée : le brouillon ne se réécrit plus

  String get nomF => _texteDe(widget.a.title).trim();
  bool get simple {
    final c = widget.a.content;
    return c == null || c is Text || (c is Padding && c.child is Text);
  }

  FormAvecResume? get _far => widget.a.content is FormAvecResume ? widget.a.content as FormAvecResume : null;
  bool get formulaire => _far != null || _champs.any((c) => c.ctl != null);

  @override
  void initState() {
    super.initState();
    if (simple) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _lire();
      _depart = _snap();
      final b = nomF.isEmpty ? null : Brouillons.de(nomF);
      setState(() {
        if (b != null && formulaire) _ancien = b;
      });
      _t = Timer.periodic(const Duration(seconds: 2), (_) => _tic());
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    if (!_fini && formulaire) _sauver(); // fermée par retour ou en touchant le menu : on garde
    super.dispose();
  }

  void _lire() => _champs = _lireChamps(_corps.currentContext);
  List<Map> _snap() => [for (final c in _champs) {'l': c.label, 'v': c.ctl?.text ?? c.valeur}];
  bool get _change {
    final s = _snap();
    if (_depart == null || s.length != _depart!.length) return s.any((x) => '${x['v']}'.trim().isNotEmpty);
    for (var i = 0; i < s.length; i++) {
      if (s[i]['v'] != _depart![i]['v']) return true;
    }
    return false;
  }

  void _tic() {
    if (!mounted || _fini) return;
    _lire();
    if (_change) _sauver();
    setState(() {});
  }

  void _sauver() {
    if (nomF.isEmpty || !_change) return;
    Brouillons.garder(nomF, [for (final c in _champs) if (c.ctl != null) {'l': c.label, 'v': c.ctl!.text}]);
    _garde = DateTime.now();
  }

  void _reprendre() {
    final L = ((_ancien?['champs'] as List?) ?? []).cast<Map>();
    final ctl = _champs.where((c) => c.ctl != null).toList();
    for (var i = 0; i < ctl.length; i++) {
      Map? v;
      for (final x in L) {
        if (x['l'] == ctl[i].label) { v = x; break; }
      }
      v ??= i < L.length ? L[i] : null;
      if (v != null && '${v['v']}'.isNotEmpty) ctl[i].ctl!.text = '${v['v']}';
    }
    setState(() { _repris = true; _ancien = null; });
  }

  Future<void> _effacerAncien() async {
    await Brouillons.effacer(nomF);
    setState(() => _ancien = null);
  }

  // Aperçu (pleine page) : true = on y va, false = retour, null = garder en brouillon
  Future<bool?> _apercu(String bouton) async {
    _lire();
    final lignes = _far?.apercu != null ? [for (final x in _far!.apercu!()) if (x.$2.trim().isNotEmpty) _Champ(x.$1, null, x.$2)] : _champs.where((c) => (c.ctl?.text ?? c.valeur).trim().isNotEmpty).toList();
    final envoi = RegExp(r'envoy|envoi|publier|prévenir', caseSensitive: false).hasMatch(bouton);
    return m.showGeneralDialog<bool?>(
      context: context,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 110),
      transitionBuilder: (c, a, _, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (d, _, __) => DansZone(PageF(
        titre: Text(nomF),
        etape: 2,
        etape2: envoi ? 'Aperçu et envoi' : 'Aperçu',
        boutons: [
          BoutonM('‹ Modifier', () => Navigator.pop(d, false), leger: true),
          BoutonM('Garder en brouillon', () => Navigator.pop(d, null)),
          BoutonM(envoi ? 'Envoyer maintenant' : 'Enregistrer', () => Navigator.pop(d, true), vert: true),
        ],
        corps: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TitreSection(envoi ? 'Vérifie : c’est exactement ce qui va partir' : 'Vérifie avant d’enregistrer'),
          if (lignes.isEmpty) Text('Aucun champ rempli.', style: texte(13.5, c: kGris2)),
          for (final (i, c) in lignes.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: kTrait2))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 220, child: Text(c.label, style: texte(13, c: kGris2))),
                Expanded(child: Text((c.ctl?.text ?? c.valeur).trim(), style: texte(13.5, w: FontWeight.w600))),
              ]),
            ),
        ]),
      )),
    );
  }

  static final _annule = RegExp(r'^(annuler|fermer|non|retour|plus tard|pas maintenant)', caseSensitive: false);
  static final _sansApercu = RegExp(r'supprim|retir|vider|effacer|^oui|^ok$|^compris|scanner|photo|choisir|importer|télécharg|imprimer|ouvrir|voir|copier|^\+|ajouter une|tester|essai|aperçu', caseSensitive: false);

  Widget _bouton(Widget w, bool principal, {required bool page}) {
    final lab = _labelBouton(w);
    VoidCallback? orig;
    if (w is BoutonM) orig = w.onTap;
    if (w is ButtonStyleButton) orig = w.onPressed;
    final annule = _annule.hasMatch(lab);
    if (orig == null) return w is BoutonM ? BoutonM(page && principal && formulaire && !annule && !_sansApercu.hasMatch(lab) && !w.rouge ? 'Aperçu ›' : w.t, null, vert: w.vert || principal, rouge: w.rouge, leger: annule) : w;
    final o = orig;
    final avecApercu = page && principal && !annule && formulaire && !_sansApercu.hasMatch(lab) && !(w is BoutonM && w.rouge);
    void tap() async {
      if (annule) {
        _fini = true;
        await Brouillons.effacer(nomF);
        o();
        return;
      }
      if (avecApercu) {
        final r = await _apercu(lab);
        if (!mounted) return;
        if (r == null) { _sauver(); _fini = true; Navigator.pop(context); return; }
        if (r != true) return;
      }
      if (principal) { _fini = true; await Brouillons.effacer(nomF); }
      o();
    }

    final rouge = w is BoutonM && w.rouge;
    final l2 = avecApercu && lab.isNotEmpty ? 'Aperçu ›' : lab;
    if (w is BoutonM) return BoutonM(l2, tap, ic: avecApercu ? null : w.ic, vert: !rouge && !annule && (w.vert || principal), rouge: rouge, leger: annule, occupe: w.occupe);
    if (lab.isNotEmpty) return BoutonM(l2, tap, vert: principal && !annule, leger: annule);
    if (w is FilledButton) return FilledButton(onPressed: tap, style: w.style, child: w.child);
    if (w is OutlinedButton) return OutlinedButton(onPressed: tap, style: w.style, child: w.child!);
    if (w is TextButton) return TextButton(onPressed: tap, style: w.style, child: w.child!);
    if (w is ElevatedButton) return ElevatedButton(onPressed: tap, style: w.style, child: w.child);
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    final actions = a.actions ?? const <Widget>[];
    final idxPrincipal = actions.lastIndexWhere((w) => _labelBouton(w).isNotEmpty && !_annule.hasMatch(_labelBouton(w)));
    final contenu = a.content ?? const SizedBox.shrink();

    // Petite confirmation (texte seul) : carte sobre au milieu
    if (simple) {
      final bts = [for (final (i, w) in actions.indexed) _bouton(w, i == idxPrincipal, page: false)];
      return _Voile(
        CarteF(Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (a.title != null) DefaultTextStyle.merge(style: titre(16, w: FontWeight.w600), child: a.title!),
            if (a.title != null && a.content != null) const SizedBox(height: 8),
            if (a.content != null) DefaultTextStyle.merge(style: texte(13.5, c: const Color(0xFF3B423A)).copyWith(height: 1.45), child: a.content!),
            const SizedBox(height: 18),
            Wrap(alignment: WrapAlignment.end, spacing: 10, runSpacing: 10, children: bts.isEmpty ? [BoutonM('OK', () => Navigator.maybePop(context), vert: true)] : bts),
          ]),
        )),
        fermable: widget.fermable,
      );
    }

    final bts = [for (final (i, w) in actions.indexed) _bouton(w, i == idxPrincipal, page: true)];
    // Ordre de la maquette : Annuler (discret) · autres actions · Garder en brouillon · action principale (verte)
    bool estAnnule(Widget w) => _annule.hasMatch(_labelBouton(w));
    final annules = [for (final (i, w) in actions.indexed) if (estAnnule(w)) bts[i]];
    final autres = [for (final (i, w) in actions.indexed) if (!estAnnule(w) && i != idxPrincipal) bts[i]];
    final ordre = <Widget>[
      if (annules.isEmpty) BoutonM(formulaire ? 'Annuler' : 'Fermer', () { if (formulaire) { _fini = true; Brouillons.effacer(nomF); } Navigator.maybePop(context); }, leger: true),
      ...annules,
      ...autres,
      if (formulaire) BoutonM('Garder en brouillon', () { _sauver(); _fini = true; Navigator.pop(context); }),
      if (idxPrincipal >= 0) bts[idxPrincipal],
    ];
    final corps = KeyedSubtree(key: _corps, child: _far?.form ?? contenu);
    bool defileW(Widget? w) => w is ScrollView || w is SingleChildScrollView || (w is SizedBox && defileW(w.child)) || (w is ConstrainedBox && defileW(w.child)) || (w is Padding && defileW(w.child));
    final dejaDefile = _far == null && defileW(contenu);
    final W = MediaQuery.sizeOf(context).width;
    Widget? resume;
    if (formulaire && W >= 700) {
      resume = _far != null
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              CadreResume(_far!.titreResume ?? 'Résumé', [Padding(padding: const EdgeInsets.only(bottom: 10), child: _far!.resume)]),
              const SizedBox(height: 14),
              NoteVerte(_far!.note ?? 'Rien n’est envoyé ni enregistré avant l’aperçu et ta confirmation.'),
            ])
          : _Resume(_champs);
    }
    return DansZone(PageF(
      titre: a.title ?? Text(_module()),
      aide: _far?.aide,
      etape: formulaire ? 1 : 0,
      etape2: bts.isNotEmpty && RegExp(r'envoy|envoi', caseSensitive: false).hasMatch(_labelBouton(actions[idxPrincipal < 0 ? 0 : idxPrincipal])) ? 'Aperçu et envoi' : 'Aperçu',
      statut: formulaire ? _Statut(_garde) : null,
      boutons: ordre,
      defile: dejaDefile,
      bandeau: _ancien != null ? _Reprise(_ancien!, _reprendre, _effacerAncien) : (_repris ? Text('✓ Brouillon repris : vérifie puis continue.', style: texte(13, c: kVf, w: FontWeight.w600)) : null),
      resume: resume,
      corps: corps,
    ));
  }
}

class _Statut extends StatelessWidget {
  final DateTime? garde;
  const _Statut(this.garde);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: garde == null ? Colors.white : kV, shape: BoxShape.circle, border: Border.all(color: garde == null ? const Color(0xFF9AA197) : const Color(0xFF4DBF0F)))),
        const SizedBox(width: 6),
        Flexible(child: Text(garde == null ? 'Brouillon enregistré tout seul' : 'Brouillon enregistré à ${_heure(garde!)}', style: texte(12, c: kGris2), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]);
}

class _Reprise extends StatelessWidget {
  final Map b;
  final VoidCallback reprendre, effacer;
  const _Reprise(this.b, this.reprendre, this.effacer);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
        decoration: BoxDecoration(color: const Color(0xFFF3FBEC), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFFDDF3C9))),
        child: Row(children: [
          const Icon(Icons.edit_note_rounded, size: 18, color: Color(0xFF4A7A22)),
          const SizedBox(width: 8),
          Expanded(child: Text('Brouillon ${quandBrouillon(b)}${Brouillons.vieux(b) ? ' (plus de 30 jours)' : ''}', style: texte(13, c: const Color(0xFF2F5F10), w: FontWeight.w600))),
          BoutonM('Effacer', effacer, leger: true),
          const SizedBox(width: 8),
          BoutonM('Reprendre', reprendre, vert: true),
        ]),
      );
}

class _Resume extends StatelessWidget {
  final List<_Champ> champs;
  const _Resume(this.champs);
  @override
  Widget build(BuildContext context) {
    final L = champs.where((c) => (c.ctl?.text ?? c.valeur).trim().isNotEmpty).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      CadreResume('Résumé', [
        if (L.isEmpty) Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 14), child: Text('Se remplit en direct pendant que tu écris.', style: texte(13, c: kGris2))),
        for (final c in L) LigneR(c.label, (c.ctl?.text ?? c.valeur).trim()),
        if (L.isNotEmpty) const SizedBox(height: 8),
      ]),
      const SizedBox(height: 14),
      const NoteVerte('Rien n’est envoyé ni enregistré avant l’aperçu et ta confirmation.'),
    ]);
  }
}

/// Accueil : la carte « Brouillons en cours »
class CarteBrouillons extends StatelessWidget {
  const CarteBrouillons({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<Map>>(
        valueListenable: Brouillons.liste,
        builder: (_, L, __) {
          if (L.isEmpty) return const SizedBox.shrink();
          String nomPage(String? c) {
            for (final r in rubriques) {
              if (r.cle == c) return r.nom;
            }
            return 'Gestion';
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kBord)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const TraitVert(h: 18),
                const SizedBox(width: 10),
                Text('Brouillons en cours', style: titre(17)),
                const SizedBox(width: 8),
                Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(20), border: Border.all(color: kN, width: 2)), child: Text('${L.length}', style: titre(14))),
              ]),
              const SizedBox(height: 14),
              LayoutBuilder(builder: (_, k) {
                final n = (k.maxWidth / 380).floor().clamp(1, 3);
                final w = (k.maxWidth - 16 * (n - 1)) / n - 1;
                return Wrap(spacing: 16, runSpacing: 14, children: [
                  for (final b in L.take(9))
                    SizedBox(
                      width: w,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kN, width: 2)),
                        child: Row(children: [
                          Container(width: 48, height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.edit_note_rounded, color: kV)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${b['titre']}', style: titre(15.5), maxLines: 2, overflow: TextOverflow.ellipsis),
                              Text('${nomPage(b['page'] as String?)} · ${quandBrouillon(b)}${Brouillons.vieux(b) ? ' · à supprimer ?' : ''}', style: texte(13, c: kG), maxLines: 2),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            BoutonM('Reprendre', () {
                              Nav.aller('${b['page'] ?? 'accueil'}');
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('Rouvre « ${b['titre']} » : le brouillon te sera proposé en haut de la fenêtre.')));
                            }, haut: 42),
                            if (Brouillons.vieux(b)) TextButton(onPressed: () => Brouillons.effacer('${b['titre']}'), child: const Text('Supprimer')),
                          ]),
                        ]),
                      ),
                    ),
                ]);
              }),
            ]),
          );
        },
      );
}
