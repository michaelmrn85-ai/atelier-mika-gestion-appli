import 'facturation.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb, Factory;
import 'package:flutter/gestures.dart' show EagerGestureRecognizer, OneSequenceGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'defilement.dart' show corrigerAccent;
import 'package:webview_flutter/webview_flutter.dart';
import 'api.dart';
import 'assistant_texte.dart';
import 'donnees.dart' show Chiffres;
import 'menu.dart';
import 'notifs.dart';
import 'signature_apercu.dart';
import 'bat_pdf.dart';
import 'visionneuse.dart' show ouvrirVisionneuse;
import 'saisie.dart';
import 'vers_telephone.dart';
import 'theme.dart';
import 'j_commun.dart' show jDateHeure;

part 'production.dart';
part 'production_suite.dart';
part 'clients.dart';
part 'produits.dart';
part 'produits_ecran.dart';
part 'devis_facture.dart';
part 'facture_ecran.dart';
part 'mail.dart';
part 'mail_ecran.dart';
part 'mail_ecrire.dart';
part 'mail_tel.dart';
part 'chat.dart';
part 'acces_l.dart';
part 'bache_fenetre.dart';
part 'client_differe.dart';

/// Prise de commande (maquette 2.0-B validée) : la Prise de commande de la Gestion web, en mode appli, une étape par écran.
/// 1 client · 2 retrait ou livraison · 3 produits et fichiers · 4 paiement · 5 récapitulatif (« Devis » ou « Encaisser »).
/// Mêmes accès au serveur que la Gestion web : tout part sur Render (clients, documents, production, suivi du client).

const _etapes = ['Client', 'Retrait ou livraison', 'Produits', 'Paiement', 'Récapitulatif'];
const _questions = ['Pour quel client ?', 'Retrait ou livraison ?', 'Quels produits ?', 'Comment le client paie-t-il ?', 'Récapitulatif'];
const _types = [('particulier', 'Particulier'), ('pro', 'Pro'), ('association', 'Association'), ('administration', 'Administration')];
const _libT = {'particulier': 'Particulier', 'pro': 'Pro', 'association': 'Association', 'administration': 'Administration'};
const _cats = [('atelier', 'Atelier'), ('support', 'Support de com’'), ('creation', 'Création')];
const _rouge = Color(0xFFB3261E);
const _promoRouge = Color(0xFFC0201B);

double r2(num n) => (n * 100).roundToDouble() / 100;
double _num(String v) => double.tryParse(v.replaceAll(RegExp(r'[^\d,.-]'), '').replaceAll(',', '.')) ?? 0;
String _sans(Object? s) {
  var t = '${s ?? ''}'.toLowerCase();
  const a = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœ', b = 'aaaaaaceeeeiiiinooooouuuuyyo';
  for (var i = 0; i < a.length; i++) {
    t = t.replaceAll(a[i], b[i]);
  }
  return t;
}

