import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';

/// Chorus Pro dans l'appli Gestion (maquette N), comme la Gestion web :
/// fiche d'une administration (interrupteur, code service, numéro d'engagement), et suivi d'une facture Chorus Pro à encaisser.

String _s(dynamic v) => v == null ? '' : '$v';
bool chorusActif(Map? c) => c != null && c['type'] == 'administration' && c['chorus'] is Map && (c['chorus'] as Map)['actif'] == true;

/// Bloc « Paiement par Chorus Pro » de la fiche d'une administration
class ChorusFiche extends StatefulWidget {
  final Map client;
  final ValueChanged<Map>? onEnregistre;
  const ChorusFiche(this.client, {super.key, this.onEnregistre});
  @override
  State<ChorusFiche> createState() => _ChorusFicheState();
}

class _ChorusFicheState extends State<ChorusFiche> {
  late bool actif;
  late final TextEditingController service, engagement;
  bool envoi = false, modifie = false;

  @override
  void initState() {
    super.initState();
    final ch = widget.client['chorus'] is Map ? widget.client['chorus'] as Map : const {};
    actif = ch['actif'] == true;
    service = TextEditingController(text: _s(ch['service']));
    engagement = TextEditingController(text: _s(ch['engagement']));
  }

  Future<void> _enregistrer() async {
    setState(() => envoi = true);
    final num = _s(widget.client['numero'] ?? widget.client['num']);
    final ch = {'actif': actif, 'service': service.text.trim(), 'engagement': engagement.text.trim()};
    final r = await Api.put('/api/clients-v2/admin/${Uri.encodeComponent(num)}', {'chorus': ch});
    if (!mounted) return;
    setState(() {
      envoi = false;
      if (r.ok) modifie = false;
    });
    message(context, r.ok ? 'Chorus Pro enregistré.' : r.erreur);
    if (r.ok) widget.onEnregistre?.call({...widget.client, 'chorus': ch});
  }

  Widget _champ(String lib, TextEditingController c, String aide) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lib, style: texte(12, c: kG, w: FontWeight.w700)),
          const SizedBox(height: 4),
          TextField(
              controller: c,
              onChanged: (_) => setState(() => modifie = true),
              style: texte(14),
              decoration: InputDecoration(
                  isDense: true,
                  hintText: aide,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCFD6C8), width: 1.5)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: kN, width: 1.5)))),
        ]),
      );

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBord, width: 1.5)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Transform(transform: Matrix4.skewX(-0.28), child: Container(width: 5, height: 16, color: kV)),
            const SizedBox(width: 8),
            Expanded(child: Text('Paiement par Chorus Pro', style: titre(15))),
            GestureDetector(
              onTap: () => setState(() {
                actif = !actif;
                modifie = true;
              }),
              child: Container(
                width: 42,
                height: 24,
                padding: const EdgeInsets.all(4),
                alignment: actif ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(color: actif ? kN : const Color(0xFFCFD6C8), borderRadius: BorderRadius.circular(99)),
                child: Container(width: 16, height: 16, decoration: BoxDecoration(color: actif ? kV : Colors.white, shape: BoxShape.circle)),
              ),
            ),
          ]),
          const SizedBox(height: 4),
          Text('Les factures de ce client passent par la plateforme Chorus Pro. Le paiement arrive par virement.', style: texte(12.5, c: kG)),
          if (actif) ...[
            _champ('Code service', service, ''),
            _champ('Numéro d’engagement (facultatif)', engagement, 'Ex. EJ-2027-0412'),
            const SizedBox(height: 8),
            Text('Le SIRET de l’administration est déjà dans la fiche. Le code service et le numéro d’engagement sont repris sur chaque facture.', style: texte(12, c: kG)),
          ],
          if (modifie) ...[
            const SizedBox(height: 12),
            SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    onPressed: envoi ? null : _enregistrer,
                    child: Text(envoi ? 'Un instant…' : 'Enregistrer', style: titre(14)))),
          ],
        ]),
      );
}

const _libEtat = {
  'DEPOSEE': 'déposée',
  'EN_COURS_ACHEMINEMENT': 'en cours d’acheminement',
  'MISE_A_DISPOSITION': 'mise à disposition',
  'A_RECYCLER': 'à recycler',
  'COMPLETEE': 'complétée',
  'SUSPENDUE': 'suspendue',
  'MANDATEE': 'mandatée',
  'MISE_EN_PAIEMENT': 'mise en paiement',
  'COMPTABILISEE': 'comptabilisée',
  'REJETEE': 'rejetée',
  'REFUSEE': 'refusée',
};

