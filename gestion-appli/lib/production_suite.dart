part of 'prisecommande.dart';

/// Production, suite (maquettes 2.0-C2 et 2.0-C3 validées) :
/// — étiquette faite sur Sendcloud quand Mondial Relay ne répond pas (étiquette déposée + lien de suivi pour le client) ;
/// — supprimer une commande avec un motif (client prévenu au choix, restaurable depuis Terminées › Supprimées) ;
/// — commandes d'un compte test : badge TEST, rien n'est envoyé ni facturé, supprimables d'un bouton.

const _motifs = [('doublon', 'Doublon'), ('client', 'Annulée par le client'), ('saisie', 'Erreur de saisie'), ('test', 'Commande test'), ('autre', 'Autre')];
const _scUrl = 'https://app.sendcloud.com/v2/shipping/list/orders';

/// Badge TEST rayé (noir, texte vert)
class BadgeTest extends StatelessWidget {
  final double t;
  const BadgeTest({super.key, this.t = 12});
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: t * .7, vertical: t * .2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: const LinearGradient(begin: Alignment(-1, -1), end: Alignment(-.82, -.5), colors: [kN, kN, Color(0xFF2B312B), Color(0xFF2B312B)], stops: [0, .5, .5, 1], tileMode: TileMode.repeated),
        ),
        child: Text('TEST', style: titre(t, c: kV).copyWith(letterSpacing: 1)),
      );
}

/// Bordure en pointillés (carte d'une commande test)
class _Pointille extends CustomPainter {
  final double r;
  const _Pointille(this.r);
  @override
  void paint(Canvas canvas, Size s) {
    final pa = Paint()
      ..color = kN
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(r)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, math.min(d + 7, m.length)), pa);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Pointille o) => false;
}

class CadrePointille extends StatelessWidget {
  final Widget child;
  const CadrePointille({super.key, required this.child});
  @override
  Widget build(BuildContext context) => CustomPaint(foregroundPainter: const _Pointille(18), child: child);
}

/// Petite boîte « à recopier » avec bouton Copier
Widget _aCopier(BuildContext context, List<(String, String)> L) => Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(color: const Color(0xFFF5F6F3), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        for (final (k, v) in L)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(width: 92, child: Text(k, style: texte(12.5, c: kG, w: FontWeight.w700))),
              Expanded(child: Text(v.isEmpty ? '—' : v, style: texte(14), overflow: TextOverflow.ellipsis)),
              SizedBox(
                height: 30,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10), side: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), backgroundColor: Colors.white),
                  onPressed: v.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: v));
                          message(context, '$k copié.');
                        },
                  child: Text('Copier', style: titre(12.5)),
                ),
              ),
            ]),
          ),
      ]),
    );

/// Titre de fenêtre : barre verte, titre, croix
Widget _teteFenetre(BuildContext context, String t) => Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 10, 14),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kT, width: 1.5))),
      child: Row(children: [const TraitVert(h: 20), const SizedBox(width: 10), Expanded(child: Text(t, style: titre(20))), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: kN))]),
    );

/// Fenêtre (Chromebook) au cadre noir et ombre verte, ou feuille du bas (téléphone)
Future<T?> _fenetre<T>(BuildContext context, {required bool large, required Widget Function(BuildContext, StateSetter) corps}) => large
    ? showDialog<T>(
        context: context,
        builder: (d) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Container(
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
              child: ClipRRect(borderRadius: BorderRadius.circular(22), child: StatefulBuilder(builder: corps)),
            ),
          ),
        ),
      )
    : showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (s) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(s).viewInsets.bottom), child: SafeArea(child: StatefulBuilder(builder: corps))),
      );

class _BoutonRouge extends StatelessWidget {
  final String t;
  final VoidCallback? onTap;
  final double haut;
  final bool plein, clair;
  const _BoutonRouge(this.t, this.onTap, {this.haut = 48, this.plein = false, this.clair = false});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: haut,
        child: Material(
          color: clair ? Colors.white : _rouge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: clair ? const BorderSide(color: Color(0xFFF0A8A8), width: 1.5) : BorderSide.none),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(mainAxisSize: plein ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.close_rounded, size: 19, color: clair ? _rouge : Colors.white), const SizedBox(width: 8), Flexible(child: Text(t, style: titre(15, c: clair ? _rouge : Colors.white), overflow: TextOverflow.ellipsis))]),
            ),
          ),
        ),
      );
}

