// Aperçu de la signature des mails, telle que le client la reçoit (HTML fait par le serveur : POST /caisse/api/signatures/apercu).
// Sur Android (téléphone et Chromebook) : la vraie signature. Ailleurs : un dessin fidèle (logo + lignes).
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide showDialog;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'api.dart';
import 'theme.dart';

class ApercuSignature extends StatefulWidget {
  final Map? sig;
  final double haut;
  const ApercuSignature(this.sig, {super.key, this.haut = 150});
  @override
  State<ApercuSignature> createState() => _ApercuSignatureState();
}

class _ApercuSignatureState extends State<ApercuSignature> {
  static bool get _vrai => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  WebViewController? wc;
  String? cle;
  double? h; // hauteur réelle de la signature : l'aperçu s'agrandit vers le bas

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void didUpdateWidget(covariant ApercuSignature o) {
    super.didUpdateWidget(o);
    _charger();
  }

  Future<void> _charger() async {
    final s = widget.sig;
    if (!_vrai || s == null) return;
    final k = s.toString();
    if (k == cle) return;
    cle = k;
    final r = await Api.post('/caisse/api/signatures/apercu', {'signature': s});
    final html = r.json is Map ? '${(r.json as Map)['html'] ?? ''}' : '';
    if (!mounted || html.isEmpty) return;
    final c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) async {
        try {
          final v = await wc?.runJavaScriptReturningResult('Math.max(document.body.scrollHeight, document.documentElement.scrollHeight)');
          final n = double.tryParse('$v');
          if (n != null && n > 0 && mounted) setState(() => h = n + 6);
        } catch (_) {}
      }, onNavigationRequest: (q) {
        if (q.url.startsWith('about:') || q.url.startsWith('data:')) return NavigationDecision.navigate;
        launchUrl(Uri.parse(q.url), mode: LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      }))
      ..loadHtmlString(html);
    setState(() => wc = c);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sig;
    return Container(
      height: wc != null ? (h ?? widget.haut) : null,
      constraints: BoxConstraints(minHeight: wc != null ? 0 : 90),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBord, width: 1.5)),
      child: s == null
          ? Center(child: Text('Sans signature', style: texte(13, c: kG, w: FontWeight.w600)))
          : wc != null
              ? WebViewWidget(controller: wc!)
              : _dessin(s),
    );
  }

  Widget _dessin(Map s) {
    final nom = '${s['nomAffiche'] ?? s['nom'] ?? ''}', role = '${s['role'] ?? ''}', tel = '${s['tel'] ?? ''}';
    final site = '${s['site'] ?? 'atelier-mika.fr'}'.replaceFirst(RegExp(r'^https?://(www\.)?'), '');
    final adr = '${s['adresse'] ?? ''}', serv = '${s['services'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 4, height: 64, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(nom, style: titre(16)),
            if (role.isNotEmpty) Text(role, style: texte(12.5, c: kG, w: FontWeight.w600)),
            const SizedBox(height: 6),
            SvgPicture.asset('assets/logo/logo-long-noir-vert.svg', height: 22),
            const SizedBox(height: 6),
            Text([if (tel.isNotEmpty) tel, site].join(' · '), style: texte(12.5, w: FontWeight.w700)),
            if (adr.isNotEmpty) Text(adr, style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
            if (serv.isNotEmpty) Text(serv, style: texte(12, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]),
    );
  }
}

/// L'aperçu en grand, dans une fenêtre
Future<void> fenetreSignature(BuildContext context, Map sig) => showDialog(
      context: context,
      builder: (d) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: kN, width: 2)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(width: 5, height: 20, transform: Matrix4.skewX(-0.3), color: kV),
                const SizedBox(width: 10),
                Expanded(child: Text('Aperçu · ${sig['nom'] ?? 'Signature'}', style: titre(19))),
                IconButton(onPressed: () => Navigator.pop(d), icon: const Icon(Icons.close_rounded)),
              ]),
              const SizedBox(height: 4),
              Text('C’est ce que le client voit en bas de tes mails.', style: texte(13, c: kG)),
              const SizedBox(height: 12),
              ApercuSignature(sig, haut: 260),
            ]),
          ),
        ),
      ),
    );
