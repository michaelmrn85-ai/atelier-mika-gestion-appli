import 'package:flutter/material.dart';
import 'donnees.dart';
import 'menu.dart';
import 'theme.dart';

/// Accueil allégé — maquette 2.2-Z6 v2 validée le 27/12/2026 :
/// Bonjour + un seul bouton vert « + Nouvelle commande », 3 chiffres (à produire, prêtes, à encaisser),
/// puis « À faire maintenant » (une ligne = une action). Le chiffre d'affaires est dans Réglages › Comptabilité.
class Accueil extends StatelessWidget {
  const Accueil({super.key});

  static const _coul = [Color(0xFFC9F7A8), Color(0xFFE7DBFF), Color(0xFFCFE6FF), Color(0xFFFFE9D6)];
  static Color _c(String t) => _coul[t.codeUnits.fold<int>(0, (a, b) => a + b) % _coul.length];
  static String _ini(String t) {
    final m = RegExp(r'[A-Za-zÀ-ÿ0-9]+').allMatches(t).map((x) => x[0]!).take(2).toList();
    return m.isEmpty ? '•' : m.map((x) => x[0]).join().toUpperCase();
  }

  static String _resume(Map c) {
    final l = c['lignes'] is List ? (c['lignes'] as List).whereType<Map>().toList() : <Map>[];
    if (l.isEmpty) return 'Commande';
    final q = l.first['qte'] ?? l.first['quantite'];
    return '${q != null ? '$q ' : ''}${l.first['nom'] ?? l.first['produit'] ?? 'article'}${l.length > 1 ? ' + ${l.length - 1}' : ''}';
  }

