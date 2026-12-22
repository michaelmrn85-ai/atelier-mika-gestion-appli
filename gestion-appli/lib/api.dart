import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'visionneuse.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'push.dart';

const base = 'https://atelier-mika.fr';

class Rep {
  final int code;
  final dynamic json;
  Rep(this.code, this.json);
  bool get ok => code >= 200 && code < 300;
  bool get expiree => code == 401;
  String get erreur => json is Map ? '${(json['erreur'] ?? json['error'] ?? 'Erreur')}' : 'Erreur (code $code)';
}

/// Connexion à la Gestion : même identifiant, mot de passe et code que la Gestion web.
/// Seul le témoin de session est gardé (jamais le mot de passe). Le téléphone est un « appareil de confiance » : connexion gardée 90 jours (notifications de nuit) ; « Se déconnecter » la retire du serveur.
class Api {
  /// Vrai quand le serveur (la Gestion) ne répond pas : l'appli affiche alors « Service momentanément indisponible » et rien d'autre
  static final ValueNotifier<bool> serveurHs = ValueNotifier(false);
  static String _s = '';
  static Future<void> init() async => _s = (await SharedPreferences.getInstance()).getString('am_s') ?? '';
  static bool get connecte => _s.isNotEmpty;
  /// Témoin de session, pour ouvrir les pages de la Gestion web dans l'appli (Prise de commande, Studio)
  static String get session => _s;

  static Future<void> _garder(String v) async {
    _s = v;
    final p = await SharedPreferences.getInstance();
    v.isEmpty ? await p.remove('am_s') : await p.setString('am_s', v);
  }

  static Future<void> deconnecter() async {
    try {
      await http.get(Uri.parse('$base/deconnexion'), headers: {'Cookie': 'am_s=$_s'}).timeout(const Duration(seconds: 10));
    } catch (_) {}
    await _garder('');
  }

  /// Retourne null si connecté, sinon le message d'erreur
  static Future<String?> connecter(String id, String mdp, String code) async {
    try {
      final c = http.Client();
      final rq = http.Request('POST', Uri.parse('$base/connexion'))
        ..followRedirects = false
        ..headers['Content-Type'] = 'application/x-www-form-urlencoded'
        ..bodyFields = {'identifiant': id, 'motdepasse': mdp, 'code': code, 'next': '/caisse/', 'appareil': 'app'};
      final r = await http.Response.fromStream(await c.send(rq).timeout(const Duration(seconds: 20)));
      c.close();
      final m = RegExp(r'am_s=([A-Za-z0-9_-]+)').firstMatch(r.headers['set-cookie'] ?? '');
      if (r.statusCode == 302 && m != null) {
        await _garder(m.group(1)!);
        Push.enregistrer();
        return null;
      }
      if (r.statusCode == 429) return 'Trop d’essais. Réessayez dans quelques minutes.';
      return 'Identifiant, mot de passe ou code incorrect.';
    } catch (_) {
      return 'Pas de connexion à internet. Réessayez.';
    }
  }

  static Map<String, String> get _h => {'Accept': 'application/json', 'Content-Type': 'application/json', 'Cookie': 'am_s=$_s'};

  static Future<Rep> _r(http.Response r) async {
    dynamic j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {}
    serveurHs.value = r.statusCode == 502 || r.statusCode == 503 || r.statusCode == 504;
    if (r.statusCode == 401) await _garder('');
    return Rep(r.statusCode, j);
  }

  /// Lecture : si la connexion n'est pas encore revenue (réveil du téléphone, coupure de 5G), on réessaie deux fois avant d'afficher l'erreur
  static Future<Rep> get(String chemin) async {
    for (var essai = 0; essai < 3; essai++) {
      try {
        return await _r(await http.get(Uri.parse('$base$chemin'), headers: _h).timeout(Duration(seconds: essai == 0 ? 12 : 30)));
      } catch (_) {
        if (essai < 2) await Future.delayed(const Duration(milliseconds: 1200));
      }
    }
    serveurHs.value = true;
    return Rep(0, {'erreur': 'Pas de connexion à internet. Réessayez.'});
  }

  static Future<Rep> post(String chemin, Map<String, dynamic> corps) async {
    try {
      return await _r(await http.post(Uri.parse('$base$chemin'), headers: _h, body: jsonEncode(corps)).timeout(const Duration(seconds: 30)));
    } catch (_) {
      return Rep(0, {'erreur': 'Pas de connexion à internet. Réessayez.'});
    }
  }

