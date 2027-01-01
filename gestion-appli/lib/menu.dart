import 'package:flutter/material.dart';

/// Les rubriques de la Gestion 2.0 : mêmes noms, mêmes groupes que la Gestion web (gestion-2027.html, MODS)
class Rubrique {
  final String cle, nom, groupe, description;
  final IconData ic;
  const Rubrique(this.cle, this.nom, this.ic, this.groupe, this.description);
}

const rubriques = <Rubrique>[
  Rubrique('accueil', 'Accueil', Icons.home_outlined, '', 'Vue d’ensemble de l’atelier.'),
  Rubrique('facturation', 'Facturation', Icons.receipt_long_outlined, '', 'Bon de commande pour Tiime, dépôt de la facture, envoi au client.'),
  Rubrique('prisecommande', 'Prise de commande', Icons.euro_rounded, 'Au quotidien', 'À l’atelier ou chez le client : client, livraison, produits, paiement.'),
  Rubrique('devislist', 'Devis', Icons.description_outlined, 'Au quotidien', 'Devis envoyés, modifiables tant que le client ne les a pas validés.'),
  Rubrique('factures', 'Facture', Icons.receipt_long_outlined, 'Au quotidien', 'Acomptes, factures à encaisser, factures et avoirs.'),
  Rubrique('productionv2', 'Production', Icons.print_outlined, 'Au quotidien', 'Le chemin de la commande, du fichier reçu à la remise au client.'),
  Rubrique('mail', 'Mail', Icons.mail_outline, 'Au quotidien', 'Ta boîte mail. Rien ne part sans clic sur Envoyer.'),
  Rubrique('chatrdv', 'Rendez-vous', Icons.event_outlined, 'Au quotidien', 'Tes rendez-vous (le chat s’ouvre avec la bulle).'),
  Rubrique('clientsv2', 'Clients', Icons.people_outline, 'Clients', 'Liste unique des clients (atelier et Web).'),
  Rubrique('clientdiffere', 'Comptes différés', Icons.draw_outlined, 'Clients', 'La charte 2027 étape par étape, puis la fiche du compte différé.'),
  Rubrique('formavis', 'Formulaires et avis', Icons.star_outline, 'Clients', 'Les demandes reçues par le site et les avis des clients.'),
  Rubrique('mailingnotif', 'Mailing', Icons.campaign_outlined, 'Clients', 'Mailings et notifications de l’appli.'),
  Rubrique('produitsv2', 'Produits et délais', Icons.inventory_2_outlined, 'Site et appli', 'Prix TTC, délais et codes Tiime.'),
  Rubrique('promosv2', 'Promos', Icons.sell_outlined, 'Site et appli', 'Prix promo avec une date de début et une date de fin.'),
  Rubrique('studio', 'Studio', Icons.edit_outlined, 'Site et appli', 'Créer des affiches, posts et bannières à la charte.'),
  Rubrique('trafserv', 'Trafic', Icons.trending_up, 'Site et appli', 'Les visiteurs en direct et l’état du serveur.'),
  Rubrique('rachat', 'Rachat de cartouches', Icons.recycling_rounded, 'Administration', 'Contrôle des vides, bons d’achat et envois à Valor’ink.'),
  Rubrique('fournisseurs', 'Fournisseurs', Icons.local_shipping_outlined, 'Administration', 'Commandes et fiches fournisseurs.'),
  Rubrique('compta', 'Comptabilité', Icons.calculate_outlined, 'Administration', 'Achats, déclarations.'),
  Rubrique('parametres', 'Paramétrage', Icons.settings_outlined, 'Administration', 'Les réglages de la Gestion.'),
  Rubrique('boutique', 'Boutique', Icons.storefront_outlined, '', 'Produits, promos, mailing, Studio.'),
  Rubrique('reglages', 'Paramètres', Icons.tune_rounded, '', 'Site, appli, horaires et réglages de la Gestion.'),
];