extension _ProdSuite on _ProductionState {
  // ———————————————————————— 2.0-C3 : commandes test
  List<Map> get _tests => p.L.where((c) => p.test(c) && !p.supprimee(c) && !p.fini(c)).toList();

  Widget _bandeauTests(bool large) {
    final T = _tests;
    if (T.isEmpty || p.rech.isNotEmpty || !const ['nouveau', 'production', 'retrait', 'livraison'].contains(p.onglet)) return const SizedBox.shrink();
    final n = T.length;
    final btn = Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _supprimerTests(T),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), child: Text('Supprimer les commandes test', style: texte(13.5, c: kN, w: FontWeight.w600))),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.inventory_2_outlined, size: 20, color: kV),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$n commande${n > 1 ? 's' : ''} test en cours', style: titre(large ? 16 : 15, c: Colors.white)),
                Text('passée${n > 1 ? 's' : ''} avec un compte test : badge TEST, rien n’est envoyé, rien n’est facturé', style: texte(12.5, c: kRailTexte)),
              ]),
            ),
            if (large) ...[const SizedBox(width: 10), btn],
          ]),
          if (!large) ...[const SizedBox(height: 10), Align(alignment: Alignment.centerLeft, child: btn)],
        ]),
      ),
    );
  }

  Future<void> _supprimerTests(List<Map> T) async {
    if (!await _oui('Supprimer ${T.length > 1 ? 'les ${T.length} commandes test' : 'la commande test ${p.numero(T.first)}'} ? Rien n’est envoyé au client.')) return;
    await p.agir('Suppression…', () async {
      for (final c in T) {
        await p.supprimer(c, 'test', '', false);
      }
    });
    if (mounted && p.msg.isEmpty) message(context, T.length > 1 ? '${T.length} commandes test supprimées.' : 'Commande test supprimée.');
  }

  Future<void> _supprimerTest(Map c) async {
    await p.agir('Suppression de la commande test…', () => p.supprimer(c, 'test', '', false));
    if (Prod.ouverte.value == '${c['id']}') Prod.ouverte.value = null;
    if (mounted && p.msg.isEmpty) message(context, 'Commande test ${p.numero(c)} supprimée.');
  }

  /// Bandeau noir en haut d'une commande test
  Widget _bandeauTest(Map c, bool large) {
    final b = _BoutonRouge('Supprimer la commande test', () => _supprimerTest(c), haut: 44, clair: true);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        decoration: BoxDecoration(color: const Color(0xFFFFFBEB), border: Border.all(color: const Color(0xFFF0C77A), width: 1.5), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFFFE9B8), borderRadius: BorderRadius.circular(8)), child: Text('TEST', style: titre(13, c: const Color(0xFF8A5A00)))),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Commande test · compte test de ${c['client'] ?? ''}', style: titre(large ? 16 : 14.5)),
                const SizedBox(height: 2),
                Text('Rien n’est envoyé au client (ni mail, ni notification), pas de facture, pas dans le chiffre d’affaires. Toutes les étapes se testent normalement.', style: texte(12.5, c: const Color(0xFF5A3A00))),
              ]),
            ),
            if (large) ...[const SizedBox(width: 14), b],
          ]),
          if (!large) ...[const SizedBox(height: 10), b],
        ]),
      ),
    );
  }

  // ———————————————————————— 2.0-C3 : supprimer avec un motif
  Future<void> _supprimer(Map c) async {
    if (p.test(c)) return _supprimerTest(c);
    String? motif;
    var prevenir = true;
    final txt = TextEditingController();
    final ok = await _fenetre<bool>(context, large: widget.large, corps: (d, set) {
      Widget pastille((String, String) m) {
        final on = motif == m.$1;
        return Material(
          color: on ? kD : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: BorderSide(color: on ? kV : kBord, width: on ? 2 : 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: () => set(() {
              motif = m.$1;
              if (m.$1 == 'test' || m.$1 == 'doublon') prevenir = false;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 18, height: 18, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? kN : const Color(0xFF9AA394), width: 2)), child: on ? Container(width: 9, height: 9, decoration: const BoxDecoration(color: kN, shape: BoxShape.circle)) : null),
                const SizedBox(width: 9),
                Text(m.$2, style: texte(14, w: FontWeight.w700)),
              ]),
            ),
          ),
        );
      }

      return SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _teteFenetre(d, 'Supprimer ${widget.large ? 'la commande ' : ''}${p.numero(c)}'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('MOTIF', style: etiquette(10.5)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final m in _motifs) pastille(m)]),
              const SizedBox(height: 12),
              TextField(
                controller: txt,
                minLines: 2,
                maxLines: 3,
                style: texte(14.5),
                decoration: InputDecoration(hintText: 'Précise si besoin (ex. la cliente a annulé au téléphone)', hintStyle: texte(13.5, c: kG2), filled: true, fillColor: Colors.white, enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kBord, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kV, width: 2))),
              ),
              const SizedBox(height: 12),
              Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBordBouton, width: 1.5)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => set(() => prevenir = !prevenir),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      _CaseC(prevenir),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Prévenir le client avec le motif', style: texte(15, w: FontWeight.w800)), Text('mail + notification · sa commande passe en « Annulée »', style: texte(12.5, c: kG))])),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const _Info('Les factures déjà faites ne sont pas touchées. La commande reste dans « Terminées › Supprimées » avec le motif, et peut être restaurée.'),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                if (widget.large) _BoutonB('Garder la commande', () => Navigator.pop(d, false)) else Expanded(child: _BoutonB('Garder', () => Navigator.pop(d, false), plein: true)),
                const SizedBox(width: 10),
                if (widget.large) _BoutonRouge('Supprimer la commande', motif == null ? null : () => Navigator.pop(d, true)) else Expanded(child: _BoutonRouge('Supprimer', motif == null ? null : () => Navigator.pop(d, true), plein: true)),
              ]),
              if (motif == null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Choisis d’abord le motif.', textAlign: TextAlign.right, style: texte(12, c: kG, w: FontWeight.w600))),
            ]),
          ),
        ]),
      );
    });
    if (ok != true || motif == null) return;
    final ouvert = Prod.ouverte.value == '${c['id']}';
    final r = await p.agir('Suppression de la commande…', () => p.supprimer(c, motif!, txt.text.trim(), prevenir));
    if (r && ouvert) Prod.ouverte.value = null;
    if (mounted && r) message(context, 'Commande ${p.numero(c)} supprimée${prevenir ? ' · client prévenu' : ''}.');
  }

  /// Commande supprimée : motif + Restaurer
  Widget _bandeauSupprimee(Map c) {
    final x = _m(p.sv(c)['suppression']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFFFDE7E5), border: Border.all(color: _rouge.withValues(alpha: .4), width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          const Icon(Icons.delete_outline_rounded, color: _rouge),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Commande supprimée le ${_jjmm(p.sv(c)['supprimee'])}', style: titre(15, c: _rouge)),
              Text([if (_v(x['libelle'])) 'Motif : ${x['libelle']}', if (_v(x['texte'])) '« ${x['texte']} »', _v(x['prevenu']) ? 'client prévenu' : 'client non prévenu'].join(' · '), style: texte(12.5, c: _rouge)),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _restaurer(Map c) async {
    final ok = await p.agir('Restauration…', () => p.sPost(c, '/restaurer'));
    if (ok && mounted) message(context, 'Commande ${p.numero(c)} restaurée.');
  }

  // ———————————————————————— 2.0-C2 : étiquette Sendcloud
  bool _modeSc(Map c) {
    final s = p.sv(c);
    return !_v(_m(s['mr'])['numero']) && (_manuel || _scOn.contains('${c['id']}') || s['etiquette'] != null || _v(_m(s['colis'])['transporteur'] == 'sendcloud'));
  }

  /// Choix Auto / Manuel (en cas de souci technique avec Sendcloud)
  Widget _choixEnvoi(Map c) => Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('MODE D’ENVOI', style: etiquette(10.5)),
        _Puce('Auto', s: 'API Sendcloud · étiquette créée', on: !_manuel, onTap: () => _modeEnvoi(false)),
        _Puce('Manuel', s: 'lien + n° de suivi', on: _manuel, onTap: () => _modeEnvoi(true)),
      ]);

  Future<void> _modeEnvoi(bool m) async {
    if (m == _manuel) return;
    _rafr(() => _manuel = m);
    (await SharedPreferences.getInstance()).setBool('envoiManuel', m);
  }

  bool _mrEnPanne(Map c) => _mrKo.contains('${c['id']}') && !_v(_m(p.sv(c)['mr'])['numero']);

  List<(String, String)> _infosSc(Map c) {
    final X = _m(p.EXP[c['id']]), pt = _m(X['point']);
    final pk = _poids.text.trim().isNotEmpty ? _poids.text.trim() : '${X['poidsPese'] ?? X['poidsKg'] ?? ''}'.replaceAll('.', ',');
    final num = '${pt['id'] ?? pt['numero'] ?? pt['num'] ?? ''}';
    return [
      ('Nom', '${c['client'] ?? ''}'),
      ('Point relais', [if (_v(pt['nom'])) '${pt['nom']}', if (num.isNotEmpty && num != 'null') 'n° $num'].join(' · ')),
      ('Poids', pk.isEmpty || pk == 'null' ? '' : '$pk kg'),
      ('Tél.', '${c['tel'] ?? ''}'),
    ];
  }

  Future<void> _ouvrirSendcloud(Map c) async {
    final ok = await _fenetre<bool>(context, large: widget.large, corps: (d, set) => SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _teteFenetre(d, 'Faire l’étiquette avec Sendcloud'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text.rich(TextSpan(children: [const TextSpan(text: 'Sendcloud s’ouvre dans un nouvel onglet. Crée l’envoi '), TextSpan(text: 'Mondial Relay · point relais', style: texte(14.5, w: FontWeight.w800)), const TextSpan(text: ' avec ces informations, imprime l’étiquette, puis reviens ici.')]), style: texte(14.5, c: kG)),
                const SizedBox(height: 12),
                _aCopier(d, _infosSc(c)),
                const SizedBox(height: 12),
                const _Info('La commande reste à l’étape « Étiquette et envoi » : rien n’est perdu.'),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  _BoutonB('Annuler', () => Navigator.pop(d, false)),
                  const SizedBox(width: 10),
                  _BoutonV('Ouvrir Sendcloud', () => Navigator.pop(d, true), ic: Icons.upload_rounded),
                ]),
              ]),
            ),
          ]),
        ));
    if (ok != true) return;
    _rafr(() => _scOn.add('${c['id']}'));
    launchUrl(Uri.parse(_scUrl), mode: LaunchMode.externalApplication);
  }

  Future<void> _deposerEtiquette(Map c) async {
    final r = await FilePicker.platform.pickFiles(withData: true, type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png']);
    final f = r?.files.firstOrNull;
    if (f == null || f.bytes == null) return;
    if (f.bytes!.length > 8 * 1024 * 1024) return _rafr(() => p.msg = 'Fichier trop lourd (8 Mo maximum).');
    final ok = await p.agir('Envoi de l’étiquette…', () async {
      final x = await Api.postLong('/caisse/api/production-suivi/${Uri.encodeComponent(p.cle(c))}/etiquette', {'donnees': base64Encode(f.bytes!), 'nom': f.name});
      if (!x.ok) throw x.erreur;
    });
    if (ok && mounted) message(context, 'Étiquette déposée.');
  }

  String _lienSc() {
    final u = _lien.text.trim(), n = _numSc.text.trim();
    if (RegExp(r'^https://\S{4,}$').hasMatch(u)) return u;
    if (RegExp(r'^[A-Za-z0-9-]{4,40}$').hasMatch(n)) return 'https://www.mondialrelay.fr/suivi-de-colis/?numeroExpedition=${Uri.encodeComponent(n)}';
    return '';
  }

  Future<void> _colisSc(Map c) async {
    final u = _lien.text.trim(), n = _numSc.text.trim();
    if (_lienSc().isEmpty) return _rafr(() => p.msg = 'Colle le lien de suivi Sendcloud (https://…) ou tape le n° de suivi.');
    final ok = await p.agir('Enregistrement du colis…', () => p.sPost(c, '/colis', {'transporteur': 'sendcloud', 'numero': n, 'url': RegExp(r'^https://').hasMatch(u) ? u : '', if (_manuel) 'manuel': true}));
    if (ok && mounted) message(context, p.test(c) ? 'Colis enregistré (commande test : le client n’est pas prévenu).' : 'Colis enregistré : le lien de suivi part au client (mail + appli + site).');
  }

  /// Étape 7 quand Mondial Relay n'a pas pu créer l'étiquette
  List<Widget> _envoiPanne(Map c) => [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(color: const Color(0xFFFDEDEB), border: Border.all(color: const Color(0xFFF3B9B3), width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.close_rounded, color: _rouge, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('L’étiquette n’a pas pu être créée', style: titre(15, c: _rouge)),
                Text('Sendcloud ne répond pas pour le moment. Tu peux réessayer, ou faire l’étiquette à la main sur Sendcloud et revenir ici.', style: texte(13.5, c: _rouge, w: FontWeight.w600)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Puce('Réessayer', s: 'avec le poids pesé', on: false, onTap: () => _etiquetteMr(c)),
          _Puce('Faire à la main sur Sendcloud', s: 'ouvre Sendcloud · infos prêtes à copier', on: true, onTap: () => _ouvrirSendcloud(c)),
          _Puce('Étiquette demi-A4', s: 'logo + nom du client', on: false, onTap: () => Api.ouvrirPdf('/api/reception/etiquettes.pdf?ids=${Uri.encodeComponent('${c['id']}')}', 'etiquette-${p.numero(c)}')),
        ]),
      ];

  /// Étape 7 : étiquette faite sur Sendcloud
  List<Widget> _envoiSendcloud(Map c, bool large) {
    final et = _m(p.sv(c)['etiquette']);
    final pdf = '${et['type'] ?? ''}'.contains('pdf');
    Text sec(String t) => Text(t, style: etiquette(10.5));
    final man = _manuel;
    return [
      if (p.sv(c)['colis'] == null) ...[_choixEnvoi(c), const SizedBox(height: 12)],
      Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(9)), child: Text(man ? 'Manuel' : 'Sendcloud', style: titre(12.5, c: man ? kV : Colors.white))),
            Text(man ? 'Envoi manuel' : 'Étiquette faite sur Sendcloud', style: titre(large ? 17 : 15.5)),
            _BoutonB('Ouvrir Sendcloud', () => launchUrl(Uri.parse(_scUrl), mode: LaunchMode.externalApplication), ic: Icons.upload_rounded, haut: 38),
          ]),
          const SizedBox(height: 14),
          sec(man ? 'À RECOPIER SUR L’ÉTIQUETTE' : 'À RECOPIER DANS SENDCLOUD'),
          const SizedBox(height: 6),
          _aCopier(context, _infosSc(c)),
          const SizedBox(height: 14),
          sec(man ? '1 · L’ÉTIQUETTE (FACULTATIF)' : '1 · L’ÉTIQUETTE'),
          const SizedBox(height: 6),
          if (et.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Container(width: 44, height: 52, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(8)), child: Text(pdf ? 'PDF' : 'IMG', style: titre(11.5, c: kV))),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_v(et['nom']) ? '${et['nom']}' : 'etiquette', style: texte(14.5, w: FontWeight.w800), overflow: TextOverflow.ellipsis), Text('déposée le ${_jjmm(et['le'])} à ${_heure(et['le'])}', style: texte(12.5, c: kG))])),
                const SizedBox(width: 8),
                Material(
                  color: kPale,
                  borderRadius: BorderRadius.circular(99),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () => Api.ouvrirPdf('/caisse/api/production-suivi/${Uri.encodeComponent(p.cle(c))}/etiquette', 'etiquette-${p.numero(c)}'),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.check_rounded, size: 16, color: kVt), const SizedBox(width: 6), Text('Imprimer', style: texte(13.5, c: kVt, w: FontWeight.w800))])),
                  ),
                ),
                IconButton(onPressed: () => _deposerEtiquette(c), icon: const Icon(Icons.swap_horiz_rounded, size: 19, color: kG), tooltip: 'Remplacer'),
              ]),
            )
          else
            CadrePointille(
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _deposerEtiquette(c),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [const Icon(Icons.upload_file_rounded, color: kN), const SizedBox(width: 12), Expanded(child: Text(man ? 'Déposer l’étiquette (PDF, PNG ou JPEG)' : 'Déposer l’étiquette Sendcloud (PDF, PNG ou JPEG)', style: texte(14, w: FontWeight.w700)))]),
                ),
              ),
            ),
          const SizedBox(height: 14),
          sec('2 · LE LIEN DE SUIVI POUR LE CLIENT'),
          const SizedBox(height: 6),
          TextField(
            controller: _lien,
            onChanged: (_) => _rafr(() {}),
            style: texte(14, w: FontWeight.w600),
            decoration: InputDecoration(
              isDense: true,
              hintText: man ? 'Colle ici le lien de suivi (https://…)' : 'Colle ici le lien de suivi Sendcloud (https://…)',
              hintStyle: texte(13.5, c: kG2),
              prefixIcon: const Icon(Icons.link_rounded, color: kN, size: 19),
              suffixIcon: RegExp(r'^https://\S{4,}$').hasMatch(_lien.text.trim()) ? const Icon(Icons.check_rounded, color: kN, size: 19) : null,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBordBouton, width: 1.5)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [const Expanded(child: Divider(color: kT, thickness: 1.5)), Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('ou', style: texte(12.5, c: kG, w: FontWeight.w700))), const Expanded(child: Divider(color: kT, thickness: 1.5))]),
          ),
          CadrePointille(
            child: TextField(
              controller: _numSc,
              onChanged: (_) => _rafr(() {}),
              style: texte(14, w: FontWeight.w600),
              decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: 'N° de suivi seul (ex. 48291063) : le lien Mondial Relay est fait pour toi', hintStyle: texte(13.5, c: kG2), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15)),
            ),
          ),
          if (man) const Padding(padding: EdgeInsets.only(top: 12), child: _Info('La Gestion suit ce lien toute seule (toutes les 30 min) : « Suivi de livraison » se met à jour, et la commande se ferme quand le colis est livré.')),
        ]),
      ),
    ];
  }
}