// ——— jours ouvrés (mêmes fériés que la Gestion web) ———
const _feries = ['01-01', '05-01', '05-08', '07-14', '08-15', '11-01', '11-11', '12-25'];
bool _ouvre(DateTime d) => d.weekday < 6 && !_feries.contains('${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
DateTime _plusOuvres(DateTime d, int n) {
  var x = DateTime(d.year, d.month, d.day);
  while (!_ouvre(x)) {
    x = x.add(const Duration(days: 1));
  }
  for (var i = 0; i < n; i++) {
    x = x.add(const Duration(days: 1));
    while (!_ouvre(x)) {
      x = x.add(const Duration(days: 1));
    }
  }
  return x;
}

class Ligne {
  String ref, nom, cat, type;
  int qte;
  double prix, plein, pa, poids;
  int delai;
  bool promo, libre;
  /// Maquettes 2.2-F et 2.2-G (24/12/2026) : total TTC tapé pour toute la quantité, gardé au centime près ;
  /// réf. affichée (facultative) et prix d'achat HT pour toute la quantité (ligne libre, bâche)
  double? montant;
  String refAff;
  double paHtTot;
  Ligne({required this.ref, required this.nom, this.cat = 'atelier', this.type = '', this.qte = 1, this.prix = 0, this.plein = 0, this.pa = 0, this.poids = 0.05, this.delai = 1, this.promo = false, this.libre = false, this.montant, this.refAff = '', this.paHtTot = 0});
  double get total => montant ?? r2(prix * qte);
  /// après un changement de quantité ou de montant : prix à l'unité et prix d'achat TTC à l'unité recalculés
  void recalc() {
    if (montant != null && qte > 0) prix = montant! / qte;
    if (paHtTot > 0 && qte > 0) pa = paHtTot * 1.2 / qte;
  }
}

class Fic {
  final String nom;
  final Uint8List o;
  String desc, pour;
  Fic(this.nom, this.o, this.desc, this.pour);
  String get ext => nom.split('.').last.toUpperCase().replaceAll('JPEG', 'JPG');
}

/// L'état de la commande en cours : il reste en mémoire si on change de rubrique et qu'on revient
class Pc extends ChangeNotifier {
  static final e = Pc();
  static final lieu = ValueNotifier<String>('atelier');

  int etape = 1;
  List<Map>? clients, prods;
  String cq = '', pq = '', typeTel = 'particulier', siretMsg = '', msg = '';
  Map? client;
  Map<String, String>? neuf;
  bool occupe = false, refusRemise = false;
  String livMode = 'retrait', livRelais = 'client';
  final lignes = <Ligne>[];
  int nLibre = 0;
  Map<String, dynamic>? livInfo;
  String profil = 'particulier', moyen = 'cb', acompteMode = 'aucun', partie = '', partieMode = 'eur';
  String benefDon = '', motifDon = '';   // mode « Don » : produit offert, bon de don en PDF
  // Maquette 3.4 : lien de paiement SumUp. Le client choisit sur la page : l'acompte proposé ou la totalité (pour tous les clients)
  String lienMt = '', lienAutre = '';
  bool lienMail = true, lienAppli = true;
  String? lienChoisi;   // code du lien à ouvrir dans l'onglet « Liens »
  ({String titre, String texte})? lienFin;
  String get mtLien => lienMt.isNotEmpty ? lienMt : (paSupport > 0 ? 'pa' : 'total');
  double get montantLien => mtLien == 'pa' ? math.min(paSupport, total) : mtLien == 'autre' ? math.min(_num(lienAutre), total) : total;
  String get texteLien => montantLien < total - 0.005 ? 'acompte ${euros(montantLien)} ou totalité ${euros(total)}' : euros(total);
  bool paieTouche = false;
  final fics = <Fic>[];
  String ficMsg = '';
  ({String titre, String texte})? fin;
  /// Devis rouvert depuis Devis (pas encore validé par le client) : on le modifie puis il repart au client
  String? editId;
  String editRef = '';

  void maj() => notifyListeners();

  /// Même chose que la Gestion web (prise-commande.js, ouvrirDevis) : client, lignes, livraison et acompte repris, on arrive au récapitulatif
  Future<void> ouvrirDevis(Map d) async {
    _vider();
    fin = null;
    msg = '';
    if (clients == null || prods == null) await charger();
    editId = '${d['id']}';
    editRef = '${d['ref'] ?? ''}'.isEmpty ? 'brouillon' : '${d['ref']}';
    final c = (d['client'] as Map?) ?? {};
    client = (clients ?? []).firstWhere((x) => c['numero'] != null && '${x['numero']}' == '${c['numero']}', orElse: () => {...c, 'prenom': ''});
    for (final l in (d['lignes'] as List? ?? []).whereType<Map>()) {
      if (l['ref'] == 'LIVR-MR') continue;
      final p = (prods ?? []).where((x) => x['ref'] == l['ref']).firstOrNull;
      final prix = (num.tryParse('${l['prix']}') ?? 0).toDouble(), ttc = p == null ? prix : (num.tryParse('${p['ttc']}') ?? prix).toDouble();
      final t = '${l['type'] ?? ''}';
      lignes.add(Ligne(
        ref: '${l['ref'] ?? ''}',
        nom: '${l['nom'] ?? ''}',
        cat: const {'support': 'support', 'ephemere': 'support', 'creation': 'creation'}[t] ?? 'atelier',
        type: t == 'ephemere' ? 'ephemere' : '',
        qte: (num.tryParse('${l['qte']}') ?? 1).round(),
        prix: prix,
        plein: ttc,
        promo: p != null && prix < ttc,
        pa: (num.tryParse('${l['paTtc']}') ?? 0).toDouble(),
        poids: p == null ? 0.05 : (num.tryParse('${p['poids']}') ?? 0.05).toDouble(),
        delai: p == null ? 1 : (num.tryParse('${p['delai']}') ?? 1).toInt(),
        libre: RegExp(r'^LIB\d+$').hasMatch('${l['ref'] ?? ''}') || (l['montant'] != null && p == null),
        montant: l['montant'] == null ? null : (num.tryParse('${l['montant']}') ?? 0).toDouble(),
      ));
    }
    nLibre = lignes.where((l) => l.libre).length;
    final rem = d['remise'];
    refusRemise = !(rem is Map && rem['type'] != null && rem['type'] != 'aucune');
    final lv = (d['livraison'] as Map?) ?? {};
    livMode = '${lv['mode'] ?? 'retrait'}';
    livRelais = '${lv['relais'] ?? 'client'}';
    if (lv['lieu'] != null) Pc.lieu.value = '${lv['lieu']}';
    final a = (d['acompteDemande'] as Map?) ?? {};
    profil = c['type'] != null && c['type'] != 'particulier' ? 'pro' : 'particulier';
    paieTouche = true;
    final v = num.tryParse('${a['valeur']}') ?? 0;
    acompteMode = a['actif'] != true ? 'aucun' : a['mode'] == 'pa' ? 'pa' : a['mode'] == 'pct' && v >= 100 ? 'total' : 'partie';
    partie = a['actif'] == true && a['mode'] != 'pa' ? '${a['valeur'] ?? ''}' : '';
    partieMode = a['mode'] == 'pct' ? 'pct' : 'eur';
    etape = 5;
    maj();
    majLiv();
  }

  Future<void> charger() async {
    final a = await Api.get('/api/clients-v2/admin');
    clients = [for (final c in (a.ok && a.json is Map ? a.json['clients'] as List? ?? [] : [])) if (c is Map) c];
    final b = await Api.get('/api/produits-v2/admin');
    prods = [
      for (final p in (b.ok && b.json is Map ? b.json['produits'] as List? ?? [] : []))
        if (p is Map && p['actif'] != false && p['retire'] != true && (num.tryParse('${p['ttc']}') ?? 0) > 0) p
    ];
    maj();
  }

  // ——— client ———
  String nomC(Map? c) {
    if (c == null) return '';
    final n = [c['prenom'], c['nom']].where((x) => x != null && '$x'.isNotEmpty).join(' ');
    return n.isNotEmpty ? n : '${c['entreprise'] ?? c['numero'] ?? 'Client'}';
  }

  String get nomN => neuf == null ? '' : [neuf!['prenom'], neuf!['nom']].where((x) => x != null && x.isNotEmpty).join(' ');
  String get typeC => '${client?['type'] ?? neuf?['type'] ?? 'particulier'}';
  bool get estPro => typeC != 'particulier';
  // Dès le 01/01/2027 : association 15 %, pro et administration 10 %
  int get pctR => typeC == 'association' ? 15 : 10;

  // ——— prix : promo de la Gestion, puis remise du compte (association 15 %, pro / administration 10 %) sur les lignes sans promo ———
  static double? promoDe(Map p) {
    final pr = p['promo'];
    final v = pr is Map ? num.tryParse('${pr['ttc']}')?.toDouble() : null;
    final ttc = num.tryParse('${p['ttc']}')?.toDouble() ?? 0;
    return v != null && v > 0 && v < ttc ? v : null;
  }

  double get sousTotal => r2(lignes.fold(0.0, (s, l) => s + l.total));
  // Compte différé (28/12/2026) : la remise se fait sur le bon de facturation du 1er du mois, pas à la commande
  double get remisePro => estPro && !refusRemise && moyen != 'differe' ? r2(lignes.where((l) => !l.promo).fold(0.0, (s, l) => s + l.total) * pctR / 100) : 0;
  double get gainPromo => r2(lignes.fold(0.0, (s, l) => s + (l.promo ? (l.plein - l.prix) * l.qte : 0)));
  double get poids => r2(0.25 + lignes.fold(0.0, (s, l) => s + l.poids * l.qte));
  String get _cleLiv => '$poids|${r2(sousTotal - remisePro)}|$typeC';
  double get fraisLivr => livMode != 'relais' || livInfo == null || livInfo!['cle'] != _cleLiv ? 0 : (livInfo!['frais'] as num).toDouble();
  bool get offertLiv => livInfo != null && livInfo!['cle'] == _cleLiv && livInfo!['offert'] == true;
  double get total => r2(sousTotal - remisePro + fraisLivr);
  double get paSupport => r2(lignes.where((l) => l.cat == 'support' && l.pa > 0).fold(0.0, (s, l) => s + l.pa * l.qte));
  double get acompte {
    final t = total;
    if (acompteMode == 'pa') return math.min(paSupport, t);
    if (acompteMode == 'total') return t;
    if (acompteMode == 'partie') return math.min(t, partieMode == 'pct' ? r2(t * math.min(100, _num(partie)) / 100) : r2(_num(partie)));
    return 0;
  }

  int get delaiFab => lignes.isEmpty ? 1 : lignes.map((l) => math.max(1, l.delai)).reduce(math.max);
  DateTime get pret => _plusOuvres(DateTime.now(), delaiFab);

  Future<void> majLiv() async {
    if (livMode != 'relais' || lignes.isEmpty) return;
    final k = _cleLiv;
    if (livInfo != null && livInfo!['cle'] == k) return;
    livInfo = {'cle': k, 'frais': 0, 'offert': false, 'attente': true};
    final r = await Api.get('/api/documents-v2/prise-commande/livraison?kg=$poids&montant=${r2(sousTotal - remisePro)}&type=${Uri.encodeComponent(typeC)}');
    final j = r.json is Map ? r.json as Map : {};
    livInfo = r.ok ? {'cle': k, 'frais': num.tryParse('${j['frais']}') ?? 0, 'offert': j['offert'] == true, 'seuil': j['seuil'], 'trop': j['poidsMax'] == true} : {'cle': k, 'frais': 0, 'offert': false, 'erreur': true};
    maj();
  }

  // Poids estimé d'un produit : format × grammage × quantité du lot quand la fiche les donne, sinon 50 g
  static const _dim = {'a6': [0.105, 0.148], 'a5': [0.148, 0.21], 'a4': [0.21, 0.297], 'a3': [0.297, 0.42], 'a2': [0.42, 0.594], 'a1': [0.594, 0.841], 'a0': [0.841, 1.189], '10x15': [0.1, 0.15], '13x18': [0.13, 0.18], 'dl': [0.099, 0.21], 'cdv': [0.085, 0.055]};
  static double poidsDe(Map p) {
    final nom = _sans(p['produit'] ?? p['nom']);
    final m = RegExp(r'\b(a[0-6]|10x15|13x18|dl)\b').firstMatch(_sans(p['format'] ?? p['produit'] ?? p['nom']));
    final f = m?.group(1) ?? (RegExp(r'carte.*visite').hasMatch(nom) ? 'cdv' : null);
    final g = int.tryParse(RegExp(r'(\d{2,3})').firstMatch('${p['grammage'] ?? p['papier'] ?? ''}')?.group(1) ?? '') ?? (RegExp(r'carte|flyer|affiche').hasMatch(nom) ? 300 : 80);
    final n = num.tryParse('${p['qte']}') ?? num.tryParse(RegExp(r'(\d+)\s*ex').firstMatch('${p['format'] ?? ''}')?.group(1) ?? '') ?? 1;
    if (f == null || _dim[f] == null) return 0.05;
    final d = _dim[f]!;
    return r2(math.max(0.005, d[0] * d[1] * g / 1000 * n));
  }

  void ajouterProduit(Map p) {
    final pr = promoDe(p);
    final fam = '${p['famille'] ?? ''}';
    lignes.add(Ligne(
      ref: '${p['ref']}',
      nom: '${p['produit'] ?? p['nom']}${p['format'] != null && '${p['format']}'.isNotEmpty ? ' ${p['format']}' : ''}',
      cat: fam == 'support' || fam == 'ephemere' ? 'support' : fam == 'creation' ? 'creation' : 'atelier',
      type: fam == 'ephemere' ? 'ephemere' : '',
      prix: pr ?? (num.tryParse('${p['ttc']}') ?? 0).toDouble(),
      plein: (num.tryParse('${p['ttc']}') ?? 0).toDouble(),
      promo: pr != null,
      pa: (num.tryParse('${p['pa']}') ?? 0).toDouble(),
      poids: poidsDe(p),
      delai: int.tryParse('${p['delai']}') ?? 1,
    ));
    pq = '';
    maj();
    majLiv();
  }

  void ajouterLibre() {
    nLibre++;
    lignes.add(Ligne(ref: 'LIB${nLibre.toString().padLeft(4, '0')}', nom: '', libre: true));
    maj();
  }

  bool get etapeOk => etape == 1 ? (client != null || (neuf != null && (neuf!['nom'] ?? '').isNotEmpty && (neuf!['email'] ?? '').isNotEmpty)) : etape == 3 ? lignes.isNotEmpty && lignes.every((l) => l.total > 0 && l.qte > 0) : true;

  Future<void> suivant() async {
    if (!etapeOk || occupe) return;
    if (etape == 1 && neuf != null && client == null) {
      occupe = true;
      maj();
      final r = await Api.post('/api/clients-v2/admin', neuf!);
      occupe = false;
      if (!r.ok || r.json is! Map || r.json['client'] is! Map) {
        msg = '${(r.json is Map ? r.json['erreur'] : null) ?? 'Client non enregistré.'}';
        return maj();
      }
      client = r.json['client'] as Map;
      clients?.add(client!);
      neuf = null;
      siretMsg = '';
    }
    etape++;
    msg = '';
    if (etape == 4 && !paieTouche) profil = estPro ? 'pro' : 'particulier';
    maj();
    majLiv();
  }

  void precedent() {
    if (etape > 1) etape--;
    msg = '';
    maj();
  }

  void allerEtape(int n) {
    if (n <= etape) {
      etape = n;
      maj();
    }
  }

  void choisirClient(Map c) {
    client = c;
    neuf = null;
    fin = null;
    etape = 2;
    maj();
  }

  List<Map> siretRes = [];
  int siretChoix = -1;
  // un clic sur un bouton vert remplit la fiche du nouveau client (maquette 2.1-A)
  void prendreSiret(int i) {
    final e = siretRes[i], sg = (e['siege'] as Map?) ?? {};
    siretChoix = i;
    neuf!['nom'] = '${e['nom_complet'] ?? neuf!['nom'] ?? ''}';
    neuf!['siret'] = '${sg['siret'] ?? neuf!['siret']}';
    final t = _tvaDe(e['siren']);
    if (t.isNotEmpty) neuf!['tva'] = t;
    final adr = [sg['numero_voie'], sg['type_voie'], sg['libelle_voie']].where((x) => x != null && '$x'.isNotEmpty).join(' ');
    if (adr.isNotEmpty) neuf!['adresse'] = adr;
    if (sg['code_postal'] != null) neuf!['cp'] = '${sg['code_postal']}';
    if (sg['libelle_commune'] != null) neuf!['ville'] = '${sg['libelle_commune']}';
    siretMsg = 'Fiche remplie depuis l’annuaire officiel : vérifie les informations.';
    maj();
  }

  Future<void> chercherSiret(String v) async {
    neuf!['siret'] = v.trim();
    final s = v.replaceAll(RegExp(r'\s'), '');
    if (s.isEmpty) return;
    siretMsg = 'Recherche dans l’annuaire des entreprises…';
    maj();
    try {
      final r = await http.get(Uri.parse('https://recherche-entreprises.api.gouv.fr/search?q=${Uri.encodeComponent(s)}&limit=5')).timeout(const Duration(seconds: 15));
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      siretRes = [for (final x in (d['results'] as List? ?? [])) if (x is Map) x];
      siretChoix = -1;
      siretMsg = siretRes.isEmpty ? 'Introuvable dans l’annuaire : remplissez à la main.' : '';
    } catch (_) {
      siretMsg = 'Annuaire injoignable : remplissez à la main.';
    }
    maj();
  }

  // ——— fichiers ———
  static String poidsF(int o) => o < 1048576 ? '${math.max(1, (o / 1024).round())} Ko' : '${((o / 104857.6).round() / 10).toString().replaceAll('.', ',')} Mo';
  static String _formatMm(double w, double h) {
    final a = math.min(w, h), b = math.max(w, h);
    const f = [('A0', 841, 1189), ('A1', 594, 841), ('A2', 420, 594), ('A3', 297, 420), ('A4', 210, 297), ('A5', 148, 210), ('A6', 105, 148)];
    for (final x in f) {
      if ((x.$2 - a).abs() < 4 && (x.$3 - b).abs() < 4) return x.$1;
    }
    return '${w.round()} × ${h.round()} mm';
  }

  Future<String> _desc(String nom, Uint8List o) async {
    try {
      if (nom.toLowerCase().endsWith('.pdf')) {
        final d = await PdfDocument.openData(o);
        final p = d.pages.first, n = d.pages.length;
        final t = '${_formatMm(p.width * 25.4 / 72, p.height * 25.4 / 72)} · $n ${n > 1 ? 'pages' : 'page'} · ${poidsF(o.length)}';
        await d.dispose();
        return t;
      }
      final im = await decodeImageFromList(o);
      return '${nombre(im.width)} × ${nombre(im.height)} px · ${poidsF(o.length)}';
    } catch (_) {
      return poidsF(o.length);
    }
  }

  Future<void> ajouterFichiers(List<(String, Uint8List)> liste) async {
    ficMsg = '';
    for (final f in liste) {
      if (fics.length >= 10) {
        ficMsg = '10 fichiers maximum.';
        break;
      }
      if (!RegExp(r'\.(pdf|jpe?g|png)$', caseSensitive: false).hasMatch(f.$1)) {
        ficMsg = '« ${f.$1} » : format non accepté (PDF, JPG ou PNG).';
        continue;
      }
      final x = Fic(f.$1, f.$2, poidsF(f.$2.length), lignes.length == 1 ? lignes.first.nom : '');
      fics.add(x);
      _desc(f.$1, f.$2).then((d) {
        x.desc = d;
        maj();
      });
    }
    maj();
  }

  Future<void> choisirFichiers() async {
    final r = await FilePicker.platform.pickFiles(allowMultiple: true, type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'], withData: true);
    if (r == null) return;
    await ajouterFichiers([for (final f in r.files) if (f.bytes != null) (f.name, f.bytes!)]);
  }

  Future<void> photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 92);
    if (x == null) return;
    final n = x.name.toLowerCase().endsWith('.png') ? x.name : 'photo-${DateTime.now().millisecondsSinceEpoch}.jpg';
    await ajouterFichiers([(n, await x.readAsBytes())]);
  }

  // ——— envoi au serveur ———
  Map<String, dynamic> corps(String action) {
    final t = total, a = acompte, c = client ?? {};
    final avec = acompteMode != 'aucun' && a > 0 && !(action == 'encaisser' && a >= t);
    final p = pret;
    return {
      'action': action,
      'moyen': moyen,
      'client': {'numero': c['numero'], 'nom': c['nom'], 'prenom': c['prenom'], 'type': c['type'] ?? 'particulier', 'email': c['email'], 'telephone': c['telephone'], 'adresse': c['adresse'], 'cp': c['cp'], 'ville': c['ville']},
      'lignes': [for (final l in lignes) {'ref': l.refAff.isNotEmpty ? l.refAff : l.ref, 'type': l.type.isNotEmpty ? l.type : const {'support': 'support', 'creation': 'creation', 'atelier': 'impression'}[l.cat] ?? '', 'nom': l.nom.isEmpty ? 'Produit libre' : corrigerAccent(l.nom), 'qte': l.qte, 'prix': l.montant != null ? r2(l.montant! / l.qte) : l.prix, if (l.montant != null) 'montant': l.montant, 'paTtc': l.pa}],
      'remise': remisePro > 0 ? {'type': 'eur', 'valeur': remisePro} : {'type': 'aucune'},
      'acompte': avec
          ? {'actif': true, 'mode': acompteMode == 'pa' ? 'pa' : acompteMode == 'total' ? 'pct' : partieMode == 'pct' ? 'pct' : 'libre', 'valeur': acompteMode == 'total' ? 100 : _num(partie), 'moyens': moyen == 'virement' ? ['virement_instantane', 'cb'] : ['cb', 'virement_instantane']}
          : {'actif': false, 'mode': 'pa', 'valeur': 0},
      'livraison': {'mode': livMode, 'relais': livRelais, 'poidsKg': poids, 'lieu': Pc.lieu.value},
      'delai': livMode == 'retrait' ? 'Prêt le ${jourLong(p)}' : livMode == 'atelier' ? 'Livraison le ${jourLong(_plusOuvres(p, 1))}' : 'Point relais : 3 à 4 jours ouvrés après fabrication',
    };
  }

  static const libMoyen = {'lien': 'lien de paiement', 'don': 'don (produit offert)', 'cb': 'carte bancaire', 'especes': 'espèces', 'cheque': 'chèque', 'virement': 'virement', 'differe': 'facture à 30 jours', 'chorus': 'Chorus Pro'};

  String get libMoyenX => profil == 'pro' && moyen == 'virement' ? 'virement instantané' : libMoyen[moyen] ?? moyen;

  String question(String action) {
    final t = total, a = acompte;
    if (action == 'encaisser' && moyen == 'lien') return 'Envoyer le lien de paiement ($texteLien) à ${nomC(client)} ?\nLa commande part en Production dès que le client a payé.';
    if (action == 'encaisser' && moyen == 'don') return 'Enregistrer le don à ${benefDon.trim().isEmpty ? nomC(client) : benefDon.trim()} (valeur ${euros(t)}) ?\nRien n’est encaissé : un bon de don est créé en PDF.';
    if (action == 'devis') return editId != null ? 'Enregistrer et renvoyer le devis $editRef de ${euros(t)} à ${nomC(client)} ?' : 'Envoyer le devis de ${euros(t)} à ${nomC(client)} ?';
    if (a > 0 && a < t) return 'Demander l’acompte de ${euros(a)} à ${nomC(client)} ?\nIl reçoit une notification ou un mail ; la commande passe en production dès qu’il valide.';
    return 'Encaisser ${euros(t)} ($libMoyenX) ?\nLa facture est faite et la commande part en Production.';
  }

  Future<void> valider(String action) async {
    if (occupe) return;
    final t = total;
    if (action != 'devis' && moyen == 'cb' && t > 0 && t < 1) {
      msg = 'Carte : 1 € minimum (SumUp). Sous 1 €, le client règle en espèces.';
      return maj();
    }
    if (action == 'encaisser' && moyen == 'don') return _don();
    if (action == 'encaisser' && moyen == 'lien') return _lien();
    occupe = true;
    msg = '';
    maj();
    Rep r;
    final ed = editId;
    if (ed != null && action == 'devis') {
      // Devis rouvert : enregistré puis renvoyé au client (même chemin que la Gestion web)
      final m = await Api.post('/api/documents-v2/${Uri.encodeComponent(ed)}/modifier', corps(action));
      if (!m.ok) {
        r = m;
      } else {
        final env = await Api.post('/api/documents-v2/${Uri.encodeComponent(ed)}/envoyer', {});
        r = Rep(200, {'action': 'devis', 'document': (m.json is Map ? m.json['document'] : null) ?? {'id': ed, 'ref': editRef}, 'envoi': env.json is Map ? env.json : {'message': env.erreur}});
      }
    } else {
      r = await Api.post('/api/documents-v2/prise-commande', {...corps(action), if (ed != null) 'remplace': ed});
    }
    if (!r.ok || r.json is! Map) {
      occupe = false;
      msg = r.json is Map ? r.erreur : 'Enregistrement impossible.';
      return maj();
    }
    final j = r.json as Map, d = (j['document'] as Map?) ?? {}, e = j['envoi'] as Map?;
    var ficKo = '';
    if (fics.isNotEmpty) {
      final url = j['action'] == 'encaisser' && j['commandeId'] != null
          ? '/api/production-v2/commandes/${Uri.encodeComponent('${j['commandeId']}')}/fichiers'
          : d['id'] != null
              ? '/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/fichiers'
              : '';
      final err = url.isEmpty ? 'commande introuvable' : await Api.envoyerFichiers(url, [for (final x in fics) (x.nom, x.o, x.pour)]);
      if (err != null) ficKo = ' Attention : les fichiers ne sont pas partis ($err). Ajoute-les depuis Production.';
    }
    final ref = '${d['ref'] ?? ''}';
    if (j['action'] == 'devis') {
      final ac = d['acompteDemande'] is Map && d['acompteDemande']['actif'] == true;
      final ok = e != null && (e['mail'] == true || e['appli'] == true);
      fin = (
        titre: '${ac ? 'Acompte demandé · devis ' : 'Devis '}$ref envoyé',
        texte: ok ? 'Envoyé au client${e['mail'] == true ? ' par mail' : ''}${e['appli'] == true ? '${e['mail'] == true ? ' et' : ''} dans l’appli' : ''}.' : '${e?['message'] ?? 'Le client n’a pas pu être prévenu : envoyez-le depuis Devis.'}',
      );
    } else {
      fin = (titre: 'Facture $ref${d['statut'] == 'confirmee' ? ' encaissée' : ' faite'}', texte: 'La commande est dans Production. Le client la suit en temps réel ; un avis lui sera demandé à la fin.');
    }
    if (fics.isNotEmpty) fin = (titre: fin!.titre, texte: fin!.texte + (ficKo.isNotEmpty ? ficKo : ' ${fics.length} ${fics.length > 1 ? 'fichiers joints.' : 'fichier joint.'}'));
    if (d['id'] != null) Api.ouvrirPdf('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/pdf', ref.isEmpty ? 'document' : ref);
    _vider();
    occupe = false;
    maj();
  }

  // Lien de paiement : devis interne en attente ; payé, la commande part en Production (serveur liens-paiement.js)
  Future<void> _lien() async {
    final m = montantLien;
    if (m < 1) {
      msg = 'Le lien doit être d’au moins 1 € (minimum SumUp).';
      return maj();
    }
    occupe = true;
    msg = '';
    maj();
    final r = await Api.post('/api/documents-v2/prise-commande', {...corps('lien'), 'lien': {'montant': m, 'mail': lienMail, 'appli': lienAppli}, if (editId != null) 'remplace': editId});
    if (!r.ok || r.json is! Map) {
      occupe = false;
      msg = r.erreur;
      return maj();
    }
    final j = r.json as Map, d = (j['document'] as Map?) ?? {}, l = (j['lien'] as Map?) ?? {};
    if (fics.isNotEmpty && d['id'] != null) await Api.envoyerFichiers('/api/documents-v2/${Uri.encodeComponent('${d['id']}')}/fichiers', [for (final x in fics) (x.nom, x.o, x.pour)]);
    final env = l['envoi'] as Map?;
    lienFin = (titre: 'Lien de paiement envoyé', texte: env != null && (env['mail'] == true || env['appli'] == true) ? 'Envoyé${env['mail'] == true ? ' par e-mail' : ''}${env['appli'] == true ? '${env['mail'] == true ? ' et' : ''} dans l’appli' : ''}. Le client choisit : ${texteLien}.' : 'Pas envoyé (ni e-mail ni appli) : envoie-le par SMS ou montre le QR code.');
    lienChoisi = '${l['code'] ?? ''}';
    _vider();
    lienMt = '';
    lienAutre = '';
    occupe = false;
    Pc.lieu.value = 'liens';
    maj();
  }

  // Don : rien à encaisser, le bon de don (DON-0001…) est créé et s'ouvre en PDF
  Future<void> _don() async {
    final b = benefDon.trim().isEmpty ? nomC(client).trim() : benefDon.trim();
    if (lignes.isEmpty) {
      msg = 'Ajoute au moins un produit.';
      return maj();
    }
    if (b.isEmpty) {
      msg = 'Indique le bénéficiaire du don.';
      return maj();
    }
    occupe = true;
    msg = '';
    maj();
    final c = corps('encaisser');
    final r = await Api.post('/api/documents-v2/don', {...c, 'beneficiaire': b, 'motif': motifDon.trim(), 'lignes': [for (final (i, l) in (c['lignes'] as List).indexed) {...(l as Map), 'produit': lignes[i].nom}]});
    occupe = false;
    if (!r.ok || r.json is! Map) {
      msg = r.erreur;
      return maj();
    }
    final d = ((r.json as Map)['don'] as Map?) ?? {};
    var ficKo = '';
    if (fics.isNotEmpty && '${d['commandeId'] ?? ''}'.isNotEmpty) {
      final err = await Api.envoyerFichiers('/api/production-v2/commandes/${Uri.encodeComponent('${d['commandeId']}')}/fichiers', [for (final x in fics) (x.nom, x.o, x.pour)]);
      if (err != null) ficKo = ' Attention : les fichiers ne sont pas partis ($err). Ajoute-les depuis Production.';
    }
    fin = (titre: 'Don ${d['ref'] ?? ''} enregistré', texte: '$b · valeur ${euros((d['valeur'] as num?)?.toDouble() ?? total)}. La commande est dans Production ; le bon de don est dans Facturation › Dons.$ficKo');
    if (d['ref'] != null) Api.ouvrirPdf('/api/documents-v2/dons/${Uri.encodeComponent('${d['ref']}')}/pdf', 'Bon de don ${d['ref']}');
    _vider();
    benefDon = '';
    motifDon = '';
    maj();
  }

  void _vider() {
    etape = 1;
    editId = null;
    editRef = '';
    fics.clear();
    ficMsg = '';
    client = null;
    neuf = null;
    lignes.clear();
    nLibre = 0;
    refusRemise = false;
    livInfo = null;
    livMode = 'retrait';
    livRelais = 'client';
    profil = 'particulier';
    moyen = 'cb';
    acompteMode = 'aucun';
    partie = '';
    partieMode = 'eur';
    paieTouche = false;
    cq = '';
    pq = '';
  }

  void toutEffacer() {
    _vider();
    fin = null;
    msg = '';
    maj();
  }
}