  /// Envoi de gros fichiers (outils, pièces jointes) : 2 minutes au lieu de 30 s
  static Future<Rep> postLong(String chemin, Map<String, dynamic> corps) async {
    try {
      return await _r(await http.post(Uri.parse('$base$chemin'), headers: _h, body: jsonEncode(corps)).timeout(const Duration(seconds: 120)));
    } catch (_) {
      return Rep(0, {'erreur': 'Envoi impossible (connexion trop lente ou coupée). Réessayez.'});
    }
  }

  static Future<Rep> put(String chemin, Map<String, dynamic> corps) async {
    try {
      return await _r(await http.put(Uri.parse('$base$chemin'), headers: _h, body: jsonEncode(corps)).timeout(const Duration(seconds: 30)));
    } catch (_) {
      return Rep(0, {'erreur': 'Pas de connexion à internet. Réessayez.'});
    }
  }

  static Future<Rep> supprimer(String chemin) async {
    try {
      return await _r(await http.delete(Uri.parse('$base$chemin'), headers: _h).timeout(const Duration(seconds: 30)));
    } catch (_) {
      return Rep(0, {'erreur': 'Pas de connexion à internet. Réessayez.'});
    }
  }

  /// Télécharge un fichier de la Gestion (avec la session) ; retourne les octets ou null
  static Future<Uint8List?> octets(String chemin) async {
    try {
      final r = await http.get(Uri.parse(chemin.startsWith('http') ? chemin : '$base$chemin'), headers: {'Cookie': 'am_s=$_s'}).timeout(const Duration(seconds: 90));
      return r.statusCode == 200 ? r.bodyBytes : null;
    } catch (_) {
      return null;
    }
  }

  /// Enregistre des octets dans le dossier temporaire et ouvre le fichier avec l'appli du téléphone (imprimer, partager…)
  static Future<String?> ouvrirOctets(Uint8List b, String nom) async {
    try {
      if (await ouvrirVisionneuse(b, nom)) return null;
      final d = await getTemporaryDirectory();
      final f = File('${d.path}/${nom.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_')}');
      await f.writeAsBytes(b);
      await OpenFilex.open(f.path);
      return null;
    } catch (_) {
      return 'Impossible d’ouvrir le fichier.';
    }
  }

  /// Télécharge un PDF de la Gestion (avec la session) et l'ouvre dans l'appli de lecture du téléphone
  static Future<String?> ouvrirPdf(String chemin, String nom) async {
    try {
      final r = await http.get(Uri.parse('$base$chemin'), headers: {'Cookie': 'am_s=$_s'}).timeout(const Duration(seconds: 60));
      if (r.statusCode != 200) return 'Document introuvable (code ${r.statusCode}).';
      if (await ouvrirVisionneuse(r.bodyBytes, nom.toLowerCase().endsWith('.pdf') ? nom : '$nom.pdf')) return null;
      final d = await getTemporaryDirectory();
      final f = File('${d.path}/$nom.pdf');
      await f.writeAsBytes(r.bodyBytes);
      await OpenFilex.open(f.path);
      return null;
    } catch (_) {
      return 'Impossible d’ouvrir le document.';
    }
  }
  /// Envoi d'octets bruts (photo d'un produit ou d'une famille : /api/accueil-photos-bin/<clé>)
  static Future<Rep> envoyerBrut(String chemin, Uint8List b, String type) async {
    try {
      return await _r(await http.post(Uri.parse('$base$chemin'), headers: {'Cookie': 'am_s=$_s', 'Content-Type': type, 'Accept': 'application/json'}, body: b).timeout(const Duration(seconds: 90)));
    } catch (_) {
      return Rep(0, {'erreur': 'Envoi impossible (connexion trop lente ou coupée). Réessayez.'});
    }
  }

  /// Envoi de fichiers (formulaire multipart, champ « fichiers ») avec la liste « pour » : comme la Gestion web
  static Future<String?> envoyerFichiers(String chemin, List<(String, Uint8List, String)> fichiers) async {
    try {
      final rq = http.MultipartRequest('POST', Uri.parse('$base$chemin'))..headers['Cookie'] = 'am_s=$_s'..headers['Accept'] = 'application/json';
      rq.fields['pour'] = jsonEncode([for (final f in fichiers) f.$3]);
      for (final f in fichiers) {
        rq.files.add(http.MultipartFile.fromBytes('fichiers', f.$2, filename: f.$1));
      }
      final r = await http.Response.fromStream(await rq.send().timeout(const Duration(seconds: 180)));
      if (r.statusCode >= 200 && r.statusCode < 300) return null;
      try {
        final j = jsonDecode(utf8.decode(r.bodyBytes));
        return '${j['erreur'] ?? j['error'] ?? 'envoi impossible'}';
      } catch (_) {
        return 'envoi impossible (code ${r.statusCode})';
      }
    } catch (_) {
      return 'connexion trop lente ou coupée';
    }
  }
}
