import 'package:flutter/material.dart';

/// Les rubriques de la Gestion 2.0 : mêmes noms, mêmes groupes que la Gestion web (gestion-2027.html, MODS)
class Rubrique {
  final String cle, nom, groupe, description;
  final IconData ic;
  const Rubrique(this.cle, this.nom, this.ic, this.groupe, this.description);
}

const rubriques = <Rubrique>[
  Rubrique('accueil', 'Accueil', Icons.home_outlined, '', 'Vue d’ensemble de l’atelier.'),
  Rubrique('prisecommande', 'Prise de commande', Icons.euro_rounded, 'Au quotidien', 'À l’atelier ou chez le client : client, livraison, produits, paiement.'),
  Rubrique('devislist', 'Devis', Icons.description_outlined, 'Au quotidien', 'Devis envoyés, modifiables tant que le client ne les a pas validés.'),
  Rubrique('factures', 'Facture', Icons.receipt_long_outlined, 'Au quotidien', 'Acomptes, factures à encaisser, factures et avoirs.'),
  Rubrique('productionv2', 'Production', Icons.print_outlined, 'Au quotidien', 'Le chemin de la commande, du fichier reçu à la remise au client.'),
  Rubrique('mail', 'Mail', Icons.mail_outline, 'Au quotidien', 'Ta boîte mail. Rien ne part sans clic sur Envoyer.'),
  Rubrique('chatrdv', 'Rendez-vous', Icons.event_outlined, 'Au quotidien', 'Tes rendez-vous (le chat s’ouvre avec la bulle).'),
  Rubrique('clientsv2', 'Clients', Icons.people_outline, 'Clients', 'Liste unique des clients (atelier et Web).'),
  Rubrique('clientdiffere', 'Client différé', Icons.draw_outlined, 'Clients', 'La charte 2027 étape par étape, puis la fiche du compte différé.'),
  Rubrique('formavis', 'Formulaires et avis', Icons.star_outline, 'Clients', 'Les demandes reçues par le site et les avis des clients.'),
  Rubrique('mailingnotif', 'Mailing et notifications', Icons.campaign_outlined, 'Clients', 'Mailings et notifications de l’appli.'),
  Rubrique('produitsv2', 'Produits', Icons.inventory_2_outlined, 'Site et appli', 'Les produits et leurs prix.'),
  Rubrique('promosv2', 'Promos', Icons.sell_outlined, 'Site et appli', 'Prix promo avec une date de début et une date de fin.'),
  Rubrique('studio', 'Studio', Icons.edit_outlined, 'Site et appli', 'Créer des affiches, posts et bannières à la charte.'),
  Rubrique('trafserv', 'Trafic et serveur', Icons.trending_up, 'Site et appli', 'Les visiteurs en direct et l’état du serveur.'),
  Rubrique('fournisseurs', 'Fournisseurs', Icons.local_shipping_outlined, 'Administration', 'Commandes et fiches fournisseurs.'),
  Rubrique('compta', 'Comptabilité', Icons.calculate_outlined, 'Administration', 'Achats, déclarations.'),
  Rubrique('parametres', 'Paramétrage', Icons.settings_outlined, 'Administration', 'Les réglages de la Gestion.'),
  Rubrique('boutique', 'Boutique', Icons.storefront_outlined, '', 'Produits, promos, mailing, Studio.'),
  Rubrique('reglages', 'Réglages', Icons.tune_rounded, '', 'Fournisseurs, comptabilité, trafic, paramétrage.'),
];

/// Menu allégé (maquette 2.2-Z6 v2 validée le 27/12/2026) : 8 rubriques ; les anciennes pages deviennent des onglets.
class Groupe {
  final String cle, nom;
  final IconData ic;
  final List<String> pages; // la première s'ouvre par défaut ; « boutique » / « reglages » = page de cartes
  final bool tuiles;
  const Groupe(this.cle, this.nom, this.ic, this.pages, {this.tuiles = false});
}

const groupes = <Groupe>[
  Groupe('accueil', 'Accueil', Icons.home_outlined, ['accueil']),
  Groupe('commandes', 'Commandes', Icons.print_outlined, ['productionv2', 'prisecommande']),
  Groupe('devisfac', 'Devis et factures', Icons.euro_rounded, ['devislist', 'factures']),
  Groupe('mail', 'Mail', Icons.mail_outline, ['mail']),
  Groupe('chatrdv', 'Rendez-vous', Icons.event_outlined, ['chatrdv']),
  Groupe('clients', 'Clients', Icons.people_outline, ['clientsv2', 'clientdiffere', 'formavis']),
  Groupe('boutique', 'Boutique', Icons.storefront_outlined, ['produitsv2', 'promosv2', 'mailingnotif', 'studio'], tuiles: true),
  Groupe('reglages', 'Réglages', Icons.tune_rounded, ['fournisseurs', 'compta', 'trafserv', 'parametres'], tuiles: true),
];

/// Nom court d'une page quand elle est un onglet de sa rubrique
const nomOnglet = {'productionv2': 'Production', 'prisecommande': 'Prise de commande', 'devislist': 'Devis', 'factures': 'Factures', 'clientsv2': 'Fiches', 'clientdiffere': 'Comptes différés', 'formavis': 'Demandes et avis'};

/// Rubrique (groupe) d'une page
Groupe groupeDe(String cle) => groupes.firstWhere((g) => g.cle == cle || g.pages.contains(cle), orElse: () => groupes.first);

/// Clé à ouvrir quand on touche une rubrique du menu
String entreeDe(Groupe g) => g.tuiles ? g.cle : g.pages.first;

Rubrique rubrique(String cle) => rubriques.firstWhere((r) => r.cle == cle, orElse: () => rubriques.first);

/// Anciennes clés (notifications, Gestion web) → rubrique de la 2.0
String cleRubrique(String k) => const {
      'chatlive': 'chatrdv', 'rdv': 'chatrdv', 'trafic': 'trafserv', 'serveur': 'trafserv', 'promos': 'promosv2', 'produits': 'produitsv2',
      'clients': 'clientsv2', 'commandes': 'productionv2', 'devisfac': 'devislist', 'devis': 'devislist', 'production': 'productionv2', 'mailing': 'mailingnotif',
    }[k] ??
    (rubriques.any((r) => r.cle == k) ? k : 'accueil');

/// Navigation : la rubrique affichée (le Shell l'écoute)
class Nav {
  static final page = ValueNotifier<String>('accueil');
  /// Nouveau mail touché dans une notification : réponse rapide par-dessus l'écran en cours (maquette 2.0-H)
  static void Function(int uid)? mailRapide;
  /// Notification de chat : la page Rendez-vous s'ouvre sur les conversations
  static void Function()? chat;
  static void aller(String cle) {
    if (cle == 'chat') { chat?.call(); cle = 'chatrdv'; }
    final m = RegExp(r'^mail:(\d+)$').firstMatch(cle);
    if (m != null) {
      if (mailRapide != null) return mailRapide!(int.parse(m[1]!));
      cle = 'mail';
    }
    page.value = cleRubrique(cle);
  }
}