/// Menu Gestion 2027 (maquette 3.0 v2, 28/12/2026) : 10 modules. Tiime fait les devis et les factures, le Crédit Mutuel encaisse (carte en ligne Monetico et carte à l’atelier).
class Groupe {
  final String cle, nom;
  final IconData ic;
  final List<String> pages; // la première s'ouvre par défaut ; « reglages » = page de cartes
  final bool tuiles;
  const Groupe(this.cle, this.nom, this.ic, this.pages, {this.tuiles = false});
}

const groupes = <Groupe>[
  Groupe('production', 'Production', Icons.print_outlined, ['productionv2']),
  Groupe('prise', 'Prise de commande', Icons.add_shopping_cart_rounded, ['prisecommande']),
  Groupe('facturation', 'Facturation', Icons.receipt_long_outlined, ['facturation']),
  Groupe('fournisseurs', 'Fournisseurs', Icons.local_shipping_outlined, ['fournisseurs']),   // maquette 3.4
  Groupe('rachat', 'Rachat de cartouches', Icons.recycling_rounded, ['rachat']),   // 02/01/2027 : à part de la Production
  Groupe('produits', 'Produits', Icons.inventory_2_outlined, ['produitsv2']),   // 28/12/2026 : sorti de Paramètres
  Groupe('mail', 'Mail', Icons.mail_outline, ['mail']),
  Groupe('clients', 'Clients', Icons.people_outline, ['clientsv2', 'formavis']),
  Groupe('differe', 'Comptes différés', Icons.schedule_rounded, ['clientdiffere']),
  Groupe('chatrdv', 'Rendez-vous', Icons.event_outlined, ['chatrdv']),
  Groupe('mailing', 'Mailing', Icons.campaign_outlined, ['mailingnotif']),
  Groupe('trafic', 'Trafic', Icons.trending_up, ['trafserv']),
  Groupe('reglages', 'Paramètres', Icons.tune_rounded, ['parametres']),   // 29/12/2026 : s'ouvre directement sur le Paramétrage
];

/// Nom court d'une page quand elle est un onglet de sa rubrique
const nomOnglet = {'productionv2': 'Production', 'prisecommande': 'Prise de commande', 'devislist': 'Devis', 'factures': 'Factures', 'clientsv2': 'Fiches', 'clientdiffere': 'Comptes différés', 'formavis': 'Avis et demandes'};

/// Rubrique (groupe) d'une page
Groupe groupeDe(String cle) => groupes.firstWhere((g) => g.cle == cle || g.pages.contains(cle), orElse: () => groupes.first);

/// Clé à ouvrir quand on touche une rubrique du menu
String entreeDe(Groupe g) => g.tuiles ? g.cle : g.pages.first;

Rubrique rubrique(String cle) => rubriques.firstWhere((r) => r.cle == cle, orElse: () => rubriques.first);

/// Anciennes clés (notifications, Gestion web) → rubrique de la 2.0
String cleRubrique(String k) => const {
      'chatlive': 'chatrdv', 'rdv': 'chatrdv', 'trafic': 'trafserv', 'serveur': 'trafserv', 'promos': 'promosv2', 'produits': 'produitsv2',
      'clients': 'clientsv2', 'commandes': 'productionv2', 'devisfac': 'facturation', 'devis': 'facturation', 'devislist': 'facturation', 'factures': 'facturation', 'cmfacture': 'facturation', 'dvencaisser': 'facturation',
      'production': 'productionv2', 'mailing': 'mailingnotif', 'accueil': 'productionv2', 'prise': 'prisecommande', 'differe': 'clientdiffere', 'cmdiff': 'clientdiffere', 'boutique': 'produitsv2', 'promosv2': 'produitsv2', 'studio': 'produitsv2', 'compta': 'facturation',
    }[k] ??
    (rubriques.any((r) => r.cle == k) ? k : 'productionv2');

/// Navigation : la rubrique affichée (le Shell l'écoute)
class Nav {
  static final page = ValueNotifier<String>('productionv2');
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
