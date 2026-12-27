part of 'prisecommande.dart';

// Mail · écrans (maquette 2.0-H) : Chromebook (liste + mail ouvert / réponse), et les morceaux partagés avec le téléphone

const _mlGrisL = Color(0xFFEEF1EA);
const _mlBordC = Color(0xFFBFC6BB);

/// En-tête Chromebook : Mail, recherche, Nouveau message
class EnTeteMail extends StatelessWidget {
  const EnTeteMail({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Ml.e,
        builder: (context, _) {
          final e = Ml.e, sans = e.box == 'journal' || e.ecr?.nouveau == true;
          return Row(children: [
            const TraitVert(h: 22),
            const SizedBox(width: 10),
            Expanded(child: Text('Mail', style: titre(23))),
            if (e.box != 'journal') ...[SizedBox(width: 300, height: 42, child: _MlRech(e)), const SizedBox(width: 12)],
            if (!sans) ...[_BoutonV('Nouveau message', () => e.nouveau(), ic: Icons.add_rounded, haut: 42), const SizedBox(width: 12)],
          ]);
        },
      );
}

class _MlRech extends StatelessWidget {
  final Ml e;
  const _MlRech(this.e);
  @override
  Widget build(BuildContext context) => TextField(
        controller: e.rech,
        textInputAction: TextInputAction.search,
        onSubmitted: e.chercher,
        onChanged: (v) {
          if (v.isEmpty && e.requete.isNotEmpty) e.chercher('');
        },
        style: texte(13.5, w: FontWeight.w600),
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Chercher un mail',
          hintStyle: texte(13.5, c: kG2, w: FontWeight.w600),
          prefixIcon: const Icon(Icons.search_rounded, color: kG2, size: 18),
          prefixIconConstraints: const BoxConstraints(minWidth: 40),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kN, width: 2)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kV, width: 2)),
        ),
      );
}

class MailEcran extends StatefulWidget {
  final bool large;
  const MailEcran({super.key, required this.large});
  @override
  State<MailEcran> createState() => _MailEcranState();
}

class _MailEcranState extends State<MailEcran> {
  Ml get e => Ml.e;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => e.demarrer());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: e, builder: (context, _) => widget.large ? _grand(context) : MailTel(e));

  Widget _grand(BuildContext context) {
    e.grand = true;
    final f = e.ecr;
    final onglets = _OngDf([for (final d in _mlDossiers) (d.$1, d.$2, d.$1 == 'inbox' && (e.nonLus ?? 0) > 0 ? e.nonLus : null, true)], e.box, e.choisirBox);
    if (e.box == 'journal') {
      return Column(children: [
        onglets,
        Expanded(child: _MlJournal(e, large: true)),
        _actDf(context, _mlEssaiTx(e), _BoutonB('Envoyer un mail d’essai', e.essai, ic: Icons.send_outlined, haut: 42)),
      ]);
    }
    final Widget droite;
    String act;
    if (f != null) {
      droite = _MlEcrire(e, f);
      act = f.nouveau
          ? (f.groupe != null ? 'Même liste que le Mailing : seulement les comptes qui ont accepté de recevoir les informations de l’atelier.' : 'Le mail part de l’adresse de l’atelier. Une photo se colle directement dans le texte (Ctrl + V) ou s’ajoute avec le bouton image.')
          : 'La réponse s’écrit à la place du mail ouvert : la liste reste visible. Une photo se colle directement dans le texte (Ctrl + V) ou s’ajoute avec le bouton image.';
    } else if (e.selec.isNotEmpty) {
      droite = _MlSelVide(e.selec.length);
      act = 'Un appui long sur un mail (ou la case à gauche) lance la sélection.';
    } else if (e.cur != null) {
      // Chromebook : la carte ne défile pas, c'est le mail lui-même qui défile (molette, pavé tactile, doigt)
      droite = e.cur!['rebond'] is Map ? _MlCarte(child: _MlLecture(e, e.cur!)) : _MlCarte(defile: false, child: _MlLecture(e, e.cur!, remplir: true));
      act = 'Un mail qui arrive s’ajoute tout seul en haut de la liste. Les pièces jointes s’ouvrent dans la visionneuse (Imprimer, Télécharger).';
    } else {
      droite = _MlVide(e.ouverture != null ? 'Ouverture du mail…' : 'Choisis un mail dans la liste.');
      act = 'Un mail qui arrive s’ajoute tout seul en haut de la liste. Les pièces jointes s’ouvrent dans la visionneuse (Imprimer, Télécharger).';
    }
    return Column(children: [
      onglets,
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 84, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _dfMsgMl(e),
            Expanded(
              child: f?.nouveau == true
                  ? Align(alignment: Alignment.topCenter, child: droite)
                  : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      // 2.2-Z4 : les boîtes en cartes, puis la légende des couleurs
                      if (MediaQuery.sizeOf(context).width > 1250) ...[SizedBox(width: 190, child: _MlBoites(e)), const SizedBox(width: 16)],
                      SizedBox(width: 400, child: Align(alignment: Alignment.topCenter, child: _MlListe(e))),
                      const SizedBox(width: 18),
                      Expanded(child: Align(alignment: Alignment.topCenter, child: droite)),
                    ]),
            ),
          ]),
        ),
      ),
      _actDf(context, act),
    ]);
  }
}

String _mlEssaiTx(Ml e) {
  final s = _m(e.journal?['essai']);
  if (s.isEmpty) return 'Le mail d’essai vérifie que l’envoi fonctionne : il part vers l’adresse de l’atelier par le même chemin que les mails clients.';
  return s['ok'] == true ? 'Le mail d’essai vérifie que l’envoi fonctionne : dernier essai réussi ${_mlQuandLong(s['le'])}.' : 'Dernier mail d’essai en échec : ${s['raison'] ?? 'raison inconnue'}.';
}

Widget _dfMsgMl(Ml e) => e.msg.isEmpty
    ? const SizedBox()
    : Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: e.msgOk ? kNonLu : const Color(0xFFFFE3E0), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Icon(e.msgOk ? Icons.check_rounded : Icons.error_outline_rounded, size: 17, color: e.msgOk ? kVt : _dfRouge),
            const SizedBox(width: 8),
            Expanded(child: Text(e.msg, style: texte(13, c: e.msgOk ? kVt : _dfRouge, w: FontWeight.w700))),
            InkWell(onTap: () => e.dire(''), child: Icon(Icons.close_rounded, size: 16, color: e.msgOk ? kVt : _dfRouge)),
          ]),
        ),
      );

/// La carte noire à ombre verte du mail ouvert (mc)
class _MlCarte extends StatelessWidget {
  final Widget child;
  final EdgeInsets pad;
  final bool defile;
  const _MlCarte({required this.child, this.pad = const EdgeInsets.fromLTRB(20, 18, 20, 18), this.defile = true});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(right: 5, bottom: 5),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kMenuBord, width: 1.5), borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x140D0F0D), blurRadius: 12, offset: Offset(0, 3))]),
        child: ClipRRect(borderRadius: BorderRadius.circular(20), child: defile ? SingleChildScrollView(padding: pad, child: child) : Padding(padding: pad, child: child)),
      );
}

class _MlVide extends StatelessWidget {
  final String t;
  const _MlVide(this.t);
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 60),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: _mlBordC, width: 1.5)),
        child: Column(children: [
          if (t.startsWith('Ouverture')) const ChargementM() else Container(width: 64, height: 64, decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.mail_outline_rounded, size: 30)),
          const SizedBox(height: 10),
          Text(t, style: texte(14, c: kG, w: FontWeight.w600), textAlign: TextAlign.center),
        ]),
      );
}

class _MlSelVide extends StatelessWidget {
  final int n;
  const _MlSelVide(this.n);
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _Pointilles(),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 60),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            Container(width: 64, height: 64, decoration: BoxDecoration(color: kD, borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.inbox_outlined, size: 30)),
            const SizedBox(height: 10),
            Text('$n mail${n > 1 ? 's' : ''} sélectionné${n > 1 ? 's' : ''}', style: titre(18)),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(style: texte(13.5, c: kG, w: FontWeight.w500), children: [
                const TextSpan(text: 'Choisis l’action dans la barre noire en haut de la liste :\n'),
                TextSpan(text: 'Lu', style: texte(13.5, c: kG, w: FontWeight.w800)),
                const TextSpan(text: ' les marque comme lus, '),
                TextSpan(text: 'Corbeille', style: texte(13.5, c: kG, w: FontWeight.w800)),
                const TextSpan(text: ' les retire de la boîte.'),
              ]),
              textAlign: TextAlign.center,
            ),
          ]),
        ),
      );
}

