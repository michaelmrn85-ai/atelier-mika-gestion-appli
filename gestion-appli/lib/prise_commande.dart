import 'dart:async';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'api.dart';
import 'theme.dart';

/// Maquette AD (validée le 21/12/2026) : Prise de commande avec les 3 onglets de la Gestion web.
/// « Atelier » et « Chez le client » : la page de la Gestion web elle-même (mêmes étapes, mêmes données, aucune copie).
/// « En live » : écran de l'appli (téléphone : liste puis demande ; tablette : 3 colonnes comme le web).
class PriseCommande extends StatefulWidget {
  final String? lieu;
  const PriseCommande({super.key, this.lieu});
  @override
  State<PriseCommande> createState() => _PriseCommandeState();
}

class _PriseCommandeState extends State<PriseCommande> {
  // Des demandes en live attendent : on ouvre directement « En live »
  late String lieu = widget.lieu ?? (Live.nb.value > 0 ? 'live' : 'atelier');
  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.of(context).size.width >= 700;
    final seg = SegLieux(lieu, (k) => setState(() => lieu = k));
    final corps = lieu == 'live' ? const EnLive() : PageWeb('prisecommande/$lieu', key: ValueKey('pc-$lieu'));
    if (large) {
      return Scaffold(
        backgroundColor: kFond27,
        body: Column(children: [
          EnteteTablette('Prise de commande', droite: SizedBox(width: 340, child: seg)),
          Expanded(child: corps),
        ]),
      );
    }
    return Scaffold(
      backgroundColor: kFond27,
      appBar: const BarreHaut('Prise de commande', sous: 'À l’atelier, chez le client ou en live'),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 4), child: seg),
        Expanded(child: corps),
      ]),
    );
  }
}

/// Atelier · Chez le client · En live n (l'onglet actif en noir)
class SegLieux extends StatelessWidget {
  final String lieu;
  final ValueChanged<String> onChange;
  const SegLieux(this.lieu, this.onChange, {super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: Live.nb,
        builder: (_, n, __) => Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            for (final o in [['atelier', 'Atelier'], ['client', 'Chez le client'], ['live', n > 0 ? 'En live $n' : 'En live']])
              Expanded(
                child: GestureDetector(
                  onTap: () => onChange(o[0]),
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: lieu == o[0] ? kN : Colors.transparent, borderRadius: BorderRadius.circular(9)),
                    child: Text(o[1], maxLines: 1, style: texte(12.5, c: lieu == o[0] ? Colors.white : kG, w: FontWeight.w700)),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// En-tête blanc des écrans tablette : trait vert penché + titre, puis contenu à droite
class EnteteTablette extends StatelessWidget {
  final String titreTxt;
  final Widget? droite;
  final Widget? milieu;
  const EnteteTablette(this.titreTxt, {super.key, this.droite, this.milieu});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kT, width: 1.5))),
        child: SafeArea(
          bottom: false,
          left: false,
          child: SizedBox(
            height: 62,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                Transform(transform: Matrix4.skewX(-0.45), child: Container(width: 15, height: 6, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2)))),
                const SizedBox(width: 10),
                Text(titreTxt, style: titre(21)),
                const SizedBox(width: 14),
                if (milieu != null) milieu!,
                const Spacer(),
                if (droite != null) droite!,
              ]),
            ),
          ),
        ),
      );
}

/// Une page de la Gestion web ouverte dans l'appli, sans son menu ni son bandeau (?appli=1) : la même session que l'appli
class PageWeb extends StatefulWidget {
  final String ancre;
  const PageWeb(this.ancre, {super.key});
  @override
  State<PageWeb> createState() => _PageWebState();
}

class _PageWebState extends State<PageWeb> {
  WebViewController? wc;
  bool charge = false;
  String? err;

  @override
  void initState() {
    super.initState();
    _ouvrir();
  }

  Future<void> _ouvrir() async {
    await WebViewCookieManager().setCookie(WebViewCookie(name: 'am_s', value: Api.session, domain: 'atelier-mika.fr', path: '/'));
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kFond27)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          if (mounted) setState(() => charge = true);
        },
        onWebResourceError: (e) {
          if (mounted && e.isForMainFrame == true) setState(() => err = 'Pas de connexion au serveur. Réessaie.');
        },
      ))
      ..loadRequest(Uri.parse('$base/gestion/gestion-2027.html?appli=1#${widget.ancre}'));
    if (mounted) setState(() => wc = c);
  }

  @override
  Widget build(BuildContext context) {
    if (err != null) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err!, style: texte(14, c: kG)),
        const SizedBox(height: 10),
        bt27('Réessayer', () {
          setState(() {
            err = null;
            charge = false;
          });
          wc?.reload();
        }, vert: true),
      ]));
    }
    return Stack(children: [
      if (wc != null) WebViewWidget(controller: wc!),
      if (!charge) const Center(child: CircularProgressIndicator(color: kN)),
    ]);
  }
}

