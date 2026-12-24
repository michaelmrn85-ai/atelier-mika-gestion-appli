import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'theme.dart';

/// Assistant d'écriture ✦ (même fonctionnement que la Gestion web, maquette validée le 10/12/2026).
/// Un petit bouton ✦ rond noir apparaît dans le coin du champ ; il ouvre un volet du bas (fond noir, pastilles d'actions).
/// L'assistant lit le texte du champ (controller) et ne le remplace qu'après « Remplacer ».
/// Route serveur : POST /caisse/api/assistant/texte {action, consigne, adresse, ecran, champ, texte, contexte}.

const _interdits = {
  'rech', 'recherche', 'rechercher', 'search', 'filtre', 'filtrer', 'cherche', 'chercher', 'email', 'mail', 'courriel', 'telephone', 'téléphone', 'tel',
  'siret', 'siren', 'tva', 'iban', 'bic', 'prix', 'montant', 'ttc', 'ht', 'qte', 'qté', 'quantité', 'quantite', 'code', 'ref', 'référence', 'reference',
  'nom', 'prénom', 'prenom', 'suivi', 'retrait', 'date', 'heure', 'mot', 'passe', 'identifiant', 'numéro', 'numero', 'n°', 'cp', 'postal', 'url', 'lien', 'remise', 'taux', 'pourcentage',
};

/// Vrai si l'étiquette d'un champ désigne un texte libre (pas une recherche, un montant, un code…).
bool champTexteLibre(String etiquette, {TextInputType? type, bool secret = false}) {
  if (secret) return false;
  if (type != null && type != TextInputType.text && type != TextInputType.multiline && type != TextInputType.streetAddress) return false;
  final mots = etiquette
      .replaceAllMapped(RegExp(r'([a-zà-ÿ])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .toLowerCase()
      .split(RegExp(r'[^a-zà-ÿ0-9°]+'))
      .where((m) => m.isNotEmpty);
  return !mots.any(_interdits.contains);
}

/// Entoure un champ de saisie d'un bouton ✦ (coin haut droit).
class ChampIA extends StatelessWidget {
  final TextEditingController controller;
  final String champ;
  final String ecran;
  final String contexte;
  final Widget child;
  const ChampIA({super.key, required this.controller, required this.champ, required this.child, this.ecran = '', this.contexte = ''});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        child,
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            onTap: () => ouvrirAssistant(context, controller: controller, champ: champ, ecran: ecran, contexte: contexte),
            child: Container(
              key: const ValueKey('assistant-ia'),
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: kN, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))]),
              child: Text('✦', style: titre(14, c: kV)),
            ),
          ),
        ),
      ]);
}

Future<void> ouvrirAssistant(BuildContext context, {required TextEditingController controller, required String champ, String ecran = '', String contexte = ''}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _Volet(controller: controller, champ: champ, ecran: ecran, contexte: contexte),
  );
}

class _Volet extends StatefulWidget {
  final TextEditingController controller;
  final String champ, ecran, contexte;
  const _Volet({required this.controller, required this.champ, required this.ecran, required this.contexte});
  @override
  State<_Volet> createState() => _VoletState();
}