String _jr(dynamic v) {
  final d = DateTime.tryParse(_s(v))?.toLocal();
  return d == null ? '' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// État Chorus Pro d'une facture : texte et genre de pastille (pill27)
(String, String) etatChorus(Map d) {
  final c = d['chorus'] is Map ? d['chorus'] as Map : const {};
  final fl = _s(c['flux']).isNotEmpty, dep = c['depotLe'] != null, rej = c['rejetee'] == true, et = _s(c['etat']);
  if (rej) return ('Chorus Pro · rejetée', 'r');
  if (RegExp('PAIEMENT|MANDAT|COMPTA').hasMatch(et)) return ('Chorus Pro · ${_libEtat[et] ?? et.toLowerCase()}', 'v');
  if (fl) return ('Chorus Pro · ${et.isNotEmpty && et != 'deposee' ? (_libEtat[et] ?? et.toLowerCase().replaceAll('_', ' ')) : 'déposée le ${_jr(c['depotLe'])}'}', 'n');
  if (dep) return ('Chorus Pro · déposée le ${_jr(c['depotLe'])}', 'n');
  return ('Chorus Pro · à déposer', 'o');
}

/// Volet d'une facture Chorus Pro à encaisser : déposer, suivre l'état, encaisser le virement reçu
Future<bool> voletChorus(BuildContext context, Map d, String reste) async {
  final c = d['chorus'] is Map ? d['chorus'] as Map : const {};
  final fl = _s(c['flux']).isNotEmpty, dep = c['depotLe'] != null, rej = c['rejetee'] == true;
  final id = Uri.encodeComponent(_s(d['id'])), client = d['client'] is Map ? _s((d['client'] as Map)['nom']) : '';
  final e = etatChorus(d);
  final choix = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (x) {
        Widget b(String t, String k, {bool vert = false}) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SizedBox(
                width: double.infinity,
                height: 46,
                child: vert
                    ? FilledButton(style: FilledButton.styleFrom(backgroundColor: kV, foregroundColor: kN, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => Navigator.pop(x, k), child: Text(t, style: titre(14)))
                    : OutlinedButton(style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => Navigator.pop(x, k), child: Text(t, style: titre(14)))));
        return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${_s(d['ref'])} · $client', style: titre(16)),
              const SizedBox(height: 6),
              Row(children: [pill27(e.$1, e.$2), const Spacer(), Text('Reste $reste', style: titre(14))]),
              if (rej && _s(c['motif']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_s(c['motif']).replaceFirst(RegExp(r'^État Chorus Pro : '), 'Motif : '), style: texte(12.5, c: const Color(0xFFA01010), w: FontWeight.w600))),
              const SizedBox(height: 6),
              if ((!fl && !dep) || rej) b(rej ? 'Déposer de nouveau' : 'Déposer sur Chorus Pro', 'deposer', vert: true),
              if (fl && !rej) b('Actualiser l’état', 'etat'),
              if (!fl && !dep) b('Déposée à la main', 'main'),
              b('Virement reçu via Chorus Pro', 'virement', vert: fl || dep),
              b('Voir la facture (PDF)', 'pdf'),
            ]));
      });
  if (choix == null || !context.mounted) return false;
  if (choix == 'pdf') {
    Api.ouvrirPdf('/api/documents-v2/$id/pdf', _s(d['ref']));
    return false;
  }
  if (choix == 'virement') {
    final ok = await showDialog<bool>(
        context: context,
        builder: (x) => AlertDialog(
              title: Text('Virement reçu via Chorus Pro', style: titre(17)),
              content: Text('${_s(d['ref'])} ($client) : $reste.\nLa facture est encaissée en virement.', style: texte(14)),
              actions: [TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Annuler')), TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Encaisser'))],
            ));
    if (ok != true || !context.mounted) return false;
  }
  final chemin = {'deposer': 'chorus-deposer', 'etat': 'chorus-etat', 'main': 'chorus-depose', 'virement': 'encaisser'}[choix]!;
  final r = choix == 'deposer' || choix == 'etat'
      ? await Api.postLong('/api/documents-v2/$id/$chemin', {})
      : await Api.post('/api/documents-v2/$id/$chemin', choix == 'virement' ? {'moyen': 'virement', 'via': 'chorus'} : {});
  if (!context.mounted) return r.ok;
  message(
      context,
      !r.ok
          ? r.erreur
          : choix == 'deposer'
              ? 'Facture déposée sur Chorus Pro.'
              : choix == 'etat'
                  ? 'État Chorus Pro mis à jour.'
                  : choix == 'main'
                      ? 'Notée comme déposée à la main.'
                      : 'Virement encaissé.');
  return r.ok;
}