/// Bord en pointillés (carte de la sélection)
class _Pointilles extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = _mlBordC
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final chemin = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(22)));
    for (final m in chemin.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        c.drawPath(m.extractPath(d, math.min(d + 5, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ——————————————————————————————————— la liste
class _MlListe extends StatelessWidget {
  final Ml e;
  final bool tel;
  const _MlListe(this.e, {this.tel = false});
  @override
  Widget build(BuildContext context) {
    final L = e.msgs, sel = e.selec.isNotEmpty;
    final nom = _mlDossiers.firstWhere((d) => d.$1 == e.box).$2;
    final total = (e.liste?['total'] as num?)?.toInt() ?? L.length, per = (e.liste?['per'] as num?)?.toInt() ?? 50;
    final pages = e.requete.isEmpty ? math.max(1, (total / math.max(1, per)).ceil()) : 1;
    final teteSel = Container(
      color: kN,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(children: [
        if (sel) ...[
          Container(width: 18, height: 18, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(5)), child: const Icon(Icons.check_rounded, size: 13, color: kN)),
          const SizedBox(width: 10),
          Expanded(child: Text('${e.selec.length} sélectionné${e.selec.length > 1 ? 's' : ''}', style: texte(13.5, c: Colors.white, w: FontWeight.w700))),
          _MlK(e.selec.length == L.length ? 'Aucun' : 'Tout', () {
            if (e.selec.length == L.length) {
              e.selec.clear();
            } else {
              e.selec.addAll([for (final m in L) (m['uid'] as num?)?.toInt() ?? 0]);
            }
            e.maj();
          }),
          const SizedBox(width: 6),
          _MlK('Lu', e.enAttente ? null : () => e.lot('seen')),
          const SizedBox(width: 6),
          _MlK(e.box == 'trash' ? 'Supprimer' : 'Corbeille', e.enAttente ? null : () => e.lot('delete'), rouge: true),
          const SizedBox(width: 6),
          _MlK('Annuler', () {
            e.selec.clear();
            e.maj();
          }),
        ] else ...[
          Flexible(child: Text(e.requete.isNotEmpty ? 'Recherche · ${L.length} résultat${L.length > 1 ? 's' : ''}' : e.box == 'inbox' ? '$nom · ${e.nonLus ?? 0} non lu${(e.nonLus ?? 0) > 1 ? 's' : ''}' : '$nom · $total mail${total > 1 ? 's' : ''}', style: texte(13.5, c: Colors.white, w: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 10),
          const Spacer(),
          if (L.isNotEmpty) ...[_MlK('Tout sélectionner', () {
            e.selec.addAll([for (final m in L) (m['uid'] as num?)?.toInt() ?? 0]);
            e.maj();
          }), const SizedBox(width: 10)],
          if (!tel) Text(e.occupe ? 'Mise à jour…' : 'Mis à jour ${e.depuis()}', style: texte(12, c: _mlBordC, w: FontWeight.w500)),
        ],
      ]),
    );
    final F = e.filtres;
    Widget ch(String k, String t) => Padding(
          padding: const EdgeInsets.only(right: 6, bottom: 6),
          child: InkWell(
            onTap: () {
              e.filtre = k;
              e.maj();
            },
            borderRadius: BorderRadius.circular(99),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: e.filtre == k ? kN : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 2)),
              child: Text(t, style: titre(12.5, c: e.filtre == k ? kV : kN)),
            ),
          ),
        );
    final nNv = e.envoyes ? 0 : L.where((m) => m['seen'] != true).length;
    final sem = [for (final x in e.suivi ?? const <Map>[]) if (DateTime.now().difference(_mlDate(x['at']) ?? DateTime(2000)).inDays < 7) x];
    Widget kpi(int n, String t) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kN, width: 2)),
            child: Column(children: [Text('$n', style: titre(20)), Text(t, style: texte(11.5, c: kG), textAlign: TextAlign.center)]),
          ),
        );
    final tete = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!e.envoyes && e.requete.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 12, height: 12, decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(4), border: Border.all(color: const Color(0xFFA8E07F), width: 1.5))), const SizedBox(width: 6), Text('Nouveau, pas encore ouvert', style: texte(12.5, c: kG))]),
            Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 12, height: 12, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4), border: Border.all(color: kBord, width: 1.5))), const SizedBox(width: 6), Text('Déjà ouvert', style: texte(12.5, c: kG))]),
            if (!tel) Text(e.occupe ? 'Mise à jour…' : 'Mis à jour ${e.depuis()}', style: texte(12, c: kG)),
          ]),
        ),
      Wrap(children: [
        ch('tous', 'Tous'),
        if (!e.envoyes) ch('nouveaux', 'Nouveaux${nNv > 0 ? ' $nNv' : ''}'),
        if (e.envoyes) ...[ch('ouv', 'Ouverts'), ch('pasouv', 'Pas encore ouverts'), ch('clic', 'Cliqués')] else ...[ch('clients', 'Clients'), ch('paiements', 'Paiements'), ch('fournisseurs', 'Fournisseurs')],
        ch('pj', 'Avec pièce jointe'),
      ]),
      if (e.envoyes && e.suivi != null)
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: Row(children: [kpi(sem.length, 'envoyés cette semaine'), const SizedBox(width: 8), kpi(sem.where((x) => _l(x['ouv']).isNotEmpty).length, 'ouverts'), const SizedBox(width: 8), kpi(sem.where((x) => _l(x['clics']).isNotEmpty).length, 'liens cliqués')]),
        ),
    ]);
    final lignes = [
      if (L.isEmpty)
        if (e.occupe) const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: ChargementM(legende: 'Chargement des mails…'))) else Padding(padding: const EdgeInsets.all(18), child: Text(e.liste == null ? (e.msg.isNotEmpty ? e.msg : 'La boîte mail ne répond pas.') : e.requete.isNotEmpty ? 'Aucun mail ne correspond.' : 'Aucun mail ici.', style: texte(13.5, c: kG))),
      if (L.isNotEmpty && F.isEmpty) Padding(padding: const EdgeInsets.all(18), child: Text('Aucun mail pour ce filtre.', style: texte(13.5, c: kG))),
      for (final (i, m) in F.indexed) ...[
        if (i == 0 || _mlJour(m['date']) != _mlJour(F[i - 1]['date']))
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
            child: Row(children: [Text(_mlJour(m['date']), style: titre(12, c: kG)), const SizedBox(width: 8), const Expanded(child: Divider(height: 1, thickness: 1.5, color: _mlGrisL))]),
          ),
        _MlLigne(e, m, i, tel: tel),
      ],
      if (pages > 1)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            _Gk('', e.page > 1 ? () { e.page--; e.charger(); } : null, ic: Icons.chevron_left_rounded, ton: 'g', haut: 32),
            Expanded(child: Text('Page ${e.page} sur $pages', style: texte(12.5, c: kG, w: FontWeight.w700), textAlign: TextAlign.center)),
            _Gk('', e.page < pages ? () { e.page++; e.charger(); } : null, ic: Icons.chevron_right_rounded, ton: 'g', haut: 32),
          ]),
        ),
    ];
    // 2.2-Z4 : plus de bandeau noir ; les mails sont des cartes posées sur le fond
    return tel
        ? Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (sel) ClipRRect(borderRadius: BorderRadius.circular(14), child: teteSel) else tete, ...lignes]))
        : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (sel) ClipRRect(borderRadius: BorderRadius.circular(14), child: teteSel) else tete,
            if (sel) const SizedBox(height: 8),
            Flexible(child: RefreshIndicator(onRefresh: () => e.charger(frais: true), child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(right: 6, bottom: 8), children: lignes))),
          ]);
  }
}