class _VoletState extends State<_Volet> {
  final consigne = TextEditingController();
  String adresse = 'vous', sortie = '', erreur = '', derniere = 'ameliorer';
  bool occupe = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final a = p.getString('ngAdresse');
      if (a != null && mounted) setState(() => adresse = a);
    });
  }

  @override
  void dispose() {
    consigne.dispose();
    super.dispose();
  }

  Future<void> _lancer(String action, {String plus = ''}) async {
    if (occupe) return;
    final texteActuel = widget.controller.text;
    if (action != 'rediger' && texteActuel.trim().isEmpty) return setState(() => erreur = 'Écrivez d’abord quelques mots dans le champ : l’assistant les reprend.');
    if (action == 'rediger' && consigne.text.trim().isEmpty && texteActuel.trim().isEmpty) return setState(() => erreur = 'Dites ce que vous voulez écrire dans la case ci-dessus.');
    setState(() {
      occupe = true;
      erreur = '';
      derniere = action;
    });
    final r = await Api.post('/caisse/api/assistant/texte', {
      'action': action,
      'consigne': [consigne.text.trim(), plus].where((x) => x.isNotEmpty).join(' '),
      'adresse': adresse,
      'ecran': widget.ecran,
      'champ': widget.champ,
      'texte': texteActuel,
      'contexte': widget.contexte,
    });
    if (!mounted) return;
    setState(() {
      occupe = false;
      if (r.ok && r.json is Map && '${r.json['texte'] ?? ''}'.trim().isNotEmpty) {
        sortie = '${r.json['texte']}'.trim();
      } else {
        erreur = r.ok ? 'Pas de proposition, réessayez.' : r.erreur;
      }
    });
  }

  Future<void> _adresse(String a) async {
    setState(() => adresse = a);
    (await SharedPreferences.getInstance()).setString('ngAdresse', a);
    _lancer('ameliorer', plus: a == 'tu' ? 'Passe tout le texte au tutoiement.' : 'Passe tout le texte au vouvoiement.');
  }

  void _remplacer() {
    final t = sortie;
    widget.controller.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    Navigator.pop(context);
  }

  Widget _pastille(String t, VoidCallback f, {bool actif = false}) => GestureDetector(
        onTap: occupe ? null : f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(color: actif ? kV : const Color(0xFF1B1F1B), borderRadius: BorderRadius.circular(99)),
          child: Text(t, style: texte(12.5, c: actif ? kN : Colors.white, w: FontWeight.w700)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final clavier = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: clavier),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .85),
        padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(context).padding.bottom),
        decoration: const BoxDecoration(color: kN, borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('✦ Assistant d’écriture', style: titre(17, c: Colors.white))),
              GestureDetector(onTap: () => Navigator.pop(context), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close, color: Color(0xFFC9D2C4), size: 22))),
            ]),
            const SizedBox(height: 4),
            Text('${widget.champ} · rien ne change tant que vous n’avez pas touché « Remplacer ».', style: texte(12.5, c: const Color(0xFFC9D2C4))),
            const SizedBox(height: 12),
            Wrap(spacing: 6, runSpacing: 6, children: [
              _pastille('Corriger', () => _lancer('corriger')),
              _pastille('Améliorer', () => _lancer('ameliorer')),
              _pastille('Raccourcir', () => _lancer('court')),
              _pastille('Plus pro', () => _lancer('pro')),
              _pastille('Plus chaleureux', () => _lancer('chaleureux')),
              _pastille('Vouvoyer', () => _adresse('vous'), actif: adresse == 'vous'),
              _pastille('Tutoyer', () => _adresse('tu'), actif: adresse == 'tu'),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: consigne,
              minLines: 2,
              maxLines: 4,
              style: texte(13, c: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF1B1F1B),
                hintText: 'Ou demandez ce que vous voulez : « ajoute le délai de 3 jours »…',
                hintStyle: texte(13, c: const Color(0xFF8A9284)),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: occupe ? null : () => _lancer('rediger'),
              child: Opacity(
                opacity: occupe ? .6 : 1,
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(12)),
                  child: Text(occupe ? 'L’assistant écrit…' : 'Demander à l’assistant', style: texte(13.5, c: kN, w: FontWeight.w800)),
                ),
              ),
            ),
            if (erreur.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(erreur, style: texte(12.5, c: const Color(0xFFFF9D93)))),
            if (sortie.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Proposition', style: titre(13)),
                  const SizedBox(height: 6),
                  ConstrainedBox(constraints: const BoxConstraints(maxHeight: 220), child: SingleChildScrollView(child: SelectableText(sortie, style: texte(13).copyWith(height: 1.5)))),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: _remplacer,
                        child: Container(height: 40, alignment: Alignment.center, decoration: BoxDecoration(color: kN, borderRadius: BorderRadius.circular(10)), child: Text('Remplacer', style: texte(13, c: Colors.white, w: FontWeight.w800))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onTap: occupe ? null : () => _lancer(derniere),
                        child: Container(height: 40, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kMenuBord, width: 1.5)), child: Text('Refaire', style: texte(13, w: FontWeight.w800))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => Clipboard.setData(ClipboardData(text: sortie)),
                      child: Container(height: 40, width: 44, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: kMenuBord, width: 1.5)), child: const Icon(Icons.copy, size: 17)),
                    ),
                  ]),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