// ======================================================================= écran
class PriseCommande extends StatefulWidget {
  final bool large;
  const PriseCommande({super.key, required this.large});
  @override
  State<PriseCommande> createState() => _PriseCommandeState();
}

class _PriseCommandeState extends State<PriseCommande> {
  final e = Pc.e;
  final _defile = ScrollController();

  @override
  void initState() {
    super.initState();
    e.addListener(_maj);
    Pc.lieu.addListener(_maj);
    if (e.clients == null) e.charger();
  }

  @override
  void dispose() {
    e.removeListener(_maj);
    Pc.lieu.removeListener(_maj);
    _defile.dispose();
    super.dispose();
  }

  int _vu = 0;
  void _maj() {
    if (!mounted) return;
    setState(() {});
    if (_vu != e.etape) {
      _vu = e.etape;
      if (_defile.hasClients) _defile.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Pc.lieu.value == 'live') return _EnLive(large: widget.large);
    if (Pc.lieu.value == 'liens') return _Liens(large: widget.large);
    return widget.large ? _grand() : _petit();
  }

  // ——————————————————— Chromebook
  Widget _grand() => Column(children: [
        _frise(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: SingleChildScrollView(controller: _defile, padding: const EdgeInsets.only(bottom: 90), child: _corps(true))),
              const SizedBox(width: 18),
              SizedBox(width: 286, child: _EnCours(e)),
            ]),
          ),
        ),
        _actions(),
      ]);

  Widget _frise() => Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: null,
        child: Row(children: [
          for (var i = 0; i < 5; i++) ...[
            if (i > 0) Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(color: i + 1 <= e.etape ? kV : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(3)))),
            InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: i + 1 <= e.etape ? () => e.allerEtape(i + 1) : null,
              child: Row(children: [
                _rondEtape(i + 1),
                const SizedBox(width: 8),
                Text(_etapes[i], style: texte(13, c: i + 1 < e.etape ? kVt : i + 1 == e.etape ? kN : kG2, w: i + 1 == e.etape ? FontWeight.w800 : FontWeight.w700)),
              ]),
            ),
          ],
        ]),
      );

  Widget _rondEtape(int k) {
    final fait = k < e.etape, on = k == e.etape;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? kN : fait ? kPale : kGrisBtn,
        border: fait ? Border.all(color: kV, width: 2) : null,
        boxShadow: on ? const [BoxShadow(color: Color(0x5979FF22), spreadRadius: 4)] : null,
      ),
      child: fait ? const Icon(Icons.check_rounded, size: 15, color: kVt) : Text('$k', style: titre(13, c: on ? kV : kG2)),
    );
  }

  static const _aides = ['', 'Le client est enregistré dans Clients (site et appli).', 'Les dates se calculent selon les produits.', 'Promos et remise pro appliquées automatiquement.', 'Le client reçoit la demande d’acompte dans l’appli ou par mail.'];

  Widget _actions() => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(children: [
          if (e.etape > 1) _BoutonB(_etapes[e.etape - 2], e.precedent, retour: true),
          const SizedBox(width: 12),
          Expanded(
            child: Text(e.etape < 5 ? _aides[e.etape] : 'Tout part sur le serveur : facture, production, suivi du client sur le site et l’appli.', textAlign: TextAlign.right, style: texte(12.5, c: kG, w: FontWeight.w600)),
          ),
          if (e.etape < 5) ...[const SizedBox(width: 12), _BoutonV('Suivant : ${_etapes[e.etape].toLowerCase()} →', e.etapeOk ? e.suivant : null, occupe: e.occupe)],
        ]),
      );

  // ——————————————————— Téléphone : plein écran
  Widget _petit() {
    final haut = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        Container(
          padding: EdgeInsets.fromLTRB(14, haut + 6, 14, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              BoutonRond(e.etape > 1 ? Icons.chevron_left_rounded : Icons.close_rounded, () => e.etape > 1 ? e.precedent() : Nav.aller('accueil'), taille: 36, aide: e.etape > 1 ? 'Étape d’avant' : 'Quitter'),
              const SizedBox(width: 10),
              Expanded(child: Text(e.editId != null ? 'Devis ${e.editRef}' : 'Prise de commande', style: titre(19), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ValueListenableBuilder<int>(valueListenable: Cloche.nonLues, builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, () => ouvrirClocheTel(context), taille: 36, badge: n, aide: 'Notifications')),
            ]),
            if (e.etape == 1) ...[const SizedBox(height: 8), const SegLieu(petit: true)],
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: Text.rich(TextSpan(children: [const TextSpan(text: 'Étape '), TextSpan(text: '${e.etape} sur 5', style: texte(12, w: FontWeight.w800)), TextSpan(text: ' · ${_etapes[e.etape - 1]}')]), style: texte(12, c: kG, w: FontWeight.w700))),
              if (e.etape < 5) Text('Ensuite : ${_etapes[e.etape].toLowerCase()}', style: texte(12, c: kG, w: FontWeight.w700)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(child: Container(height: 5, decoration: BoxDecoration(color: i + 1 < e.etape ? kV : i + 1 == e.etape ? kN : const Color(0xFFE1E7DC), borderRadius: BorderRadius.circular(9)))),
              ],
            ]),
          ]),
        ),
        Expanded(child: SingleChildScrollView(controller: _defile, padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), child: _corps(false))),
        if (e.etape < 5)
          Container(
            decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
            padding: EdgeInsets.fromLTRB(12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
            child: Row(children: [
              Expanded(
                child: InkWell(
                  onTap: _feuilleCommande,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(euros(e.total), style: titre(19)),
                    Row(children: [Text('TTC · voir la commande', style: texte(11.5, c: kG, w: FontWeight.w600)), const Icon(Icons.keyboard_arrow_up_rounded, size: 15, color: kG)]),
                  ]),
                ),
              ),
              _BoutonV('Suivant →', e.etapeOk ? e.suivant : null, occupe: e.occupe),
            ]),
          ),
      ]),
    );
  }

  void _feuilleCommande() => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (c) => Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + MediaQuery.of(c).padding.bottom), child: _EnCours(e)),
      );

  // ——————————————————— contenu de l'étape
  Widget _corps(bool large) {
    final w = switch (e.etape) { 1 => _client(large), 2 => _livraison(large), 3 => _produits(large), 4 => _paiement(), _ => _recap(large) };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (e.fin != null && e.etape == 1) ...[
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          decoration: BoxDecoration(color: kD, border: Border.all(color: const Color(0xFF79C043), width: 1.5), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('✓ ${e.fin!.titre}', style: titre(16)), Text(e.fin!.texte, style: texte(13.5, c: kVt))])),
            IconButton(onPressed: () => setState(() => e.fin = null), icon: const Icon(Icons.close_rounded, size: 18)),
          ]),
        ),
        const SizedBox(height: 14),
      ],
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Flexible(child: Text(_questions[e.etape - 1], style: titre(large ? 22 : 20))),
        if (large && e.etape == 2) ...[const SizedBox(width: 10), Flexible(child: Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(_fabrication, style: texte(13, c: kG, w: FontWeight.w600))))],
      ]),
      const SizedBox(height: 12),
      w,
      if (e.msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(e.msg, style: texte(14, c: _rouge, w: FontWeight.w700))),
    ]);
  }

  String get _fabrication => e.lignes.isEmpty ? 'Les dates s’affinent quand les produits sont choisis.' : 'Fabrication : ${e.delaiFab} jour${e.delaiFab > 1 ? 's' : ''} ouvré${e.delaiFab > 1 ? 's' : ''} (le plus long des produits)';

  // ——— 1 · Client
  Widget _client(bool large) {
    if (e.neuf != null) return _neuf(large);
    final m = _sans(e.cq).trim();
    final L = (e.clients ?? []).where((c) => m.isEmpty || _sans([c['numero'], c['entreprise'], c['nom'], c['prenom'], c['email'], c['telephone']].join(' ')).contains(m)).toList();
    final typeDe = (Map c) => '${c['type'] ?? 'particulier'}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Recherche(large ? 'Rechercher un client : nom, téléphone, e-mail, n° client…' : 'Nom, téléphone, e-mail…', e.cq, (v) => setState(() => e.cq = v)),
      const SizedBox(height: 12),
      if (e.clients == null)
        Padding(padding: const EdgeInsets.all(20), child: Text('Chargement des clients…', style: texte(14, c: kG)))
      else if (large)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final t in _types) ...[
            if (t != _types.first) const SizedBox(width: 10),
            Expanded(child: _colonneClients('${t.$2}s', L.where((c) => typeDe(c) == t.$1).toList())),
          ],
        ])
      else ...[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final t in _types) Padding(padding: const EdgeInsets.only(right: 6), child: _Puce(t.$1 == 'administration' ? 'Admin.' : '${t.$2}s', on: e.typeTel == t.$1, rond: true, onTap: () => setState(() => e.typeTel = t.$1))),
          ]),
        ),
        const SizedBox(height: 10),
        ...[
          for (final c in L.where((c) => typeDe(c) == e.typeTel).take(30))
            Padding(padding: const EdgeInsets.only(bottom: 8), child: _ClientTuile(e, c, carte: true)),
          if (!L.any((c) => typeDe(c) == e.typeTel)) Padding(padding: const EdgeInsets.all(12), child: Text('Aucun', style: texte(13, c: kG2))),
        ],
      ],
      const SizedBox(height: 12),
      InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => e.neuf = {'type': 'particulier', 'siret': ''}),
        child: Container(
          padding: const EdgeInsets.all(13),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFFF6FFF0), border: Border.all(color: const Color(0xFF79C043), width: 2), borderRadius: BorderRadius.circular(16)),
          child: Text(large ? '+ Client introuvable : nouveau client' : '+ Nouveau client', style: titre(14.5)),
        ),
      ),
    ]);
  }

  Widget _colonneClients(String t, List<Map> L) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(6, 2, 6, 6), child: Row(children: [Expanded(child: Text(t.toUpperCase(), style: etiquette(10.5))), Text('${L.length}', style: etiquette(10.5))])),
          if (L.isEmpty) Padding(padding: const EdgeInsets.all(6), child: Text('Aucun', style: texte(13, c: kG2))),
          for (final c in L.take(5)) _ClientTuile(e, c),
        ]),
      );

  Widget _neuf(bool large) {
    final n = e.neuf!, pro = n['type'] != 'particulier';
    final champs = [('nom', pro ? 'Raison sociale' : 'Nom'), if (!pro) ('prenom', 'Prénom'), ('email', 'E-mail (obligatoire)'), ('telephone', 'Téléphone')];
    return _Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Nouveau client', style: titre(17)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final t in _types) _Puce(t.$2, on: n['type'] == t.$1, rond: true, onTap: () => setState(() => n['type'] = t.$1))]),
        if (pro) ...[
          const SizedBox(height: 14),
          Text('SIRET (${n['type'] == 'association' ? 'facultatif' : 'obligatoire pour un pro et une administration'} : remplit le nom et l’adresse)', style: texte(12.5, c: kG, w: FontWeight.w700)),
          const SizedBox(height: 6),
          _Champ(key: ValueKey('siret${n['siret']}'), valeur: n['siret'] ?? '', aide: '14 chiffres, ou le nom de la structure', fin: (v) => e.chercherSiret(v)),
          if (e.siretRes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: PucesVertes(_annuPuces(e.siretRes), choisi: e.siretChoix, onTap: e.prendreSiret, ic: Icons.apartment_rounded)),
          if (e.siretMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(e.siretMsg, style: texte(13, c: kVt, w: FontWeight.w700))),
        ],
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final c in champs)
            SizedBox(
              width: large ? 300 : double.infinity,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.$2, style: texte(12.5, w: FontWeight.w700)),
                const SizedBox(height: 4),
                _Champ(key: ValueKey('${c.$1}${n['siret']}'), valeur: n[c.$1] ?? '', clavier: c.$1 == 'email' ? TextInputType.emailAddress : c.$1 == 'telephone' || c.$1 == 'cp' ? TextInputType.phone : null, change: (v) => setState(() => n[c.$1] = v)),
              ]),
            ),
        ]),
        const SizedBox(height: 10),
        SizedBox(width: large ? 610 : double.infinity, child: _AdresseMap(n, key: ValueKey('adr${n['siret']}${e.siretChoix}'), large: large, change: () => setState(() {}))),
        const SizedBox(height: 14),
        Align(alignment: Alignment.centerLeft, child: _BoutonB('Annuler', () => setState(() => e.neuf = null))),
      ]),
    );
  }

  // ——— 2 · Retrait ou livraison
  Widget _livraison(bool large) {
    final p = e.pret, liv = _plusOuvres(p, 1), r1 = _plusOuvres(p, 3), r2_ = _plusOuvres(p, 4);
    final prixRelais = e.lignes.isEmpty ? 'selon le poids' : e.livInfo?['attente'] == true ? '…' : e.offertLiv ? 'offert' : euros(e.fraisLivr);
    String court(DateTime d) => '${jourSeul(d)} ${d.day}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!large) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_fabrication, style: texte(13, c: kG, w: FontWeight.w600))),
      _Option(large, on: e.livMode == 'retrait', ic: Icons.storefront_outlined, t: 'Retrait à l’atelier', s: '3 rue de la Fragonnette, Chauché', d: 'Prêt le ${jourLong(p)} (estimé)', px: 'gratuit', onTap: () => _liv('retrait')),
      _Option(large, on: e.livMode == 'atelier', ic: Icons.local_shipping_outlined, t: 'Livraison par l’atelier', s: 'Gratuite sous 15 km et dans les communes desservies', d: 'Livrée le ${jourLong(liv)} (estimé)', px: 'gratuit', onTap: () => _liv('atelier')),
      _Option(large, on: e.livMode == 'relais', ic: Icons.location_on_outlined, t: 'Point relais Mondial Relay', s: 'Partout en France · poids estimé ${'${e.poids}'.replaceAll('.', ',')} kg', d: r1.month == r2_.month ? 'Entre le ${court(r1)} et le ${jourLong(r2_)}' : 'Entre le ${jourLong(r1)} et le ${jourLong(r2_)}', px: prixRelais, pxVert: e.lignes.isEmpty || e.offertLiv, onTap: () => _liv('relais')),
      if (e.livMode == 'relais') ...[
        const SizedBox(height: 6),
        Text('LE POINT RELAIS', style: etiquette(10.5)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Puce('Le client le choisit', s: 'il reçoit une notification ou un mail', on: e.livRelais == 'client', onTap: () => setState(() => e.livRelais = 'client')),
          _Puce('Je le choisis maintenant', s: 'avec le client, par code postal', on: e.livRelais == 'maintenant', onTap: () => setState(() => e.livRelais = 'maintenant')),
        ]),
        if (e.offertLiv) ...[const SizedBox(height: 12), _Info('Promo en cours : livraison en point relais offerte dès ${e.livInfo?['seuil'] ?? 10} € d’achat.')],
        if (e.livInfo?['trop'] == true) ...[const SizedBox(height: 12), _Info('Colis trop lourd pour un point relais : choisis le retrait ou la livraison par l’atelier.', jaune: true)],
      ],
    ]);
  }

  void _liv(String m) {
    e.livMode = m;
    e.maj();
    e.majLiv();
  }

  // ——— 3 · Produits et fichiers
  Widget _produits(bool large) {
    final m = _sans(e.pq).trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final T = m.isEmpty ? <Map>[] : (e.prods ?? []).where((p) {
      final t = _sans([p['ref'], p['produit'], p['nom'], p['format']].join(' '));
      return m.every(t.contains);
    }).take(6).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: _Recherche(large ? 'Rechercher un produit : flyers A5, cartes de visite, impression A4…' : 'Rechercher un produit…', e.pq, (v) => setState(() => e.pq = v), cle: 'pq${e.lignes.length}')),
        const SizedBox(width: 10),
        _BoutonB(large ? 'Produit libre' : 'Libre', e.ajouterLibre, ic: Icons.add_rounded, haut: 52),
      ]),
      if (T.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            for (final p in T)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => estAuM2(p) ? fenetreBache(context, e, p) : e.ajouterProduit(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: Row(children: [
                    Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '${p['produit'] ?? p['nom']}${p['format'] != null ? ' · ${p['format']}' : ''}  ', style: texte(14, w: FontWeight.w700)), TextSpan(text: '${p['ref']}', style: texte(12, c: kG))]))),
                    if (Pc.promoDe(p) != null) ...[
                      Text(euros(num.tryParse('${p['ttc']}')), style: texte(12.5, c: const Color(0xFF9AA394)).copyWith(decoration: TextDecoration.lineThrough)),
                      const SizedBox(width: 6),
                      Text(euros(Pc.promoDe(p)), style: titre(15, c: _promoRouge)),
                    ] else
                      Text(euros(num.tryParse('${p['ttc']}')), style: titre(15)),
                  ]),
                ),
              ),
          ]),
        ),
      const SizedBox(height: 12),
      if (e.lignes.isEmpty)
        _Carte(child: Padding(padding: const EdgeInsets.all(8), child: Text('Aucun produit : recherchez-en un ou ajoutez un produit libre.', textAlign: TextAlign.center, style: texte(14, c: const Color(0xFF9AA394))))),
      for (var i = 0; i < e.lignes.length; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: _LigneTuile(e, i, large)),
      if (e.lignes.isNotEmpty) _remises(),
      const SizedBox(height: 14),
      _Fichiers(e, large),
    ]);
  }

  Widget _remises() => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        if (e.gainPromo > 0) Text('Promos de la Gestion appliquées : − ${euros(e.gainPromo)}', textAlign: TextAlign.right, style: texte(13, c: _promoRouge, w: FontWeight.w700)),
        if (e.estPro)
          e.refusRemise
              ? Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('Remise ${_libT[e.typeC]!.toLowerCase()} refusée · ', style: texte(13, w: FontWeight.w700)),
                  InkWell(onTap: () => setState(() => e.refusRemise = false), child: Text('la remettre', style: texte(13, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline, decorationColor: kV, decorationThickness: 3))),
                ])
              : Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Flexible(child: Text('Remise ${_libT[e.typeC]!.toLowerCase()} ${e.pctR} % (hors produits en promo) : − ${euros(e.remisePro)}', textAlign: TextAlign.right, style: texte(13, c: kVt, w: FontWeight.w700))),
                  InkWell(onTap: () => setState(() => e.refusRemise = true), child: const Padding(padding: EdgeInsets.only(left: 6), child: Text('×', style: TextStyle(color: _rouge, fontSize: 17, fontWeight: FontWeight.w800)))),
                ]),
      ]);

  // ——— 4 · Paiement
  Widget _paiement() {
    final pa = e.paSupport, t = e.total;
    final moyens = e.profil == 'pro'
        ? [('cb', 'Carte bancaire', ''), ('lien', 'Lien de paiement', 'le client paie à distance'), ('virement', 'Virement instantané', ''), ('differe', 'Facture à 30 jours', 'compte différé'), ('cheque', 'Chèque', ''), if (e.typeC == 'administration') ('chorus', 'Chorus Pro', ''), ('don', 'Don', 'produit offert')]
        : [('cb', 'Carte bancaire', ''), ('lien', 'Lien de paiement', 'le client paie à distance'), ('especes', 'Espèces', ''), ('cheque', 'Chèque', ''), ('virement', 'Virement', ''), ('don', 'Don', 'produit offert')];
    final don = e.moyen == 'don' || e.moyen == 'lien', lien = e.moyen == 'lien';
    final prevenir = !don && (e.acompteMode != 'aucun' || (e.livMode == 'relais' && e.livRelais == 'client'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('MODE DE PAIEMENT', style: etiquette(10.5)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _Puce('Particulier', on: e.profil == 'particulier', onTap: () => _profil('particulier')),
        _Puce('Pro', s: 'association, administration', on: e.profil == 'pro', onTap: () => _profil('pro')),
      ]),
      const SizedBox(height: 16),
      Text('MOYEN DE PAIEMENT', style: etiquette(10.5)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final m in moyens) _Puce(m.$2, s: m.$3.isEmpty ? null : m.$3, on: e.moyen == m.$1, onTap: () => setState(() { e.moyen = m.$1; if (m.$1 == 'don' || m.$1 == 'lien') e.acompteMode = 'aucun'; }))]),
      if (lien) ...[
        const SizedBox(height: 16),
        Text('CE QUE LE CLIENT PEUT PAYER', style: etiquette(10.5)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (pa > 0) _Puce('Acompte ou totalité', s: 'au choix du client · acompte ${euros(math.min(pa, t))}', on: e.mtLien == 'pa', onTap: () => setState(() => e.lienMt = 'pa')),
          _Puce('Autre acompte ou totalité', s: 'au choix du client · acompte à saisir', on: e.mtLien == 'autre', onTap: () => setState(() => e.lienMt = 'autre')),
          _Puce('La totalité seulement', s: euros(t), on: e.mtLien == 'total', onTap: () => setState(() => e.lienMt = 'total')),
        ]),
        if (e.mtLien == 'autre') ...[const SizedBox(height: 10), SizedBox(width: 160, child: _Champ(valeur: e.lienAutre, aide: 'Acompte en €', clavier: const TextInputType.numberWithOptions(decimal: true), droite: true, change: (v) => setState(() => e.lienAutre = v)))],
        const SizedBox(height: 16),
        Text('ENVOYER LE LIEN PAR', style: etiquette(10.5)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Puce('E-mail', s: '${(e.client ?? {})['email'] ?? ''}'.isEmpty ? 'pas d’e-mail sur la fiche' : '${e.client!['email']}', on: e.lienMail, onTap: () => setState(() => e.lienMail = !e.lienMail)),
          _Puce('Notification', s: 's’il a l’appli Atelier Mika', on: e.lienAppli, onTap: () => setState(() => e.lienAppli = !e.lienAppli)),
        ]),
        const SizedBox(height: 10),
        _Info('Le client reçoit une invitation (notification ou e-mail), relit sa commande et choisit : l’acompte ou la totalité. SMS et QR code : juste après, dans l’onglet Liens.'),
      ],
      if (e.moyen == 'don') ...[
        const SizedBox(height: 14),
        Text('BÉNÉFICIAIRE DU DON', style: etiquette(10.5)),
        const SizedBox(height: 6),
        _Champ(valeur: e.benefDon, aide: e.nomC(e.client).isEmpty ? 'Association, école, personne…' : e.nomC(e.client), change: (v) => e.benefDon = v),
        const SizedBox(height: 10),
        Text('MOTIF (FACULTATIF)', style: etiquette(10.5)),
        const SizedBox(height: 6),
        _Champ(valeur: e.motifDon, aide: 'Ex. : lot pour la tombola de l’école', change: (v) => e.motifDon = v),
        const SizedBox(height: 10),
        _Info('Produit offert : rien n’est encaissé. Un bon de don (DON-0001…) est créé en PDF avec les produits et leur valeur.'),
      ],
      if (e.moyen == 'cb' && t > 0 && t < 1) ...[const SizedBox(height: 10), _Info('Carte : 1 € minimum (SumUp). Sous 1 €, le client règle en espèces.', jaune: true)],
      if (!don) ...[
      const SizedBox(height: 16),
      Text('ACOMPTE', style: etiquette(10.5)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _Puce('Sans acompte', s: 'tout se règle à l’encaissement', on: e.acompteMode == 'aucun', onTap: () => setState(() => e.acompteMode = 'aucun')),
        if (pa > 0) _Puce('Prix d’achat du support de com’', s: '${euros(pa)} · ce que coûte le support', on: e.acompteMode == 'pa', onTap: () => setState(() => e.acompteMode = 'pa')),
        _Puce('La totalité', s: euros(t), on: e.acompteMode == 'total', onTap: () => setState(() => e.acompteMode = 'total')),
        _Puce('Une partie', s: e.acompteMode == 'partie' && e.acompte > 0 ? euros(e.acompte) : 'montant ou pourcentage', on: e.acompteMode == 'partie', onTap: () => setState(() => e.acompteMode = 'partie')),
      ]),
      if (e.acompteMode == 'partie') ...[
        const SizedBox(height: 10),
        Row(children: [
          SizedBox(width: 110, child: _Champ(valeur: e.partie, aide: e.partieMode == 'pct' ? '30' : '20,00', droite: true, gras: true, clavier: const TextInputType.numberWithOptions(decimal: true), change: (v) => setState(() => e.partie = v))),
          const SizedBox(width: 8),
          _Puce('€', on: e.partieMode == 'eur', onTap: () => setState(() => e.partieMode = 'eur')),
          const SizedBox(width: 8),
          _Puce('%', on: e.partieMode == 'pct', onTap: () => setState(() => e.partieMode = 'pct')),
        ]),
      ],
      ],
      if (prevenir) ...[
        const SizedBox(height: 14),
        _Info.riche([
          TextSpan(text: 'Le client reçoit une notification dans l’appli, ou un mail', style: texte(13.5, w: FontWeight.w800)),
          TextSpan(text: ', pour ${[if (e.acompteMode != 'aucun') 'payer l’acompte de ${euros(e.acompte)}', if (e.livMode == 'relais' && e.livRelais == 'client') 'choisir son point relais'].join(' et ')}. La commande passe en production dès qu’il valide.'),
        ]),
      ],
    ]);
  }

  void _profil(String p) => setState(() {
        e.profil = p;
        e.paieTouche = true;
        e.moyen = 'cb';
      });

  // ——— 5 · Récapitulatif
  Widget _recap(bool large) {
    final t = e.total, a = e.acompte, p = e.pret;
    final lv = e.livMode == 'retrait'
        ? 'Retrait à l’atelier · prêt le ${jourLong(p)}'
        : e.livMode == 'atelier'
            ? 'Livraison par l’atelier · le ${jourLong(_plusOuvres(p, 1))}'
            : 'Point relais · ${e.livRelais == 'client' ? 'choisi par le client' : 'choisi'} · ${e.fraisLivr > 0 ? euros(e.fraisLivr) : 'offert'}';
    Widget L(String k, String v) => Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEEF1EA)))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 2, child: Text(k, style: texte(13, c: kG))),
            const SizedBox(width: 12),
            Expanded(flex: 3, child: Text(v, textAlign: TextAlign.right, style: texte(13, w: FontWeight.w700))),
          ]),
        );
    final enc = e.moyen == 'lien' ? 'Envoyer le lien · ${e.texteLien}' : e.moyen == 'don' ? 'Enregistrer le don' : a > 0 && a < t ? 'Demander l’acompte de ${euros(a)}' : 'Encaisser ${euros(a > 0 ? a : t)}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Carte(
        pad: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          L('Client', '${e.nomC(e.client).isEmpty ? e.nomN : e.nomC(e.client)} · ${_libT[e.typeC]}'),
          L('Retrait ou livraison', lv),
          L('Lieu de la prise de commande', Pc.lieu.value == 'atelier' ? 'à l’atelier' : 'chez le client'),
          for (final l in e.lignes) L('${l.nom.isEmpty ? 'Produit libre' : l.nom} × ${l.qte}', euros(l.total)),
          if (e.fics.isNotEmpty) L('Fichiers', e.fics.map((x) => x.nom).join('\n')),
          if (e.remisePro > 0) L('Remise ${_libT[e.typeC]!.toLowerCase()} ${e.pctR} %', '− ${euros(e.remisePro)}'),
          if (e.estPro && e.moyen == 'differe') L('Remise ${_libT[e.typeC]!.toLowerCase()} ${e.pctR} %', 'sur la facture du mois'),
          if (e.livMode == 'relais') L('Livraison point relais', e.fraisLivr > 0 ? euros(e.fraisLivr) : 'offerte'),
          const SizedBox(height: 6),
          Row(children: [Expanded(child: Text('Total TTC', style: titre(24))), Text(euros(t), style: titre(24))]),
          Align(alignment: Alignment.centerRight, child: Text('dont TVA ${euros(t - t / 1.2)} · ${euros(t / 1.2)} HT', style: texte(12, c: kG))),
          L('Paiement', e.moyen == 'lien' ? 'Lien de paiement · ${e.texteLien}${e.montantLien < t - 0.005 ? ', au choix du client' : ''}' : e.moyen == 'don' ? 'Don · rien à encaisser${e.benefDon.trim().isNotEmpty ? ' · ${e.benefDon.trim()}' : ''}' : '${e.profil == 'pro' ? 'Pro' : 'Particulier'} · ${e.libMoyenX}'),
          if (a > 0) L('Acompte demandé', '${euros(a)} · reste ${euros(t - a)}'),
        ]),
      ),
      const SizedBox(height: 14),
      Flex(direction: large ? Axis.horizontal : Axis.vertical, crossAxisAlignment: CrossAxisAlignment.start, children: [
        _fin(large, _BoutonB(e.editId != null ? 'Enregistrer et renvoyer le devis' : 'Devis', () => _confirmer('devis'), ic: Icons.description_outlined, haut: 56, plein: true), 'Envoyé au client (appli ou mail). Il reste modifiable dans Devis tant que le client ne l’a pas validé.'),
        SizedBox(width: 12, height: 10),
        _fin(large, _BoutonV(enc, () => _confirmer('encaisser'), ic: e.moyen == 'lien' ? Icons.link_rounded : e.moyen == 'don' ? Icons.volunteer_activism_outlined : Icons.euro_rounded, haut: 56, plein: true, occupe: e.occupe), e.moyen == 'lien' ? 'La commande part en Production dès que le client a payé. Tu reçois une notification « Lien payé ».' : e.moyen == 'don' ? 'Rien n’est encaissé : le bon de don est créé en PDF.' : '${a > 0 && a < t ? 'La commande passe en production dès que le client paie l’acompte.' : 'Crée la facture et lance la production.'} Le client suit sa commande en temps réel ; un avis lui est demandé à la fin.'),
      ]),
    ]);
  }

  Widget _fin(bool large, Widget b, String aide) {
    final c = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [b, if (large) Padding(padding: const EdgeInsets.fromLTRB(2, 6, 2, 0), child: Text(aide, style: texte(11.5, c: kG)))]);
    return large ? Expanded(child: c) : c;
  }

  Future<void> _confirmer(String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Expanded(child: Text(action == 'devis' ? 'Envoyer le devis' : 'Valider la commande', style: titre(19)))]),
        content: Text(e.question(action), style: texte(14.5)),
        actions: [
          BoutonM('Annuler', () => Navigator.pop(c, false)),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), onPressed: () => Navigator.pop(c, true), child: Text('Confirmer', style: titre(14.5))),
        ],
      ),
    );
    if (ok == true) await e.valider(action);
  }
}