class _MlK extends StatelessWidget {
  final String t;
  final VoidCallback? onTap;
  final bool rouge;
  const _MlK(this.t, this.onTap, {this.rouge = false});
  @override
  Widget build(BuildContext context) {
    final c = rouge ? const Color(0xFFFF8A80) : Colors.white;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), border: Border.all(color: c, width: 1.5)),
        child: Text(t, style: titre(12.5, c: c)),
      ),
    );
  }
}

class _MlIni extends StatelessWidget {
  final String qui;
  final double t;
  final Color? fond;
  const _MlIni(this.qui, {this.t = 36, this.fond});
  @override
  Widget build(BuildContext context) => Container(
        width: t,
        height: t,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fond ?? _mlCouleur(qui), borderRadius: BorderRadius.circular(t > 40 ? 13 : 11)),
        child: Text(_mlIni(qui), style: titre(t > 40 ? 15 : 12.5)),
      );
}

class _MlLigne extends StatelessWidget {
  final Ml e;
  final Map m;
  final int i;
  final bool tel;
  const _MlLigne(this.e, this.m, this.i, {this.tel = false});
  @override
  Widget build(BuildContext context) {
    final uid = (m['uid'] as num?)?.toInt() ?? 0, nonLu = m['seen'] != true && !e.envoyes;
    final rb = !e.envoyes && _mlEstRebond(m);
    final qui = rb ? 'Mail non distribué' : e.envoyes ? 'À : ${_mlNom(m['to'])}' : _mlNom(m['from']);
    final selMode = e.selec.isNotEmpty, coche = e.selec.contains(uid);
    final on = !tel && !selMode && e.ecr?.nouveau != true && (e.cur?['uid'] == uid || e.ouverture == uid);
    final pj = '${m['pj'] ?? ''}';
    Widget caseC() => GestureDetector(
          onTap: () => e.basculerSel(uid),
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(color: coche ? kV : Colors.white, borderRadius: BorderRadius.circular(5), border: Border.all(color: coche ? kN : _mlBordC, width: coche ? 2 : 1.5)),
            child: coche ? const Icon(Icons.check_rounded, size: 12, color: kN) : null,
          ),
        );
    final ty = mlTypes[e.typeExp(m)]!, sv = e.suiviDe(m), al = e.envoyes ? null : _mlAlerte(m);
    final nOuv = _l(sv?['ouv']).length, nClic = _l(sv?['clics']).length;
    final etat = sv == null ? null : nClic > 0 ? ('Cliqué', kN, kV) : nOuv > 0 ? ('Ouvert', kV, kN) : ('Pas ouvert', Colors.white, kG);
    final sous = sv == null ? '' : '${nClic > 0 ? 'Lien cliqué · ' : ''}${nOuv > 0 ? 'Ouvert ${nOuv > 1 ? '$nOuv fois · dernier à ' : 'à '}${_mlHeure(_l(sv['ouv']).last)}' : 'Envoyé, pas encore ouvert'}';
    Widget pill(String t, Color fond, Color c, {Color? bord}) => Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(6), border: Border.all(color: bord ?? kN, width: 1.5)),
          child: Text(t, style: titre(10.5, c: c)),
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (selMode) return e.basculerSel(uid);
            e.ouvrir(uid);
            if (tel) Navigator.of(context).push(MaterialPageRoute(builder: (_) => _MlLireTel(e)));
          },
          onLongPress: () => e.basculerSel(uid),
          // 2.2-Z4 : carte ; nouveau = fond vert pâle + barre verte ; ouvert = bord noir + ombre verte
          child: Container(
            decoration: BoxDecoration(
              color: coche ? const Color(0xFFF7FFF0) : nonLu ? const Color(0xFFF1FFE5) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: on || coche ? kN : nonLu ? const Color(0xFFA8E07F) : kBord, width: on || coche ? 2 : 1.5),
              boxShadow: on ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null,
            ),
            child: Stack(children: [
              if (nonLu) Positioned(left: 0, top: 12, bottom: 12, child: Container(width: 5, decoration: const BoxDecoration(color: kV, borderRadius: BorderRadius.horizontal(right: Radius.circular(4))))),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (selMode) ...[Padding(padding: const EdgeInsets.only(top: 10), child: caseC()), const SizedBox(width: 10)],
                  if (rb)
                    Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFFDEDEB), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.warning_amber_rounded, size: 19, color: _dfRouge))
                  else
                    _MlIni(qui.replaceFirst('À : ', ''), t: 40, fond: ty.$1),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(qui, style: titre(14.5, w: nonLu ? FontWeight.w800 : FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text('${m['subject'] ?? ''}', style: texte(13.5, c: nonLu ? kN : kG, w: nonLu ? FontWeight.w700 : FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (sous.isNotEmpty) Text(sous, style: texte(12.5, c: kG), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(_mlHeure(m['date']), style: texte(12, c: kG, w: FontWeight.w600)),
                    if (rb) pill('Échec', _dfRouge, Colors.white, bord: _dfRouge)
                    else if (nonLu) pill('Nouveau', kV, kN)
                    else if (!e.envoyes) Padding(padding: const EdgeInsets.only(top: 4), child: Text(on ? 'Ouvert' : '✓ Lu', style: titre(10.5, c: kG))),
                    if (etat != null) pill(etat.$1, etat.$2, etat.$3, bord: etat.$1 == 'Pas ouvert' ? const Color(0xFFB8C0B3) : kN),
                    if (pj.isNotEmpty) pill(pj, const Color(0xFFF1FFE5), kN),
                    if (al != null) pill(al, const Color(0xFFFFE9D6), const Color(0xFF8A3B00), bord: const Color(0xFFFF8A1F)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 2.2-Z4 : les boîtes en cartes (Reçus, Envoyés, Spam, Corbeille, Journal) et la légende des couleurs
class _MlBoites extends StatelessWidget {
  final Ml e;
  const _MlBoites(this.e);
  static const _ic = {'inbox': Icons.move_to_inbox_rounded, 'sent': Icons.outbox_rounded, 'junk': Icons.report_gmailerrorred_rounded, 'trash': Icons.delete_outline_rounded, 'journal': Icons.receipt_long_rounded};
  @override
  Widget build(BuildContext context) {
    Widget carte(String k, String t) {
      final on = e.box == k, n = k == 'inbox' ? (e.nonLus ?? 0) : 0;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          onTap: () => e.choisirBox(k),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(color: on ? const Color(0xFFF1FFE5) : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? kN : kBord, width: 2), boxShadow: on ? const [BoxShadow(color: kV, offset: Offset(3, 3))] : null),
            child: Row(children: [
              Container(width: 32, height: 32, decoration: BoxDecoration(color: on ? kV : kFond, borderRadius: BorderRadius.circular(10)), child: Icon(_ic[k], size: 17, color: kN)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: titre(14), maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (k == 'inbox') Text(n > 0 ? '$n nouveau${n > 1 ? 'x' : ''}' : 'à jour', style: texte(11.5, c: kG, w: FontWeight.w600)),
                ]),
              ),
              if (n > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(99)), child: Text('$n', style: titre(12.5, c: kV))),
            ]),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final d in _mlDossiers) carte(d.$1, d.$2),
      Padding(padding: const EdgeInsets.fromLTRB(4, 10, 4, 6), child: Text('COULEURS', style: titre(11, c: kG))),
      for (final t in mlTypes.values)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Row(children: [Container(width: 10, height: 10, decoration: BoxDecoration(color: t.$1, borderRadius: BorderRadius.circular(3))), const SizedBox(width: 8), Text(t.$2, style: texte(13))]),
        ),
    ]);
  }
}

