import 'package:flutter/material.dart';
import 'api.dart';
import 'data.dart';
import 'theme.dart';

/// Maquette AM (22/12/2026) : « À faire par l'atelier » : les consignes du client (pages blanches,
/// texte à décaler, à remonter sous l'ourlet), à cocher. Même liste que la Gestion web (/api/production-v2/commandes).
const kOr = Color(0xFFF59E0B);
const kOrFond = Color(0xFFFFFBEB);
const kOrBord = Color(0xFFF5C66B);
const kOrTexte = Color(0xFF92400E);

List<Map> aFaireDe(String id) {
  final a = (Donnees.prod[id] ?? const {})['aFaire'];
  return a is List ? [for (final x in a) if (x is Map) x] : [];
}

int resteAFaire(String id) => aFaireDe(id).where((a) => '${a['faitLe'] ?? ''}'.isEmpty).length;

/// Pastille de la carte : « ! 2 à faire » ou « ✓ fait »
Widget? pastilleAFaire(String id) {
  final t = aFaireDe(id).length;
  if (t == 0) return null;
  final n = resteAFaire(id);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: n > 0 ? const Color(0xFFFEF3C7) : kV, borderRadius: BorderRadius.circular(99), border: n > 0 ? Border.all(color: kOrBord) : null),
    child: Text(n > 0 ? '! $n à faire' : '✓ fait', style: titre(11, c: n > 0 ? kOrTexte : kN)),
  );
}

({String b, String s}) _texte(String t) {
  var m = RegExp(r'^(.*?) \((fichier de .*)\)$').firstMatch(t);
  if (m != null) return (b: m[1]!, s: '${m[2]} · demandé par le client');
  m = RegExp(r'^(.*?) : (l’atelier le .*)$').firstMatch(t);
  if (m != null) {
    final a = m[2]!, c = m[1]!;
    return (b: '${a[0].toUpperCase()}${a.substring(1)} · ${c[0].toLowerCase()}${c.substring(1)}', s: 'demandé par le client (« pour moi »)');
  }
  return (b: t, s: 'demandé par le client');
}

String _quand(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return 'fait';
  String z(int v) => v.toString().padLeft(2, '0');
  return 'fait le ${z(d.day)}/${z(d.month)} à ${z(d.hour)}:${z(d.minute)}';
}

class BlocAFaire extends StatefulWidget {
  final String id;
  final VoidCallback? onChange;
  const BlocAFaire(this.id, {super.key, this.onChange});
  @override
  State<BlocAFaire> createState() => _BlocAFaireState();
}

class _BlocAFaireState extends State<BlocAFaire> {
  final Set<String> _envoi = {};

  Future<void> _cocher(Map a, bool fait) async {
    final cle = '${a['cle']}';
    setState(() => _envoi.add(cle));
    final r = await Api.post('/api/production-v2/commandes/${Uri.encodeComponent(widget.id)}/a-faire', {'cle': cle, 'fait': fait, 'depuis': 'appli'});
    if (!mounted) return;
    setState(() {
      _envoi.remove(cle);
      if (r.ok && r.json is Map && r.json['consigne'] is Map) {
        final n = r.json['consigne'] as Map;
        a['faitLe'] = n['faitLe'];
        a['depuis'] = n['depuis'];
      }
    });
    if (!r.ok) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(r.erreur)));
    widget.onChange?.call();
  }

  @override
  Widget build(BuildContext context) {
    final A = aFaireDe(widget.id);
    if (A.isEmpty) return const SizedBox.shrink();
    final faits = A.length - resteAFaire(widget.id);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(color: kOrFond, borderRadius: BorderRadius.circular(14), border: Border.all(color: kOr, width: 2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 20, height: 20, alignment: Alignment.center, decoration: const BoxDecoration(color: kOr, shape: BoxShape.circle), child: Text('!', style: titre(13, c: Colors.white))),
          const SizedBox(width: 8),
          Expanded(child: Text('À faire par l’atelier · $faits sur ${A.length}', style: titre(14.5, c: kOrTexte))),
        ]),
        const SizedBox(height: 4),
        for (var k = 0; k < A.length; k++) _ligne(A[k], k > 0),
      ]),
    );
  }

  Widget _ligne(Map a, bool trait) {
    final fait = '${a['faitLe'] ?? ''}'.isNotEmpty, t = _texte('${a['texte'] ?? ''}'), occupe = _envoi.contains('${a['cle']}');
    return InkWell(
      onTap: occupe ? null : () => _cocher(a, !fait),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: trait ? const Border(top: BorderSide(color: kOrBord)) : null),
        child: Opacity(
          opacity: fait ? .6 : 1,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(top: 1),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: fait ? kV : Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: kN, width: 2)),
              child: occupe ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: kN)) : fait ? const Icon(Icons.check, size: 15, color: kN) : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.b, style: texte(13.5, w: FontWeight.w700).copyWith(decoration: fait ? TextDecoration.lineThrough : null)),
                Text(fait ? _quand('${a['faitLe']}') + (a['depuis'] == 'appli' ? ' (appli Gestion)' : '') : t.s, style: texte(11.5, c: kG)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
