// Maquette 2.2-H (validée le 24/12/2026) : le Chromebook envoie une tâche au téléphone (signer, prendre en photo, scanner).
// Serveur : vers-telephone.js (POST/GET /api/gestion/vers-telephone…).
// • Côté Chromebook : VersTel.demander(…) puis une fenêtre d'attente qui se ferme toute seule quand le téléphone a fini.
// • Côté téléphone : la notification « tel-… » ouvre la bonne rubrique et fait sonner VersTel.signal ;
//   les photos et scans se font ici (VersTel.traiter), la signature dans la rubrique Client différé.
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'api.dart';
import 'theme.dart';

class VersTel {
  static final signal = ValueNotifier<int>(0);
  static final mesDemandes = <String>{};   // demandes lancées depuis CET appareil : il ne doit pas les traiter lui-même
  static BuildContext? Function()? contexte;

  /// Le téléphone a touché une notification « tel-… » : photos et scans traités ici, la signature par la rubrique
  static void sonner() {
    signal.value++;
    Future.delayed(const Duration(milliseconds: 700), traiter);
  }

  static Future<List<Map>> enAttente({String? type}) async {
    final r = await Api.get('/api/gestion/vers-telephone');
    if (!r.ok || r.json is! Map) return [];
    return [for (final d in (r.json['demandes'] as List? ?? [])) if (d is Map && !mesDemandes.contains('${d['id']}') && (type == null || d['type'] == type)) d];
  }

  static bool _enCours = false;
  static Future<void> traiter() async {
    if (_enCours) return;
    _enCours = true;
    try {
      for (final d in [...await enAttente(type: 'photo'), ...await enAttente(type: 'scan')]) {
        final ctx = contexte?.call();
        if (ctx == null || !ctx.mounted) return;
        final scan = d['type'] == 'scan';
        final oui = await showDialog<bool>(
          context: ctx,
          builder: (k) => AlertDialog(
            title: Text(scan ? '📄 Document à scanner' : '📷 Photo à prendre', style: titre(19)),
            content: Text('${d['libelle'] ?? ''}'.isEmpty ? 'Demandé depuis la Gestion.' : 'Pour : ${d['libelle']}', style: texte(14.5)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(k, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(k, true), child: Text(scan ? 'Scanner' : 'Prendre la photo')),
            ],
          ),
        );
        final id = Uri.encodeComponent('${d['id']}');
        if (oui != true) {
          await Api.post('/api/gestion/vers-telephone/$id/annuler', {});
          continue;
        }
        final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: scan ? 95 : 90, maxWidth: scan ? 2600 : 2200);
        if (x == null) continue;
        final r = await Api.envoyerBrut('/api/gestion/vers-telephone/$id/fichier', await x.readAsBytes(), x.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
        final c2 = contexte?.call();
        if (c2 != null && c2.mounted) {
          ScaffoldMessenger.maybeOf(c2)?.showSnackBar(SnackBar(content: Text(r.ok ? '✓ Envoyé sur la Gestion.' : r.erreur)));
        }
      }
    } finally {
      _enCours = false;
    }
  }

  /// Chromebook : crée la demande, la notification part vers les téléphones. Retourne l'id (ou null + message).
  static Future<(String?, String)> demander({required String type, required String libelle, String corps = '', String menu = '', String cle = ''}) async {
    final r = await Api.post('/api/gestion/vers-telephone', {'type': type, 'libelle': libelle, 'corps': corps, 'menu': menu, 'cle': cle});
    if (!r.ok || r.json is! Map || r.json['id'] == null) return (null, r.erreur.isEmpty ? 'Envoi impossible.' : r.erreur);
    final id = '${r.json['id']}';
    mesDemandes.add(id);
    final n = (r.json['envoyes'] as num?)?.toInt() ?? 0;
    return (id, n == 0 ? 'Aucun téléphone n’a reçu la notification : ouvrez la Gestion sur le téléphone, rubrique concernée.' : '');
  }

