// Maquette « Formulaires 2027 » v3 (validée le 01/01/2027) : toutes les fenêtres de la Gestion passent par ici.
// - fenêtre très large sur deux colonnes (formulaire à gauche, résumé en direct à droite), barre du bas fixe ;
// - brouillon enregistré tout seul (même si l'appli se ferme), « Garder en brouillon », reprise à la réouverture ;
// - aperçu avant envoi / enregistrement : rien ne part ni ne s'enregistre avant la confirmation.
// Le showDialog de la Gestion remplace celui de Flutter : chaque AlertDialog est redessiné avec ce modèle.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart' as m;
import 'package:flutter/material.dart' hide showDialog;
import 'package:shared_preferences/shared_preferences.dart';
import 'menu.dart';
import 'theme.dart';

const kFondResume = Color(0xFFF6FBF1);

/// showDialog de la Gestion : même signature que celui de Flutter.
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
    m.showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor ?? const Color(0x6B0D0F0D),
      barrierLabel: barrierLabel,
      useSafeArea: useSafeArea,
      useRootNavigator: useRootNavigator,
      routeSettings: routeSettings,
      anchorPoint: anchorPoint,
      traversalEdgeBehavior: traversalEdgeBehavior,
      builder: (c) => _habiller(builder!(c)),
    );

Widget _habiller(Widget w) {
  if (w is AlertDialog) return FenetreF(w);
  if (w is StatefulBuilder) return StatefulBuilder(key: w.key, builder: (c, s) => _habiller(w.builder(c, s)));
  return w;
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
  final String? aide, titreResume;
  final List<(String, String)> Function()? apercu;
  const FormAvecResume({super.key, required this.form, required this.resume, this.aide, this.titreResume, this.apercu});
  @override
  Widget build(BuildContext context) => form;
}

// ————————————————————————— La fenêtre
class FenetreF extends StatefulWidget {
  final AlertDialog a;
  const FenetreF(this.a, {super.key});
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
      if (b != null && formulaire) setState(() => _ancien = b);
      _t = Timer.periodic(const Duration(seconds: 2), (_) => _tic());
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    if (!_fini && formulaire) _sauver(); // fermée par ✕, retour ou en touchant à côté : on garde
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