// ——————————————————————————————————— le mail ouvert
class _MlLecture extends StatelessWidget {
  final Ml e;
  final Map m;
  final bool tel, remplir;
  const _MlLecture(this.e, this.m, {this.tel = false, this.remplir = false});
  @override
  Widget build(BuildContext context) {
    final qui = _mlNom(m['from']), ad = '${m['fromAddr'] ?? ''}';
    final lm = e.msgs.where((x) => x['uid'] == m['uid']).firstOrNull ?? m, ty = mlTypes[e.typeExp(lm)]!, sv = e.suiviDe(lm);
    final tete0 = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _MlIni(e.envoyes ? _mlNom(m['to']) : qui, t: 46, fond: ty.$1),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${m['subject'] ?? ''}', style: titre(tel ? 18 : 20)),
          const SizedBox(height: 3),
          tel
              ? Text('${_mlQuandLong(m['date'])}${ad.isEmpty ? '' : ' · $ad'}', style: texte(13, c: kG, w: FontWeight.w500))
              : Text.rich(TextSpan(style: texte(13, c: kG, w: FontWeight.w500), children: [
                  TextSpan(text: e.envoyes ? 'À : ${_mlNom(m['to'])}' : qui, style: texte(13, w: FontWeight.w700)),
                  TextSpan(text: '${ad.isEmpty || ad == qui || e.envoyes ? '' : ' · $ad'} · ${_mlQuandLong(m['date'])}'),
                ])),
          if ('${m['cc'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 2), Text('Cc : ${m['cc']}', style: texte(12, c: kG2, w: FontWeight.w500), maxLines: 2, overflow: TextOverflow.ellipsis)],
        ]),
      ),
      if (!tel) ...[
        const SizedBox(width: 8),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2), decoration: BoxDecoration(color: ty.$1, borderRadius: BorderRadius.circular(99), border: Border.all(color: kN, width: 1.5)), child: Text(ty.$2, style: titre(12))),
      ],
    ]);
    // 2.2-Z4 : carte de l'expéditeur + état « Nouveau » / « Lu »
    final lien = (String t, VoidCallback f) => InkWell(onTap: f, child: Text(t, style: texte(12.5, w: FontWeight.w600).copyWith(decoration: TextDecoration.underline)));
    final tete = Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kN, width: 2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        tete0,
        if (e.box == 'inbox' && m['rebond'] is! Map) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: e.auto
              ? [Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(6), border: Border.all(color: kN, width: 1.5)), child: Text('Nouveau', style: titre(10.5))), Text('ouvert tout seul, pas encore marqué lu ·', style: texte(12.5, c: kG)), lien('Marquer comme lu', e.marquerLu)]
              : [Text('✓ Marqué comme lu à l’ouverture ·', style: texte(12.5, c: kG)), lien('Remettre en nouveau', e.nonLu)]),
        ],
      ]),
    );
    Widget? suiviW;
    if (e.envoyes) {
      if (sv == null) {
        suiviW = Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBord, width: 2)), child: Text('Pas de suivi pour ce mail (envoyé avant le 28/12/2026, à un groupe, ou depuis une autre messagerie).', style: texte(13, c: kG)));
      } else {
        final ev = <(String, String, int)>[('Envoyé', '${sv['at']}', 0), for (final (i, d) in _l(sv['ouv']).indexed) (i == 0 ? 'Ouvert pour la 1re fois' : 'Ouvert à nouveau', '$d', 1), for (final c in _l(sv['clics'])) if (c is Map) ('A cliqué sur ${'${c['u'] ?? ''}'.replaceFirst(RegExp(r'^https?://(www\.)?'), '')}', '${c['d']}', 2)]..sort((a, b) => a.$2.compareTo(b.$2));
        suiviW = Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(16), border: Border.all(color: kN, width: 2)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Suivi du mail', style: titre(16)),
            for (final x in ev)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kBord, width: 1.5))),
                child: Row(children: [
                  Container(width: 18, height: 18, decoration: BoxDecoration(shape: BoxShape.circle, color: x.$3 == 0 ? Colors.white : x.$3 == 1 ? kV : kN, border: Border.all(color: kN, width: 2))),
                  const SizedBox(width: 10),
                  Expanded(child: Text(x.$1, style: texte(14, w: x.$3 == 0 ? FontWeight.w500 : FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis)),
                  Text(_mlJour(x.$2) == 'Aujourd’hui' ? _mlHeure(x.$2) : '${_mlJour(x.$2)} ${_mlHeure(x.$2)}', style: texte(12.5, c: kG, w: FontWeight.w600)),
                ]),
              ),
            const SizedBox(height: 6),
            Text('Certaines messageries bloquent les images : « Pas ouvert » ne veut pas toujours dire « pas lu ».', style: texte(12, c: kG)),
          ]),
        );
      }
    }
    final pj = [for (final a in _l(m['attachments'])) if (a is Map) a];
    if (m['rebond'] is Map) return _MlRebondLecture(e, m, tel: tel);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      tete,
      if (suiviW != null) ...[SizedBox(height: tel ? 10 : 12), suiviW],
      SizedBox(height: tel ? 10 : 12),
      _MlActions(e, m, seulIcones: tel),
      if (!tel && !e.envoyes) ...[const SizedBox(height: 12), _MlFiche(e)],
      if (pj.isNotEmpty) ...[
        SizedBox(height: tel ? 10 : 12),
        // 2.2-I : les photos jointes en vignettes (touche pour voir en grand)
        if (pj.any(_mlEstPhoto)) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [for (final a in pj.where(_mlEstPhoto).take(12)) _MlVignette(e, m, a, t: tel ? 96 : 120)]),
          const SizedBox(height: 8),
        ],
        Wrap(spacing: 8, runSpacing: 8, children: [for (final a in pj) _MlPjChip(nom: '${a['name'] ?? 'pièce jointe'}', taille: tel && a != pj.first ? '' : _mlTaille(a['size']), onTap: () => _mlOuvrirPj(context, e, m, a))]),
      ],
      if (_mlImagesBloquees(m) && !e.imgs) ...[
        SizedBox(height: tel ? 10 : 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            const Icon(Icons.image_not_supported_outlined, size: 17),
            const SizedBox(width: 10),
            Expanded(child: Text('Images du mail masquées (protection de la vie privée).', style: texte(12.5, w: FontWeight.w600))),
            _Gk('Afficher les images', e.afficherImages, ton: 'g', haut: 30),
          ]),
        ),
      ],
      SizedBox(height: tel ? 10 : 12),
      if (remplir) Expanded(child: _MlCorps(m, imgs: e.imgs, histo: e.citeVu, remplir: true, outils: true)) else _MlCorps(m, imgs: e.imgs, histo: e.citeVu, tel: tel),
      if (_mlACite(m)) ...[
        const SizedBox(height: 12),
        InkWell(
          onTap: () {
            e.citeVu = !e.citeVu;
            e.maj();
          },
          child: Row(children: [
            Icon(e.citeVu ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: kG),
            const SizedBox(width: 6),
            Container(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kV, width: 2))),
              child: Text(e.citeVu ? 'Masquer le message précédent' : 'Afficher le message précédent', style: texte(12.5, w: FontWeight.w700)),
            ),
          ]),
        ),
      ],
      if (e.box == 'inbox' && m['rebond'] is! Map) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in const ['Bien reçu, je vous envoie le devis aujourd’hui.', 'Pouvez-vous m’envoyer le fichier en PDF ?', 'Votre commande est prête, vous pouvez venir la chercher à l’atelier.'])
            InkWell(
              onTap: () {
                if (tel) Navigator.of(context).maybePop();
                e.repondre(rapide: t);
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: const Color(0xFFF1FFE5), borderRadius: BorderRadius.circular(10), border: Border.all(color: kN, width: 1.5)), child: Text('« $t »', style: texte(13, w: FontWeight.w600))),
            ),
        ]),
      ],
      if (tel && !e.envoyes) ...[const SizedBox(height: 10), _MlFiche(e, tel: true)],
    ]);
  }
}

bool _mlImagesBloquees(Map m) => RegExp(r'''<img[^>]+src=["']?https?:''', caseSensitive: false).hasMatch('${m['html'] ?? ''}');

Future<void> _mlOuvrirPj(BuildContext context, Ml e, Map m, Map a) async {
  e.dire('Ouverture de ${a['name']}…');
  final b = await Api.octets('$_mlApi/attachment?box=${Uri.encodeComponent(e.box)}&uid=${m['uid']}&i=${a['i']}');
  if (b == null) return e.dire('La pièce jointe ne s’ouvre pas.', ok: false);
  e.dire('');
  final err = await Api.ouvrirOctets(b, '${a['name'] ?? 'piece-jointe'}');
  if (err != null) e.dire(err, ok: false);
}

bool _mlEstPhoto(Map a) => RegExp(r'\.(jpe?g|png|gif|webp|heic)$', caseSensitive: false).hasMatch('${a['name'] ?? ''}') || '${a['type'] ?? a['contentType'] ?? ''}'.startsWith('image/');