/// Compteur des demandes en live à traiter (onglet, barre du bas, menu)
class Live {
  static final ValueNotifier<int> nb = ValueNotifier(0);
  static List<Map> demandes = [];
  static bool aTraiter(Map d) => d['statut'] == 'nouvelle' || d['statut'] == 'prepare' || d['statut'] == 'modif';
  static Future<bool> charger() async {
    final r = await Api.get('/api/live-atelier');
    if (!r.ok || r.json is! Map) return false;
    demandes = [for (final x in (r.json['demandes'] as List? ?? const [])) if (x is Map) x];
    nb.value = demandes.where(aTraiter).length;
    return true;
  }
}

String _heure(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  return d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

/// Commande en live côté atelier : les mêmes routes que la Gestion web (/api/live-atelier)
class EnLive extends StatefulWidget {
  const EnLive({super.key});
  @override
  State<EnLive> createState() => _EnLiveState();
}

class _EnLiveState extends State<EnLive> {
  String? sel;
  List<Map> lignes = [];
  String sig = '', msg = '', info = '', pq = '';
  bool occupe = false, charge = false;
  Timer? t, sauve;
  List<Map>? prods;
  final mot = TextEditingController(), chat = TextEditingController(), rech = TextEditingController();

  Map? get d => sel == null ? null : Live.demandes.cast<Map?>().firstWhere((x) => x!['id'] == sel, orElse: () => null);

  @override
  void initState() {
    super.initState();
    _charger();
    t = Timer.periodic(const Duration(seconds: 3), (_) => _charger());
    Api.get('/api/produits-v2/admin').then((r) {
      if (!mounted) return;
      final l = r.json is Map ? r.json['produits'] : null;
      prods = [for (final p in (l is List ? l : const [])) if (p is Map && p['actif'] != false && p['retire'] != true && num27(p['ttc']) > 0) p];
    });
  }

  @override
  void dispose() {
    t?.cancel();
    sauve?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    if (occupe) return;
    final ok = await Live.charger();
    if (!mounted) return;
    if (sel != null) Api.post('/api/live-atelier/${Uri.encodeComponent(sel!)}/ouvrir', {});
    final s = Live.demandes.map((x) => '${x['id']}${x['majLe']}${x['vuClientLe']}${(x['messages'] as List?)?.length}').join('|');
    if (s == sig && charge) return;
    sig = s;
    setState(() {
      charge = true;
      if (!ok) msg = 'Le serveur ne répond pas.';
    });
  }

  void _ouvrir(Map x) {
    setState(() {
      sel = '${x['id']}';
      lignes = [for (final l in (x['lignesAtelier'] as List? ?? const [])) if (l is Map) Map.of(l)];
      mot.text = '${x['mot'] ?? ''}';
      msg = '';
      info = '';
    });
    Api.post('/api/live-atelier/${Uri.encodeComponent(sel!)}/ouvrir', {});
    if (MediaQuery.of(context).size.width < 700) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PageDemande(this))).then((_) {
        if (mounted) setState(() => sel = null);
      });
    }
  }

  double get total => lignes.fold(0.0, (s, l) => s + num27(l['prix']) * num27(l['qte']));
  bool get fige => d?['statut'] == 'valide';

  void _sauver() {
    sauve?.cancel();
    sauve = Timer(const Duration(milliseconds: 400), () async {
      final id = sel;
      if (id == null) return;
      final r = await Api.post('/api/live-atelier/${Uri.encodeComponent(id)}/lignes', {'lignes': lignes.where((l) => '${l['nom']}'.isNotEmpty).toList(), 'mot': mot.text});
      if (mounted) setState(() => msg = r.ok ? '' : r.erreur);
    });
    setState(() {});
  }

  void _ajouter(Map p) {
    final promo = p['promo'] is Map && num27(p['promo']['ttc']) > 0 && num27(p['promo']['ttc']) < num27(p['ttc']) ? num27(p['promo']['ttc']) : num27(p['ttc']);
    final f = '${p['famille'] ?? ''}';
    lignes.add({
      'id': 'l${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
      'ref': p['ref'],
      'nom': '${p['produit'] ?? p['nom']}${'${p['format'] ?? ''}'.isNotEmpty ? ' ${p['format']}' : ''}',
      'detail': '',
      'type': f == 'support' || f == 'ephemere' ? 'support' : f == 'creation' ? 'creation' : 'impression',
      'qte': 1,
      'prix': promo,
      'paTtc': num27(p['pa']),
    });
    rech.clear();
    pq = '';
    _sauver();
  }

  void _libre() {
    lignes.add({'id': 'l${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', 'ref': '', 'nom': pq.trim(), 'detail': '', 'type': 'impression', 'qte': 1, 'prix': 0});
    rech.clear();
    pq = '';
    _sauver();
  }

  Future<void> _poster(String u, Map<String, dynamic> corps, {String ok = ''}) async {
    if (occupe || sel == null) return;
    setState(() {
      occupe = true;
      msg = '';
    });
    final r = await Api.post('/api/live-atelier/${Uri.encodeComponent(sel!)}/$u', corps);
    occupe = false;
    await Live.charger();
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        info = ok;
      } else {
        msg = r.erreur;
      }
    });
  }

  Future<void> _envoyer(bool envoyer) => _poster(envoyer ? 'envoyer' : 'devis-seul', {'lignes': lignes.where((l) => '${l['nom']}'.isNotEmpty).toList(), 'mot': mot.text},
      ok: envoyer ? 'Devis + BAT envoyés : le client les voit tout de suite.' : 'Devis enregistré.');

  void _ecrire() {
    final x = chat.text.trim();
    if (x.isEmpty) return;
    chat.clear();
    _poster('message', {'texte': x});
  }

  // ——— Morceaux communs ———
  (String, String) _tag(Map x) {
    if (x['statut'] == 'valide') return ('Validée · en production', 'g');
    if (x['statut'] == 'modif') return ('Modification demandée', 'o');
    if (x['statut'] == 'devis') return ('Devis ${x['devis']?['ref'] ?? ''} envoyé', 'g');
    if (x['clientEnLigne'] == true) return ('• En ligne · tu prépares', 'v');
    final n = (x['fichiers'] as List? ?? const []).length;
    return ('Nouvelle · $n fichier${n > 1 ? 's' : ''}', 'n');
  }

  Widget _carteListe(Map x) {
    final on = x['id'] == sel;
    final tg = _tag(x);
    return GestureDetector(
      onTap: () => _ouvrir(x),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(color: on ? kD : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? const Color(0xFF79C043) : kBord, width: 1.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text('${x['id']}', style: titre(14.5))), Text(_heure(x['creeLe']), style: texte(11.5, c: kG, w: FontWeight.w600))]),
          Text('${x['prenom'] ?? ''}${'${x['message'] ?? ''}'.isNotEmpty ? ' · « ${x['message']} »' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: texte(12, c: kG)),
          const SizedBox(height: 5),
          pill27(tg.$1, tg.$2),
        ]),
      ),
    );
  }

  Widget liste({bool tablette = false}) {
    final L = Live.demandes;
    return RefreshIndicator(
      color: kN,
      onRefresh: _charger,
      child: ListView(padding: EdgeInsets.fromLTRB(tablette ? 8 : 12, tablette ? 8 : 10, tablette ? 8 : 12, 90), children: [
        if (!charge) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator(color: kN))),
        if (charge && L.isEmpty)
          Padding(padding: const EdgeInsets.all(24), child: Text('Aucune commande en live pour le moment. Les demandes déposées sur le site et l’appli arrivent ici en direct.', textAlign: TextAlign.center, style: texte(13.5, c: kG))),
        for (final x in L) _carteListe(x),
      ]),
    );
  }

  Widget _vignette(Map x, Map f) {
    final pdf = '${f['mime']}'.contains('pdf');
    final url = '$base/api/live-atelier/${Uri.encodeComponent('${x['id']}')}/fichier/${Uri.encodeComponent('${f['id']}')}';
    final w = num27(f['largeur']), h = num27(f['hauteur']);
    String qualite = '';
    if (!pdf && w > 0 && h > 0) {
      const fmts = [['A3', 297, 420], ['A4', 210, 297], ['A5', 148, 210], ['A6', 105, 148]];
      for (final ff in fmts) {
        final mm = [w, h].reduce((a, b) => a > b ? a : b) / 150 * 25.4;
        if (mm >= (ff[2] as int)) {
          qualite = 'bonne qualité en ${ff[0]}';
          break;
        }
      }
    } else if (pdf && '${f['format'] ?? ''}'.isNotEmpty) {
      qualite = '${f['format']} · ${f['pages'] ?? 1} p.';
    }
    return GestureDetector(
      onTap: () async {
        final b = await Api.octets(url);
        if (b != null) await Api.ouvrirOctets(b, '${f['nom']}');
      },
      child: SizedBox(
        width: 78,
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: pdf ? kN : Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: pdf ? kN : kBord, width: 1.5)),
            alignment: Alignment.center,
            child: f['mini'] == true
                ? Image.network('$url?mini=1', headers: {'Cookie': 'am_s=${Api.session}'}, fit: BoxFit.cover, width: 64, height: 64, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined))
                : Text(pdf ? 'PDF' : '${f['nom']}'.split('.').last.toUpperCase(), style: titre(12, c: pdf ? kV : kN)),
          ),
          const SizedBox(height: 3),
          Text(qualite.isEmpty ? '${f['nom']}' : '✓ $qualite', maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: texte(10, c: qualite.isEmpty ? kG : kVt, w: FontWeight.w700)),
        ]),
      ),
    );
  }

  Widget _champ(TextEditingController c, String h, {ValueChanged<String>? onChanged, VoidCallback? onEnvoi, int lignesMax = 1, bool loupe = false}) => TextField(
        controller: c,
        onChanged: onChanged,
        onSubmitted: onEnvoi == null ? null : (_) => onEnvoi(),
        minLines: 1,
        maxLines: lignesMax,
        style: texte(13.5),
        decoration: InputDecoration(
          hintText: h,
          hintStyle: texte(13, c: kG),
          isDense: true,
          filled: true,
          fillColor: kFond27,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: BorderSide.none),
          prefixIcon: loupe ? const Icon(Icons.search, color: kG, size: 19) : null,
          prefixIconConstraints: const BoxConstraints(minWidth: 36),
          suffixIcon: onEnvoi == null ? null : IconButton(onPressed: onEnvoi, icon: const Icon(Icons.send, color: kN, size: 19)),
        ),
      );

  Widget _recherche() {
    final k = pq.trim().toLowerCase();
    final res = k.length < 2
        ? <Map>[]
        : (prods ?? []).where((p) => '${p['produit'] ?? p['nom']} ${p['format'] ?? ''} ${p['ref']}'.toLowerCase().contains(k)).take(8).toList();
    return Column(children: [
      _champ(rech, 'Ajouter un produit…', loupe: true, onChanged: (v) => setState(() => pq = v)),
      if (k.length >= 2)
        Container(
          margin: const EdgeInsets.only(top: 4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBord, width: 1.5)),
          child: Column(children: [
            for (final p in res)
              ListTile(
                dense: true,
                onTap: () => _ajouter(p),
                title: Text('${p['produit'] ?? p['nom']}${'${p['format'] ?? ''}'.isNotEmpty ? ' · ${p['format']}' : ''}', style: texte(13, w: FontWeight.w700)),
                subtitle: Text('${p['ref']}', style: texte(11, c: kG)),
                trailing: Text(eur27(num27(p['ttc'])), style: texte(13, w: FontWeight.w700)),
              ),
            ListTile(dense: true, onTap: _libre, title: Text('+ Produit libre « ${pq.trim()} »', style: texte(13, c: kVt, w: FontWeight.w700))),
          ]),
        ),
    ]);
  }

  Widget _tableau({bool detail = false}) => Container(
        margin: const EdgeInsets.only(top: 8),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBord, width: 1.5)),
        child: Column(children: [
          Container(
            color: kN,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(children: [
              Expanded(flex: 5, child: Text('Produit', style: texte(11.5, c: Colors.white, w: FontWeight.w700))),
              if (detail) Expanded(flex: 4, child: Text('Détail', style: texte(11.5, c: Colors.white, w: FontWeight.w700))),
              SizedBox(width: 50, child: Text('Qté', textAlign: TextAlign.right, style: texte(11.5, c: Colors.white, w: FontWeight.w700))),
              SizedBox(width: 74, child: Text('Prix TTC', textAlign: TextAlign.right, style: texte(11.5, c: Colors.white, w: FontWeight.w700))),
              if (!fige) const SizedBox(width: 28),
            ]),
          ),
          for (var i = 0; i < lignes.length; i++) _ligne(i, detail),
          if (lignes.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: kT))),
              child: Row(children: [Expanded(child: Text('Total', style: texte(13, w: FontWeight.w800))), Text(eur27(total), style: texte(13, w: FontWeight.w800)), if (!fige) const SizedBox(width: 28)]),
            ),
          if (lignes.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text('Ajoute les produits : le client les voit arriver en direct.', style: texte(12.5, c: kG))),
        ]),
      );

  Widget _ligne(int i, bool detail) {
    final l = lignes[i];
    Widget num(String k, double w, {bool prix = false}) => SizedBox(
          width: w,
          child: fige
              ? Text(prix ? eur27(num27(l[k])) : '${l[k]}', textAlign: TextAlign.right, style: texte(12.5))
              : TextFormField(
                  key: ValueKey('${l['id']}$k'),
                  initialValue: prix ? num27(l[k]).toStringAsFixed(2).replaceAll('.', ',') : '${l[k]}',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.right,
                  style: texte(12.5),
                  decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 6)),
                  onChanged: (v) {
                    l[k] = prix ? num27(v) : (num27(v).round() < 1 ? 1 : num27(v).round());
                    _sauver();
                  },
                ),
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: kT))),
      child: Row(children: [
        Expanded(
          flex: 5,
          child: fige || '${l['ref'] ?? ''}'.isNotEmpty
              ? Text('${l['nom']}', style: texte(12.5))
              : TextFormField(key: ValueKey('${l['id']}nom'), initialValue: '${l['nom']}', style: texte(12.5), decoration: const InputDecoration(isDense: true, border: InputBorder.none, hintText: 'Produit'), onChanged: (v) {
                  l['nom'] = v;
                  _sauver();
                }),
        ),
        if (detail)
          Expanded(
            flex: 4,
            child: fige
                ? Text('${l['detail'] ?? ''}', style: texte(12.5, c: kG))
                : TextFormField(key: ValueKey('${l['id']}detail'), initialValue: '${l['detail'] ?? ''}', style: texte(12.5, c: kG), decoration: const InputDecoration(isDense: true, border: InputBorder.none, hintText: 'fichier · options'), onChanged: (v) {
                    l['detail'] = v;
                    _sauver();
                  }),
          ),
        num('qte', 50),
        num('prix', 74, prix: true),
        if (!fige)
          SizedBox(
            width: 28,
            child: IconButton(padding: EdgeInsets.zero, onPressed: () {
              lignes.removeAt(i);
              _sauver();
            }, icon: const Icon(Icons.close, size: 17, color: Color(0xFFB3261E)), tooltip: 'Retirer la ligne'),
          ),
      ]),
    );
  }

  Widget _boutons({bool rangee = false}) {
    final x = d!;
    final ok = lignes.isNotEmpty && lignes.every((l) => '${l['nom']}'.isNotEmpty && num27(l['prix']) > 0) && !occupe;
    final env = GestureDetector(
      onTap: ok ? () => _envoyer(true) : null,
      child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: ok ? kV : kV.withValues(alpha: .4), borderRadius: BorderRadius.circular(13)), child: Text(x['statut'] == 'devis' || x['statut'] == 'modif' ? 'Renvoyer devis + BAT →' : 'Envoyer devis + BAT au client →', textAlign: TextAlign.center, style: titre(14.5))),
    );
    final seul = GestureDetector(
      onTap: lignes.isNotEmpty && !occupe ? () => _envoyer(false) : null,
      child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(13)), child: Text('Enregistrer en devis seulement', textAlign: TextAlign.center, style: titre(14))),
    );
    if (fige) return Padding(padding: const EdgeInsets.only(top: 12), child: pill27('Validée par le client · commande ${x['commandeId']} en production', 'v'));
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: rangee ? Row(children: [Expanded(flex: 10, child: seul), const SizedBox(width: 8), Expanded(flex: 13, child: env)]) : Column(children: [env, const SizedBox(height: 8), seul]),
    );
  }

  Widget _bulle(Map m) {
    final atelier = m['de'] == 'atelier';
    return Align(
      alignment: atelier ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(color: atelier ? Colors.white : kN, border: atelier ? Border.all(color: kBord) : null, borderRadius: BorderRadius.circular(13)),
        child: Text('${m['texte']}', style: texte(13, c: atelier ? kN : Colors.white)),
      ),
    );
  }

  Widget recap() {
    final x = d!;
    return ListView(padding: const EdgeInsets.all(12), children: [
      titre27('Récap en direct'),
      Row(children: [Text('Total', style: texte(13)), const Spacer(), Text(eur27(total), style: titre(19))]),
      const SizedBox(height: 4),
      Text('${'${x['delai'] ?? ''}'.isNotEmpty ? 'Délai : ${x['delai']}\n' : ''}Retrait : le client choisit après validation', style: texte(12, c: kG)),
      const SizedBox(height: 14),
      titre27('Mini-chat'),
      for (final m in (x['messages'] as List? ?? const []).whereType<Map>()) _bulle(m),
      const SizedBox(height: 8),
      _champ(chat, 'Écrire au client…', onEnvoi: _ecrire),
    ]);
  }

  Widget centre({bool tablette = false}) {
    final x = d!;
    final fics = (x['fichiers'] as List? ?? const []).whereType<Map>().toList();
    return ListView(padding: EdgeInsets.fromLTRB(tablette ? 14 : 12, 12, tablette ? 14 : 12, 90), children: [
      // Téléphone : le numéro et « Le client regarde en direct » sont déjà dans l'en-tête noir
      if (tablette) Row(children: [
        Text('${x['id']}', style: titre(17)),
        const SizedBox(width: 8),
        pill27(x['pro'] == true ? 'Client pro' : 'Particulier'),
        const Spacer(),
        if (x['clientEnLigne'] == true) Flexible(child: Text('● Le client regarde ta préparation en direct', textAlign: TextAlign.right, style: texte(11.5, c: kVt, w: FontWeight.w700))),
      ]),
      if (tablette) Text('${x['prenom']} · ${x['contact'] ?? ''}', style: texte(12, c: kG)),
      if ('${x['message'] ?? ''}'.isNotEmpty)
        Container(margin: EdgeInsets.only(top: tablette ? 8 : 0), padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord), borderRadius: BorderRadius.circular(13)), child: Text('« ${x['message']} »', style: texte(13.5))),
      if (fics.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 6, runSpacing: 6, children: [for (final f in fics) _vignette(x, f)])),
      const SizedBox(height: 8),
      if (!fige) _recherche(),
      _tableau(detail: tablette),
      if (!fige) ...[const SizedBox(height: 8), _champ(mot, 'Un mot pour le client (facultatif)', onChanged: (_) => _sauver(), lignesMax: 3)],
      _boutons(rangee: tablette),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg, style: texte(13, c: const Color(0xFFB3261E), w: FontWeight.w700))),
      if (info.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(info, style: texte(13, c: kVt, w: FontWeight.w700))),
      if (!tablette) ...[const SizedBox(height: 14), titre27('Mini-chat'), for (final m in (x['messages'] as List? ?? const []).whereType<Map>()) _bulle(m), const SizedBox(height: 8), _champ(chat, 'Écrire au client…', onEnvoi: _ecrire)],
      Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => _poster('archiver', x['statut'] == 'archivee' ? {'remettre': true} : {}, ok: 'Demande archivée.'), child: Text(x['statut'] == 'archivee' ? 'Remettre' : 'Archiver', style: texte(12.5, c: kG, w: FontWeight.w700)))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.of(context).size.width >= 700;
    if (!large) return liste();
    Widget col(Widget c, {double? w, int flex = 0}) {
      final box = Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBord, width: 1.5)), clipBehavior: Clip.antiAlias, child: c);
      return w != null ? SizedBox(width: w, child: box) : Expanded(flex: flex, child: box);
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        col(liste(tablette: true), w: 240),
        const SizedBox(width: 12),
        if (d == null)
          Expanded(child: Center(child: Text('Choisis une demande à gauche.', style: texte(14, c: kG))))
        else ...[
          col(centre(tablette: true), flex: 1),
          const SizedBox(width: 12),
          col(recap(), w: 250),
        ],
      ]),
    );
  }
}

/// Téléphone : la demande ouverte en plein écran (« ‹ LIVE-0012 · Le client regarde en direct »)
class _PageDemande extends StatefulWidget {
  final _EnLiveState p;
  const _PageDemande(this.p);
  @override
  State<_PageDemande> createState() => _PageDemandeState();
}

class _PageDemandeState extends State<_PageDemande> {
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.p.d;
    return Scaffold(
      backgroundColor: kFond27,
      appBar: AppBar(
        backgroundColor: kN,
        foregroundColor: Colors.white,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${x?['id'] ?? ''}', style: titre(18, c: Colors.white)),
          if (x?['clientEnLigne'] == true) Text('● Le client regarde en direct', style: texte(11.5, c: kV, w: FontWeight.w600)),
        ]),
      ),
      body: x == null ? const SizedBox() : widget.p.centre(),
    );
  }
}