/// Aperçu de la 1re page d'un PDF de la Gestion (page A4 de l'étiquette Sendcloud, maquette 2.0-C4)
class ApercuPdf extends StatefulWidget {
  final String chemin;
  final double largeur;
  const ApercuPdf(this.chemin, {super.key, this.largeur = 252});
  @override
  State<ApercuPdf> createState() => _ApercuPdfState();
}

class _ApercuPdfState extends State<ApercuPdf> {
  static final Map<String, Future<ui.Image?>> _cache = {};
  late Future<ui.Image?> f = _cache.putIfAbsent(widget.chemin, _charger);

  Future<ui.Image?> _charger() async {
    try {
      final o = await Api.octets(widget.chemin);
      if (o == null) return null;
      pdfrxFlutterInitialize();
      final d = await PdfDocument.openData(o);
      final pg = d.pages.first, k = 600 / pg.width;
      final img = await pg.render(fullWidth: pg.width * k, fullHeight: pg.height * k, backgroundColor: 0xFFFFFFFF);
      final u = img == null ? null : await img.createImage();
      img?.dispose();
      await d.dispose();
      return u;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.largeur, h = w * 297 / 210;
    return FutureBuilder<ui.Image?>(
      future: f,
      builder: (_, s) => Container(
        width: w,
        height: h,
        decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 2))]),
        child: s.data != null
            ? RawImage(image: s.data, fit: BoxFit.contain)
            : Center(child: s.connectionState == ConnectionState.done ? Text('Aperçu indisponible', style: texte(12, c: kG)) : const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: kN))),
      ),
    );
  }
}