/// Vignette d'une photo jointe ; touche = visionneuse en grand
class _MlVignette extends StatefulWidget {
  final Ml e;
  final Map m, a;
  final double t;
  const _MlVignette(this.e, this.m, this.a, {this.t = 120});
  @override
  State<_MlVignette> createState() => _MlVignetteState();
}

class _MlVignetteState extends State<_MlVignette> {
  static final _cache = <String, Uint8List>{};
  Uint8List? b;
  String get _url => '$_mlApi/attachment?box=${Uri.encodeComponent(widget.e.box)}&uid=${widget.m['uid']}&i=${widget.a['i']}';
  @override
  void initState() {
    super.initState();
    b = _cache[_url];
    if (b == null && ((widget.a['size'] as num?) ?? 0) < 15e6) {
      Api.octets(_url).then((x) {
        if (x == null || !mounted) return;
        _cache[_url] = x;
        setState(() => b = x);
      });
    }
  }

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => b != null ? ouvrirVisionneuse(b!, '${widget.a['name'] ?? 'photo'}', context: context) : _mlOuvrirPj(context, widget.e, widget.m, widget.a),
        child: Container(
          width: widget.t,
          height: widget.t,
          decoration: BoxDecoration(color: _mlGrisL, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(12)),
          clipBehavior: Clip.antiAlias,
          child: b == null
              ? const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kN)))
              : Image.memory(b!, fit: BoxFit.cover, cacheWidth: (widget.t * 3).round(), errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.image_outlined))),
        ),
      );
}

class _MlPjChip extends StatelessWidget {
  final String nom, taille;
  final VoidCallback? onTap, retirer;
  const _MlPjChip({required this.nom, this.taille = '', this.onTap, this.retirer});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: kBord, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(6)), child: Text(_mlExt(nom), style: titre(10.5, c: kV))),
              const SizedBox(width: 8),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 240), child: Text(nom, style: texte(13, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (taille.isNotEmpty) ...[const SizedBox(width: 8), Text(taille, style: texte(11.5, c: kG, w: FontWeight.w500))],
              if (retirer != null) ...[const SizedBox(width: 8), InkWell(onTap: retirer, child: const Text('×', style: TextStyle(color: Color(0xFF8A9285), fontSize: 15)))],
            ]),
          ),
        ),
      );
}

class _MlActions extends StatelessWidget {
  final Ml e;
  final Map m;
  final bool seulIcones;
  const _MlActions(this.e, this.m, {this.seulIcones = false});
  @override
  Widget build(BuildContext context) {
    final tous = e._ccTous(m).isNotEmpty, rep = !e.envoyes && !seulIcones && m['rebond'] is! Map;
    // 2.0-H2 : une seule ligne fine ; Répondre et Assistant gardent leur nom, le reste en petites icônes (nom au survol)
    return Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (rep) _Gk('Répondre', e.repondre, ic: Icons.reply_rounded, ton: 'v', haut: 32),
      if (e.envoyes && !seulIcones) _Gk('Relancer', e.relancer, ic: Icons.refresh_rounded, ton: 'v', haut: 32),
      if (e.envoyes && seulIcones) _MlIc(Icons.refresh_rounded, 'Relancer', e.relancer),
      if (rep) Container(width: 1.5, height: 20, margin: const EdgeInsets.symmetric(horizontal: 3), color: kBord),
      if (rep && tous) _MlIc(Icons.reply_all_rounded, 'Répondre à tous', () => e.repondre(tous: true)),
      _MlIc(Icons.forward_rounded, 'Transférer', e.transferer),
      if (e.box == 'inbox') _MlIc(Icons.block_rounded, 'Spam', e.enAttente ? null : () => e.deplacer('junk')),
      if (e.box == 'junk' || e.box == 'trash') _MlIc(Icons.move_to_inbox_outlined, 'Pas un spam', e.enAttente ? null : () => e.deplacer('inbox')),
      _MlIc(Icons.print_outlined, 'Imprimer', () => _mlImprimer(context, e, m)),
      _MlIc(Icons.delete_outline_rounded, e.box == 'trash' ? 'Supprimer définitivement' : 'Corbeille', e.enAttente ? null : () => _mlSupprimer(context, e), rouge: true),
    ]);
  }
}

Future<void> _mlSupprimer(BuildContext context, Ml e) async {
  if (e.box == 'trash' && !await _dfConfirmer(context, 'Supprimer ce mail', 'Le mail sera supprimé définitivement.', oui: 'Supprimer')) return;
  await e.supprimer();
}

/// Répondre avec l'assistant : la réponse s'ouvre, puis l'assistant propose le texte à partir du mail reçu
Future<void> _mlRepondreIA(BuildContext context, Ml e) async {
  final m = e.cur;
  e.repondre();
  final f = e.ecr;
  if (m == null || f == null) return;
  await Future<void>.delayed(const Duration(milliseconds: 60));
  if (!context.mounted) return;
  await ouvrirAssistant(context, controller: f.blocs.first.t!, champ: 'Réponse au mail', ecran: 'Mail', contexte: 'Mail reçu de ${m['from'] ?? ''}, objet « ${m['subject'] ?? ''} » :\n${_mlTexteDe(_mlSansCite(m)).substring(0, math.min(3000, _mlTexteDe(_mlSansCite(m)).length))}');
  e.garderBrouillon();
}

Map _mlSansCite(Map m) => {...m, 'html': '${m['html'] ?? ''}'.isEmpty ? '' : _mlCoupeCite('${m['html']}'), 'text': '${m['html'] ?? ''}'.isEmpty ? _mlCoupeCite('${m['text'] ?? ''}') : ''};

Future<void> _mlImprimer(BuildContext context, Ml e, Map m) async {
  e.dire('Préparation de l’impression…');
  try {
    var h = '${m['html'] ?? ''}';
    final inl = m['inline'];
    if (inl is Map) h = h.replaceAllMapped(RegExp(r'cid:([^"\s)>' "'" r']+)', caseSensitive: false), (x) => '${inl[x.group(1)] ?? ''}'.isNotEmpty ? '${inl[x.group(1)]}' : x.group(0)!);
    if (h.trim().isEmpty) h = '<pre style="white-space:pre-wrap;font:14px Arial">${_mlEsc('${m['text'] ?? ''}')}</pre>';
    final page = '<html><head><meta charset="utf-8"><style>body{font:13px/1.5 Arial,sans-serif;color:#111}img{max-width:100%}.t{border-bottom:2px solid #79FF22;padding-bottom:8px;margin-bottom:14px}</style></head><body><div class="t"><b style="font-size:17px">${_mlEsc('${m['subject'] ?? ''}')}</b><br>De : ${_mlEsc('${m['from'] ?? ''}')}<br>À : ${_mlEsc('${m['to'] ?? ''}')}<br>${_mlEsc(_mlQuandLong(m['date']))}</div>$h</body></html>';
    // ignore: deprecated_member_use
    final pdf = await Printing.convertHtml(html: page);
    e.dire('');
    await Api.ouvrirOctets(pdf, 'mail.pdf');
  } catch (x) {
    e.dire('Impression impossible sur cet appareil.', ok: false);
  }
}