  static String _jour(dynamic d) {
    final t = DateTime.tryParse('${d ?? ''}');
    if (t == null) return '';
    const mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
    return '${t.day} ${mois[t.month - 1]}';
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bx) {
        final large = bx.maxWidth >= 760;
        return ValueListenableBuilder<int>(
          valueListenable: Chiffres.tic,
          builder: (_, __, ___) {
            final h = DateTime.now().hour;
            final salut = h < 5 || h >= 18 ? 'Bonsoir' : 'Bonjour';
            final l = <Widget>[];
            for (final c in Chiffres.aProduire.take(4)) {
              final n = '${c['client'] ?? 'Client'}';
              l.add(_Ligne(_ini(n), _c(n), '$n · ${_resume(c)}', 'Commande du ${_jour(c['date'])}', 'Ouvrir', 'productionv2', vert: true));
            }
            for (final c in Chiffres.pretes.take(3)) {
              final n = '${c['client'] ?? 'Client'}';
              l.add(_Ligne(_ini(n), _c(n), '$n · ${_resume(c)}', 'Prête', 'Prévenir', 'productionv2'));
            }
            for (final d in Chiffres.facRetard.take(3)) {
              final reste = d['totaux'] is Map ? (d['totaux'] as Map)['reste'] as num? : null;
              l.add(_Ligne('€', const Color(0xFFCFE6FF), 'Facture ${d['ref'] ?? ''} · ${euros(reste)}', d['client'] is Map ? '${(d['client'] as Map)['nom'] ?? ''}' : '', 'Relancer', 'factures'));
            }
            for (final r in Chiffres.rdvAFaire.take(3)) {
              final dem = r['statut'] == 'demande';
              l.add(_Ligne('◷', const Color(0xFFECEFE8), '${r['heure'] != null ? '${r['heure']} · ' : ''}${r['nom'] ?? 'Rendez-vous'}', '${dem ? 'À confirmer · ' : ''}${r['objet'] ?? ''}${r['date'] != null ? ' · ${_jour(r['date'])}' : ''}', dem ? 'Confirmer' : '', 'chatrdv', vert: dem));
            }
            for (final a in Chiffres.avisAValider.take(3)) {
              final n = ((a['note'] as num?) ?? 0).toInt().clamp(0, 5);
              l.add(_Ligne('★', const Color(0xFFFFF1B8), '${'★' * n}${'☆' * (5 - n)} · ${a['nom'] ?? 'Client'}', 'Avis à valider · « ${'${a['commentaire'] ?? ''}'.length > 60 ? '${'${a['commentaire']}'.substring(0, 60)}…' : a['commentaire'] ?? ''} »', 'Valider', 'formavis', vert: true));
            }
            final m = Chiffres.mails ?? 0;
            if (m > 0) l.add(_Ligne('✉', const Color(0xFFECEFE8), '$m ${m > 1 ? 'mails à lire' : 'mail à lire'}', 'Boîte de réception', 'Lire', 'mail'));
            final k = [
              _Chiffre(Chiffres.prod == null ? '—' : '${Chiffres.aProduire.length}', 'à produire', 'productionv2'),
              _Chiffre(Chiffres.prod == null ? '—' : '${Chiffres.pretes.length}', large ? 'prêtes à remettre' : 'prêtes', 'productionv2'),
              _Chiffre(Chiffres.aEncaisser == null ? '—' : euros(Chiffres.aEncaisser), 'à encaisser', 'factures'),
            ];
            return RefreshIndicator(
              color: kN,
              onRefresh: Chiffres.charger,
              child: ListView(padding: EdgeInsets.fromLTRB(large ? 24 : 14, large ? 20 : 14, large ? 90 : 14, 90), children: [
                Row(children: [
                  const TraitVert(h: 22),
                  const SizedBox(width: 10),
                  Expanded(child: Text('$salut Michaël', style: titre(large ? 26 : 22))),
                  BoutonM(large ? 'Nouvelle commande' : 'Commande', () => Nav.aller('prisecommande'), ic: Icons.add_rounded, vert: true),
                ]),
                const SizedBox(height: 14),
                Row(children: [for (var i = 0; i < k.length; i++) ...[if (i > 0) SizedBox(width: large ? 12 : 8), Expanded(child: k[i])]]),
                const SizedBox(height: 16),
                const CarteBrouillons(),   // Formulaires 2027 : les brouillons en cours
                Row(children: [Text('À faire maintenant', style: texte(13, c: kG, w: FontWeight.w700)), const SizedBox(width: 8), const Expanded(child: Divider(color: kT, thickness: 1.5))]),
                const SizedBox(height: 8),
                if (l.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kT, width: 1.5)),
                    child: Text('Rien à faire, tout est à jour.', textAlign: TextAlign.center, style: texte(14.5, c: kG)),
                  )
                else
                  for (final w in l) Padding(padding: const EdgeInsets.only(bottom: 7), child: w),
              ]),
            );
          },
        );
      });
}

class _Chiffre extends StatelessWidget {
  final String v, lib, cle;
  const _Chiffre(this.v, this.lib, this.cle);
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kN, width: 2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Nav.aller(cle),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, style: titre(30))),
              Text(lib, style: texte(13, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      );
}

class _Ligne extends StatelessWidget {
  final String av, t, s, bouton, cle;
  final Color c;
  final bool vert;
  const _Ligne(this.av, this.c, this.t, this.s, this.bouton, this.cle, {this.vert = false});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kT, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Nav.aller(cle),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12)), child: av == '◷' ? const Icon(Icons.event_outlined, size: 20, color: kN) : av == '✉' ? const Icon(Icons.mail_outline, size: 20, color: kN) : Text(av, style: titre(13))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: titre(15), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (s.isNotEmpty) Text(s, style: texte(13, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              const SizedBox(width: 10),
              if (bouton.isNotEmpty) BoutonM(bouton, () => Nav.aller(cle), vert: vert, haut: 36) else Text('Voir', style: texte(13.5, c: kG, w: FontWeight.w600).copyWith(decoration: TextDecoration.underline)),
            ]),
          ),
        ),
      );
}
