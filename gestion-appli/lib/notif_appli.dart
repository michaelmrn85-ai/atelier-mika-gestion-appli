// Bulle Outils · Notif appli (maquette v1 validée le 01/01/2027)
// Envoie une notification à tous les téléphones qui ont l'appli client (Firebase), tout de suite ou à une heure choisie.
// Le serveur garde les envois (/caisse/api/push/annonces) ; une notification programmée s'annule tant qu'elle n'est pas partie.
import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';

const _A = '/caisse/api';
const _liens = [
  ('/', 'Accueil de l’appli'),
  ('/?famille=saison', 'Produits de saison'),
  ('/?famille=impression', 'Impression de documents'),
  ('/?famille=supports', 'Supports de com’'),
  ('/compte', 'Mon compte'),
];
const _moisC = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
String _2(int n) => n.toString().padLeft(2, '0');
String _heure(DateTime d) => '${_2(d.hour)}:${_2(d.minute)}';
String _jourLong(DateTime d) => '${_jours[d.weekday - 1]} ${d.day} ${_mois[d.month - 1]}';
String _maj(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class NotifAppli extends StatefulWidget {
  final bool large;
  const NotifAppli({super.key, required this.large});
  @override
  State<NotifAppli> createState() => _NotifAppliState();
}

class _NotifAppliState extends State<NotifAppli> {
  final titreC = TextEditingController(), corpsC = TextEditingController();
  int? appareils;
  bool actif = true, charge = true, envoi = false, assistant = false;
  String lien = '/';
  bool plusTard = false;
  DateTime quand = DateTime.now().add(const Duration(hours: 1));
  List<Map> envois = [];
  String? msg;
  bool msgOk = false;

  @override
  void initState() {
    super.initState();
    quand = DateTime(quand.year, quand.month, quand.day, quand.hour, 0);
    titreC.addListener(() => setState(() {}));
    corpsC.addListener(() => setState(() {}));
    _charger();
  }

  @override
  void dispose() {
    titreC.dispose();
    corpsC.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    final r = await Api.get('$_A/push/annonces');
    if (!mounted) return;
    setState(() {
      charge = false;
      if (r.ok && r.json is Map) {
        final j = r.json as Map;
        actif = j['actif'] == true;
        appareils = (j['appareils'] as num?)?.toInt() ?? 0;
        envois = ((j['annonces'] as List?) ?? []).whereType<Map>().toList();
      } else {
        _dire(r.erreur);
      }
    });
  }

  void _dire(String m, {bool ok = false}) => setState(() {
        msg = m;
        msgOk = ok;
      });

  String get _tel => '${appareils ?? 0} téléphone${(appareils ?? 0) > 1 ? 's' : ''}';

  String? _verifier() {
    final t = titreC.text.trim(), c = corpsC.text.trim();
    if (!actif) return 'Les notifications de l’appli sont indisponibles sur le serveur pour le moment.';
    if ((appareils ?? 0) == 0) return 'Aucun téléphone client n’est inscrit aux notifications.';
    if (t.isEmpty) return 'Écris le titre.';
    if (c.isEmpty) return 'Écris le message.';
    if (t.length > 80) return 'Le titre fait au plus 80 caractères (là : ${t.length}).';
    if (c.length > 200) return 'Le message fait au plus 200 caractères (là : ${c.length}).';
    if (plusTard && !quand.isAfter(DateTime.now().add(const Duration(minutes: 2)))) return 'Choisis une heure à venir.';
    return null;
  }

  Future<void> _aider() async {
    final t = corpsC.text.trim();
    setState(() => assistant = true);
    final r = await Api.post('$_A/assistant/texte', {
      'action': t.isEmpty ? 'rediger' : 'ameliorer',
      'consigne': t.isEmpty ? 'Écris un court message (2 phrases) pour les clients de l’appli, sur le sujet du titre. Moins de 200 caractères.' : 'Garde moins de 200 caractères.',
      'ecran': 'Notif appli',
      'champ': 'Message de la notification',
      'texte': t,
      'contexte': 'Titre : ${titreC.text.trim()}',
    });
    if (!mounted) return;
    setState(() => assistant = false);
    if (r.ok && r.json is Map && (r.json as Map)['texte'] is String) {
      corpsC.text = '${(r.json as Map)['texte']}'.trim();
    } else {
      _dire(r.erreur);
    }
  }

  Future<void> _choisirQuand() async {
    final d = await showDatePicker(context: context, initialDate: quand.isAfter(DateTime.now()) ? quand : DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 120)));
    if (d == null || !mounted) return;
    final h = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(quand));
    if (h == null) return;
    setState(() {
      quand = DateTime(d.year, d.month, d.day, h.hour, h.minute);
      plusTard = true;
    });
  }

  Future<void> _envoyer() async {
    final err = _verifier();
    if (err != null) return _dire(err);
    final t = titreC.text.trim(), c = corpsC.text.trim();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: kN, width: 2)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Envoyer cette notification ?', style: titre(19)),
            const SizedBox(height: 10),
            Text(t, style: texte(14.5, w: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(plusTard ? 'Programmée ${_jourLong(quand)} à ${_heure(quand)}, vers $_tel.' : 'Envoi tout de suite, vers $_tel.', style: texte(14, c: const Color(0xFF333333))),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _bouton('Annuler', () => Navigator.pop(ctx, false))),
              const SizedBox(width: 10),
              Expanded(child: _bouton('Confirmer', () => Navigator.pop(ctx, true), vert: true)),
            ]),
          ]),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => envoi = true);
    final h = '${quand.year}-${_2(quand.month)}-${_2(quand.day)}T${_2(quand.hour)}:${_2(quand.minute)}';
    final r = await Api.post('$_A/push/annonces', {'titre': t, 'corps': c, 'horaire': plusTard ? h : '', 'lien': lien, 'confirme': true});
    if (!mounted) return;
    setState(() => envoi = false);
    if (!r.ok) return _dire(r.erreur);
    titreC.clear();
    corpsC.clear();
    _dire(plusTard ? 'Programmée : ${_jourLong(quand)} à ${_heure(quand)}.' : 'C’est parti : la notification part vers $_tel.', ok: true);
    _charger();
  }

  Future<void> _annuler(Map a) async {
    final r = await Api.supprimer('$_A/push/annonces/${a['id']}');
    if (!mounted) return;
    if (!r.ok) _dire(r.erreur);
    _charger();
  }

  // ------------------------------------------------------------------ éléments
  Widget _bouton(String t, VoidCallback? tap, {bool vert = false, double haut = 46}) => GestureDetector(
        onTap: tap,
        child: Opacity(
          opacity: tap == null ? .5 : 1,
          child: Container(
            height: haut,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: vert ? kV : Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(13), boxShadow: const [BoxShadow(color: kN, offset: Offset(3, 3))]),
            child: Text(t, style: titre(haut > 40 ? 16 : 13), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      );

  Widget _carte(Widget child) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  Widget _radio(String lab, bool on, VoidCallback tap, {String? sous, bool trait = true}) => GestureDetector(
        onTap: tap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: trait ? const Border(top: BorderSide(color: kT)) : null),
          child: Row(children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: kN, width: 2.2)),
              alignment: Alignment.center,
              child: on ? Container(width: 10, height: 10, decoration: BoxDecoration(color: kV, shape: BoxShape.circle, border: Border.all(color: kN, width: 1.2))) : null,
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lab, style: texte(14, w: on ? FontWeight.w700 : FontWeight.w600)),
              if (sous != null) Text(sous, style: texte(12.5, c: kG)),
            ])),
          ]),
        ),
      );

  Widget _champ(String lab, TextEditingController c, int max, {int lignes = 1, Widget? gauche}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(lab, style: texte(13, w: FontWeight.w700)),
        const SizedBox(height: 5),
        TextField(
          controller: c,
          minLines: lignes,
          maxLines: lignes == 1 ? 1 : lignes + 3,
          style: texte(14, w: FontWeight.w600),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD2C6), width: 1.5)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kN, width: 2)),
          ),
        ),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(child: gauche ?? const SizedBox()),
          Text('${c.text.trim().length} / $max', style: texte(12, c: c.text.trim().length > max ? const Color(0xFFB3261E) : kG, w: FontWeight.w600)),
        ]),
      ]);

  Widget _audience() => Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: BoxDecoration(color: kD, border: Border.all(color: kN, width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.phone_iphone_rounded, size: 22, color: kN),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: charge
                  ? Text('Je compte les téléphones…', style: texte(14, c: kG, w: FontWeight.w600))
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(actif ? _tel : 'Notifications indisponibles', style: titre(20)),
                      Text(actif ? 'ont l’appli avec les notifications' : 'Le serveur ne peut pas envoyer pour le moment', style: texte(12.5, c: kG, w: FontWeight.w600)),
                    ])),
        ]),
      );

  Widget _formulaire() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _audience(),
        const SizedBox(height: 14),
        _champ('Titre', titreC, 80),
        const SizedBox(height: 8),
        _champ('Message', corpsC, 200,
            lignes: 3,
            gauche: Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                onTap: assistant ? null : _aider,
                child: Container(
                  padding: const EdgeInsets.only(bottom: 1),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: kV, width: 3))),
                  child: Text(assistant ? '✨ L’assistant écrit…' : '✨ Aide de l’assistant', style: texte(13, w: FontWeight.w700)),
                ),
              ),
            )),
        const SizedBox(height: 12),
        _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Au toucher, ouvrir', style: titre(16)),
          const SizedBox(height: 4),
          for (var i = 0; i < _liens.length; i++) _radio(_liens[i].$2, lien == _liens[i].$1, () => setState(() => lien = _liens[i].$1), trait: i > 0),
        ])),
        const SizedBox(height: 12),
        _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Quand', style: titre(16)),
          const SizedBox(height: 4),
          _radio('Maintenant', !plusTard, () => setState(() => plusTard = false), trait: false),
          _radio('Programmer', plusTard, _choisirQuand, sous: '${_maj(_jourLong(quand))} · ${_heure(quand)}'),
        ])),
      ]);

  Widget _envoyerW() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (msg != null) ...[
          Text(msg!, style: texte(13.5, c: msgOk ? const Color(0xFF2B4A17) : const Color(0xFFB3261E), w: FontWeight.w700)),
          const SizedBox(height: 10),
        ],
        _bouton(envoi ? 'Envoi…' : (plusTard ? 'Programmer pour $_tel' : 'Envoyer à $_tel'), envoi || charge ? null : _envoyer, vert: true, haut: 50),
      ]);

  Widget _apercu() {
    final t = titreC.text.trim().isEmpty ? 'Titre de la notification' : titreC.text.trim();
    final c = corpsC.text.trim().isEmpty ? 'Le message apparaît ici.' : corpsC.text.trim();
    final d = plusTard ? quand : DateTime.now();
    return _carte(Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Aperçu sur le téléphone', style: titre(16)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 22, 12, 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B3A2A), Color(0xFF121812)])),
          child: Column(children: [
            Text(_heure(d), style: titre(44, c: Colors.white)),
            Text(_jourLong(d), style: texte(13, c: const Color(0xFFDDEEDD))),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .93), borderRadius: BorderRadius.circular(18)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(9)), child: Text('AM', style: titre(15, c: kV))),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Expanded(child: Text('Atelier Mika', style: texte(11.5, c: kG, w: FontWeight.w600))), Text('maintenant', style: texte(11.5, c: kG, w: FontWeight.w600))]),
                  Text(t, style: texte(14, w: FontWeight.w700)),
                  Text(c, style: texte(13.5)),
                ])),
              ]),
            ),
          ]),
        ),
      ]),
    ));
  }

  Widget _derniers() {
    String date(Map a) {
      final ms = (a['quand'] as num?)?.toInt();
      if (ms == null) return '';
      final d = DateTime.fromMillisecondsSinceEpoch(ms);
      return '${_maj(_jours[d.weekday - 1].substring(0, 3))}. ${d.day} ${_moisC[d.month - 1]} ${_heure(d)}';
    }

    Widget pill(String etat) {
      final (lab, fond, bord, coul) = switch (etat) {
        'planifie' => ('Programmée', const Color(0xFFFFF4C2), kN, kN),
        'envoi' => ('En cours', kD, kN, kN),
        'traite' => ('Envoyée', kV, kN, kN),
        'annule' => ('Annulée', const Color(0xFFEEEEEE), const Color(0xFF999999), const Color(0xFF666666)),
        _ => ('Échec', const Color(0xFFFDE7E5), const Color(0xFFB3261E), const Color(0xFFB3261E)),
      };
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: fond, border: Border.all(color: bord, width: 1.5), borderRadius: BorderRadius.circular(99)),
        child: Text(lab, style: texte(11.5, c: coul, w: FontWeight.w700)),
      );
    }

    return _carte(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Derniers envois', style: titre(16)),
      const SizedBox(height: 4),
      if (envois.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(charge ? 'Chargement…' : 'Aucun envoi pour le moment.', style: texte(13.5, c: kG))),
      for (var i = 0; i < envois.length; i++)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: i > 0 ? const Border(top: BorderSide(color: kT)) : null),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${envois[i]['titre'] ?? ''}', style: texte(14, w: FontWeight.w700)),
              Text('${envois[i]['corps'] ?? ''}', style: texte(13, c: const Color(0xFF333333)), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(
                  [
                    date(envois[i]),
                    if (envois[i]['envoyes'] is num) '${envois[i]['envoyes']} reçue${(envois[i]['envoyes'] as num) > 1 ? 's' : ''}',
                    if (envois[i]['echecs'] is num && (envois[i]['echecs'] as num) > 0) '${envois[i]['echecs']} échec${(envois[i]['echecs'] as num) > 1 ? 's' : ''}',
                  ].where((x) => x.isNotEmpty).join(' · '),
                  style: texte(12, c: kG)),
              if (envois[i]['etat'] == 'planifie') ...[
                const SizedBox(height: 6),
                SizedBox(width: 96, child: _bouton('Annuler', () => _annuler(envois[i]), haut: 30)),
              ],
            ])),
            const SizedBox(width: 8),
            pill('${envois[i]['etat']}'),
          ]),
        ),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.large) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_formulaire(), const SizedBox(height: 14), _envoyerW()])),
          const SizedBox(width: 18),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_apercu(), const SizedBox(height: 14), _derniers()])),
        ]),
      );
    }
    return ListView(padding: const EdgeInsets.all(14), children: [
      _formulaire(),
      const SizedBox(height: 14),
      _envoyerW(),
      const SizedBox(height: 16),
      _apercu(),
      const SizedBox(height: 14),
      _derniers(),
      const SizedBox(height: 20),
    ]);
  }
}