/// La fiche du client qui a écrit (retrouvé par son adresse)
class _MlFiche extends StatelessWidget {
  final Ml e;
  final bool tel;
  const _MlFiche(this.e, {this.tel = false});
  @override
  Widget build(BuildContext context) {
    final c = e.fiche;
    if (c == null) return const SizedBox();
    final aucun = c['_aucun'] == true, nom = aucun ? '' : _nomClient(c);
    final type = aucun ? '' : (c['type'] == 'pro' ? 'Professionnel' : _libT['${c['type'] ?? ''}'] ?? 'Particulier');
    final nb = aucun ? 0 : Df.e.devis.where((d) => d.client.toLowerCase() == nom.toLowerCase()).length;
    void ouvrirFiche() {
      Cli.e.vue = 'liste';
      Cli.e.choisir(c);
      if (tel) Navigator.of(context).popUntil((r) => r.isFirst);
      Nav.aller('clientsv2');
    }

    void devis() {
      Pc.e.choisirClient(c);
      if (tel) Navigator.of(context).popUntil((r) => r.isFirst);
      Nav.aller('prisecommande');
    }

    void creer() {
      Cli.e.nouveau();
      Cli.e.n['type'] = 'particulier';
      Cli.e.n['email'] = '${e.cur?['fromAddr'] ?? ''}';
      if (tel) Navigator.of(context).popUntil((r) => r.isFirst);
      Nav.aller('clientsv2');
    }

    return Container(
      padding: tel ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8) : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: kFond, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        if (tel)
          Expanded(child: Text(aucun ? 'Pas encore de fiche' : nom, style: titre(13), maxLines: 1, overflow: TextOverflow.ellipsis))
        else ...[
          Text('Fiche client', style: titre(14)),
          const SizedBox(width: 12),
          Expanded(child: Text(aucun ? 'Pas encore de fiche pour cette adresse' : '$nom · $type${nb > 0 ? ' · $nb devis' : ''}', style: texte(13, c: const Color(0xFF33402E), w: FontWeight.w500), maxLines: 2, overflow: TextOverflow.ellipsis)),
        ],
        const SizedBox(width: 8),
        if (aucun)
          _Gk('Créer la fiche', creer, haut: 32)
        else ...[
          _Gk(tel ? 'Fiche' : 'Ouvrir la fiche', ouvrirFiche, haut: 32),
          SizedBox(width: tel ? 8 : 12),
          _Gk('Faire un devis', devis, haut: 32),
        ],
      ]),
    );
  }
}

/// Corps du mail : page web (mise en page et images du mail) sur l'appareil, texte et photos sinon
class _MlCorps extends StatefulWidget {
  final Map m;
  final bool imgs, histo, tel, remplir, outils;
  const _MlCorps(this.m, {this.imgs = false, this.histo = false, this.tel = false, this.remplir = false, this.outils = false});
  @override
  State<_MlCorps> createState() => _MlCorpsState();
}

class _MlCorpsState extends State<_MlCorps> {
  WebViewController? wc;
  double haut = 160;
  bool get _large => RegExp(r'<table', caseSensitive: false).hasMatch(_html);
  String _cle = '';
  // 2.2-I : taille du mail (− / 100 % / +), retenue sur l'appareil
  static double zoom = 1;
  static bool _zoomLu = false;
  static const _zoomK = 'ng-mail-zoom';
  Future<void> _lireZoom() async {
    if (_zoomLu) return;
    _zoomLu = true;
    final p = await SharedPreferences.getInstance();
    final z = p.getDouble(_zoomK);
    if (z != null && mounted) setState(() => zoom = z);
    _appliquerZoom();
  }

  Future<void> _changerZoom(double v) async {
    setState(() => zoom = double.parse(v.clamp(.6, 2.0).toStringAsFixed(1)));
    (await SharedPreferences.getInstance()).setDouble(_zoomK, zoom);
    _appliquerZoom();
  }

  Future<void> _appliquerZoom() async {
    try {
      if (wc == null) return;
      if (widget.tel) {
        // téléphone : le mail s'ajuste à la largeur de l'écran
        await wc!.runJavaScript('document.body.style.zoom="1";var k=window.innerWidth/Math.max(document.documentElement.scrollWidth,1);document.body.style.zoom=String(k<1?k:1);');
      } else if (widget.outils) {
        await wc!.runJavaScript('document.body.style.zoom="${zoom.toStringAsFixed(2)}"');
      }
      _mesurer();
    } catch (_) {}
  }

  static bool get _web => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  String get _html => '${widget.m['html'] ?? ''}';
  bool get _aHtml => _html.replaceAll(RegExp(r'<style[\s\S]*?</style>|<head[\s\S]*?</head>|<[^>]*>|&nbsp;|\s', caseSensitive: false), '').isNotEmpty || RegExp(r'<img\b', caseSensitive: false).hasMatch(_html);

  String _remplacer(String h) {
    final inl = widget.m['inline'];
    if (inl is Map) h = h.replaceAllMapped(RegExp(r'cid:([^"\s)>' "'" r']+)', caseSensitive: false), (x) => '${inl[x.group(1)] ?? ''}'.isNotEmpty ? '${inl[x.group(1)]}' : x.group(0)!);
    if (!widget.imgs) h = h.replaceAllMapped(RegExp(r'''(<img[^>]+)src=(["']?)https?:''', caseSensitive: false), (x) => '${x[1]}data-bloque=${x[2]}http:');
    return h;
  }

  String _page() {
    var h = _remplacer(widget.histo ? _html : _mlCoupeCite(_html));
    final mailing = _large && !widget.histo;
    // 2.2-I : mailing / confirmation à sa vraie largeur, centré sur fond gris (Chromebook), ou pleine largeur (téléphone)
    final cadre = !mailing ? '' : widget.tel ? 'body{background:#fff}.mlcadre{max-width:680px;margin:0 auto}' : 'html,body{background:#EEF0EC}body{padding:18px 10px}.mlcadre{max-width:680px;margin:0 auto;background:#fff;border-radius:6px;box-shadow:0 1px 4px rgba(0,0,0,.08);overflow:hidden}';
    if (mailing) h = '<div class="mlcadre">$h</div>';
    final css = '$cadre${mailing ? 'img{max-width:100%;height:auto}' : ''}body{font:14px/1.6 Inter,Arial,Helvetica,sans-serif;color:#1c2119;margin:0;word-wrap:break-word}p{margin:0 0 8px}img{max-width:100%;height:auto${mailing ? '' : ';border-radius:12px'}}${widget.histo || _mlTransfere(h) ? '' : 'blockquote,.gmail_quote,.yahoo_quoted{display:none!important}'}';
    const vue = 'width=device-width, initial-scale=1, minimum-scale=0.2, maximum-scale=6, user-scalable=yes';
    return '<!doctype html><html><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="script-src \'none\'"><meta name="viewport" content="$vue"><style>$css</style></head><body>$h</body></html>';
  }

  void _charger() {
    final cle = '${widget.m['uid']}|${widget.imgs}|${widget.histo}|${(widget.m['inline'] as Map?)?.length ?? 0}';
    if (cle == _cle) return;
    _cle = cle;
    if (!_web || !_aHtml) return;
    wc ??= WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..enableZoom(true)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) {
          _appliquerZoom();
          Future.delayed(const Duration(milliseconds: 1200), _appliquerZoom);
        },
        onNavigationRequest: (q) {
          if (q.url.startsWith('about:') || q.url.startsWith('data:')) return NavigationDecision.navigate;
          launchUrl(Uri.parse(q.url), mode: LaunchMode.externalApplication);
          return NavigationDecision.prevent;
        },
      ));
    wc!.loadHtmlString(_page());
  }

  Future<void> _mesurer() async {
    try {
      final r = await wc?.runJavaScriptReturningResult('(document.documentElement.scrollHeight / window.innerWidth).toString()');
      final ratio = double.tryParse('$r'.replaceAll('"', ''));
      if (ratio == null || !mounted) return;
      final l = (context.size?.width ?? 600);
      final h = (ratio * l + 8).clamp(80.0, 12000.0);
      if ((h - haut).abs() > 4) setState(() => haut = h);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    _charger();
    if (widget.outils) _lireZoom();
    if (_web && _aHtml && wc != null && widget.tel && _large) {
      // 2.2-I : mailing sur téléphone : toute la largeur de l'écran, ajusté, on fait défiler normalement ; « Lire en grand » pour zoomer
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: haut,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
          clipBehavior: Clip.antiAlias,
          child: WebViewWidget(controller: wc!),
        ),
        const SizedBox(height: 10),
        _Gk('Lire en grand · pincer pour zoomer', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _MlGrand(_page(), '${widget.m['subject'] ?? 'Mail'}'))), ic: Icons.fullscreen_rounded, large: true, haut: 40),
      ]);
    }
    if (widget.remplir) {
      if (_web && _aHtml && wc != null) {
        final vueW = Container(
          decoration: BoxDecoration(color: _large && !widget.histo ? const Color(0xFFEEF0EC) : Colors.white, border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
          clipBehavior: Clip.antiAlias,
          child: WebViewWidget(controller: wc!, gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())}),
        );
        if (!widget.outils) return vueW;
        // 2.2-I : − / 100 % / + et Plein écran
        Widget bt(String t, VoidCallback f, {bool on = false}) => InkWell(
              onTap: f,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                color: on ? const Color(0xFFF1FFE5) : Colors.white,
                child: Text(t, style: titre(13)),
              ),
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            Container(
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kBordBouton, width: 1.5), borderRadius: BorderRadius.circular(11)),
              clipBehavior: Clip.antiAlias,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                bt('−', () => _changerZoom(zoom - .1)),
                bt('${(zoom * 100).round()} %', () => _changerZoom(1), on: true),
                bt('+', () => _changerZoom(zoom + .1)),
              ]),
            ),
            const SizedBox(width: 8),
            _Gk('Plein écran', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _MlGrand(_page(), '${widget.m['subject'] ?? 'Mail'}', zoom: zoom))), ic: Icons.fullscreen_rounded, haut: 34),
          ]),
          const SizedBox(height: 8),
          Expanded(child: vueW),
        ]);
      }
      return SingleChildScrollView(child: _MlCorpsSimple(_aHtml ? _remplacer(widget.histo ? _html : _mlCoupeCite(_html)) : '', texteBrut: widget.histo ? '${widget.m['text'] ?? ''}' : _mlCoupeCite('${widget.m['text'] ?? ''}')));
    }
    if (_web && _aHtml && wc != null) return SizedBox(height: haut, child: WebViewWidget(controller: wc!));
    return _MlCorpsSimple(_aHtml ? _remplacer(widget.histo ? _html : _mlCoupeCite(_html)) : '', texteBrut: widget.histo ? '${widget.m['text'] ?? ''}' : _mlCoupeCite('${widget.m['text'] ?? ''}'));
  }
}

