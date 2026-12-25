part of 'prisecommande.dart';

// Mail · Journal des envois, téléphone, et réponse rapide depuis la notification (maquette 2.0-H)

const _mlCoulType = {
  'Facture': (Color(0xFFE3F5D6), Color(0xFF2F7A0C)),
  'Devis': (kN, kV),
  'BAT': (kN, kV),
  'Livraison': (Color(0xFFFFF1D6), Color(0xFF8A5A00)),
  'Relance': (Color(0xFFFFF1D6), Color(0xFF8A5A00)),
  'Mailing': (kN, Colors.white),
  'Mail': (Color(0xFFE6EAE1), Color(0xFF3D443A)),
  'Commande': (Color(0xFFE3F5D6), Color(0xFF2F7A0C)),
};
const _mlFiltresJ = [('Devis', 'Devis'), ('Facture', 'Factures'), ('Livraison', 'Livraison'), ('BAT', 'BAT'), ('Relance', 'Relances'), ('Mailing', 'Mailings'), ('Compte', 'Compte client'), ('Avis', 'Avis'), ('Commande', 'Commandes'), ('Mail', 'Mails écrits')];

bool _mlEchec(Map l) => l['resultat'] == 'echec' && l['renvoye'] == null;
bool _mlEchecL(Map l) => _mlEchec(l) || (l['type'] == 'Mailing' && ((l['echecs'] as num?) ?? 0) > 0);

class _MlType extends StatelessWidget {
  final String t;
  const _MlType(this.t);
  @override
  Widget build(BuildContext context) {
    final c = _mlCoulType[t] ?? (kGrisBtn, kG);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: c.$1, borderRadius: BorderRadius.circular(99)),
      child: Text(t == 'Mail' ? 'Mail écrit' : t, style: titre(11, c: c.$2), maxLines: 1),
    );
  }
}

