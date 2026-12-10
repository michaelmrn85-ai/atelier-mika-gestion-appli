import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'api.dart';
import 'theme.dart';

/// Les rubriques déjà disponibles sur le serveur et non encore portées en Flutter.
class GestionModule extends StatefulWidget {
  final String nom;
  final String rubrique;
  const GestionModule(this.nom, this.rubrique, {super.key});

  @override
  State<GestionModule> createState() => _GestionModuleState();
}

class _GestionModuleState extends State<GestionModule> {
  late final WebViewController _web = WebViewController();
  bool _charge = false;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _ouvrir();
  }

  Future<void> _ouvrir() async {
    setState(() {
      _erreur = null;
      _charge = false;
    });
    final origine = Uri.parse(base);
    try {
      if (!Api.connecte) {
        if (mounted) setState(() => _erreur = 'Reconnectez-vous à la Gestion.');
        return;
      }
      await _web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await _web.setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (requete) {
          if (!requete.isMainFrame) return NavigationDecision.navigate;
          final cible = Uri.tryParse(requete.url);
          if (cible == null || cible.scheme != origine.scheme || cible.host != origine.host || cible.port != origine.port) return NavigationDecision.prevent;
          if (cible.path == '/connexion') {
            if (mounted) setState(() => _erreur = 'Session expirée. Reconnectez-vous à la Gestion.');
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
        onPageFinished: (_) async {
          if (!mounted || _erreur != null) return;
          try {
            await _web.runJavaScript('''
              const gestion = document.getElementById('g27');
              if (gestion) {
                const style = document.createElement('style');
                style.textContent = '#g27 > aside { display:none !important } #g27 > main { padding:14px !important; min-width:0 }';
                document.head.appendChild(style);
              }
            ''');
            if (mounted) setState(() => _charge = true);
          } catch (_) {
            if (mounted) setState(() => _erreur = 'La rubrique est indisponible.');
          }
        },
        onHttpError: (erreur) {
          if (!mounted || erreur.request?.uri.path != '/api/gestion/session-appli') return;
          final statut = erreur.response?.statusCode;
          setState(() => _erreur = statut == 401
              ? 'Session expirée. Reconnectez-vous à la Gestion.'
              : 'Impossible de charger cette rubrique.');
        },
        onWebResourceError: (erreur) {
          if (erreur.isForMainFrame == true && mounted) {
            setState(() => _erreur = 'Impossible de charger cette rubrique.');
          }
        },
      ));
      if (mounted) await Api.ouvrirGestionWeb(_web, widget.rubrique);
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Impossible de charger cette rubrique.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: BarreHaut(widget.nom),
        body: _erreur != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_erreur!, style: texte(14)),
                TextButton(onPressed: _ouvrir, child: const Text('Réessayer')),
              ]))
            : Stack(children: [
                WebViewWidget(controller: _web),
                if (!_charge) const ColoredBox(
                  color: Colors.white,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ]),
      );
}