  /// Chromebook : photo ou scan pris sur le téléphone → (nom, octets) quand il arrive, null si annulé.
  static Future<(String, Uint8List)?> fichierDepuisTelephone(BuildContext context, {required bool scan, required String libelle}) async {
    final (id, alerte) = await demander(type: scan ? 'scan' : 'photo', libelle: libelle, corps: libelle);
    if (!context.mounted) return null;
    if (id == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(alerte)));
      return null;
    }
    final fini = await showDialog<Map>(context: context, barrierDismissible: false, builder: (_) => AttenteTelephone(id: id, texte: scan ? 'Scannez le document avec le téléphone' : 'Prenez la photo avec le téléphone', alerte: alerte));
    if (fini == null || fini['etat'] != 'fait') return null;
    final b = await Api.octets('/api/gestion/vers-telephone/${Uri.encodeComponent(id)}/fichier');
    if (b == null) return null;
    final ext = '${fini['mime']}' == 'image/png' ? 'png' : '${fini['mime']}' == 'application/pdf' ? 'pdf' : 'jpg';
    return ('${scan ? 'scan' : 'photo'}-${DateTime.now().millisecondsSinceEpoch}.$ext', b);
  }
}

/// Fenêtre d'attente (Chromebook) : interroge la demande toutes les 3 s, se ferme toute seule quand c'est fait.
class AttenteTelephone extends StatefulWidget {
  final String id, texte, alerte;
  const AttenteTelephone({super.key, required this.id, required this.texte, this.alerte = ''});
  @override
  State<AttenteTelephone> createState() => _AttenteTelephoneState();
}

class _AttenteTelephoneState extends State<AttenteTelephone> {
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 3), (_) async {
      final r = await Api.get('/api/gestion/vers-telephone/${Uri.encodeComponent(widget.id)}');
      if (!mounted || !r.ok || r.json is! Map) return;
      final e = '${r.json['etat']}';
      if (e != 'attente') {
        t?.cancel();
        Navigator.pop(context, r.json as Map);
      }
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        content: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFF1FFE5), border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Container(width: 14, height: 14, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, boxShadow: [BoxShadow(color: kV.withValues(alpha: .35), spreadRadius: 6)])),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('Envoyé sur votre téléphone · en attente', style: titre(16)),
                const SizedBox(height: 4),
                Text('${widget.texte}. Cette fenêtre se ferme toute seule dès que c’est fait.', style: texte(13, c: kG)),
                if (widget.alerte.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.alerte, style: texte(12.5, c: const Color(0xFFB35F00), w: FontWeight.w700))),
              ]),
            ),
          ]),
        ),
        actions: [
          OutlinedButton(
            onPressed: () async {
              t?.cancel();
              await Api.post('/api/gestion/vers-telephone/${Uri.encodeComponent(widget.id)}/annuler', {});
              if (context.mounted) Navigator.pop(context, {'etat': 'annule'});
            },
            child: const Text('Annuler'),
          ),
        ],
      );
}

/// Les deux boutons verts « Prendre en photo / Scanner sur mon téléphone » (à côté de « Choisir un fichier »)
class BoutonsTelephone extends StatelessWidget {
  final String libelle;
  final Future<void> Function(String nom, Uint8List octets) recu;
  final bool petit;
  const BoutonsTelephone({super.key, required this.libelle, required this.recu, this.petit = false});
  @override
  Widget build(BuildContext context) {
    Widget b(String t, IconData ic, bool scan) => Material(
          color: kV,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kBordBouton, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final f = await VersTel.fichierDepuisTelephone(context, scan: scan, libelle: libelle);
              if (f != null) await recu(f.$1, f.$2);
            },
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: petit ? 10 : 14, vertical: petit ? 8 : 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(ic, size: 18, color: kN), const SizedBox(width: 6), Text(t, style: titre(petit ? 13 : 14))]),
            ),
          ),
        );
    return Wrap(spacing: 8, runSpacing: 8, children: [
      b(petit ? 'Photo sur mon téléphone' : 'Prendre en photo sur mon téléphone', Icons.photo_camera_outlined, false),
      b(petit ? 'Scan sur mon téléphone' : 'Scanner sur mon téléphone', Icons.document_scanner_outlined, true),
    ]);
  }
}