String _mlHeureJ(Object? iso) {
  final d = _mlDate(iso);
  if (d == null) return '';
  final h = '${_p2(d.hour)}:${_p2(d.minute)}', auj = DateTime.now();
  final j = DateTime(auj.year, auj.month, auj.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  return j == 0 ? h : j == 1 ? 'Hier $h' : '${_p2(d.day)}/${_p2(d.month)} $h';
}

String _mlResultat(Map l) {
  if (l['type'] == 'Mailing') return ((l['echecs'] as num?) ?? 0) > 0 ? '× ${l['echecs']} échec${(l['echecs'] as num) > 1 ? 's' : ''}' : '✓ Envoyé';
  if (l['renvoye'] != null) { final r = _mlDate(l['renvoye']); return '↻ Renvoyé ${r == null ? '' : '${_p2(r.hour)}:${_p2(r.minute)}'}'; }
  return l['resultat'] == 'ok' ? '✓ Envoyé' : '× Échec';
}

Color _mlCoulRes(Map l) => _mlResultat(l).startsWith('✓') ? kVt : _mlResultat(l).startsWith('×') ? _dfRouge : kG;

class _MlJournal extends StatefulWidget {
  final Ml e;
  final bool large;
  const _MlJournal(this.e, {required this.large});
  @override
  State<_MlJournal> createState() => _MlJournalState();
}

class _MlJournalState extends State<_MlJournal> {
  String? ouvert;
  int nb = 150;
  Ml get e => widget.e;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (e.journal == null && !e.occupe) e.chargerJournal();
    });
  }

  List<Map> get tout => [for (final l in _l(e.journal?['lignes'])) if (l is Map) l];
  List<Map> get lignes => tout.where((l) => e.jFiltre == 'echecs' ? _mlEchecL(l) : e.jFiltre.isEmpty || l['type'] == e.jFiltre).toList();

  (int, int, int, String) _chiffres() {
    final maint = DateTime.now();
    final mois = tout.where((l) => _mlDate(l['le'])?.month == maint.month && _mlDate(l['le'])?.year == maint.year).toList();
    int n(Map l) => l['type'] == 'Mailing' ? ((l['nb'] as num?) ?? 1).toInt() : 1;
    final env = mois.fold<int>(0, (s, l) => s + n(l));
    final ok = mois.fold<int>(0, (s, l) => s + (l['type'] == 'Mailing' ? ((l['ok'] as num?) ?? 0).toInt() : (l['resultat'] == 'ok' || l['renvoye'] != null ? 1 : 0)));
    final auj = ((_m(e.journal?['jour'])['envoyes'] as num?) ?? 0).toInt();
    final pc = env == 0 ? '—' : '${(ok / env * 100).toStringAsFixed(1).replaceAll('.', ',').replaceAll(',0', '')} %';
    return (env, auj, tout.where(_mlEchecL).length, pc);
  }

  Future<void> _renvoyer(Map l) async {
    var adresse = '';
    if (RegExp(r'adresse refusée|n’existe pas|pleine', caseSensitive: false).hasMatch('${l['raison'] ?? ''}')) {
      final c = TextEditingController(text: '${l['adresse'] ?? ''}');
      final ok = await _fenetreDf<bool>(context,
          titre_: 'Renvoyer le mail',
          corps: (c2, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Le serveur du client a refusé l’adresse. Corrige-la si besoin :', style: texte(13.5, c: kG, w: FontWeight.w600)),
                const SizedBox(height: 10),
                TextField(controller: c, keyboardType: TextInputType.emailAddress, style: texte(14, w: FontWeight.w600), decoration: InputDecoration(enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBord, width: 1.5)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)))),
              ]),
          pied: (c2, set) => [_BoutonB('Annuler', () => Navigator.pop(c2, false), haut: 44), _BoutonV('Renvoyer', () => Navigator.pop(c2, true), ic: Icons.refresh_rounded, haut: 44)]);
      if (ok != true) return;
      adresse = c.text.trim() == '${l['adresse'] ?? ''}' ? '' : c.text.trim();
    }
    await e.renvoyer(l, adresse: adresse);
  }

  String _detail(Map l) {
    final d = <String>[];
    if ('${l['adresse'] ?? ''}'.isNotEmpty) d.add('À : ${l['adresse']}${((l['copies'] as num?) ?? 0) > 0 ? ' (+${l['copies']} en copie)' : ''}');
    if (l['pj'] is List && (l['pj'] as List).isNotEmpty) d.add('Pièces jointes : ${(l['pj'] as List).join(', ')}');
    if (((l['taille'] as num?) ?? 0) > 0) d.add('Taille : ${_mlTaille(l['taille'])}');
    final dt = _mlDate(l['le']);
    if (dt != null) d.add('Envoyé le ${dt.day} ${_moisNoms[dt.month - 1]} ${dt.year} à ${_p2(dt.hour)}:${_p2(dt.minute)}');
    if ('${l['technique'] ?? ''}'.isNotEmpty) d.add('Réponse du serveur : ${l['technique']}');
    return d.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    if (e.journal == null) return Padding(padding: const EdgeInsets.all(24), child: Text(e.occupe ? 'Chargement du journal…' : e.msg, style: texte(14, c: kG)));
    final k = _chiffres(), L = lignes, vis = L.take(nb).toList();
    final types = tout.map((l) => '${l['type']}').toSet();
    final filtres = <(String, String)>[('', 'Tous'), ('echecs', 'Échecs ${k.$3}'), for (final f in _mlFiltresJ) if (types.contains(f.$1)) f];
    Widget pill((String, String) f) {
      final on = e.jFiltre == f.$1, r = f.$1 == 'echecs';
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Material(
          color: on ? kV : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99), side: BorderSide(color: on ? kN : r ? _dfRouge : kBord, width: 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: () {
              e.jFiltre = f.$1;
              nb = 150;
              e.maj();
            },
            child: Padding(padding: EdgeInsets.symmetric(horizontal: widget.large ? 14 : 11, vertical: 7), child: Text(f.$2, style: texte(13, c: on ? kN : r ? _dfRouge : kN, w: FontWeight.w800))),
          ),
        ),
      );
    }

    Widget kpi(String n, String t, {bool noir = false, bool rouge = false, bool petit = false}) => Container(
          padding: EdgeInsets.symmetric(horizontal: petit ? 10 : 14, vertical: petit ? 8 : 10),
          decoration: BoxDecoration(color: noir ? kV : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: noir ? kV : kBord, width: 1.5)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n, style: titre(petit ? 19 : 24, c: noir ? kN : rouge ? _dfRouge : kN)),
            Text(t, style: texte(12, c: noir ? const Color(0xFF2F3A2A) : kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        );

    if (!widget.large) {
      return RefreshIndicator(
        onRefresh: e.chargerJournal,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [
          _dfMsgMl(e),
          Row(children: [
            Expanded(child: kpi('${k.$1}', 'ce mois', noir: true, petit: true)),
            const SizedBox(width: 6),
            Expanded(child: kpi('${k.$2}', 'aujourd’hui', petit: true)),
            const SizedBox(width: 6),
            Expanded(child: kpi('${k.$3}', 'échec${k.$3 > 1 ? 's' : ''}', rouge: true, petit: true)),
          ]),
          const SizedBox(height: 10),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final f in filtres) pill(f)])),
          const SizedBox(height: 10),
          if (vis.isEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(tout.isEmpty ? 'Aucun mail noté pour l’instant.' : 'Aucun mail pour ce filtre.', style: texte(13.5, c: kG))),
          for (final l in vis)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: _mlEchec(l) ? const Color(0xFFFFF1EF) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _mlEchec(l) ? _dfRouge : kBord, width: 1.5)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [_MlType('${l['type']}'), const SizedBox(width: 8), Expanded(child: Text('${l['sujet'] ?? ''}', style: texte(13.5, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis))]),
                const SizedBox(height: 5),
                Row(children: [
                  Expanded(child: Text('${l['type'] == 'Mailing' ? '${l['nb']} contacts' : l['dest'] ?? ''} · ${_mlHeureJ(l['le'])}', style: texte(12.5, c: kG, w: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Text(_mlResultat(l).replaceFirst(RegExp(r' \d.*$'), ''), style: texte(12, c: _mlCoulRes(l), w: FontWeight.w700)),
                ]),
                if (_mlEchec(l) && '${l['raison'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 3), Text('${l['raison']}', style: texte(11.5, c: kG, w: FontWeight.w500))],
                if (_mlEchec(l) && l['renvoyable'] == true) ...[const SizedBox(height: 6), _Gk('Renvoyer', () => _renvoyer(l), ic: Icons.refresh_rounded, ton: 'v', haut: 36, large: true)],
              ]),
            ),
          if (L.length > nb) _Gk('Voir plus (${L.length - nb})', () => setState(() => nb += 150), ton: 'g', large: true),
        ]),
      );
    }

    Widget ligne(Map l) {
      final rg = _mlEchec(l) || (l['type'] == 'Mailing' && ((l['echecs'] as num?) ?? 0) > 0 && ((l['ok'] as num?) ?? 0) == 0);
      final sous = l['type'] == 'Mailing' ? '${l['ok'] ?? 0} / ${l['nb']} envoyés${((l['echecs'] as num?) ?? 0) > 0 ? ' · ${l['raison'] ?? ''}' : ''}' : ('${l['raison'] ?? ''}'.isNotEmpty && l['renvoye'] == null ? '${l['raison']}' : '');
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(color: rg ? const Color(0xFFFFF1EF) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: rg ? _dfRouge : kBord, width: 1.5)),
          child: Column(children: [
            Row(children: [
              SizedBox(width: 96, child: Text(_mlHeureJ(l['le']), style: texte(13, w: FontWeight.w700))),
              const SizedBox(width: 12),
              SizedBox(width: 110, child: Align(alignment: Alignment.centerLeft, child: _MlType('${l['type']}'))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${l['sujet'] ?? ''}${l['type'] == 'Mailing' ? ' · ${l['nb']} destinataires' : ''}', style: texte(13, w: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (sous.isNotEmpty) Text(sous, style: texte(11.5, c: kG, w: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              const SizedBox(width: 12),
              SizedBox(width: 190, child: Text(l['type'] == 'Mailing' ? '${l['nb']} contacts' : '${l['dest'] ?? ''}', style: texte(13, w: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 12),
              SizedBox(width: 110, child: Text(_mlResultat(l), style: texte(12.5, c: _mlCoulRes(l), w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 12),
              SizedBox(
                width: 100,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _mlEchec(l) && l['renvoyable'] == true
                      ? _Gk('Renvoyer', () => _renvoyer(l), ic: Icons.refresh_rounded, ton: 'v', haut: 30)
                      : l['type'] == 'Mailing'
                          ? const SizedBox()
                          : InkWell(
                              onTap: () => setState(() => ouvert = ouvert == '${l['id']}' ? null : '${l['id']}'),
                              child: Container(decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kV, width: 2))), child: Text(ouvert == '${l['id']}' ? 'Fermer' : 'Détail', style: texte(12, w: FontWeight.w700))),
                            ),
                ),
              ),
            ]),
            if (ouvert == '${l['id']}') ...[const SizedBox(height: 8), Align(alignment: Alignment.centerLeft, child: Text(_detail(l), style: texte(12.5, c: kG, w: FontWeight.w500)))],
          ]),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _dfMsgMl(e),
        Row(children: [
          Expanded(child: kpi('${k.$1}', 'envoyés ce mois-ci', noir: true)),
          const SizedBox(width: 10),
          Expanded(child: kpi('${k.$2}', 'aujourd’hui')),
          const SizedBox(width: 10),
          Expanded(child: kpi('${k.$3}', k.$3 > 1 ? 'échecs à renvoyer' : 'échec à renvoyer', rouge: true)),
          const SizedBox(width: 10),
          Expanded(child: kpi(k.$4, 'arrivés sans problème')),
        ]),
        const SizedBox(height: 12),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [for (final f in filtres) pill(f)])),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
          child: Row(children: [
            for (final (t, w) in [('Heure', 96.0), ('Type', 110.0), ('Objet', 0.0), ('Destinataire', 190.0), ('Résultat', 110.0), ('', 100.0)]) ...[
              if (w == 0) Expanded(child: Text(t, style: texte(12, c: kN, w: FontWeight.w700))) else SizedBox(width: w, child: Text(t, style: texte(12, c: kN, w: FontWeight.w700))),
              if (t.isNotEmpty) const SizedBox(width: 12),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: RefreshIndicator(
            onRefresh: e.chargerJournal,
            child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
              if (vis.isEmpty) Padding(padding: const EdgeInsets.all(14), child: Text(tout.isEmpty ? 'Aucun mail noté pour l’instant : chaque mail envoyé par le site ou la Gestion apparaîtra ici.' : 'Aucun mail pour ce filtre.', style: texte(13.5, c: kG))),
              for (final l in vis) ligne(l),
              if (L.length > nb) Center(child: _Gk('Voir plus (${L.length - nb})', () => setState(() => nb += 150), ton: 'g')),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ——————————————————————————————————— téléphone
Widget _mlTeteTel(BuildContext context, {required Widget gauche, required String titre_, required Widget droite, List<Widget> sous = const []}) => Container(
      padding: EdgeInsets.fromLTRB(14, MediaQuery.of(context).padding.top + 6, 14, 10),
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: kV, width: 3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [gauche, const SizedBox(width: 10), Expanded(child: Text(titre_, style: titre(19), maxLines: 1, overflow: TextOverflow.ellipsis)), droite]),
        for (final w in sous) ...[const SizedBox(height: 8), w],
      ]),
    );

Widget _mlCloche(BuildContext context) => ValueListenableBuilder<int>(valueListenable: Cloche.nonLues, builder: (_, n, __) => BoutonRond(Icons.notifications_none_rounded, () => ouvrirClocheTel(context), taille: 36, badge: n, aide: 'Notifications'));

class MailTel extends StatelessWidget {
  final Ml e;
  const MailTel(this.e, {super.key});
  @override
  Widget build(BuildContext context) {
    final j = e.box == 'journal';
    return Scaffold(
      backgroundColor: kFond,
      body: Column(children: [
        _mlTeteTel(context,
            gauche: BoutonRond(Icons.close_rounded, () => Nav.aller('accueil'), taille: 36, aide: 'Quitter'),
            titre_: 'Mail',
            droite: _mlCloche(context),
            sous: [
              if (!j) SizedBox(height: 42, child: _MlRech(e)),
              _MlSeg(e),
            ]),
        Expanded(
          child: j
              ? _MlJournal(e, large: false)
              : RefreshIndicator(
                  onRefresh: () => e.charger(frais: true),
                  child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [_dfMsgMl(e), _MlListe(e, tel: true)]),
                ),
        ),
        _basTelDf(context, [
          if (j)
            _BoutonV('Mail d’essai', e.essai, ic: Icons.send_outlined, plein: true, haut: 50)
          else
            _BoutonV('Nouveau message', () async {
              await e.nouveau();
              if (context.mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => _MlEcrireTel(e)));
            }, ic: Icons.add_rounded, plein: true, haut: 50),
        ]),
      ]),
    );
  }
}