  // Aperçu avant envoi / enregistrement : true = on y va, false = retour, null = garder en brouillon
  Future<bool?> _apercu(String bouton) async {
    _lire();
    final lignes = _far?.apercu != null ? [for (final x in _far!.apercu!()) if (x.$2.trim().isNotEmpty) _Champ(x.$1, null, x.$2)] : _champs.where((c) => (c.ctl?.text ?? c.valeur).trim().isNotEmpty).toList();
    final envoi = RegExp(r'envoy|envoi|publier|prévenir', caseSensitive: false).hasMatch(bouton);
    final large = MediaQuery.sizeOf(context).width >= 700;
    return m.showDialog<bool?>(
      context: context,
      barrierColor: const Color(0x6B0D0F0D),
      builder: (d) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: EdgeInsets.all(large ? 24 : 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Tete(envoi ? 'Aperçu avant envoi' : 'Aperçu avant enregistrement', envoi ? 'Vérifie : c’est exactement ce qui va partir.' : 'Vérifie avant d’enregistrer : « $nomF ».', () => Navigator.pop(d, false), large: large),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(large ? 40 : 20, 26, large ? 40 : 20, 26),
                child: Container(
                  decoration: BoxDecoration(color: kFondResume, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFC7F5A6), width: 1.5)),
                  padding: const EdgeInsets.all(22),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(nomF, style: titre20),
                    const SizedBox(height: 12),
                    if (lignes.isEmpty) Text('Aucun champ rempli.', style: texte(15, c: kG)),
                    for (final c in lignes)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: large
                            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                SizedBox(width: 230, child: Text(c.label, style: texte(15, c: kG))),
                                Expanded(child: Text((c.ctl?.text ?? c.valeur).trim(), style: texte(16, w: FontWeight.w600))),
                              ])
                            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(c.label, style: texte(13, c: kG)),
                                Text((c.ctl?.text ?? c.valeur).trim(), style: texte(16, w: FontWeight.w600)),
                              ]),
                      ),
                  ]),
                ),
              ),
            ),
            _Pied(
              large: large,
              gauche: BoutonM('‹ Modifier', () => Navigator.pop(d, false), haut: 56),
              boutons: [
                BoutonM('Garder en brouillon', () => Navigator.pop(d, null), haut: 56),
                BoutonM(envoi ? 'Envoyer maintenant' : 'Enregistrer', () => Navigator.pop(d, true), vert: true, haut: 56, ic: envoi ? Icons.send_rounded : Icons.check_rounded),
              ],
            ),
          ]),
        ),
      ),
    );
  }

  static final _annule = RegExp(r'^(annuler|fermer|non|retour|plus tard|pas maintenant)', caseSensitive: false);
  static final _sansApercu = RegExp(r'supprim|retir|vider|effacer|^oui|^ok$|^compris|scanner|photo|choisir|importer|télécharg|imprimer|ouvrir|voir|copier|^\+|ajouter une|tester|essai|aperçu', caseSensitive: false);

  Widget _bouton(Widget w, bool principal) {
    final lab = _labelBouton(w);
    VoidCallback? orig;
    if (w is BoutonM) orig = w.onTap;
    if (w is ButtonStyleButton) orig = w.onPressed;
    if (orig == null) return w;
    final o = orig;
    final annule = _annule.hasMatch(lab);
    final avecApercu = principal && !annule && formulaire && !_sansApercu.hasMatch(lab) && !(w is BoutonM && w.rouge);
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

    if (w is BoutonM) {
      final l2 = avecApercu && lab.isNotEmpty ? (RegExp(r'envoy|envoi', caseSensitive: false).hasMatch(lab) ? 'Aperçu avant envoi ›' : 'Aperçu avant enregistrement ›') : lab;
      return BoutonM(l2, tap, ic: avecApercu ? null : w.ic, vert: !w.rouge && (w.vert || principal && !annule), rouge: w.rouge, haut: w.haut < 52 ? 56 : w.haut, plein: w.plein, occupe: w.occupe, taille: w.taille ?? 16);
    }
    if (w is FilledButton) return FilledButton(onPressed: tap, style: w.style, child: w.child);
    if (w is OutlinedButton) return OutlinedButton(onPressed: tap, style: w.style, child: w.child!);
    if (w is TextButton) return TextButton(onPressed: tap, style: w.style, child: w.child!);
    if (w is ElevatedButton) return ElevatedButton(onPressed: tap, style: w.style, child: w.child);
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    final ms = MediaQuery.sizeOf(context);
    final large = ms.width >= 700;
    final deuxCol = ms.width >= 1100 && formulaire;
    final W = simple ? (ms.width - 24).clamp(280.0, 600.0) : (ms.width - (large ? 48 : 24)).clamp(280.0, 1560.0);
    final actions = a.actions ?? const <Widget>[];
    final idxPrincipal = actions.lastIndexWhere((w) => _labelBouton(w).isNotEmpty && !_annule.hasMatch(_labelBouton(w)));
    final boutons = [for (final (i, w) in actions.indexed) _bouton(w, i == idxPrincipal)];
    final contenu = a.content ?? const SizedBox.shrink();
    final corps = KeyedSubtree(
      key: _corps,
      child: DefaultTextStyle.merge(style: texte(16), child: _far?.form ?? contenu),
    );
    // Une fenêtre qui défile déjà toute seule (liste, SingleChildScrollView) garde son défilement
    bool defile(Widget? w) => w is ScrollView || w is SingleChildScrollView || (w is SizedBox && defile(w.child)) || (w is ConstrainedBox && defile(w.child)) || (w is Padding && defile(w.child));
    final dejaDefile = _far == null && defile(contenu);
    final bas = ms.height < 900; // Chromebook, portable : fenêtre compacte en hauteur
    final pad = EdgeInsets.fromLTRB(large ? 40 : 20, bas ? 20 : 28, large ? 40 : 20, bas ? 20 : 28);
    final gauche = dejaDefile
        ? Padding(padding: pad, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (_ancien != null) _Reprise(_ancien!, _reprendre, _effacerAncien),
            Flexible(child: corps),
          ]))
        : SingleChildScrollView(
      padding: pad,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (_ancien != null) _Reprise(_ancien!, _reprendre, _effacerAncien),
        if (_repris) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text('✓ Brouillon repris : vérifie puis continue.', style: texte(14.5, c: kVf, w: FontWeight.w700))),
        corps,
        if (_far != null && !deuxCol) ...[const SizedBox(height: 24), _far!.resume],
      ]),
    );
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: EdgeInsets.symmetric(horizontal: large ? 24 : 12, vertical: bas ? 10 : (large ? 24 : 12)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: W,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: simple || !formulaire ? 0 : (ms.height - 24).clamp(0, 640).toDouble()),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (a.title != null) _Tete.widget(a.title!, () { Navigator.maybePop(context); }, large: large, simple: simple, aide: _far?.aide),
            Flexible(
              child: deuxCol
                  ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: gauche),
                      Container(
                        width: 400,
                        decoration: const BoxDecoration(color: kFondResume, border: Border(left: BorderSide(color: Color(0xFFE3E8DF), width: 1.5))),
                        child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(32, bas ? 20 : 30, 32, bas ? 20 : 30), child: _far != null ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Row(children: [const TraitVert(h: 18), const SizedBox(width: 10), Text(_far!.titreResume ?? 'Résumé', style: titre(17))]), const SizedBox(height: 14), _far!.resume]) : _Resume(_champs)),
                      ),
                    ])
                  : gauche,
            ),
            if (boutons.isNotEmpty || formulaire)
              _Pied(
                large: large,
                info: formulaire ? _Statut(_garde) : null,
                boutons: [
                  if (formulaire) BoutonM('Garder en brouillon', () { _sauver(); _fini = true; Navigator.pop(context); }, haut: 56, taille: 16),
                  ...boutons,
                ],
              ),
          ]),
        ),
      ),
    );
  }
}

