import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as im;
import 'api.dart';

/// Studio (maquette 2.0-K validée le 23/12/2026) : les données, compatibles avec le Studio de la Gestion web
/// (mêmes créations, mêmes éléments : text, rect, oval, icon, emoji, img).

class Fmt {
  final String nom, dim, banniere;
  final int w, h;
  const Fmt(this.nom, this.dim, this.w, this.h, {this.banniere = ''});
}

int _mmpx(double mm, double max) => (mm / 25.4 * (max <= 150 ? 300 : 150)).round();
Fmt _a(String nom, String dim, double wm, double hm) => Fmt(nom, dim, _mmpx(wm, math.max(wm, hm)), _mmpx(hm, math.max(wm, hm)));

final groupesFmt = <(String, List<Fmt>)>[
  ('Réseaux sociaux', const [Fmt('Post carré', '1080 × 1080 px', 1080, 1080), Fmt('Post portrait', '1080 × 1350 px', 1080, 1350), Fmt('Story', '1080 × 1920 px', 1080, 1920), Fmt('Couverture Facebook', '1640 × 624 px', 1640, 624)]),
  ('Impression', [
    _a('Affiche A3', '297 × 420 mm', 297, 420), _a('Affiche A4', '210 × 297 mm', 210, 297), _a('Flyer A5', '148 × 210 mm', 148, 210), _a('Flyer A6', '105 × 148 mm', 105, 148),
    _a('Flyer DL', '99 × 210 mm', 99, 210), _a('Carte de visite', '85 × 55 mm', 85, 55), _a('Set de table', 'A3 paysage · 420 × 297 mm', 420, 297), _a('Menu', 'A4 portrait · 210 × 297 mm', 210, 297),
    _a('Bon cadeau', '210 × 99 mm', 210, 99), _a('Étiquette', '100 × 50 mm', 100, 50),
  ]),
  ('Site et appli', const [Fmt('Bannière site PC', '1920 × 340 px', 1920, 340, banniere: 'site'), Fmt('Bannière appli et site mobile', '1920 × 570 px', 1920, 570, banniere: 'appli'), Fmt('Pop-up événement', 'A4 · 1240 × 1754 px', 1240, 1754), Fmt('Photo de famille', '1200 × 800 px', 1200, 800)]),
];

const charte = ['#79FF22', '#FFFFFF', '#0D0F0D', '#5B6358', '#E3E8DF'];
const saisons = ['#C0332B', '#1E5B2B', '#F4C95D', '#8FD3C8', '#FFB703', '#219EBC'];

const icones = [
  ['maison', '<path d="M3 11l9-8 9 8v10H3z"/>'], ['horloge', '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>'], ['bulle', '<path d="M4 4h16v12H8l-4 4z"/>'], ['étoile', '<path d="M12 3l2.7 6 6.3.6-4.8 4.2 1.5 6.2L12 16.8 6.3 20l1.5-6.2L3 9.6 9.3 9z"/>'],
  ['étiquette', '<path d="M20 12l-8 8-9-9V3h8z"/>'], ['carte', '<rect x="3" y="6" width="18" height="13" rx="2"/><path d="M3 10h18"/>'], ['flèche', '<path d="M5 12h14M13 6l6 6-6 6"/>'], ['coeur', '<path d="M12 21s-8-5-8-11a5 5 0 0 1 8-3 5 5 0 0 1 8 3c0 6-8 11-8 11z"/>'],
  ['coche', '<path d="M4 12l6 6L20 6"/>'], ['croix', '<path d="M6 6l12 12M18 6L6 18"/>'], ['plus', '<path d="M12 5v14M5 12h14"/>'], ['téléphone', '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z"/>'],
  ['courrier', '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>'], ['lieu', '<path d="M12 21s-7-6-7-12a7 7 0 0 1 14 0c0 6-7 12-7 12z"/><circle cx="12" cy="9" r="2.5"/>'], ['panier', '<path d="M3 4h3l2.5 11h9L20 7H7"/><circle cx="10" cy="19" r="1.5"/><circle cx="17" cy="19" r="1.5"/>'],
  ['imprimante', '<path d="M7 9V3h10v6M7 17H4v-8h16v8h-3"/><rect x="7" y="14" width="10" height="7"/>'], ['photo', '<rect x="3" y="6" width="18" height="14" rx="2"/><circle cx="12" cy="13" r="3.5"/><path d="M8 6l1.5-2h5L16 6"/>'], ['cadeau', '<rect x="3" y="8" width="18" height="5"/><path d="M5 13v8h14v-8M12 8v13M12 8c-3 0-5-4-2-4 2 0 2 4 2 4zM12 8c3 0 5-4 2-4-2 0-2 4-2 4z"/>'],
  ['soleil', '<circle cx="12" cy="12" r="4"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2"/>'], ['flocon', '<path d="M12 2v20M3.5 7l17 10M20.5 7l-17 10"/>'], ['feu', '<path d="M12 22c-4 0-7-3-7-7 0-3 2-5 3-7 1 2 2 3 3 3 0-3 1-6 3-8 4 3 5 8 5 12 0 4-3 7-7 7z"/>'], ['éclair', '<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>'],
  ['cloche', '<path d="M6 17V11a6 6 0 0 1 12 0v6l2 2H4z"/><path d="M10 21a2 2 0 0 0 4 0"/>'], ['drapeau', '<path d="M5 21V4M5 4h12l-2 4 2 4H5"/>'],
];
const emojis = ['🎄', '🎁', '⭐', '❤️', '🎉', '☀️', '🐰', '🎃', '✅', '📦', '🖨️', '📷', '🎅', '❄️', '🔔', '🕯️', '🥚', '🌸', '🍂', '🏷️', '🔥', '👍', '📍', '📞', '✉️', '🚚', '💡', '🎨', '✂️', '📣', '🎈', '🏆'];

