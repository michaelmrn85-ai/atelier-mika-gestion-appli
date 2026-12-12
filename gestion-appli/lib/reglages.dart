import 'push.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'notif.dart';

/// Comptes clients : fiches de la Gestion (recherche, CA, reste à encaisser)
class ComptesClients extends StatefulWidget {
  const ComptesClients({super.key});
  @override
  State<ComptesClients> createState() => _ComptesState();
}

class _ComptesState extends State<ComptesClients> {
  List<Map> l = [];
  bool charge = false;
  String? err;
  String q = '';

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final r = await Api.get('/caisse/api/clients');
    if (!mounted) return;
    setState(() {
      charge = true;
      if (r.ok && r.json is Map && r.json['clients'] is List) {
        l = [for (final x in r.json['clients'] as List) if (x is Map) x];
        err = null;
      } else {
        err = r.erreur;
      }
    });
  }

  num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
  static const types = {'particulier': 'Particulier', 'pro': 'Pro', 'association': 'Association', 'administration': 'Administration'};

  void _fiche(Map c) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${c['nom']}', style: titre(20)),
            Text('${types[c['type']] ?? ''}${c['numero'] != null ? ' · N° ${c['numero']}' : ''}', style: texte(13.5, c: kG)),
            const SizedBox(height: 12),
            for (final e in [
              ['Téléphone', '${c['tel'] ?? ''}'],
              ['E-mail', '${c['email'] ?? ''}'],
              ['Adresse', '${c['adresse'] ?? ''}'],
              ['Chiffre d’affaires', euros(_n(c['ca']))],
              ['Factures', '${c['nbFactures'] ?? 0}'],
              ['Reste à encaisser', euros(_n(c['reste']))],
              ['Offres commerciales', c['marketing'] == true ? 'Accepte' : c['marketing'] == false ? 'Refuse' : 'Non renseigné'],
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 130, child: Text(e[0], style: texte(13.5, c: kG))), Expanded(child: SelectableText(e[1].isEmpty ? '—' : e[1], style: texte(14, w: FontWeight.w700)))]),
              ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final k = q.trim().toLowerCase();
    final v = l.where((c) => k.isEmpty || '${c['nom']} ${c['email']} ${c['tel']} ${c['numero']}'.toLowerCase().contains(k)).take(100).toList();
    return Scaffold(
      appBar: const BarreHaut('Clients'),
      body: RefreshIndicator(
        color: kN,
        onRefresh: _charger,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(26)),
            child: Row(children: [
              const Icon(Icons.search, color: Color(0xFF7A8576), size: 20),
              const SizedBox(width: 10),
              Expanded(child: TextField(onChanged: (t) => setState(() => q = t), decoration: const InputDecoration(border: InputBorder.none, hintText: 'Chercher un nom, un e-mail, un N°'))),
            ]),
          ),
          const SizedBox(height: 12),
          if (!charge) const Center(child: CircularProgressIndicator(color: kN)),
          if (err != null) Text(err!, style: texte(14, c: const Color(0xFFDC2626), w: FontWeight.w700)),
          if (charge) Text('${l.length} fiche${l.length > 1 ? 's' : ''}', style: texte(13, c: kG)),
          const SizedBox(height: 8),
          for (final c in v)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: () => _fiche(c),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${c['nom']}', style: titre(14.5), overflow: TextOverflow.ellipsis),
                      Text('${types[c['type']] ?? ''}${'${c['email'] ?? ''}'.isEmpty ? '' : ' · ${c['email']}'}', style: texte(12.5, c: kG), overflow: TextOverflow.ellipsis),
                    ])),
                    Text(euros(_n(c['ca'])), style: texte(13.5, w: FontWeight.w800)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Catalogue et prix : produits de la Gestion (TTC), en lecture ; les prix se modifient dans la Gestion web
class Catalogue extends StatefulWidget {
  const Catalogue({super.key});
  @override
  State<Catalogue> createState() => _CatalogueState();
}

class _CatalogueState extends State<Catalogue> {
  List<Map> l = [];
  bool charge = false;
  String? err;
  String q = '';

  @override
  void initState() {
    super.initState();
    Api.get('/caisse/api/facturation').then((r) {
      if (!mounted) return;
      setState(() {
        charge = true;
        if (r.ok && r.json is Map && r.json['produits'] is List) {
          l = [for (final x in r.json['produits'] as List) if (x is Map) x];
        } else {
          err = r.erreur;
        }
      });
    });
  }

  num _n(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

  @override
  Widget build(BuildContext context) {
    final k = q.trim().toLowerCase();
    final v = l.where((p) => k.isEmpty || '${p['nom']} ${p['cat']}'.toLowerCase().contains(k)).take(150).toList();
    return Scaffold(
      appBar: const BarreHaut('Catalogue et prix', retour: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Prix TTC de la Gestion. Pour les modifier, passez par la Gestion web.', style: texte(13.5, c: kG)),
        const SizedBox(height: 10),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(border: Border.all(color: kN, width: 2), borderRadius: BorderRadius.circular(26)),
          child: Row(children: [
            const Icon(Icons.search, color: Color(0xFF7A8576), size: 20),
            const SizedBox(width: 10),
            Expanded(child: TextField(onChanged: (t) => setState(() => q = t), decoration: const InputDecoration(border: InputBorder.none, hintText: 'Chercher un produit'))),
          ]),
        ),
        const SizedBox(height: 12),
        if (!charge) const Center(child: CircularProgressIndicator(color: kN)),
        if (err != null) Text(err!, style: texte(14, c: const Color(0xFFDC2626), w: FontWeight.w700)),
        for (final p in v)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(border: Border.all(color: kT, width: 1.5), borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${p['nom']}', style: texte(14, w: FontWeight.w700)),
                  if ('${p['cat'] ?? ''}'.isNotEmpty) Text('${p['cat']}', style: texte(12.5, c: kG)),
                ])),
                Text(euros(_n(p['prix'])), style: texte(14, w: FontWeight.w800)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Notifications du téléphone : nouvelles commandes et nouveaux messages du chat
class Notifications extends StatefulWidget {
  const Notifications({super.key});
  @override
  State<Notifications> createState() => _NotifState();
}

class _NotifState extends State<Notifications> {
  bool? on;
  // Trafic et serveur (comme sur la Gestion web) : réglé par téléphone, appliqué par le serveur
  static const _def = {'site': false, 'appli': false, 'commande': true, 'client': true, 'alerte': true};
  static const _libs = [
    ['site', 'Un visiteur arrive sur le site', 'Notification douce'],
    ['appli', 'Un visiteur ouvre l’appli', 'Notification douce'],
    ['commande', 'Un visiteur commence une commande', 'Site ou appli, avec son panier'],
    ['client', 'Un client connecté arrive', 'Avec son nom'],
    ['alerte', 'Alerte serveur', 'Serveur lent, disque presque plein'],
  ];
  Map<String, bool> trafic = Map.of(_def);

  @override
  void initState() {
    super.initState();
    Notif.actives().then((v) {
      if (mounted) setState(() => on = v);
    });
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        for (final k in _def.keys) {
          trafic[k] = p.getBool('trafic_$k') ?? _def[k]!;
        }
      });
    });
  }

  Future<void> _regler(String k, bool v) async {
    setState(() => trafic[k] = v);
    (await SharedPreferences.getInstance()).setBool('trafic_$k', v);
    final ok = await Push.reglerTrafic(trafic);
    if (!ok && mounted) message(context, 'Réglage enregistré sur le téléphone ; le serveur sera prévenu à la prochaine connexion.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const BarreHaut('Notifications', retour: true),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text('Le téléphone vous prévient d’une nouvelle commande ou d’un nouveau message du chat, même appli fermée (vérification toutes les 15 minutes environ). La session de la Gestion se termine seulement quand vous vous déconnectez.', style: texte(13.5, c: kG)),
          const SizedBox(height: 14),
          if (on != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: kV,
              activeTrackColor: kN,
              title: Text('Recevoir les notifications', style: texte(15, w: FontWeight.w700)),
              value: on!,
              onChanged: (v) async {
                setState(() => on = v);
                final ok = await Notif.regler(v);
                if (!ok && mounted) message(context, 'Autorisez les notifications dans les réglages du téléphone.');
              },
            ),
          const SizedBox(height: 10),
          titre27('Trafic et serveur'),
          Text('Comme sur la Gestion web, avec le site et l’appli client.', style: texte(12.5, c: kG)),
          const SizedBox(height: 8),
          carte27(
            Column(children: [
              for (var i = 0; i < _libs.length; i++)
                Container(
                  decoration: BoxDecoration(border: i == _libs.length - 1 ? null : const Border(bottom: BorderSide(color: kT, width: 1.5))),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: kV,
                    activeTrackColor: kN,
                    title: Text(_libs[i][1], style: texte(14, w: FontWeight.w600)),
                    subtitle: Text(_libs[i][2], style: texte(11.5, c: kG)),
                    value: trafic[_libs[i][0]] ?? false,
                    onChanged: (v) => _regler(_libs[i][0], v),
                  ),
                ),
            ]),
            pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          ),
          Text('Les notifications arrivent même quand l’appli est fermée.', style: texte(12, c: kG, w: FontWeight.w600)),
        ]),
      );
}