extension _ProdA4 on _ProductionState {
  /// Étiquette créée par Sendcloud (page A4 complète)
  bool _scA4(Map c) {
    final mr = _m(p.sv(c)['mr']);
    return mr['fournisseur'] == 'sendcloud' && _v(mr['numero']);
  }

  String _cheminEt(Map c) => '/caisse/api/production-suivi/${Uri.encodeComponent(p.cle(c))}/etiquette';

  Future<void> _imprimerA4(Map c) async {
    final o = await Api.octets(_cheminEt(c));
    if (o == null) return _rafr(() => p.msg = 'Étiquette introuvable : réessaie dans un instant.');
    await Printing.layoutPdf(name: 'etiquette-${p.numero(c)}', onLayout: (_) async => o);
  }

  /// Maquette 2.0-C4 · écran 2 : étiquette créée, aperçu de la page A4, imprimer / télécharger, lien de suivi récupéré tout seul
  List<Widget> _envoiA4(Map c, bool large) {
    final mr = _m(p.sv(c)['mr']);
    final droite = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('PAGE A4 COMPLÈTE', style: etiquette(12)),
      const SizedBox(height: 6),
      Text.rich(TextSpan(style: texte(14, c: const Color(0xFF3D443A)).copyWith(height: 1.5), children: const [
        TextSpan(text: 'En haut : l’étiquette Mondial Relay '),
        TextSpan(text: 'à sa vraie taille', style: TextStyle(fontWeight: FontWeight.w800, color: kN)),
        TextSpan(text: ' (le code-barres reste lisible au point relais).\nEn bas : ton logo et le nom du client.'),
      ])),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        _BoutonV('Imprimer la page A4', () => _imprimerA4(c), ic: Icons.download_rounded, haut: 46),
        _BoutonB('Télécharger le PDF', () => Api.ouvrirPdf(_cheminEt(c), 'etiquette-${p.numero(c)}'), haut: 46),
      ]),
      const SizedBox(height: 14),
      Text('LIEN DE SUIVI', style: etiquette(12)),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const Icon(Icons.link_rounded, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(_v(mr['url']) ? 'Récupéré tout seul depuis Sendcloud' : 'En attente chez Sendcloud', style: texte(14, w: FontWeight.w600))),
          if (_v(mr['url'])) const Icon(Icons.check_rounded, size: 18, color: kVt),
        ]),
      ),
      const SizedBox(height: 10),
      const _Info('Pas de QR code : Sendcloud crée l’envoi Mondial Relay classique (étiquette à coller). Au « Colis déposé », le client reçoit le lien de suivi : mail + notification + « Suivre mon colis ».'),
      if (_v(mr['clientPrevenuLe'])) Padding(padding: const EdgeInsets.only(top: 10), child: _Info('Suivi envoyé au client le ${_jjmm(mr['clientPrevenuLe'])} à ${_heure(mr['clientPrevenuLe'])}')),
    ]);
    final apercu = Container(
      padding: EdgeInsets.all(large ? 18 : 14),
      decoration: BoxDecoration(color: const Color(0xFFE9ECE6), borderRadius: BorderRadius.circular(14)),
      child: Center(child: ApercuPdf(_cheminEt(c), largeur: large ? 236 : 210)),
    );
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(10)), child: Text('Sendcloud', style: titre(13, c: Colors.white))),
            const SizedBox(width: 12),
            Expanded(child: Text(large ? 'Étiquette créée · Mondial Relay point relais' : 'Étiquette créée', style: titre(large ? 18 : 16), maxLines: 2, overflow: TextOverflow.ellipsis)),
            const Icon(Icons.check_rounded, size: 18, color: kVt),
            const SizedBox(width: 4),
            Text('n° ${mr['numero']}', style: titre(large ? 16 : 14, c: kVt)),
          ]),
          const SizedBox(height: 14),
          if (large) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [apercu, const SizedBox(width: 22), Expanded(child: droite)]) else ...[apercu, const SizedBox(height: 14), droite],
        ]),
      ),
    ];
  }
}