final titre20 = titre(20);

class _Tete extends StatelessWidget {
  final Widget t;
  final String? aide;
  final VoidCallback fermer;
  final bool large, simple;
  _Tete(String s, this.aide, this.fermer, {required this.large}) : t = Text(s), simple = false;
  const _Tete.widget(this.t, this.fermer, {required this.large, this.simple = false, this.aide});
  @override
  Widget build(BuildContext context) {
    final bas = MediaQuery.sizeOf(context).height < 900;
    return Container(
        padding: EdgeInsets.fromLTRB(large ? 40 : 20, large && !bas ? 28 : 16, large ? 30 : 16, large && !bas ? 22 : 14),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE3E8DF), width: 1.5))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                if (t is Text) ...[const TraitVert(h: 26), const SizedBox(width: 12)],
                Flexible(child: DefaultTextStyle.merge(style: titre(large && !simple ? 26 : 21), child: t)),
              ]),
              if (aide != null) Padding(padding: EdgeInsets.only(left: t is Text ? 23 : 0, top: 6), child: Text(aide!, style: texte(15, c: kG))),
            ]),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: 'Fermer',
            child: InkWell(
              onTap: fermer,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 2), boxShadow: const [BoxShadow(color: kN, offset: Offset(3, 3))]),
                child: const Icon(Icons.close_rounded, size: 22, color: kN),
              ),
            ),
          ),
        ]),
      );
  }
}

class _Pied extends StatelessWidget {
  final bool large;
  final Widget? info, gauche;
  final List<Widget> boutons;
  const _Pied({required this.large, required this.boutons, this.info, this.gauche});
  @override
  Widget build(BuildContext context) {
    final v = MediaQuery.sizeOf(context).height < 900 ? 12.0 : 18.0;
    return Container(
        padding: EdgeInsets.fromLTRB(large ? 40 : 16, v, large ? 40 : 16, v),
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE3E8DF), width: 1.5))),
        child: large
            ? Row(children: [
                if (gauche != null) gauche!,
                if (info != null) Expanded(flex: 2, child: info!) else const Spacer(flex: 2),
                const SizedBox(width: 14),
                Expanded(flex: 3, child: Wrap(alignment: WrapAlignment.end, spacing: 14, runSpacing: 12, children: boutons)),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (info != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: info!),
                Wrap(alignment: WrapAlignment.end, spacing: 10, runSpacing: 10, children: [if (gauche != null) gauche!, ...boutons]),
              ]),
      );
  }
}

class _Statut extends StatelessWidget {
  final DateTime? garde;
  const _Statut(this.garde);
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 11, height: 11, decoration: BoxDecoration(color: garde == null ? Colors.white : kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 2))),
        const SizedBox(width: 10),
        Flexible(
          child: Text(garde == null ? 'Brouillon enregistré tout seul dès que tu écris' : 'Brouillon enregistré à ${_heure(garde!)} · tu peux fermer et reprendre plus tard',
              style: texte(14.5, c: kG), maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      ]);
}

class _Reprise extends StatelessWidget {
  final Map b;
  final VoidCallback reprendre, effacer;
  const _Reprise(this.b, this.reprendre, this.effacer);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
        decoration: BoxDecoration(color: const Color(0xFFF1FFE6), borderRadius: BorderRadius.circular(18), border: Border.all(color: kN, width: 2)),
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 10, children: [
          Text('Brouillon ${quandBrouillon(b)}', style: titre(16)),
          if (Brouillons.vieux(b)) Text('(plus de 30 jours)', style: texte(14, c: kG)),
          BoutonM('Reprendre', reprendre, vert: true, haut: 46),
          BoutonM('Effacer le brouillon', effacer, haut: 46),
        ]),
      );
}

class _Resume extends StatelessWidget {
  final List<_Champ> champs;
  const _Resume(this.champs);
  @override
  Widget build(BuildContext context) {
    final L = champs.where((c) => (c.ctl?.text ?? c.valeur).trim().isNotEmpty).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [const TraitVert(h: 18), const SizedBox(width: 10), Text('Résumé', style: titre(17))]),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kN, width: 2)),
        child: L.isEmpty
            ? Text('Se remplit en direct pendant que tu écris.', style: texte(15, c: kG))
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final c in L)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.label, style: texte(13, c: kG)),
                      const SizedBox(height: 2),
                      Text((c.ctl?.text ?? c.valeur).trim(), style: texte(15.5, w: FontWeight.w700), maxLines: 4, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
              ]),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xFFF1FFE6), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFC7F5A6), width: 1.5)),
        child: Text('Rien n’est envoyé ni enregistré avant l’aperçu et ta confirmation.', style: texte(14, c: const Color(0xFF2F5F10))),
      ),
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