/// Affichage simple : paragraphes et photos du mail
class _MlCorpsSimple extends StatelessWidget {
  final String html, texteBrut;
  const _MlCorpsSimple(this.html, {this.texteBrut = ''});
  @override
  Widget build(BuildContext context) {
    final st = texte(14, c: const Color(0xFF1C2119), w: FontWeight.w400).copyWith(height: 1.6);
    if (html.isEmpty) return Text(texteBrut.trim(), style: st);
    final w = <Widget>[];
    final h = html.replaceAll(RegExp(r'<style[\s\S]*?</style>|<head[\s\S]*?</head>', caseSensitive: false), '');
    var i = 0;
    void texteJusque(int fin) {
      final t = _mlEntites(h.substring(i, fin).replaceAll(RegExp(r'<br\s*/?>|</p>|</div>|</tr>|</h\d>', caseSensitive: false), '\n').replaceAll(RegExp(r'<[^>]*>'), '')).replaceAll(RegExp(r'[ \t]+'), ' ');
      for (final p in t.split(RegExp(r'\n\s*\n|\n'))) {
        if (p.trim().isNotEmpty) w.add(Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(p.trim(), style: st)));
      }
    }

    for (final m in RegExp(r'<img[^>]*>', caseSensitive: false).allMatches(h)) {
      texteJusque(m.start);
      i = m.end;
      final src = RegExp(r'''src=["']?(data:image/[a-z+]+;base64,[^"' >]+)''', caseSensitive: false).firstMatch(m[0]!)?[1];
      if (src != null) {
        try {
          final b = base64Decode(src.substring(src.indexOf(',') + 1));
          w.add(Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 250),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: kBord, width: 1.5)),
                child: ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.memory(b, fit: BoxFit.cover)),
              ),
            ),
          ));
        } catch (_) {}
      }
    }
    texteJusque(h.length);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: w);
  }
}

// ——————————————————————————————————— 2.0-H2 : mail non distribué, petites icônes, lire en grand
bool _mlEstRebond(Map m) =>
    m['rebond'] is Map ||
    (RegExp(r'mailer-daemon|postmaster|mail delivery|delivery subsystem', caseSensitive: false).hasMatch('${m['from'] ?? ''}') &&
        RegExp(r'undeliver|delivery (status|failure|has failed)|non distribu|non remis|failure notice|returned mail|n.a pas pu|échec|echec|rejected|could not be delivered', caseSensitive: false).hasMatch('${m['subject'] ?? ''}'));

/// Petite icône de la barre du mail : le nom s'affiche au survol ou en appui long
class _MlIc extends StatelessWidget {
  final IconData ic;
  final String aide;
  final VoidCallback? onTap;
  final bool rouge;
  const _MlIc(this.ic, this.aide, this.onTap, {this.rouge = false});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: aide,
        child: Opacity(
          opacity: onTap == null ? .45 : 1,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: rouge ? const Color(0xFFF0C4C0) : kBord, width: 1.5)),
              child: InkWell(borderRadius: BorderRadius.circular(10), onTap: onTap, child: Icon(ic, size: 16, color: rouge ? _dfRouge : kN)),
            ),
          ),
        ),
      );
}

Map? _mlClientDe(String ad) {
  final a = ad.trim().toLowerCase();
  if (a.isEmpty) return null;
  return Cli.e.L.where((c) => '${c['email'] ?? ''}'.toLowerCase() == a || _l(c['contacts']).any((k) => k is Map && '${k['email'] ?? ''}'.toLowerCase() == a)).firstOrNull;
}

/// Renvoie le mail d'origine (même visuel, mêmes pièces jointes) ; si l'adresse change, la fiche du client est corrigée
Future<void> _mlRenvoyer(BuildContext context, Ml e, Map m, {bool corriger = true}) async {
  final rb = _m(m['rebond']), ancien = '${rb['destinataire'] ?? ''}';
  var a = ancien;
  if (corriger) {
    final t = TextEditingController(text: ancien);
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(children: [const TraitVert(h: 20), const SizedBox(width: 9), Expanded(child: Text('Corriger l’adresse', style: titre(19)))]),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Ton mail repart tel quel (même visuel, mêmes pièces jointes) à cette adresse :', style: texte(14)),
          const SizedBox(height: 10),
          TextField(controller: t, autofocus: true, keyboardType: TextInputType.emailAddress, style: texte(15, w: FontWeight.w600), decoration: InputDecoration(isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
        ]),
        actions: [
          BoutonM('Annuler', () => Navigator.pop(c)),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN), onPressed: () => Navigator.pop(c, t.text.trim()), child: Text('Renvoyer', style: titre(14.5))),
        ],
      ),
    );
    if (r == null) return;
    a = r;
  } else if (!await _dfConfirmer(context, 'Renvoyer tel quel', 'Ton mail repart à $ancien, sans changement.', oui: 'Renvoyer')) {
    return;
  }
  if (!RegExp(r'^[^\s@<>,;]+@[^\s@<>,;]+\.[^\s@<>,;]{2,}$').hasMatch(a)) return e.dire('Adresse mail invalide.', ok: false);
  if (rb['renvoyable'] != true) {
    // le retour ne contient pas le mail en entier : un nouveau message part vers la bonne adresse
    await e.nouveau(a: a, sujet: '${rb['sujet'] ?? ''}');
    return e.dire('Le mail d’origine n’est pas joint en entier à ce retour : écris-le de nouveau.', ok: false);
  }
  e.dire('Renvoi en cours…');
  final r = await Api.post('$_mlApi/renvoyer', {'box': e.box, 'uid': m['uid'], 'to': a});
  if (!r.ok) return e.dire(r.erreur, ok: false);
  var fiche = '';
  if (a.toLowerCase() != ancien.toLowerCase()) {
    if (Cli.e.L.isEmpty && !Cli.e.charge) await Cli.e.charger();
    final c = Cli.e.L.where((c) => '${c['email'] ?? ''}'.toLowerCase() == ancien.toLowerCase()).firstOrNull;
    if (c != null && await Cli.e.sauver(c, {'email': a})) fiche = ' La fiche de ${_nomClient(c)} est corrigée.';
  }
  e.dire('Mail renvoyé à $a.$fiche');
}