// ======================================================================= morceaux
/// À l'atelier / Chez le client / En live (barre du haut sur Chromebook, en haut de l'étape 1 sur téléphone)
class SegLieu extends StatelessWidget {
  final bool petit;
  const SegLieu({super.key, this.petit = false});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: Pc.lieu,
        builder: (_, l, __) => Container(
          padding: EdgeInsets.all(petit ? 3 : 4),
          decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: petit ? MainAxisSize.max : MainAxisSize.min, children: [
            for (final o in const [('atelier', 'À l’atelier'), ('client', 'Chez le client'), ('live', 'En live'), ('liens', 'Liens')])
              _segBtn(o.$1, o.$2, l == o.$1),
          ]),
        ),
      );

  Widget _segBtn(String k, String t, bool on) {
    final w = InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: () => Pc.lieu.value = k,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: petit ? 6 : 14, vertical: petit ? 7 : 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: on ? kV : Colors.transparent, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (k == 'live') ...[Container(width: 8, height: 8, decoration: const BoxDecoration(color: kV, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x4D79FF22), spreadRadius: 4)])), const SizedBox(width: 7)],
          Text(t, style: texte(petit ? 12 : 12.5, c: on ? kN : kG, w: FontWeight.w800)),
        ]),
      ),
    );
    return petit ? Expanded(child: w) : w;
  }
}