Color coul(Object? s, [Color def = Colors.white]) {
  final t = '${s ?? ''}'.replaceAll('#', '');
  if (t.length == 6) return Color(int.tryParse('FF$t', radix: 16) ?? 0xFFFFFFFF);
  if (t.length == 3) return Color(int.tryParse('FF${t[0]}${t[0]}${t[1]}${t[1]}${t[2]}${t[2]}', radix: 16) ?? 0xFFFFFFFF);
  return def;
}

String hexCoul(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
double nb(Object? v, [double d = 0]) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? d;
final _rnd = math.Random();
String hexId(int n) => List.generate(n, (_) => _rnd.nextInt(16).toRadixString(16)).join();
String urlImg(String cle) => '$base/accueil-photo/$cle';

/// Matrice de couleur équivalente aux filtres CSS brightness → contrast → saturate du Studio web
List<double> matriceFiltre(double br, double ct, double sat) {
  final b = br / 100, c = ct / 100, s = sat / 100, k = c * b, t = 255 * (0.5 - 0.5 * c);
  final m = [
    [0.2126 + 0.7874 * s, 0.7152 - 0.7152 * s, 0.0722 - 0.0722 * s],
    [0.2126 - 0.2126 * s, 0.7152 + 0.2848 * s, 0.0722 - 0.0722 * s],
    [0.2126 - 0.2126 * s, 0.7152 - 0.7152 * s, 0.0722 + 0.9278 * s],
  ];
  return [for (final r in m) ...[r[0] * k, r[1] * k, r[2] * k, 0, t], 0, 0, 0, 1, 0];
}

/// Format d'impression (mm) tiré du libellé « 148 × 210 mm »
(double, double)? impr(String format) {
  final m = RegExp(r'(\d+(?:[.,]\d+)?) × (\d+(?:[.,]\d+)?) mm').firstMatch(format);
  return m == null ? null : (double.parse(m.group(1)!.replaceAll(',', '.')), double.parse(m.group(2)!.replaceAll(',', '.')));
}

// ——— Retouche des images (dans un isolat : le téléphone reste fluide) ———

/// Réduit une image (2400 px max) et la rend assez légère pour le serveur (moins de 2,8 Mo) : PNG si possible, sinon JPEG
Future<(Uint8List, String, int, int)?> preparerImage(Uint8List b) => compute(_preparer, b);
(Uint8List, String, int, int)? _preparer(Uint8List b) {
  var i = im.decodeImage(b);
  if (i == null) return null;
  final k = math.min(1.0, 2400 / math.max(i.width, i.height));
  final estJpeg = b.length > 3 && b[0] == 0xFF && b[1] == 0xD8;
  if (k == 1 && b.length < 2.8e6 && (estJpeg || (b.length > 3 && b[0] == 0x89))) return (b, estJpeg ? 'image/jpeg' : 'image/png', i.width, i.height);
  if (k < 1) i = im.copyResize(i, width: (i.width * k).round(), height: (i.height * k).round(), interpolation: im.Interpolation.average);
  if (i.hasAlpha) {
    final p = im.encodePng(i, level: 6);
    if (p.length < 2.8e6) return (p, 'image/png', i.width, i.height);
  }
  var q = 90;
  var j = im.encodeJpg(i, quality: q);
  while (j.length > 2.8e6 && q > 50) {
    q -= 10;
    j = im.encodeJpg(i, quality: q);
  }
  return (j, 'image/jpeg', i.width, i.height);
}

/// Enlève un fond uni (la couleur des coins), comme le Studio web
Future<Uint8List?> enleverFond(Uint8List b) => compute(_fondUni, b);
Uint8List? _fondUni(Uint8List b) {
  final s = im.decodeImage(b);
  if (s == null) return null;
  final i = s.convert(numChannels: 4);
  final w = i.width, h = i.height;
  List<num> px(int x, int y) {
    final p = i.getPixel(x, y);
    return [p.r, p.g, p.b];
  }

  final coins = [px(0, 0), px(w - 1, 0), px(0, h - 1), px(w - 1, h - 1)];
  final ref = [for (var k = 0; k < 3; k++) coins.fold<num>(0, (a, q) => a + q[k]) / 4];
  bool proche(int x, int y) {
    final p = i.getPixel(x, y);
    final d = math.sqrt(math.pow(p.r - ref[0], 2) + math.pow(p.g - ref[1], 2) + math.pow(p.b - ref[2], 2));
    return d < 42;
  }

  final vu = Uint8List(w * h);
  final pile = <int>[];
  void aj(int x, int y) {
    final k = y * w + x;
    if (vu[k] == 0 && proche(x, y)) {
      vu[k] = 1;
      pile.add(k);
    }
  }

  for (var x = 0; x < w; x++) {
    aj(x, 0);
    aj(x, h - 1);
  }
  for (var y = 0; y < h; y++) {
    aj(0, y);
    aj(w - 1, y);
  }
  while (pile.isNotEmpty) {
    final k = pile.removeLast(), x = k % w, y = k ~/ w;
    i.getPixel(x, y).a = 0;
    if (x > 0) aj(x - 1, y);
    if (x < w - 1) aj(x + 1, y);
    if (y > 0) aj(x, y - 1);
    if (y < h - 1) aj(x, y + 1);
  }
  return im.encodePng(i, level: 6);
}

/// Améliore une photo : niveaux automatiques, couleurs un peu plus vives, netteté (comme le Studio web)
Future<Uint8List?> ameliorerImage(Uint8List b) => compute(_ameliorer, b);
Uint8List? _ameliorer(Uint8List b) {
  final i = im.decodeImage(b);
  if (i == null) return null;
  final hist = List<int>.filled(256, 0);
  for (final p in i) {
    hist[(p.r * 0.299 + p.g * 0.587 + p.b * 0.114).floor().clamp(0, 255)]++;
  }
  final tot = i.width * i.height;
  var lo = 0, hi = 255, s = 0;
  for (; lo < 255; lo++) {
    s += hist[lo];
    if (s > tot * 0.01) break;
  }
  s = 0;
  for (; hi > 0; hi--) {
    s += hist[hi];
    if (s > tot * 0.01) break;
  }
  final k = hi > lo + 20 ? 255 / (hi - lo) : 1.0;
  final flou = im.gaussianBlur(i.clone(), radius: 1);
  for (final p in i) {
    final f = flou.getPixel(p.x, p.y);
    final o = [p.r, p.g, p.b], fo = [f.r, f.g, f.b];
    final c = [for (final v in o) (v - lo) * k];
    final gr = c[0] * 0.299 + c[1] * 0.587 + c[2] * 0.114;
    final r = [for (var j = 0; j < 3; j++) (gr + (c[j] - gr) * 1.08 + 0.55 * (o[j] - fo[j])).clamp(0, 255)];
    p
      ..r = r[0]
      ..g = r[1]
      ..b = r[2];
  }
  return i.hasAlpha ? im.encodePng(i, level: 6) : im.encodeJpg(i, quality: 92);
}

/// Image PNG du rendu → fichier assez léger pour le serveur (PNG, ou JPEG si trop lourd)
Future<(Uint8List, String)> allegerRendu(Uint8List png, {bool jpeg = false, int qualite = 90}) => compute(_alleger, (png, jpeg, qualite));
(Uint8List, String) _alleger((Uint8List, bool, int) a) {
  if (!a.$2 && a.$1.length < 2.8e6) return (a.$1, 'image/png');
  final i = im.decodePng(a.$1)!;
  var q = a.$3;
  var j = im.encodeJpg(i, quality: q);
  while (j.length > 2.8e6 && q > 50) {
    q -= 10;
    j = im.encodeJpg(i, quality: q);
  }
  return (j, 'image/jpeg');
}

Uint8List? depuisDataUrl(String s) {
  final m = RegExp(r'^data:image/[a-z]+;base64,(.+)$').firstMatch(s);
  return m == null ? null : base64Decode(m.group(1)!);
}