/// Onglets du téléphone en segments (Reçus, Envoyés, Spam, Corbeille, Journal), largeur selon le texte
class _MlSeg extends StatelessWidget {
  final Ml e;
  const _MlSeg(this.e);
  @override
  Widget build(BuildContext context) {
    final o = [for (final d in _mlDossiers) (d.$1, d.$1 == 'journal' ? 'Journal' : d.$2, d.$1 == 'inbox' && (e.nonLus ?? 0) > 0 ? e.nonLus : null)];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: kGrisBtn, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        for (final x in o)
          Expanded(
            flex: x.$2.length * 10 + (x.$3 != null ? 30 : 0),
            child: Material(
              color: x.$1 == e.box ? kV : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
              child: InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () => e.choisirBox(x.$1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(x.$2, style: texte(12.5, c: x.$1 == e.box ? kN : kG, w: FontWeight.w800), maxLines: 1))),
                    if (x.$3 != null) ...[const SizedBox(width: 4), Container(padding: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(99)), child: Text('${x.$3}', style: titre(10.5)))],
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Téléphone : lire un mail
class _MlLireTel extends StatelessWidget {
  final Ml e;
  const _MlLireTel(this.e);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final m = e.cur;
          return Scaffold(
            backgroundColor: kFond,
            body: Column(children: [
              _mlTeteTel(context,
                  gauche: BoutonRond(Icons.chevron_left_rounded, () => Navigator.pop(context), taille: 36, aide: 'Retour'),
                  titre_: m == null ? 'Mail' : m['rebond'] is Map ? 'Mail non distribué' : (e.envoyes ? _mlNom(m['to']) : _mlNom(m['from'])),
                  droite: m == null ? const SizedBox(width: 36) : BoutonRond(Icons.more_horiz_rounded, () => _mlPlusTel(context, e, m), taille: 36, aide: 'Plus')),
              Expanded(
                child: m == null
                    ? Padding(padding: const EdgeInsets.all(24), child: e.ouverture != null ? const Center(child: ChargementM(legende: 'Ouverture du mail…')) : Text(e.msg, style: texte(14, c: kG)))
                    : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 20), children: [_dfMsgMl(e), _MlLecture(e, m, tel: true)]),
              ),
              if (m != null && m['rebond'] is Map)
                _basTelDf(context, [_BoutonV('Corriger et renvoyer', () => _mlRenvoyer(context, e, m), ic: Icons.edit_outlined, plein: true, haut: 50)])
              else if (m != null && !e.envoyes)
                _basTelDf(context, [
                  SizedBox(
                    width: 56,
                    height: 50,
                    child: Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBordBouton, width: 1.5)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () async {
                          await _mlRepondreIA(context, e);
                          if (context.mounted && e.ecr != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => _MlEcrireTel(e)));
                        },
                        child: const Tooltip(message: 'Répondre avec l’assistant', child: Icon(Icons.auto_awesome_outlined, size: 20)),
                      ),
                    ),
                  ),
                  _BoutonV('Répondre', () {
                    e.repondre();
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => _MlEcrireTel(e)));
                  }, ic: Icons.reply_rounded, plein: true, haut: 50),
                ]),
            ]),
          );
        },
      );
}

