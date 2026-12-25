import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'theme.dart';

/// Une radio : un nom et une ou plusieurs adresses (si la première ne répond pas, la suivante est essayée)
class Station {
  final String nom;
  final List<String> urls;
  const Station(this.nom, this.urls);
  Map toJson() => {'nom': nom, 'urls': urls};
}

/// Radio de la Gestion — comme la Gestion web (radio.js) : mêmes radios, reconnexion toute seule si le flux coupe,
/// titre en cours toutes les 20 s (/caisse/api/radio/titre). En plus : elle continue en veille, avec lecture / pause dans la barre Android.
class RadioMika {
  static const defaut = [
    Station('NRJ Hits', ['https://streaming.nrjaudio.fm/ou7xugf3s5gi']),
    Station('France Info', ['https://icecast.radiofrance.fr/franceinfo-midfi.mp3']),
    Station('FIP', ['https://icecast.radiofrance.fr/fip-midfi.mp3']),
    Station('Alouette', ['https://alouette.ice.infomaniak.ch/alouette-high.mp3', 'https://alouette.ice.infomaniak.ch/alouette-128.mp3']),
  ];

  static final _p = AudioPlayer();
  static List<Station> stations = List.of(defaut);
  static int choix = 0; // -1 = « Autre adresse »
  static String autre = '';
  static double volume = 0.4;

  /// Ce que l'écran affiche
  static final enCours = ValueNotifier<bool>(false);
  static final titre = ValueNotifier<String>('Radio éteinte');
  static final tic = ValueNotifier<int>(0); // liste ou choix changés

  static bool _veut = false, _demarree = false;
  static int _cand = 0, _essais = 0;
  static Timer? _tTitre, _tRec;

  static String get nom => choix < 0 ? 'Ma radio' : stations[choix.clamp(0, stations.length - 1)].nom;
  static String get _adresse {
    if (choix < 0) return autre.trim();
    final l = stations[choix.clamp(0, stations.length - 1)].urls;
    return l[_cand % l.length];
  }

  static Future<void> demarrer() async {
    if (_demarree) return;
    _demarree = true;
    final sp = await SharedPreferences.getInstance();
    try {
      final l = jsonDecode(sp.getString('radioListe') ?? 'null');
      if (l is List) {
        final ok = l.whereType<Map>().where((r) => '${r['nom'] ?? ''}'.trim().isNotEmpty && r['urls'] is List && (r['urls'] as List).isNotEmpty).map((r) => Station('${r['nom']}'.trim(), (r['urls'] as List).map((u) => '$u').toList())).toList();
        if (ok.isNotEmpty) stations = ok;
      }
    } catch (_) {}
    choix = (sp.getInt('radioChoix') ?? 0).clamp(-1, stations.length - 1);
    autre = sp.getString('radioAutre') ?? '';
    volume = sp.getDouble('radioVol') ?? 0.4;
    await _p.setVolume(volume);
    _p.playerStateStream.listen((s) {
      final joue = s.playing && s.processingState != ProcessingState.idle;
      if (enCours.value != joue) enCours.value = joue;
      if (_veut && s.processingState == ProcessingState.completed) _reconnecter();
    });
    _p.playbackEventStream.listen((_) {}, onError: (Object e, StackTrace st) {
      if (_veut) _reconnecter();
    });
    // Le flux ne bouge plus alors que la radio devrait jouer : on relance (même surveillance que le web)
    Duration dern = Duration.zero;
    DateTime depuis = DateTime.now();
    Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_veut || _tRec != null) return;
      final t = _p.position;
      if (!_p.playing || t == dern) {
        if (DateTime.now().difference(depuis).inSeconds > 15) {
          depuis = DateTime.now();
          _reconnecter();
        }
      } else {
        dern = t;
        depuis = DateTime.now();
      }
    });
  }

  static Future<void> _sauver() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('radioChoix', choix);
    await sp.setString('radioAutre', autre);
    await sp.setDouble('radioVol', volume);
  }

  static Future<void> enregistrerListe(List<Station> l) async {
    final nomActuel = nom;
    stations = l.isEmpty ? List.of(defaut) : l;
    await (await SharedPreferences.getInstance()).setString('radioListe', jsonEncode(stations.map((s) => s.toJson()).toList()));
    if (choix >= 0) {
      final i = stations.indexWhere((s) => s.nom == nomActuel);
      choix = i < 0 ? 0 : i;
    }
    await _sauver();
    tic.value++;
  }

  static Future<void> basculer() => _veut ? arreter() : jouer();

  static Future<void> jouer() async {
    final u = _adresse;
    if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(u)) {
      titre.value = 'Saisissez l’adresse du flux (https://…)';
      return;
    }
    _veut = true;
    _essais = 0;
    titre.value = 'Connexion…';
    try {
      await _p.setAudioSource(AudioSource.uri(Uri.parse(u), tag: MediaItem(id: u, title: nom, artist: 'Atelier Mika · Gestion')));
      unawaited(_p.play());
      titre.value = 'En direct';
      _titreEnCours();
    } catch (_) {
      final n = choix < 0 ? 1 : stations[choix].urls.length;
      if (_cand < n - 1) {
        _cand++;
        return jouer();
      }
      _cand = 0;
      _veut = false;
      titre.value = 'Flux indisponible : réessayez';
    }
  }

  static Future<void> arreter() async {
    _veut = false;
    _essais = 0;
    _tRec?.cancel();
    _tRec = null;
    _tTitre?.cancel();
    await _p.stop();
    titre.value = 'Radio éteinte';
  }

  static void _reconnecter() {
    if (!_veut || _tRec != null) return;
    _essais++;
    if (_essais % 2 == 0) _cand++;
    titre.value = 'Reconnexion…';
    _tRec = Timer(Duration(milliseconds: (1500 * _essais).clamp(1500, 15000)), () async {
      _tRec = null;
      if (!_veut) return;
      try {
        final u = _adresse;
        await _p.setAudioSource(AudioSource.uri(Uri.parse(u), tag: MediaItem(id: u, title: nom, artist: 'Atelier Mika · Gestion')));
        unawaited(_p.play());
        _essais = 0;
        titre.value = 'En direct';
        _titreEnCours();
      } catch (_) {
        _reconnecter();
      }
    });
  }

  static Future<void> _titreEnCours() async {
    _tTitre?.cancel();
    if (!_veut) return;
    try {
      final r = await Api.get('/caisse/api/radio/titre?u=${Uri.encodeComponent(_adresse)}');
      final t = r.ok && r.json is Map ? '${(r.json as Map)['titre'] ?? ''}'.trim() : '';
      if (_veut && _tRec == null) titre.value = t.isEmpty ? 'En direct' : t;
    } catch (_) {}
    _tTitre = Timer(const Duration(seconds: 20), _titreEnCours);
  }

  static Future<void> choisir(int i) async {
    choix = i;
    _cand = 0;
    await _sauver();
    tic.value++;
    await jouer();
  }

  static Future<void> reglerVolume(double v) async {
    volume = v;
    await _p.setVolume(v);
    tic.value++;
    await _sauver();
  }

  /// La radio s'allume à l'ouverture de la Gestion sur grand écran (comme la Gestion web sur ordinateur) ; pas sur téléphone
  static Future<void> allumageAuto(double largeur) async {
    await demarrer();
    if (largeur >= kLarge && !_veut) await jouer();
  }
}