/// La carte noire « Commande en cours »
class _EnCours extends StatelessWidget {
  final Pc e;
  const _EnCours(this.e);
  @override
  Widget build(BuildContext context) {
    final n = e.etape;
    Widget l(IconData ic, bool fait, String t, [String? s, bool vert = false]) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(ic, size: 17, color: fait ? kV : const Color(0xFF4D564A)),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [TextSpan(text: t, style: texte(13, c: fait ? kN : kG, w: fait ? FontWeight.w700 : FontWeight.w600)), if (s != null) TextSpan(text: '\n$s', style: texte(13, c: vert ? kVt : kG, w: FontWeight.w600))]),
              ),
            ),
          ]),
        );
    final nomCl = e.client != null ? e.nomC(e.client) : e.nomN;
    final nbF = e.fics.length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('Commande en cours', style: titre(16, c: kN)),
        const SizedBox(height: 10),
        nomCl.isNotEmpty || e.neuf != null ? l(Icons.person_outline_rounded, true, nomCl.isEmpty ? 'Nouveau client' : nomCl, '${_libT[e.typeC]}${e.client?['numero'] != null ? ' · n° ${e.client!['numero']}' : ''}') : l(Icons.person_outline_rounded, false, 'Pas encore de client'),
        n > 2 || e.livMode != 'retrait'
            ? l(e.livMode == 'relais' ? Icons.location_on_outlined : e.livMode == 'atelier' ? Icons.local_shipping_outlined : Icons.storefront_outlined, true,
                const {'retrait': 'Retrait à l’atelier', 'atelier': 'Livraison par l’atelier', 'relais': 'Point relais Mondial Relay'}[e.livMode]!, e.livMode == 'relais' ? (e.livRelais == 'client' ? 'choisi par le client' : 'choisi maintenant') : null)
            : l(Icons.location_on_outlined, false, 'Retrait ou livraison à choisir'),
        e.lignes.isNotEmpty ? l(Icons.inventory_2_outlined, true, '${e.lignes.length} produit${e.lignes.length > 1 ? 's' : ''}', nbF > 0 ? '● $nbF ${nbF > 1 ? 'fichiers joints' : 'fichier joint'}' : null, true) : l(Icons.inventory_2_outlined, false, 'Aucun produit'),
        n >= 4 ? l(Icons.account_balance_wallet_outlined, true, '${e.profil == 'pro' ? 'Pro' : 'Particulier'} · ${e.libMoyenX}', e.acompteMode == 'aucun' ? 'sans acompte' : e.acompteMode == 'partie' && e.partieMode == 'pct' ? 'acompte ${e.partie} %' : 'acompte ${euros(e.acompte)}') : l(Icons.account_balance_wallet_outlined, false, 'Paiement à choisir'),
        Container(height: 1.5, color: const Color(0xFFEEF1EB), margin: const EdgeInsets.only(bottom: 10)),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [Expanded(child: Text('Total', style: titre(24, c: kN))), Text(euros(e.total), style: titre(24, c: kN))]),
        Align(alignment: Alignment.centerRight, child: Text('TTC${e.acompte > 0 ? ' · acompte ${euros(e.acompte)}' : ''}', style: texte(12, c: kG, w: FontWeight.w600))),
      ]),
    );
  }
}