Future<void> _mlPlusTel(BuildContext context, Ml e, Map m) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      barrierColor: const Color(0x800D0F0D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (c) {
        Widget a(IconData ic, String t, Future<void> Function() f, {bool rouge = false}) => InkWell(
              onTap: () async {
                Navigator.pop(c);
                await f();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _mlGrisL))),
                child: Row(children: [
                  // maquette 2.2-T : carré vert clair et icône noire (comme l'appli client), rouge pour supprimer
                  Container(width: 36, height: 36, decoration: BoxDecoration(color: rouge ? const Color(0xFFFFF4F3) : const Color(0xFFF1FFE5), border: Border.all(color: rouge ? const Color(0xFFF3C9C5) : const Color(0xFFBDF59A), width: 1.5), borderRadius: BorderRadius.circular(11)), child: Icon(ic, size: 18, color: rouge ? _dfRouge : kN)),
                  const SizedBox(width: 12),
                  Text(t, style: texte(15, c: rouge ? _dfRouge : kN, w: FontWeight.w700)),
                ]),
              ),
            );
        Future<void> retour() async {
          if (context.mounted && e.cur == null) Navigator.of(context).pop();
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: const Color(0xFFD3D9CE), borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 10),
              Text('Ce mail', style: titre(18)),
              const SizedBox(height: 6),
              if (e._ccTous(m).isNotEmpty && !e.envoyes)
                a(Icons.reply_all_rounded, 'Répondre à tous', () async {
                  e.repondre(tous: true);
                  if (context.mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => _MlEcrireTel(e)));
                }),
              a(Icons.forward_rounded, 'Transférer', () async {
                e.transferer();
                if (context.mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => _MlEcrireTel(e)));
              }),
              if (e.box == 'inbox') a(Icons.mark_email_unread_outlined, 'Marquer non lu', () async {
                await e.nonLu();
                await retour();
              }),
              if (e.box == 'inbox') a(Icons.block_rounded, 'Mettre en spam', () async {
                await e.deplacer('junk');
                await retour();
              }),
              if (e.box == 'junk' || e.box == 'trash') a(Icons.move_to_inbox_outlined, 'Pas un spam', () async {
                await e.deplacer('inbox');
                await retour();
              }),
              a(Icons.print_outlined, 'Imprimer', () => _mlImprimer(context, e, m)),
              a(Icons.delete_outline_rounded, e.box == 'trash' ? 'Supprimer définitivement' : 'Mettre à la corbeille', () async {
                await _mlSupprimer(context, e);
                await retour();
              }, rouge: true),
            ]),
          ),
        );
      },
    );