/// Bouton « Mail » de la commande : écrire au client sans quitter la Production (envoyé avec ta signature, rangé dans Mail › Envoyés)
Future<void> _mailClient(BuildContext context, Prod p, Map c) async {
  final large = MediaQuery.of(context).size.width >= 900;
  final a = '${c['email'] ?? ''}'.trim();
  final sujet = TextEditingController(text: 'Votre commande ${p.numero(c)} — Atelier Mika');
  final corps = TextEditingController(text: 'Bonjour,\n\n\n\nBonne journée,');
  corps.selection = const TextSelection.collapsed(offset: 10);
  await Ml.e.chargerSigs();
  if (!context.mounted) return;
  var occupe = false;
  String err = '';
  InputDecoration deco(String h) => InputDecoration(
        isDense: true,
        hintText: h,
        hintStyle: texte(13.5, c: kG2),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
      );
  final ok = await _fenetre<bool>(context, large: large, corps: (d, set) => SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _teteFenetre(d, 'Écrire au client'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('À', style: etiquette(10.5)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: kPale, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Icon(Icons.person_outline_rounded, size: 19, color: kN),
                  const SizedBox(width: 10),
                  Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '${c['client'] ?? ''}', style: texte(14, w: FontWeight.w800)), TextSpan(text: '  $a', style: texte(13.5, c: kG))]), overflow: TextOverflow.ellipsis)),
                ]),
              ),
              const SizedBox(height: 12),
              Text('OBJET', style: etiquette(10.5)),
              const SizedBox(height: 6),
              TextField(controller: sujet, style: texte(14, w: FontWeight.w700), decoration: deco('Objet du mail')),
              const SizedBox(height: 12),
              Text('MESSAGE', style: etiquette(10.5)),
              const SizedBox(height: 6),
              TextField(controller: corps, autofocus: true, minLines: 7, maxLines: 14, style: texte(14), decoration: deco('Écris ton message')),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text('TA SIGNATURE', style: etiquette(10.5))),
                if (Ml.e.sigDe(_MlEcr('Nouveau message')) != null) TextButton.icon(onPressed: () => fenetreSignature(d, Ml.e.sigDe(_MlEcr('Nouveau message'))!), icon: const Icon(Icons.zoom_out_map_rounded, size: 16, color: kN), label: Text('Voir en grand', style: texte(12.5, w: FontWeight.w800))),
              ]),
              const SizedBox(height: 4),
              ApercuSignature(Ml.e.sigDe(_MlEcr('Nouveau message')), haut: 140),
              const SizedBox(height: 10),
              const _Info('Le mail part avec cette signature et il est rangé dans Mail › Envoyés.'),
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err, style: texte(13.5, c: _rouge, w: FontWeight.w700))),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                _BoutonB('Annuler', () => Navigator.pop(d, false)),
                const SizedBox(width: 10),
                _BoutonV('Envoyer', occupe
                    ? null
                    : () async {
                        final t = corps.text.trim();
                        if (t.replaceAll(RegExp(r'Bonjour,|Bonne journée,|\s'), '').isEmpty) return set(() => err = 'Écris ton message avant d’envoyer.');
                        if (sujet.text.trim().isEmpty) return set(() => err = 'Indique un objet.');
                        set(() { occupe = true; err = ''; });
                        final r = await Api.postLong('/caisse/api/mail/send', {
                          'to': a,
                          'subject': sujet.text.trim(),
                          'heading': 'Nouveau message',
                          'paragraphs': ['<!--R-->${_mlVersHtml(t)}'],
                          'plain': true,
                          'signatureId': '${Ml.e.sigDe(_MlEcr('Nouveau message'))?['id'] ?? ''}',
                        });
                        if (!d.mounted) return;
                        if (r.ok) return Navigator.pop(d, true);
                        set(() { occupe = false; err = 'Envoi impossible : ${r.erreur}'; });
                      }, ic: Icons.send_rounded, occupe: occupe),
              ]),
            ]),
          ),
        ]),
      ));
  if (ok == true && context.mounted) message(context, 'Mail envoyé à $a.');
}