/// Bouton rond lecture / pause
class BoutonLecture extends StatelessWidget {
  final double taille;
  const BoutonLecture({super.key, this.taille = 38});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: RadioMika.enCours,
        builder: (_, on, __) => Material(
          color: kV,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: RadioMika.basculer,
            child: SizedBox(width: taille, height: taille, child: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded, color: kN, size: taille * 0.55)),
          ),
        ),
      );
}

/// Petites barres qui bougent quand la radio joue
class Egaliseur extends StatefulWidget {
  const Egaliseur({super.key});
  @override
  State<Egaliseur> createState() => _EgaliseurState();
}

class _EgaliseurState extends State<Egaliseur> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: RadioMika.enCours,
        builder: (_, on, __) => !on
            ? const SizedBox(width: 18)
            : AnimatedBuilder(
                animation: _a,
                builder: (_, __) => SizedBox(
                  width: 18,
                  height: 14,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final f in const [0.45, 1.0, 0.7, 0.9])
                      Padding(padding: const EdgeInsets.only(right: 1.5), child: Container(width: 3, height: 4 + 10 * (((_a.value + f) % 1.0)), decoration: BoxDecoration(color: kV, borderRadius: BorderRadius.circular(2)))),
                  ]),
                ),
              ),
      );
}

/// Lecteur en bas de la barre noire (Chromebook)
class RadioBarre extends StatelessWidget {
  const RadioBarre({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFCFF5B4), width: 3), borderRadius: BorderRadius.circular(16)),
        child: AnimatedBuilder(
          animation: Listenable.merge([RadioMika.titre, RadioMika.tic]),
          builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const BoutonLecture(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(RadioMika.nom, style: titre(14), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(RadioMika.titre.value, style: texte(11.5, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              const Egaliseur(),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.volume_up_outlined, size: 15, color: Color(0xFFAAB3A5)),
              Expanded(child: SizedBox(height: 22, child: Slider(value: RadioMika.volume, onChanged: RadioMika.reglerVolume))),
              _Changer(onTap: () => ouvrirRadio(context)),
            ]),
          ]),
        ),
      );
}