/// Téléphone : écrire (plein écran)
class _MlEcrireTel extends StatelessWidget {
  final Ml e;
  const _MlEcrireTel(this.e);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: e,
        builder: (context, _) {
          final f = e.ecr;
          if (f == null) return const Scaffold(backgroundColor: Colors.white);
          Widget outil(IconData ic, String t, VoidCallback onTap) => Expanded(
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kBordBouton, width: 1.5)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onTap,
                    child: SizedBox(height: 58, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Container(width: 26, height: 26, decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(8)), child: Icon(ic, size: 16, color: kN)), const SizedBox(height: 3), Text(t, style: titre(11.5))])),
                  ),
                ),
              );
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (pop, _) async {
              if (pop) return;
              await _mlAnnuler(context, e);
              if (e.ecr == null && context.mounted) Navigator.of(context).pop();
            },
            child: Scaffold(
              backgroundColor: Colors.white,
              body: Column(children: [
                _mlTeteTel(context,
                    gauche: BoutonRond(Icons.close_rounded, () async {
                      await _mlAnnuler(context, e);
                      if (e.ecr == null && context.mounted) Navigator.of(context).pop();
                    }, taille: 36, aide: 'Fermer'),
                    titre_: f.titre,
                    droite: _BoutonV('Envoyer', f.occupe ? null : () => _mlVerifier(context, e, f), ic: Icons.send_outlined, haut: 38, occupe: f.occupe)),
                Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 16), children: [_dfMsgMl(e), _MlEcrire(e, f, tel: true)])),
                Container(
                  decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE1E7DC), width: 1.5))),
                  padding: EdgeInsets.fromLTRB(12, 10, 12, 18 + MediaQuery.of(context).padding.bottom),
                  child: Row(children: [
                    outil(Icons.image_outlined, 'Photo', () => _mlPhoto(context, e, f)),
                    const SizedBox(width: 6),
                    outil(Icons.attach_file_rounded, 'Fichier', () => _mlJoindreFichier(e, f)),
                    const SizedBox(width: 6),
                    outil(Icons.description_outlined, 'Devis', () => _mlJoindreDoc(context, e, f)),
                    const SizedBox(width: 6),
                    outil(Icons.auto_awesome_outlined, 'Assistant', () => _mlAssistant(context, e, f)),
                  ]),
                ),
              ]),
            ),
          );
        },
      );
}

