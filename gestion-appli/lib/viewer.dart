import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'theme.dart';
import 'api.dart';

/// Visionneuse de fichiers de la Gestion : PDF et images (JPEG, PNG…) dans l'appli ;
/// « Ouvrir avec… » envoie le fichier vers l'appli d'impression ou de partage du téléphone.
class Visionneuse extends StatefulWidget {
  final String chemin, nom, type;
  const Visionneuse({super.key, required this.chemin, required this.nom, this.type = ''});

  static bool estImage(String nom, String type) => type.startsWith('image/') || RegExp(r'\.(png|jpe?g|gif|webp|bmp)$', caseSensitive: false).hasMatch(nom);
  static bool estPdf(String nom, String type) => type == 'application/pdf' || nom.toLowerCase().endsWith('.pdf');

  @override
  State<Visionneuse> createState() => _VisionneuseState();
}

class _VisionneuseState extends State<Visionneuse> {
  Uint8List? octets;
  bool fini = false;

  @override
  void initState() {
    super.initState();
    Api.octets(widget.chemin).then((b) {
      if (mounted) setState(() { octets = b; fini = true; });
    });
  }

  @override
  Widget build(BuildContext context) {
    final img = Visionneuse.estImage(widget.nom, widget.type), pdf = Visionneuse.estPdf(widget.nom, widget.type);
    Widget corps;
    if (!fini) {
      corps = const Center(child: CircularProgressIndicator(color: kV));
    } else if (octets == null) {
      corps = Center(child: Padding(padding: const EdgeInsets.all(30), child: Text('Fichier introuvable ou trop lourd.', style: texte(15, c: Colors.white))));
    } else if (img) {
      corps = InteractiveViewer(maxScale: 8, child: Center(child: Image.memory(octets!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Text('Image illisible.', style: texte(15, c: Colors.white)))));
    } else if (pdf) {
      corps = PdfViewer.data(octets!, sourceName: widget.nom);
    } else {
      corps = Center(child: Padding(padding: const EdgeInsets.all(30), child: Text('Ce type de fichier s’ouvre avec une autre appli : touchez « Ouvrir avec… ».', textAlign: TextAlign.center, style: texte(15, c: Colors.white))));
    }
    return Scaffold(
      backgroundColor: const Color(0xFF111411),
      appBar: AppBar(
        backgroundColor: kN,
        foregroundColor: Colors.white,
        title: Text(widget.nom, style: titre(15, c: Colors.white), overflow: TextOverflow.ellipsis),
        actions: [
          if (octets != null)
            TextButton.icon(
              onPressed: () async {
                final e = await Api.ouvrirOctets(octets!, widget.nom);
                if (e != null && context.mounted) message(context, e);
              },
              icon: const Icon(Icons.open_in_new, color: kV, size: 18),
              label: Text('Ouvrir avec…', style: texte(13, c: kV, w: FontWeight.w700)),
            ),
        ],
      ),
      body: corps,
    );
  }
}
