import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'theme.dart';
import 'data.dart';
import 'commandes.dart';

/// Lecteur de QR code des commandes : le QR du bon de commande (adresse « …/gestion/#scan/site:ID ») ou le QR / code remis au client
/// ouvre directement la commande (récap et boutons de l'étape Suivi : retrait, livraison atelier, Mondial Relay).
class EcranScan extends StatefulWidget {
  const EcranScan({super.key});
  @override
  State<EcranScan> createState() => _EcranScanState();
}

class _EcranScanState extends State<EcranScan> {
  final MobileScannerController ctrl = MobileScannerController(formats: const [BarcodeFormat.qrCode], detectionSpeed: DetectionSpeed.noDuplicates);
  bool occupe = false;
  String msg = '';

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  /// Retrouve la commande : clé de suivi (site:ID), identifiant, numéro (CMDWEB…) ou code de retrait du client
  static Cmd? chercher(String brut) {
    var t = brut.trim();
    final i = t.indexOf('#scan/');
    if (i >= 0) {
      t = t.substring(i + 6);
      try {
        t = Uri.decodeComponent(t);
      } catch (_) {}
    }
    final m = t.toLowerCase();
    if (m.isEmpty) return null;
    for (final c in Donnees.commandes) {
      final code = '${c.j['codeRetrait'] ?? ''}'.toLowerCase();
      final numC = '${Donnees.numeros[c.id] ?? ''}'.toLowerCase();
      if (c.cle.toLowerCase() == m || c.id.toLowerCase() == m || (numC.isNotEmpty && numC == m) || (code.isNotEmpty && code == m)) return c;
    }
    return null;
  }

  Future<void> ouvrir(String brut) async {
    if (occupe) return;
    setState(() {
      occupe = true;
      msg = '';
    });
    var c = chercher(brut);
    if (c == null) {
      await Donnees.charger();
      c = chercher(brut);
    }
    if (!mounted) return;
    if (c == null) {
      setState(() {
        occupe = false;
        msg = brut.contains('#scan/site:') || brut.length < 40 ? 'Aucune commande ne correspond à ce code.' : 'Ce QR code n’est pas une commande Atelier Mika.';
      });
      return;
    }
    await ctrl.stop();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DetailCommande(c!)));
  }

  Future<void> saisir() async {
    final t = TextEditingController();
    final v = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text('Saisir le code', style: titre(18)),
              content: TextField(controller: t, autofocus: true, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(hintText: 'Code du client ou n° de commande')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
                TextButton(onPressed: () => Navigator.pop(ctx, t.text), child: const Text('Ouvrir')),
              ],
            ));
    if (v != null && v.trim().isNotEmpty) ouvrir(v);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kN,
      appBar: AppBar(backgroundColor: kN, foregroundColor: Colors.white, title: Text('Scanner une commande', style: titre(18, c: Colors.white))),
      body: Stack(children: [
        MobileScanner(
          controller: ctrl,
          onDetect: (cap) {
            for (final b in cap.barcodes) {
              final v = b.rawValue;
              if (v != null && v.isNotEmpty) {
                ouvrir(v);
                break;
              }
            }
          },
          errorBuilder: (ctx, e, _) => Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('La caméra n’est pas disponible. Autorisez-la dans les réglages du téléphone, ou saisissez le code à la main.', textAlign: TextAlign.center, style: texte(15, c: Colors.white)))),
        ),
        Center(child: Container(width: 250, height: 250, decoration: BoxDecoration(border: Border.all(color: kV, width: 4), borderRadius: BorderRadius.circular(22)))),
        Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SafeArea(
                top: false,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (occupe) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Ouverture de la commande…', style: texte(14, c: Colors.white, w: FontWeight.w700))),
                  if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(msg, textAlign: TextAlign.center, style: texte(14, c: const Color(0xFFFFB4AB), w: FontWeight.w700))),
                  Text('Placez le QR code dans le cadre', style: texte(13.5, c: Colors.white)),
                  const SizedBox(height: 12),
                  SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton(
                          onPressed: saisir,
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                          child: Text('Saisir le code à la main', style: texte(14.5, c: Colors.white, w: FontWeight.w800)))),
                ]))),
      ]),
    );
  }
}
