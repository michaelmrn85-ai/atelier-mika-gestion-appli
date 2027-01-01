import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart' hide showDialog;
import 'theme.dart';
import 'package:in_app_update/in_app_update.dart';

/// Pop-up « Mise à jour disponible » (Google Play) : au démarrage, si une version plus récente est publiée,
/// bouton « Mettre à jour » (téléchargement par Google Play) puis « Redémarrer » pour l'installer.
class MiseAJour {
  static bool _deja = false;

  static Future<void> verifier(BuildContext? Function() contexte, String de) async {
    if (_deja || !Platform.isAndroid) return;
    _deja = true;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) return;
      final ctx = contexte();
      if (ctx == null || !ctx.mounted) return;
      final go = await showDialog<bool>(context: ctx, builder: (_) => _Pop(prete: false, de: de));
      if (go != true) return;
      late StreamSubscription<InstallStatus> abo;
      abo = InAppUpdate.installUpdateListener.listen((s) async {
        if (s != InstallStatus.downloaded) return;
        await abo.cancel();
        final c2 = contexte();
        if (c2 == null || !c2.mounted) return;
        final re = await showDialog<bool>(context: c2, builder: (_) => _Pop(prete: true, de: de));
        if (re == true) await InAppUpdate.completeFlexibleUpdate();
      });
      await InAppUpdate.startFlexibleUpdate();
    } catch (_) {
      // pas installée depuis Google Play, ou Play indisponible : aucun pop-up
    }
  }
}

/// Maquette Formulaires v4 : petite carte sobre au milieu (440 px), bord fin, petits boutons
class _Pop extends StatelessWidget {
  final bool prete;
  final String de;
  const _Pop({required this.prete, required this.de});

  @override
  Widget build(BuildContext context) => CarteF(Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 30, height: 30,
              decoration: const BoxDecoration(color: kN, shape: BoxShape.circle),
              child: Icon(prete ? Icons.refresh_rounded : Icons.download_rounded, color: kV, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(prete ? 'Mise à jour installée' : 'Mise à jour disponible', style: titre(16, w: FontWeight.w600))),
          ]),
          const SizedBox(height: 10),
          Text(
              prete
                  ? 'La mise à jour est téléchargée. Redémarre l’appli pour l’utiliser.'
                  : 'Une nouvelle version $de est prête. Mets à jour pour profiter des dernières nouveautés.',
              style: texte(13.5, c: const Color(0xFF3B423A)).copyWith(height: 1.45)),
          const SizedBox(height: 18),
          Wrap(alignment: WrapAlignment.end, spacing: 10, runSpacing: 10, children: [
            if (!prete) BoutonM('Plus tard', () => Navigator.pop(context, false), leger: true),
            BoutonM(prete ? 'Redémarrer' : 'Mettre à jour', () => Navigator.pop(context, true), vert: true),
          ]),
        ]),
      ));
}