class _Changer extends StatelessWidget {
  final VoidCallback onTap;
  const _Changer({required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFFEEF1EA),
        borderRadius: BorderRadius.circular(99),
        child: InkWell(borderRadius: BorderRadius.circular(99), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), child: Text('Changer', style: texte(11.5, w: FontWeight.w700)))),
      );
}

/// Mini-lecteur noir au-dessus du menu du bas (téléphone)
class RadioMini extends StatelessWidget {
  const RadioMini({super.key});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([RadioMika.titre, RadioMika.tic, RadioMika.enCours]),
        builder: (_, __) => GestureDetector(
          onTap: () => ouvrirRadio(context),
          child: Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
            child: Row(children: [
              const BoutonLecture(taille: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(RadioMika.nom, style: titre(13.5, c: kN), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(RadioMika.titre.value, style: texte(11, c: kG, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              _Changer(onTap: () => ouvrirRadio(context)),
            ]),
          ),
        ),
      );
}

void ouvrirRadio(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RadioPage()));

/// Écran Radio : gros lecteur, volume, choix de la radio, « Autre adresse… »
class RadioPage extends StatelessWidget {
  const RadioPage({super.key});

  Future<void> _autre(BuildContext context) async {
    final c = TextEditingController(text: RadioMika.autre);
    final u = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Autre adresse', style: titre(19)),
        content: TextField(controller: c, keyboardType: TextInputType.url, autofocus: true, decoration: const InputDecoration(hintText: 'https://…flux (mp3 ou aac)')),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Annuler')), FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Écouter'))],
      ),
    );
    if (u == null || u.isEmpty) return;
    RadioMika.autre = u;
    await RadioMika.choisir(-1);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kFond,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          automaticallyImplyLeading: false,
          toolbarHeight: 64,
          titleSpacing: 16,
          shape: const Border(bottom: BorderSide(color: kV, width: 3)),
          title: Row(children: [
            BoutonRond(Icons.close, () => Navigator.pop(context), taille: 36, aide: 'Fermer'),
            const SizedBox(width: 10),
            const TraitVert(h: 20),
            const SizedBox(width: 9),
            Text('Radio', style: titre(22)),
          ]),
        ),
        body: AnimatedBuilder(
          animation: Listenable.merge([RadioMika.titre, RadioMika.tic, RadioMika.enCours]),
          builder: (_, __) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(padding: const EdgeInsets.all(14), children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: const Border(left: BorderSide(color: kV, width: 5), top: BorderSide(color: kMenuBord, width: 1.5), right: BorderSide(color: kMenuBord, width: 1.5), bottom: BorderSide(color: kMenuBord, width: 1.5))),   // 2.2-L : carte claire
                  child: Column(children: [
                    const BoutonLecture(taille: 72),
                    const SizedBox(height: 12),
                    Text(RadioMika.nom, style: titre(24, c: kN)),
                    const SizedBox(height: 2),
                    Text(RadioMika.titre.value, textAlign: TextAlign.center, style: texte(14, c: kG)),
                    const SizedBox(height: 10),
                    Row(children: [
                      const Icon(Icons.volume_up_outlined, size: 17, color: kG),
                      Expanded(child: Slider(value: RadioMika.volume, onChanged: RadioMika.reglerVolume)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 18),
                const Section('Choisir la radio'),
                const SizedBox(height: 10),
                for (var i = 0; i < RadioMika.stations.length; i++) _ligne(RadioMika.stations[i].nom, RadioMika.choix == i, () => RadioMika.choisir(i)),
                _ligne(RadioMika.choix < 0 ? 'Ma radio · ${RadioMika.autre}' : 'Autre adresse…', RadioMika.choix < 0, () => _autre(context), plus: true),
                const SizedBox(height: 6),
                Text('Les radios se changent dans Paramétrage > Radio, comme sur le web.', style: texte(12.5, c: kG)),
              ]),
            ),
          ),
        ),
      );

  Widget _ligne(String t, bool sel, VoidCallback onTap, {bool plus = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: sel ? kN : kBord, width: sel ? 2 : 1.5)),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Container(width: 38, height: 38, decoration: BoxDecoration(color: sel ? kV : (plus ? kGrisBtn : kPale), borderRadius: BorderRadius.circular(12)), child: Icon(plus ? Icons.add : Icons.radio_outlined, size: 20, color: kN)),
                const SizedBox(width: 12),
                Expanded(child: Text(t, style: titre(16, c: plus && !sel ? kG : kN), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (sel) ValueListenableBuilder<bool>(valueListenable: RadioMika.enCours, builder: (_, on, __) => Text(on ? 'en écoute' : 'choisie', style: texte(12, c: kG, w: FontWeight.w700))),
              ]),
            ),
          ),
        ),
      );
}
