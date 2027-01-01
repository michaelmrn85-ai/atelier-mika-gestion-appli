import 'package:flutter/material.dart' hide showDialog, showModalBottomSheet;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'theme.dart';

/// Assistant d'écriture ✦ (même fonctionnement que la Gestion web, maquette validée le 10/12/2026).
/// Depuis le 27/12/2026 (2.2-Z4) : petit ✦ vert dans le coin du champ, barre fine sous le champ (voir ChampIA).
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

/// 2.2-Z4 (maquette validée le 27/12/2026) : assistant réduit au minimum, partout.
/// Au repos un petit ✦ vert dans le coin du champ ; au clic une barre fine de pastilles juste sous le champ ;
/// la proposition s'affiche dessous avec Remplacer / Annuler. Plus de grand volet noir.
class ChampIA extends StatefulWidget {
  final TextEditingController controller;
  final String champ;
  final String ecran;
  final String contexte;
  final Widget child;
  const ChampIA({super.key, required this.controller, required this.champ, required this.child, this.ecran = '', this.contexte = ''});
  @override
  State<ChampIA> createState() => _ChampIAState();
}

class _ChampIAState extends State<ChampIA> {
  bool ouvert = false;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(clipBehavior: Clip.none, children: [
          widget.child,
          Positioned(top: 7, right: 7, child: PetitIA(() => setState(() => ouvert = !ouvert), actif: ouvert)),
        ]),
        if (ouvert)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: BarreIA(controller: widget.controller, champ: widget.champ, ecran: widget.ecran, contexte: widget.contexte, fermer: () => setState(() => ouvert = false)),
          ),
      ]);
}

/// Le petit ✦ vert (24 px) du coin du champ
class PetitIA extends StatelessWidget {
  final VoidCallback onTap;
  final bool actif;
  const PetitIA(this.onTap, {super.key, this.actif = false});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Assistant d’écriture',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            key: const ValueKey('assistant-ia'),
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(7), border: Border.all(color: kN, width: 1.5), boxShadow: actif ? const [BoxShadow(color: kN, offset: Offset(2, 2))] : null),
            child: Text('✦', style: titre(11.5)),
          ),
        ),
      );
}

/// Ouvert depuis un bouton (Mail : « Assistant ») : la même barre fine, dans un petit volet blanc
Future<void> ouvrirAssistant(BuildContext context, {required TextEditingController controller, required String champ, String ecran = '', String contexte = ''}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.of(c).padding.bottom),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(18)), border: Border(top: BorderSide(color: kN, width: 2))),
        child: SingleChildScrollView(child: BarreIA(controller: controller, champ: champ, ecran: ecran, contexte: contexte, fermer: () => Navigator.pop(c), auRemplacer: () => Navigator.pop(c))),
      ),
    ),
  );
}

class BarreIA extends StatefulWidget {
  final TextEditingController controller;
  final String champ, ecran, contexte;
  final VoidCallback fermer;
  final VoidCallback? auRemplacer;
  const BarreIA({super.key, required this.controller, required this.champ, required this.ecran, required this.contexte, required this.fermer, this.auRemplacer});
  @override
  State<BarreIA> createState() => _BarreIAState();
}

class _BarreIAState extends State<BarreIA> {
  final consigne = TextEditingController();
  String adresse = 'vous', sortie = '', erreur = '', derniere = 'ameliorer';
  bool occupe = false, maConsigne = false;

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
    if (action == 'rediger' && consigne.text.trim().isEmpty && texteActuel.trim().isEmpty) return setState(() => erreur = 'Dites ce que vous voulez écrire.');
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
    setState(() => sortie = '');
    (widget.auRemplacer ?? widget.fermer)();
  }

  Widget _p(String t, VoidCallback f, {bool on = false}) => GestureDetector(
        onTap: occupe ? null : f,
        child: Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: on ? const Color(0xFFF1FFE5) : Colors.white, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? kN : const Color(0xFFE3E8DF), width: 1.5)),
          child: Text(t, style: texte(12.5, w: FontWeight.w600)),
        ),
      );

  Widget _b(String t, VoidCallback? f, {bool vert = false}) => GestureDetector(
        onTap: f,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: vert ? kV : Colors.white, borderRadius: BorderRadius.circular(9), border: Border.all(color: kN, width: 1.5)),
          child: Text(t, style: titre(12.5)),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kN, width: 1.5), boxShadow: const [BoxShadow(color: kV, offset: Offset(3, 3))]),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 5, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Tooltip(message: 'Rien ne change tant que vous n’avez pas touché « Remplacer »', child: Container(width: 22, height: 22, alignment: Alignment.center, decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(7), border: Border.all(color: kN, width: 1.5)), child: Text('✦', style: titre(11)))),
            _p('Corriger', () => _lancer('corriger')),
            _p('Améliorer', () => _lancer('ameliorer')),
            _p('Raccourcir', () => _lancer('court')),
            _p('Plus pro', () => _lancer('pro')),
            _p('Plus chaleureux', () => _lancer('chaleureux')),
            _p(adresse == 'tu' ? 'Vouvoyer' : 'Tutoyer', () => _adresse(adresse == 'tu' ? 'vous' : 'tu')),
            _p('✎', () => setState(() => maConsigne = !maConsigne), on: maConsigne),
            _p('✕', widget.fermer),
            if (occupe) Text('L’assistant écrit…', style: texte(12, c: kG, w: FontWeight.w600)),
          ]),
          if (maConsigne) ...[
            const SizedBox(height: 7),
            TextField(controller: consigne, autofocus: true, minLines: 1, maxLines: 3, style: texte(13), decoration: const InputDecoration(hintText: 'Ma consigne : « ajoute le délai de 3 jours »…')),
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerLeft, child: _b('Demander', occupe ? null : () => _lancer('rediger'), vert: true)),
          ],
          if (erreur.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(erreur, style: texte(12.5, c: const Color(0xFFC2341F), w: FontWeight.w600))),
          if (sortie.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 7),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kN, width: 1.5), right: BorderSide(color: kN, width: 1.5), bottom: BorderSide(color: kN, width: 1.5))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('✦ Proposition', style: titre(12)),
                const SizedBox(height: 4),
                ConstrainedBox(constraints: const BoxConstraints(maxHeight: 200), child: SingleChildScrollView(child: SelectableText(sortie, style: texte(13.5).copyWith(height: 1.5)))),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  _b('Remplacer', _remplacer, vert: true),
                  _b('Annuler', () => setState(() => sortie = '')),
                  _b('Refaire', occupe ? null : () => _lancer(derniere)),
                  _b('Copier', () => Clipboard.setData(ClipboardData(text: sortie))),
                ]),
              ]),
            ),
        ]),
      );
}