class _ClientTuile extends StatelessWidget {
  final Pc e;
  final Map c;
  final bool carte;
  const _ClientTuile(this.e, this.c, {this.carte = false});
  @override
  Widget build(BuildContext context) {
    final on = e.client != null && '${e.client!['numero'] ?? e.client!['id']}' == '${c['numero'] ?? c['id']}';
    final nom = e.nomC(c);
    final ini = nom.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).take(2).map((x) => x[0]).join().toUpperCase();
    return InkWell(
      borderRadius: BorderRadius.circular(carte ? 14 : 12),
      onTap: () => e.choisirClient(c),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: carte ? 10 : 6, vertical: carte ? 9 : 7),
        decoration: BoxDecoration(
          color: on ? kNonLu : carte ? Colors.white : null,
          borderRadius: BorderRadius.circular(carte ? 14 : 12),
          border: carte ? Border.all(color: on ? kN : kBord, width: on ? 2 : 1.5) : on ? Border.all(color: kV, width: 2) : null,
        ),
        child: Row(children: [
          Container(width: 34, height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(11)), child: Text(ini.isEmpty ? '?' : ini, style: titre(12.5, c: kV))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nom, style: texte(13, w: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
              Text('${c['ville'] ?? c['email'] ?? c['telephone'] ?? ''}', style: texte(11.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (on && carte) const Icon(Icons.check_rounded, size: 20, color: kN),
        ]),
      ),
    );
  }
}

class _LigneTuile extends StatelessWidget {
  final Pc e;
  final int i;
  final bool large;
  const _LigneTuile(this.e, this.i, this.large);
  @override
  Widget build(BuildContext context) {
    final l = e.lignes[i];
    if (l.libre || l.montant != null) return _libre(context, l);
    final icone = Container(width: 40, height: 40, decoration: BoxDecoration(color: kPale, borderRadius: BorderRadius.circular(12)), child: Icon(l.cat == 'creation' ? Icons.edit_outlined : l.cat == 'support' ? Icons.campaign_outlined : Icons.inventory_2_outlined, size: 19, color: kN));
    final tag = _Tag(_cats.firstWhere((c) => c.$1 == l.cat).$2, l.cat);
    final infos = l.libre
        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _Champ(key: ValueKey('n${l.ref}'), valeur: l.nom, aide: 'Désignation', change: (v) => l.nom = corrigerAccent(v), fin: (_) => e.maj()),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final c in _cats) InkWell(onTap: () { l.cat = c.$1; e.maj(); }, child: _Tag(c.$2, c.$1, on: l.cat == c.$1))]),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [TextSpan(text: l.nom, style: texte(14, w: FontWeight.w700)), if (l.promo) WidgetSpan(alignment: PlaceholderAlignment.middle, child: Container(margin: const EdgeInsets.only(left: 6), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: _promoRouge, borderRadius: BorderRadius.circular(99)), child: Text('promo', style: texte(10, c: Colors.white, w: FontWeight.w800))))])),
            const SizedBox(height: 2),
            Row(children: [Text(l.ref, style: texte(12, c: kG)), const SizedBox(width: 6), tag]),
          ]);
    final qte = _Quantite(l.qte, (q) {
      l.qte = q;
      e.maj();
      e.majLiv();
    });
    final prix = Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
      if (l.promo) Text(euros(l.plein * l.qte), style: texte(11.5, c: const Color(0xFF9AA394)).copyWith(decoration: TextDecoration.lineThrough)),
      if (l.libre && l.qte > 1) Text('total ${euros(l.prix * l.qte)}', style: texte(11.5, c: kG, w: FontWeight.w700)),
      if (l.libre)
        Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 88, child: _Champ(key: ValueKey('p${l.ref}'), valeur: l.prix > 0 ? l.prix.toStringAsFixed(2).replaceAll('.', ',') : '', aide: '0,00', droite: true, gras: true, clavier: const TextInputType.numberWithOptions(decimal: true), fin: (v) { l.prix = r2(_num(v)); e.maj(); e.majLiv(); })),
          const SizedBox(width: 5),
          Text('€', style: titre(14)),
        ])
      else
        Text(euros(l.prix * l.qte), style: titre(16)),
    ]);
    final suppr = InkWell(onTap: () { e.lignes.removeAt(i); e.maj(); e.majLiv(); }, child: const Padding(padding: EdgeInsets.all(4), child: Text('×', style: TextStyle(color: _rouge, fontSize: 18, fontWeight: FontWeight.w800))));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: large
          ? Row(children: [icone, const SizedBox(width: 12), Expanded(child: infos), const SizedBox(width: 12), qte, const SizedBox(width: 14), ConstrainedBox(constraints: const BoxConstraints(minWidth: 86), child: prix), const SizedBox(width: 8), suppr])
          : Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [icone, const SizedBox(width: 12), Expanded(child: infos), suppr]),
              const SizedBox(height: 8),
              Padding(padding: const EdgeInsets.only(left: 52), child: Row(children: [qte, const Spacer(), prix])),
            ]),
    );
  }

  // Maquette 2.2-F (24/12/2026) : ligne libre (ou bâche) — réf., désignation, quantité, prix d'achat HT et total TTC pour toute la quantité
  Widget _libre(BuildContext context, Ligne l) {
    final n = l.qte, les = n > 1 ? 'pour les $n' : 'pour 1';
    final paHt = l.paHtTot > 0 ? l.paHtTot : (l.pa > 0 ? r2(l.pa * n / 1.2) : 0.0);
    final tot = l.total, ht = r2(tot / 1.2), tva = r2(tot - ht);
    Widget cadre(String lib, Widget w, {bool fort = false}) => Container(
          padding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
          decoration: BoxDecoration(boxShadow: fort ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null, color: Colors.white, border: Border.all(color: fort ? kN : kBord, width: fort ? 2 : 1.5), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [Text(lib, style: texte(11.5, c: kG, w: FontWeight.w600)), const SizedBox(height: 3), w]),
        );
    final refC = cadre('Réf. (facultatif)', _Champ(key: ValueKey('r${l.ref}'), valeur: l.refAff.isNotEmpty ? l.refAff : (RegExp(r'^LIB\d+$').hasMatch(l.ref) ? '' : l.ref), aide: '—', change: (v) => l.refAff = v.trim().toUpperCase()));
    final desC = cadre('Désignation', _Champ(key: ValueKey('n${l.ref}'), valeur: l.nom, aide: 'ex. Bâche 280 × 80 cm', change: (v) => l.nom = corrigerAccent(v), fin: (_) => e.maj()));
    final qteC = cadre('Quantité', _Quantite(n, (q) {
      l.qte = q;
      l.recalc();
      e.maj();
      e.majLiv();
    }));
    final paC = cadre('Prix d’achat HT · $les', Row(children: [
      Expanded(child: _Champ(key: ValueKey('a${l.ref}$n'), valeur: paHt > 0 ? paHt.toStringAsFixed(2).replaceAll('.', ',') : '', aide: '0,00', clavier: const TextInputType.numberWithOptions(decimal: true), fin: (v) { l.paHtTot = r2(_num(v)); l.pa = 0; l.recalc(); e.maj(); })),
      Text(' €', style: titre(14)),
    ]));
    final ttcC = cadre('Total TTC · $les', Row(children: [
      Expanded(child: _Champ(key: ValueKey('t${l.ref}$n'), valeur: tot > 0 ? tot.toStringAsFixed(2).replaceAll('.', ',') : '', aide: '0,00', gras: true, clavier: const TextInputType.numberWithOptions(decimal: true), fin: (v) { final m = r2(_num(v)); l.montant = m > 0 ? m : null; if (l.montant == null) l.prix = 0; l.recalc(); e.maj(); e.majLiv(); })),
      Text(' €', style: titre(15)),
    ]), fort: true);
    final calc = Container(
      padding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
      decoration: BoxDecoration(color: kFond, border: Border.all(color: const Color(0xFF9AA394)), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [Expanded(child: Text('Total HT', style: texte(13))), Text(euros(ht), style: titre(13.5))]),
        Row(children: [Expanded(child: Text('TVA 20 %', style: texte(13))), Text(euros(tva), style: titre(13.5))]),
      ]),
    );
    final tete = Row(children: [
      Container(width: 36, height: 36, decoration: BoxDecoration(color: kPale, borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.edit_outlined, size: 18, color: kN)),
      const SizedBox(width: 10),
      Text(l.libre ? 'Produit libre' : 'Sur mesure', style: titre(15)),
      const SizedBox(width: 10),
      Expanded(child: Wrap(spacing: 6, runSpacing: 6, children: [for (final c in _cats) InkWell(onTap: () { l.cat = c.$1; e.maj(); }, child: _Tag(c.$2, c.$1, on: l.cat == c.$1))])),
      InkWell(onTap: () { e.lignes.removeAt(i); e.maj(); e.majLiv(); }, child: const Padding(padding: EdgeInsets.all(4), child: Text('×', style: TextStyle(color: _rouge, fontSize: 20, fontWeight: FontWeight.w800)))),
    ]);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        tete,
        const SizedBox(height: 10),
        if (large) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 2, child: refC), const SizedBox(width: 8), Expanded(flex: 6, child: desC), const SizedBox(width: 8), qteC]),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: paC), const SizedBox(width: 8), Expanded(flex: 3, child: ttcC), const SizedBox(width: 8), Expanded(flex: 3, child: calc)]),
        ] else ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: refC), const SizedBox(width: 8), qteC]),
          const SizedBox(height: 8),
          desC,
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: paC), const SizedBox(width: 8), Expanded(child: ttcC)]),
          const SizedBox(height: 8),
          calc,
        ],
      ]),
    );
  }
}