class _MlRebondLecture extends StatelessWidget {
  final Ml e;
  final Map m;
  final bool tel;
  const _MlRebondLecture(this.e, this.m, {this.tel = false});
  @override
  Widget build(BuildContext context) {
    final rb = _m(m['rebond']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!tel) ...[
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFFFDEDEB), borderRadius: BorderRadius.circular(13), border: Border.all(color: _dfRouge, width: 1.5)), child: const Icon(Icons.warning_amber_rounded, color: _dfRouge, size: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Mail non distribué', style: titre(20)),
              const SizedBox(height: 3),
              Text.rich(TextSpan(style: texte(13, c: kG, w: FontWeight.w500), children: [TextSpan(text: _mlNom(m['from']), style: texte(13, w: FontWeight.w700)), TextSpan(text: ' · serveur d’envoi de l’atelier · ${_mlQuandLong(m['date'])}')])),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        _MlActions(e, m, seulIcones: true),
        const SizedBox(height: 12),
      ] else ...[
        _MlActions(e, m, seulIcones: true),
        const SizedBox(height: 10),
      ],
      _MlRebondCarte(e, m, rb, tel: tel),
      const SizedBox(height: 12),
      _MlOrigine(m),
    ]);
  }
}

class _MlRebondCarte extends StatelessWidget {
  final Ml e;
  final Map m, rb;
  final bool tel;
  const _MlRebondCarte(this.e, this.m, this.rb, {this.tel = false});
  @override
  Widget build(BuildContext context) {
    const bord = Color(0xFFF0D2CF), lib = Color(0xFF8A3B33);
    Widget champ(String t, Widget v) => Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: bord, width: 1.5), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t.toUpperCase(), style: etiquette(10.5, c: lib)), const SizedBox(height: 2), v]),
        );
    final d = _mlDate(rb['date']);
    final envoye = champ('Envoyé à', Text('${rb['destinataire'] ?? '—'}'.isEmpty ? '—' : '${rb['destinataire']}', style: texte(14, w: FontWeight.w700)));
    final ton = champ('Ton mail', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${rb['sujet'] ?? ''}'.isEmpty ? '(objet inconnu)' : '${rb['sujet']}', style: texte(14, w: FontWeight.w700)),
      if (d != null) Text('envoyé ${_mlQuandLong(rb['date'])}', style: texte(12, c: kG, w: FontWeight.w500)),
    ]));
    final c = _mlClientDe('${rb['destinataire'] ?? ''}');
    final boutons = <Widget>[
      _Gk('Corriger l’adresse et renvoyer', () => _mlRenvoyer(context, e, m), ic: Icons.edit_outlined, ton: 'v', haut: tel ? 38 : 32, large: tel),
      if (!tel && c != null)
        _Gk('Fiche client · ${_nomClient(c)}', () {
          Cli.e.vue = 'liste';
          Cli.e.choisir(c);
          Nav.aller('clientsv2');
        }, ic: Icons.people_outline_rounded, haut: 32),
      _Gk(rb['temporaire'] == true ? 'Renvoyer maintenant' : 'Renvoyer tel quel', () => _mlRenvoyer(context, e, m, corriger: false), ic: Icons.refresh_rounded, haut: tel ? 38 : 32, large: tel),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: const Color(0xFFFFF8F7), border: Border.all(color: _dfRouge, width: 2), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: _dfRouge, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(rb['temporaire'] == true ? 'Ton mail n’est pas encore arrivé' : 'Ton mail n’est pas arrivé', style: titre(17, c: _dfRouge)),
              Text('Le serveur du destinataire l’a refusé${tel ? '' : ' ${_mlQuandLong(m['date'])}'}.', style: texte(13, c: kG, w: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        if (tel) ...[envoye, const SizedBox(height: 10), ton] else Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: envoye), const SizedBox(width: 10), Expanded(child: ton)]),
        const SizedBox(height: 10),
        champ('Pourquoi', Text('${rb['raison'] ?? ''}', style: texte(14, w: FontWeight.w700))),
        if ('${rb['diagnostic'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 10),
          champ('Réponse du serveur', SelectableText('${rb['diagnostic']}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.45, color: Color(0xFF3D443A)))),
        ],
        const SizedBox(height: 12),
        if (tel) ...[for (final b in boutons) Padding(padding: const EdgeInsets.only(bottom: 8), child: b)] else Wrap(spacing: 7, runSpacing: 7, children: boutons),
      ]),
    );
  }
}

/// « Voir ton mail d'origine » : ton visuel, replié sous le détail
class _MlOrigine extends StatefulWidget {
  final Map m;
  const _MlOrigine(this.m);
  @override
  State<_MlOrigine> createState() => _MlOrigineState();
}

class _MlOrigineState extends State<_MlOrigine> {
  bool vu = false;
  @override
  void didUpdateWidget(covariant _MlOrigine o) {
    super.didUpdateWidget(o);
    if (o.m['uid'] != widget.m['uid']) vu = false;
  }

  @override
  Widget build(BuildContext context) {
    final o = _m(widget.m['origine']);
    if (o.isEmpty || ('${o['html'] ?? ''}'.isEmpty && '${o['text'] ?? ''}'.isEmpty)) return const SizedBox();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        onTap: () => setState(() => vu = !vu),
        child: Row(children: [
          Icon(vu ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: kG),
          const SizedBox(width: 6),
          Container(decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kV, width: 2))), child: Text(vu ? 'Masquer ton mail d’origine' : 'Voir ton mail d’origine (ton visuel)', style: texte(12.5, w: FontWeight.w700))),
        ]),
      ),
      if (vu) ...[
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(border: Border.all(color: kBord, width: 1.5), borderRadius: BorderRadius.circular(14)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              color: kFond,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${o['subject'] ?? ''}', style: titre(13.5)),
                Text('À : ${o['to'] ?? ''}${o['date'] == null ? '' : ' · ${_mlQuandLong(o['date'])}'}', style: texte(12, c: kG, w: FontWeight.w500)),
              ]),
            ),
            Padding(padding: const EdgeInsets.all(10), child: _MlCorps({...o, 'uid': '${widget.m['uid']}-origine'}, imgs: true, histo: true)),
          ]),
        ),
      ],
    ]);
  }
}

/// Lire en grand (téléphone) : le mail en plein écran, de gauche à droite et de haut en bas, − / + et « Ajuster à l'écran »
class _MlGrand extends StatefulWidget {
  final String page, titre_;
  final double zoom;
  const _MlGrand(this.page, this.titre_, {this.zoom = 1});
  @override
  State<_MlGrand> createState() => _MlGrandState();
}

class _MlGrandState extends State<_MlGrand> {
  late final WebViewController wc = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Colors.white)
    ..enableZoom(true)
    ..setNavigationDelegate(NavigationDelegate(
      onPageFinished: (_) => widget.zoom != 1 ? _zoom(widget.zoom) : null,
      onNavigationRequest: (q) {
        if (q.url.startsWith('about:') || q.url.startsWith('data:')) return NavigationDecision.navigate;
        launchUrl(Uri.parse(q.url), mode: LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      },
    ))
    ..loadHtmlString(widget.page.replaceFirst(RegExp(r'<meta name="viewport"[^>]*>'), '<meta name="viewport" content="width=device-width, initial-scale=1, minimum-scale=0.2, maximum-scale=6, user-scalable=yes">'));
  double z = 1;

  Future<void> _zoom(double v) async {
    z = v.clamp(.4, 3.0);
    await wc.runJavaScript('document.body.style.zoom="${z.toStringAsFixed(2)}"');
    setState(() {});
  }

  Future<void> _ajuster() async {
    try {
      final r = await wc.runJavaScriptReturningResult('document.body.style.zoom="1";(window.innerWidth / Math.max(document.documentElement.scrollWidth, 1)).toString()');
      final k = double.tryParse('$r'.replaceAll('"', '')) ?? 1;
      await _zoom(k > 1 ? 1 : k);
      await wc.runJavaScript('window.scrollTo(0,0)');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: Column(children: [
          _mlTeteTel(context,
              gauche: BoutonRond(Icons.close_rounded, () => Navigator.pop(context), taille: 36, aide: 'Fermer'),
              titre_: 'Lire en grand',
              droite: SizedBox(width: 52, child: Text('${(z * 100).round()} %', textAlign: TextAlign.right, style: titre(13)))),
          Expanded(child: WebViewWidget(controller: wc, gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())})),
          _basTelDf(context, [
            _Gk('', () => _zoom(z - .2), ic: Icons.zoom_out_rounded, haut: 46),
            _Gk('', () => _zoom(z + .2), ic: Icons.zoom_in_rounded, haut: 46),
            Expanded(child: _Gk('Ajuster à l’écran', _ajuster, ic: Icons.fit_screen_outlined, haut: 46, large: true)),
          ]),
        ]),
      );
}