// ——————————————————————————————————— réponse rapide (notification « Nouveau mail »)
/// À appeler une fois au démarrage : une notification de mail touchée ouvre la réponse rapide par-dessus l'écran en cours
void installerMailRapide(BuildContext? Function() contexte) {
  Nav.mailRapide = (uid) async {
    final c = contexte();
    if (c == null || !c.mounted) {
      Nav.page.value = 'mail';
      return;
    }
    await _mlRapide(c, uid);
  };
}

Future<void> _mlRapide(BuildContext context, int uid) async {
  final r = await Api.get('$_mlApi/message?box=inbox&uid=$uid');
  if (!context.mounted) return;
  if (!r.ok) {
    Nav.page.value = 'mail';
    return;
  }
  final m = _m(r.json);
  final e = Ml.e;
  final cc = e._ccTous(m);
  final p = _mlPrenom(m['from']);
  final rep = TextEditingController(text: 'Bonjour${p.isEmpty ? '' : ' $p'},\n\n\nBonne journée,');
  e.chargerSigs();
  var occupe = false;
  String err = '';
  final qui = _mlNom(m['from']), societe = e.nomCarnet('${m['fromAddr'] ?? ''}');
  final h = _mlDate(m['date']);
  final texteMail = _mlTexteDe(_mlSansCite(m));
  await _fenetreDf<void>(
    context,
    titre_: '${m['subject'] ?? ''}',
    corps: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('$qui${societe.isNotEmpty && societe != qui ? ' · $societe' : ''}${h == null ? '' : ' · à ${_p2(h.hour)}:${_p2(h.minute)}'}', style: texte(12.5, c: kG, w: FontWeight.w600)),
      const SizedBox(height: 8),
      // 23/12 : le mail s'affiche avec sa mise en page et ses images (comme dans Mail), dans un cadre qui défile
      if ('${m['html'] ?? ''}'.trim().isNotEmpty)
        SizedBox(height: math.min(380, MediaQuery.of(c).size.height * .45), child: _MlCorps(m, imgs: true, remplir: true))
      else
        Text(texteMail.length > 700 ? '${texteMail.substring(0, 700)}…' : texteMail, style: texte(14, c: const Color(0xFF1C2119), w: FontWeight.w400).copyWith(height: 1.6)),
      if (cc.isNotEmpty) ...[
        const SizedBox(height: 4),
        _MlLg(
          l: 'Cc',
          tel: true,
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final a in List.of(cc))
              _MlPill(e.nomCarnet(a).isEmpty ? a : e.nomCarnet(a), retirer: () => set(() => cc.remove(a))),
          ]),
        ),
      ],
      const SizedBox(height: 10),
      TextField(
        controller: rep,
        maxLines: null,
        minLines: 3,
        style: texte(14, w: FontWeight.w400).copyWith(height: 1.5),
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBordBouton, width: 1.5)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
        ),
      ),
      if (err.isNotEmpty) ...[const SizedBox(height: 8), Text(err, style: texte(13, c: _dfRouge, w: FontWeight.w700))],
    ]),
    pied: (c, set) => [
      _BoutonB('Voir dans Mail', () {
        Navigator.pop(c);
        Nav.page.value = 'mail';
        if (e.box != 'inbox') e.choisirBox('inbox');
        e.ouvrir(uid);
      }, haut: 48),
      _BoutonV(cc.isEmpty ? 'Envoyer' : 'Envoyer à tous', occupe
          ? null
          : () async {
              if (rep.text.trim().isEmpty) return;
              set(() => occupe = true);
              final s = '${m['subject'] ?? ''}';
              final res = await Api.postLong('/caisse/api/mail/send', {
                'to': '${m['fromAddr'] ?? ''}',
                'cc': cc.join(', '),
                'subject': RegExp(r'^re\s*:', caseSensitive: false).hasMatch(s) ? s : 'RE : $s',
                'heading': 'Réponse',
                'paragraphs': ['<!--R-->${_mlVersHtml(rep.text.trim())}', _mlCitation(m)],
                'plain': true,
                'signatureId': '${e.sigDe(_MlEcr('Répondre'))?['id'] ?? ''}',
                'inReplyTo': '${m['messageId'] ?? ''}',
                'references': ['${m['references'] ?? ''}', '${m['messageId'] ?? ''}'].where((x) => x.isNotEmpty).join(' '),
              });
              if (!c.mounted) return;
              if (res.ok) {
                Navigator.pop(c);
                e.dire('Réponse envoyée à $qui${cc.isEmpty ? '' : ' (et ${cc.length} en copie)'}.');
              } else {
                set(() {
                  occupe = false;
                  err = 'Envoi impossible : ${res.erreur}';
                });
              }
            }, ic: Icons.send_outlined, haut: 48, occupe: occupe),
    ],
  );
}