class _Quantite extends StatelessWidget {
  final int q;
  final ValueChanged<int> change;
  const _Quantite(this.q, this.change);
  @override
  Widget build(BuildContext context) {
    Widget b(String t, VoidCallback? f) => InkWell(
          customBorder: const CircleBorder(),
          onTap: f,
          child: Container(width: 30, height: 30, alignment: Alignment.center, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Text(t, style: titre(16, c: f == null ? kG2 : kN))),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        b('−', q > 1 ? () => change(q - 1) : null),
        InkWell(
          onTap: () async {
            final c = TextEditingController(text: '$q');
            final v = await showDialog<int>(
              context: context,
              builder: (d) => AlertDialog(
                backgroundColor: Colors.white,
                title: Text('Quantité', style: titre(19)),
                content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number, style: titre(20), onSubmitted: (s) => Navigator.pop(d, int.tryParse(s))),
                actions: [FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), onPressed: () => Navigator.pop(d, int.tryParse(c.text)), child: Text('OK', style: titre(14)))],
              ),
            );
            if (v != null && v > 0) change(v);
          },
          child: ConstrainedBox(constraints: const BoxConstraints(minWidth: 40), child: Text('$q', textAlign: TextAlign.center, style: titre(14))),
        ),
        b('+', () => change(q + 1)),
      ]),
    );
  }
}

class _Fichiers extends StatelessWidget {
  final Pc e;
  final bool large;
  const _Fichiers(this.e, this.large);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const TraitVert(h: 16),
            const SizedBox(width: 8),
            Text('Fichiers de la commande', style: titre(16)),
            if (e.fics.isNotEmpty) ...[const SizedBox(width: 8), Pastille(e.fics.length, inverse: true)],
            const Spacer(),
            if (large) Text('Ils partent avec la commande en Production', style: texte(12, c: kG)),
          ]),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFFF6FFF0), border: Border.all(color: const Color(0xFF79C043), width: 2), borderRadius: BorderRadius.circular(14)),
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 8, children: [
              const Icon(Icons.upload_rounded, size: 22, color: kN),
              Text(large ? 'PDF, JPG ou PNG · 10 fichiers maximum · une clé USB ou un mail du client, ça marche aussi' : 'PDF, JPG ou PNG · 10 max.', style: texte(13, w: FontWeight.w700)),
              _petitBouton('Choisir', Icons.folder_open_outlined, true, e.choisirFichiers),
              _petitBouton('Photo', Icons.photo_camera_outlined, false, e.photo),
              if (large) BoutonsTelephone(petit: true, libelle: 'Prise de commande${e.client != null ? ' · ${e.client!['nom'] ?? ''}' : ''}', recu: (n, b) => e.ajouterFichiers([(n, b)])),   // 2.2-H
            ]),
          ),
          if (e.ficMsg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(e.ficMsg, style: texte(13.5, c: _rouge, w: FontWeight.w700))),
          for (var i = 0; i < e.fics.length; i++) _fic(context, i),
        ]),
      );

  Widget _petitBouton(String t, IconData ic, bool noir, VoidCallback f) => Material(
        color: noir ? kV : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: noir ? BorderSide.none : const BorderSide(color: kN, width: 2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: f,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(ic, size: 16, color: kN), const SizedBox(width: 6), Text(t, style: titre(13, c: kN))])),
        ),
      );

  Widget _fic(BuildContext context, int i) {
    final x = e.fics[i];
    final noms = e.lignes.where((l) => l.nom.isNotEmpty).map((l) => l.nom).toSet().toList();
    final pour = PopupMenuButton<String>(
      color: Colors.white,
      onSelected: (v) {
        x.pour = v;
        e.maj();
      },
      itemBuilder: (_) => [PopupMenuItem(value: '', child: Text('Toute la commande', style: texte(13.5, w: FontWeight.w700))), for (final n in noms) PopupMenuItem(value: n, child: Text(n, style: texte(13.5, w: FontWeight.w700)))],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: Text('Pour : ${x.pour.isEmpty ? 'toute la commande' : x.pour}', overflow: TextOverflow.ellipsis, style: texte(12, w: FontWeight.w700))), const Icon(Icons.arrow_drop_down_rounded, size: 18)]),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Row(children: [
          Container(constraints: const BoxConstraints(minWidth: 32), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(8)), child: Text(x.ext, textAlign: TextAlign.center, style: titre(10.5, c: kV))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(x.nom, style: texte(13, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis), Text(x.desc, style: texte(11.5, c: kG))])),
          if (large) ...[const SizedBox(width: 8), ConstrainedBox(constraints: const BoxConstraints(maxWidth: 240), child: pour)],
          InkWell(onTap: () { e.fics.removeAt(i); e.ficMsg = ''; e.maj(); }, child: const Padding(padding: EdgeInsets.all(6), child: Text('×', style: TextStyle(color: _rouge, fontSize: 17, fontWeight: FontWeight.w800)))),
        ]),
        if (!large) Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: Alignment.centerLeft, child: pour)),
      ]),
    );
  }
}

class _EnLive extends StatelessWidget {
  final bool large;
  const _EnLive({required this.large});
  @override
  Widget build(BuildContext context) => _LLive(large: large);
}

class _Carte extends StatelessWidget {
  final Widget child;
  final EdgeInsets pad;
  const _Carte({required this.child, this.pad = const EdgeInsets.fromLTRB(16, 14, 16, 14)});
  @override
  Widget build(BuildContext context) => Container(padding: pad, decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(18)), child: child);
}

class _Recherche extends StatefulWidget {
  final String aide, valeur, cle;
  final ValueChanged<String> change;
  const _Recherche(this.aide, this.valeur, this.change, {this.cle = ''});
  @override
  State<_Recherche> createState() => _RechercheState();
}

class _RechercheState extends State<_Recherche> {
  late final c = TextEditingController(text: widget.valeur);
  @override
  void didUpdateWidget(covariant _Recherche o) {
    super.didUpdateWidget(o);
    if (widget.valeur != c.text) c.text = widget.valeur;
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        onChanged: widget.change,
        style: texte(15, w: FontWeight.w600),
        decoration: InputDecoration(
          hintText: widget.aide,
          hintStyle: texte(15, c: kG2, w: FontWeight.w600),
          prefixIcon: const Icon(Icons.search_rounded, color: kG2),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kN, width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kV, width: 2)),
        ),
      );
}

class _Champ extends StatefulWidget {
  final String valeur;
  final String? aide;
  final TextInputType? clavier;
  final bool droite, gras;
  final ValueChanged<String>? change, fin;
  const _Champ({super.key, required this.valeur, this.aide, this.clavier, this.droite = false, this.gras = false, this.change, this.fin});
  @override
  State<_Champ> createState() => _ChampState();
}

class _ChampState extends State<_Champ> {
  late final c = TextEditingController(text: widget.valeur);
  final f = FocusNode();
  @override
  void initState() {
    super.initState();
    f.addListener(() {
      if (!f.hasFocus) widget.fin?.call(c.text);
    });
  }

  @override
  void dispose() {
    f.dispose();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: c,
        focusNode: f,
        keyboardType: widget.clavier,
        textAlign: widget.droite ? TextAlign.right : TextAlign.left,
        onChanged: widget.change,
        onSubmitted: widget.fin,
        style: texte(14.5, w: widget.gras ? FontWeight.w800 : FontWeight.w600),
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.aide,
          hintStyle: texte(14, c: kG2),
          filled: true,
          fillColor: const Color(0xFFF7F8F5),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kV, width: 2)),
        ),
      );
}

/// Adresse d'un client (maquette 2.1-A) : Rue avec recherche, boutons verts, puis Code postal et Ville ; écrit dans la fiche [m]
class _AdresseMap extends StatefulWidget {
  final Map m;
  final bool large;
  final VoidCallback? change;
  const _AdresseMap(this.m, {super.key, this.large = true, this.change});
  @override
  State<_AdresseMap> createState() => _AdresseMapState();
}

class _AdresseMapState extends State<_AdresseMap> {
  late final rue = TextEditingController(text: '${widget.m['adresse'] ?? ''}'), cp = TextEditingController(text: '${widget.m['cp'] ?? ''}'), ville = TextEditingController(text: '${widget.m['ville'] ?? ''}');
  @override
  void dispose() {
    rue.dispose();
    cp.dispose();
    ville.dispose();
    super.dispose();
  }

  void ecrire() {
    widget.m['adresse'] = rue.text;
    widget.m['cp'] = cp.text;
    widget.m['ville'] = ville.text;
    widget.change?.call();
  }

  @override
  Widget build(BuildContext context) => AdresseRecherche(
        rue: rue,
        cp: cp,
        ville: ville,
        large: widget.large,
        libRue: 'Adresse (tape le début : la recherche se lance seule)',
        change: ecrire,
        champ: (c, lib, {change, clavier}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lib, style: texte(12.5, c: kG, w: FontWeight.w600)),
            const SizedBox(height: 4),
            TextField(
              controller: c,
              keyboardType: clavier,
              onChanged: change,
              style: texte(14.5, w: FontWeight.w600),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFF7F8F5),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kV, width: 2)),
              ),
            ),
          ]),
        ),
      );
}

/// Résultats de l'annuaire des entreprises (recherche-entreprises.api.gouv.fr) en boutons verts
List<({String t, String s})> _annuPuces(List L) => [
      for (final x in L.whereType<Map>())
        (() {
          final sg = (x['siege'] as Map?) ?? const {};
          final sir = '${sg['siret'] ?? ''}';
          return (t: '${x['nom_complet'] ?? x['nom_raison_sociale'] ?? ''}${x['etat_administratif'] == 'C' ? ' · fermée' : ''}', s: [if (sir.length == 14) 'SIRET ${sir.substring(0, 3)} ${sir.substring(3, 6)} ${sir.substring(6, 9)} ${sir.substring(9)}', [sg['code_postal'], sg['libelle_commune']].where((v) => v != null && '$v'.isNotEmpty).join(' ')].where((v) => v.isNotEmpty).join(' · '));
        })(),
    ];

/// N° de TVA intracommunautaire français calculé depuis le SIREN
String _tvaDe(Object? siren) {
  final s = '${siren ?? ''}';
  if (!RegExp(r'^\d{9}$').hasMatch(s)) return '';
  final k = (12 + 3 * (int.parse(s) % 97)) % 97;
  return 'FR${k.toString().padLeft(2, '0')}$s';
}

class _Option extends StatelessWidget {
  final bool large, on, pxVert;
  final IconData ic;
  final String t, s, d, px;
  final VoidCallback onTap;
  const _Option(this.large, {required this.on, required this.ic, required this.t, required this.s, required this.d, required this.px, this.pxVert = true, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: large ? 16 : 12, vertical: large ? 13 : 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: on ? kN : kBord, width: on ? 2 : 1.5),
              boxShadow: on ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null,
            ),
            child: Row(children: [
              CarreM(ic: ic, on: on, taille: large ? 44 : 38),
              SizedBox(width: large ? 14 : 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: titre(large ? 16 : 15)),
                  Text(s, style: texte(large ? 12.5 : 12, c: kG)),
                  const SizedBox(height: 3),
                  Text(d, style: texte(12.5, c: kVt, w: FontWeight.w700)),
                ]),
              ),
              const SizedBox(width: 10),
              Text(px, style: titre(large ? 16 : 14, c: pxVert ? kVt : kN)),
            ]),
          ),
        ),
      );
}

class _Puce extends StatelessWidget {
  final String t;
  final String? s;
  final bool on, rond;
  final VoidCallback onTap;
  const _Puce(this.t, {this.s, required this.on, required this.onTap, this.rond = false});
  @override
  Widget build(BuildContext context) => Material(
        color: on ? kV : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rond ? 99 : 14), side: BorderSide(color: on ? kN : const Color(0xFFCFD6C8), width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(rond ? 99 : 14),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: rond ? 7 : 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(t, style: texte(rond ? 12.5 : 13.5, c: kN, w: FontWeight.w800)),
              if (s != null) Text(s!, style: texte(11.5, c: on ? const Color(0xFF2F3A2A) : kG)),
            ]),
          ),
        ),
      );
}

class _Tag extends StatelessWidget {
  final String t, cat;
  final bool on;
  const _Tag(this.t, this.cat, {this.on = false});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        decoration: BoxDecoration(
          color: on ? kN : cat == 'support' ? kD : cat == 'creation' ? const Color(0xFFF4EFFF) : Colors.white,
          border: Border.all(color: on ? kN : cat == 'support' ? const Color(0xFF79C043) : cat == 'creation' ? const Color(0xFFC9B6FF) : kBord, width: 1.5),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(t, style: texte(10.5, c: kN, w: FontWeight.w700)),
      );
}

class _Info extends StatelessWidget {
  final String? t;
  final List<InlineSpan>? spans;
  final bool jaune;
  const _Info(this.t, {this.jaune = false}) : spans = null;
  const _Info.riche(this.spans)
      : t = null,
        jaune = true;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: jaune ? const Color(0xFFFFF8E1) : kNonLu, borderRadius: BorderRadius.circular(14)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!jaune) ...[const Icon(Icons.check_rounded, size: 17, color: kVt), const SizedBox(width: 8)],
          Expanded(child: t != null ? Text(t!, style: texte(13, c: jaune ? kN : kVt, w: FontWeight.w600)) : Text.rich(TextSpan(children: spans, style: texte(13.5)))),
        ]),
      );
}

class _BoutonV extends StatelessWidget {
  final String t;
  final VoidCallback? onTap;
  final IconData? ic;
  final double haut;
  final bool plein, occupe;
  const _BoutonV(this.t, this.onTap, {this.ic, this.haut = 48, this.plein = false, this.occupe = false});
  @override
  Widget build(BuildContext context) => BoutonM(t, onTap, ic: ic, vert: true, haut: haut, plein: plein, occupe: occupe);
}

class _BoutonB extends StatelessWidget {
  final String t;
  final VoidCallback onTap;
  final bool retour, plein;
  final IconData? ic;
  final double haut;
  const _BoutonB(this.t, this.onTap, {this.retour = false, this.ic, this.haut = 48, this.plein = false});
  @override
  Widget build(BuildContext context) => BoutonM(t, onTap, ic: retour ? Icons.chevron_left_rounded : ic, haut: haut, plein: plein);
}


/// Maquette 3.4 : les liens de paiement SumUp (liste, détail, QR code, Copier, SMS, Relancer, Vérifier, Annuler)
class _Liens extends StatefulWidget {
  final bool large;
  const _Liens({required this.large});
  @override
  State<_Liens> createState() => _LiensState();
}

class _LiensState extends State<_Liens> {
  final e = Pc.e;
  List<Map>? liens;
  String msg = '';
  bool occupe = false;
  final qr = <String, Uint8List?>{};

  @override
  void initState() {
    super.initState();
    charger();
  }

  Future<void> charger() async {
    final r = await Api.get('/api/liens-paiement');
    if (!mounted) return;
    setState(() {
      liens = r.json is Map ? ((r.json['liens'] as List?) ?? const []).whereType<Map>().toList() : <Map>[];
      if (!r.ok) msg = r.erreur;
      if (e.lienChoisi == null || !liens!.any((l) => l['code'] == e.lienChoisi)) e.lienChoisi = liens!.isNotEmpty ? '${liens!.first['code']}' : null;
    });
    _qr();
  }

  Future<void> _qr() async {
    final c = e.lienChoisi;
    if (c == null || qr.containsKey(c)) return;
    qr[c] = null;
    final o = await Api.octets('/api/liens-paiement/$c/qr.svg');
    if (mounted) setState(() => qr[c] = o);
  }

  static const _st = {'paye': ('Payé', kV, kN), 'ouvert': ('Ouvert', Color(0xFFFFF1DC), Color(0xFF9A5B00)), 'envoye': ('Envoyé', Color(0xFFF1FFE6), kN), 'expire': ('Expiré', Color(0xFFEEF1EA), kG), 'annule': ('Annulé', Color(0xFFEEF1EA), kG)};

  String _mt(Map l) {
    final m = (l['montant'] as num?) ?? 0, t = (l['ttc'] as num?) ?? m;
    if (l['statut'] == 'paye') return euros((l['paye'] as num?) ?? m);
    return m < t - 0.005 ? '${euros(m)} ou ${euros(t)}' : euros(t);
  }

  Future<void> _action(Map l, String a) async {
    if (occupe) return;
    if (a == 'annuler') {
      final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: Text('Annuler ce lien ?', style: titre(17)), content: Text('Le client ne pourra plus payer avec ce lien.', style: texte(14)), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Non')), TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Annuler le lien'))]));
      if (ok != true) return;
    }
    setState(() => occupe = true);
    final r = await Api.post('/api/liens-paiement/${l['code']}/$a', {if (a == 'relancer') 'email': l['_email'] ?? (l['client'] as Map?)?['email']});
    if (!mounted) return;
    setState(() {
      occupe = false;
      msg = r.ok ? (a == 'relancer' ? 'Lien renvoyé au client.' : a == 'verifier' ? (r.json is Map && (r.json['lien'] as Map?)?['statut'] == 'paye' ? 'Payé : la commande est en Production.' : 'Pas encore payé chez SumUp.') : 'Lien annulé.') : r.erreur;
    });
    charger();
  }

  Future<void> _sms(Map l) async {
    final c = (l['client'] as Map?) ?? {}, tel = '${c['telephone'] ?? ''}'.replaceAll(' ', '');
    final corps = 'Atelier Mika : réglez votre commande (${l['objet'] ?? ''}) ici : ${l['url']}';
    await launchUrl(Uri.parse('sms:$tel?body=${Uri.encodeComponent(corps)}'));
  }

  Widget _ligne(Map l) {
    final on = l['code'] == e.lienChoisi, st = _st[l['statut']] ?? _st['envoye']!, c = (l['client'] as Map?) ?? {};
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() {
          e.lienChoisi = '${l['code']}';
          _qr();
        }),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? kN : kBord, width: on ? 2 : 1.5), boxShadow: on ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null),
          child: Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(color: l['statut'] == 'paye' ? kV : const Color(0xFFEEF1EA), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.link_rounded, size: 20)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c['nom'] ?? 'Client'} · ${_mt(l)}', style: titre(14), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('${l['objet'] ?? ''} · envoyé ${jDateHeure('${l['envoi']?['le'] ?? l['creeLe'] ?? ''}')}', style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
            ])),
            Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: st.$2, borderRadius: BorderRadius.circular(99), border: Border.all(color: st.$3 == kG ? kBord : st.$3)), child: Text(st.$1, style: texte(11, c: st.$3, w: FontWeight.w800))),
          ]),
        ),
      ),
    );
  }

  Widget _detail(Map l) {
    final c = (l['client'] as Map?) ?? {}, st = '${l['statut']}', paye = st == 'paye', fini = paye || st == 'annule';
    final m = (l['montant'] as num?) ?? 0, t = (l['ttc'] as num?) ?? m, i = paye ? 3 : st == 'ouvert' ? 1 : 0;
    final env = (l['envoi'] as Map?) ?? {};
    Widget etape(String n, int k) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 7),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: k < (paye ? 4 : i) ? const Color(0xFFF1FFE6) : k == i && !paye ? kV : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: k <= i || paye ? kN : kBord, width: k == i && !paye ? 2 : 1.5),
            ),
            child: Text(n, style: texte(11.5, c: k <= i || paye ? kN : kG, w: FontWeight.w800)),
          ),
        );
    Widget info(String k, String v) => Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEEF1EA)))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 110, child: Text(k, style: texte(13, c: kG))), Expanded(child: Text(v, style: texte(13, w: FontWeight.w600)))]),
        );
    final q = qr[l['code']];
    return _Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${c['nom'] ?? 'Client'} · ${_mt(l)}', style: titre(17)),
        Text('${l['objet'] ?? ''}${m < t - 0.005 && !paye ? ' · acompte ou totalité, au choix du client' : ''}', style: texte(12.5, c: kG)),
        const SizedBox(height: 10),
        Row(children: [etape('Envoyé', 0), etape('Ouvert', 1), etape('Payé', 2), etape('En production', 3)]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (!fini) Container(width: 112, height: 112, padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 2)), child: q == null ? const Center(child: CircularProgressIndicator(color: kN, strokeWidth: 2)) : SvgPicture.memory(q)),
          if (!fini) const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
              decoration: BoxDecoration(color: const Color(0xFFF1FFE6), borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5)),
              child: Row(children: [
                Expanded(child: Text('${l['url'] ?? ''}'.replaceFirst('https://', ''), style: texte(13, w: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
                _BoutonB('Copier', () {
                  Clipboard.setData(ClipboardData(text: '${l['url'] ?? ''}'));
                  setState(() => msg = 'Lien copié.');
                }, haut: 34),
              ]),
            ),
            if (!fini) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Le client est devant toi ? Il scanne le QR code et paie tout de suite.', style: texte(12, c: kG))),
          ])),
        ]),
        const SizedBox(height: 10),
        info('Envoyé par', '${[if (env['mail'] == true) 'e-mail', if (env['appli'] == true) 'notification'].join(' + ').ifVide('pas envoyé')} · ${jDateHeure('${env['le'] ?? l['creeLe'] ?? ''}')}'),
        info('Ouvert', l['ouvertLe'] != null ? '${jDateHeure('${l['ouvertLe']}')}${paye ? '' : ' · pas encore payé'}' : 'pas encore'),
        if (paye) info('Payé', '${euros((l['paye'] as num?) ?? m)} · ${jDateHeure('${l['payeLe'] ?? ''}')}${((l['paye'] as num?) ?? m) < t - 0.005 ? ' · reste ${euros(t - ((l['paye'] as num?) ?? m))} au retrait' : ''}'),
        if (!fini) info('Valable', 'jusqu’au ${jDateHeure('${l['expire'] ?? ''}')}'),
        if (!fini) info('Téléphone', '${c['telephone'] ?? ''}'.isEmpty ? 'pas de numéro sur la fiche' : '${c['telephone']}'),
        const SizedBox(height: 10),
        if (!fini)
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _BoutonB('Relancer', () => _action(l, 'relancer'), ic: Icons.mail_outline, haut: 40),
            _BoutonB('SMS', () => _sms(l), ic: Icons.sms_outlined, haut: 40),
            _BoutonB('Vérifier chez SumUp', () => _action(l, 'verifier'), ic: Icons.refresh_rounded, haut: 40),
            TextButton(onPressed: () => _action(l, 'annuler'), child: Text('Annuler le lien', style: texte(13, c: kG, w: FontWeight.w700).copyWith(decoration: TextDecoration.underline))),
          ]),
        if (st == 'expire') Padding(padding: const EdgeInsets.only(top: 8), child: _BoutonV('Relancer (7 jours de plus)', () => _action(l, 'relancer'), ic: Icons.mail_outline)),
        const SizedBox(height: 10),
        _Info(paye ? 'Payé : la commande est en Production et dans Facturation › À déposer.' : 'Payé, il passe tout seul en Production et dans Facturation › À déposer, comme un paiement au terminal.'),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L = liens;
    final sel = L?.firstWhere((l) => l['code'] == e.lienChoisi, orElse: () => const {});
    final haut = <Widget>[
      if (!widget.large) const Padding(padding: EdgeInsets.only(bottom: 12), child: SegLieu(petit: true)),
      if (e.lienFin != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
            decoration: BoxDecoration(color: const Color(0xFFF1FFE6), borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 1.5)),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('✓ ${e.lienFin!.titre}', style: titre(15)), Text(e.lienFin!.texte, style: texte(12.5, c: kG))])),
              IconButton(onPressed: () => setState(() => e.lienFin = null), icon: const Icon(Icons.close_rounded, size: 18)),
            ]),
          ),
        ),
      if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Info(msg, jaune: !msg.startsWith('Lien') && !msg.startsWith('Payé'))),
    ];
    if (L == null) return const Center(child: CircularProgressIndicator(color: kN));
    final liste = [
      Text('LIENS DE PAIEMENT', style: etiquette(10.5)),
      const SizedBox(height: 8),
      if (L.isEmpty) Text('Aucun lien. Choisis « Lien de paiement » à l’étape Paiement de la prise de commande.', style: texte(13.5, c: kG)),
      for (final l in L) _ligne(l),
    ];
    if (widget.large) {
      return RefreshIndicator(
        color: kN,
        onRefresh: charger,
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 16, 24, 24), children: [
          ...haut,
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: liste)),
            const SizedBox(width: 18),
            Expanded(child: sel == null || sel.isEmpty ? const SizedBox() : _detail(sel)),
          ]),
        ]),
      );
    }
    return RefreshIndicator(
      color: kN,
      onRefresh: charger,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        ...haut,
        if (sel != null && sel.isNotEmpty) ...[_detail(sel), const SizedBox(height: 16)],
        ...liste,
      ]),
    );
  }
}

extension _Vide on String {
  String ifVide(String v) => isEmpty ? v : this;
}
