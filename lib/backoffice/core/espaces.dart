/// ⭐ V2.29.4 — LES TROIS ESPACES BACK-OFFICE DU MINISTÈRE, en natif Flutter.
///
/// Demande du pasteur : reproduire EXACTEMENT les trois panels web
/// (back-office principal, secrétariat, trésorerie) dans l'application —
/// module par module, page par page — avec le design de l'app de gestion.
/// Le modal web (WebView) reste disponible tant que la version native
/// n'est pas validée : les deux cohabitent depuis l'écran « Espaces »
/// (chaque module non encore porté s'ouvre dans SA page web exacte).
///
/// CE FICHIER est la source de vérité de la NAVIGATION : chaque section
/// et chaque module reprend UN POUR UN les libellés ET les chemins de la
/// sidebar web (src/components/admin/admin-shell.tsx et les layouts
/// staff-space) — ni plus, ni moins.
library;

import 'package:flutter/material.dart';

/// Les trois espaces privés du ministère.
enum Espace { admin, secretariat, tresorerie }

/// Métadonnées d'un espace : titre, sous-domaine officiel, préfixe des
/// routes API (le même que le web), rôles autorisés à la connexion
/// (contrat src/lib/staff-space/session.ts — la secrétaire n'accède qu'au
/// secrétariat, le trésorier qu'à la trésorerie, les deux super admins
/// accèdent à tout).
extension EspaceX on Espace {
  String get titre => switch (this) {
        Espace.admin => 'Back-office',
        Espace.secretariat => 'Secrétariat',
        Espace.tresorerie => 'Trésorerie',
      };

  String get sousDomaine => switch (this) {
        Espace.admin => 'admin.mouvementchristlibere.com',
        Espace.secretariat => 'secretariat.mouvementchristlibere.com',
        Espace.tresorerie => 'tresorerie.mouvementchristlibere.com',
      };

  /// Préfixe des routes API du web (ex. `/secretariat/api/demandes`).
  String get prefixeApi => switch (this) {
        Espace.admin => '/admin',
        Espace.secretariat => '/secretariat',
        Espace.tresorerie => '/tresorerie',
      };

  /// Rôles acceptés par la connexion de CET espace (web : login route de
  /// chaque espace — ALLOWED_ADMIN_ROLES / ROLES_SECRETARIAT /
  /// ROLES_TRESORERIE). La validation FINALE reste côté serveur : le
  /// mobile affiche un message clair si le rôle n'est pas autorisé.
  List<String> get rolesAutorises => switch (this) {
        Espace.admin => ['SUPER_ADMIN', 'ADMIN', 'MODERATOR'],
        Espace.secretariat => ['SECRETARY', 'SUPER_ADMIN'],
        Espace.tresorerie => ['TREASURER', 'SUPER_ADMIN'],
      };

  /// Description affichée sur la carte d'entrée (écran Espaces).
  String get description => switch (this) {
        Espace.admin =>
          'Administration du ministère — contenu, médias, membres.',
        Espace.secretariat =>
          'Demandes de rencontre, retraites, annonces, courrier.',
        Espace.tresorerie => 'Journal financier — hautement confidentiel.',
      };

  IconData get icone => switch (this) {
        Espace.admin => Icons.admin_panel_settings_outlined,
        Espace.secretariat => Icons.support_agent_outlined,
        Espace.tresorerie => Icons.account_balance_wallet_outlined,
      };
}

/// Un module de la navigation : libellé de la sidebar + CHEMIN WEB exact
/// (ouvre la bonne page dans le WebView de secours tant que le portage
/// natif du module n'est pas validé).
class ModuleNav {
  final String label;
  final String chemin;
  const ModuleNav(this.label, this.chemin);
}

/// Une section de la sidebar (titre + modules).
class SectionNav {
  final String titre;
  final List<ModuleNav> modules;
  const SectionNav(this.titre, this.modules);
}

/// ⭐ NAVIGATION EXACTE DU WEB — section par section, module par module.
///
/// Admin : admin-shell.tsx (V3.80 → V4.38) ; Secrétariat / Trésorerie :
/// secretariat-layout-client.tsx / tresorerie-layout-client.tsx.
const Map<Espace, List<SectionNav>> kNavigations = {
  Espace.admin: [
    SectionNav("Vue d'ensemble", [
      ModuleNav('Dashboard', '/admin/dashboard'),
    ]),
    SectionNav('Contenu', [
      ModuleNav('Serviteurs', '/admin/servants'),
      ModuleNav('Biographies', '/admin/biographies'),
      ModuleNav('Témoignages', '/admin/testimonies'),
      // V3.100 — soumissions du site public à valider/rejeter.
      ModuleNav('Vies transformées', '/admin/vie-transformee'),
      ModuleNav('Enseignements', '/admin/teachings'),
      // V3.45 — bannières du site public (photos + textes).
      ModuleNav('Sections Hero', '/admin/heroes'),
    ]),
    SectionNav('Média', [
      ModuleNav('Vidéos', '/admin/videos'),
      ModuleNav('Lives', '/admin/lives'),
      // V3.79 — module Afrika (chantre de l'Éternel).
      ModuleNav('Adoration & Louanges', '/admin/adoration'),
      // ⭐ V2.29.10 — modules à fichiers portés en natif (parité web :
      // admin-shell.tsx — Galerie, Communauté, Bibliothèque).
      ModuleNav('Galerie', '/admin/galerie'),
      ModuleNav('Communauté', '/admin/communaute'),
      ModuleNav('Bibliothèque', '/admin/bibliotheque'),
      // V3.89 — MCL Creative Studio (miniatures & affiches).
      ModuleNav('Studio Créatif', '/admin/studio'),
      // V4.26 — multi-comptes YouTube + TikTok par serviteur.
      ModuleNav('Comptes YouTube', '/admin/youtube-accounts'),
      ModuleNav('Comptes TikTok', '/admin/tiktok-accounts'),
      // V4.38 — bibliothèque documentaire (livres gratuits).
      ModuleNav('Bibliothèque', '/admin/bibliotheque'),
    ]),
    SectionNav('Communauté', [
      ModuleNav('Canaux', '/admin/channels'),
      ModuleNav('Membres Live', '/admin/live-members'),
      ModuleNav('Utilisateurs', '/admin/users'),
      // V3.89 — mêmes annonces que le secrétariat (vue partagée).
      ModuleNav('Annonces', '/admin/annonces'),
    ]),
    SectionNav('Activité', [
      // V3.74 — réception des demandes transmises par la secrétaire.
      ModuleNav('Demandes reçues', '/admin/demandes'),
      ModuleNav('Dons', '/admin/donations'),
      // V3.83 — FedaPay / Paystack (super admins).
      ModuleNav('Passerelles de paiement', '/admin/paiements'),
      // V3.2 — les demandes arrivent directement ici (confidentialité).
      ModuleNav('Intercession', '/admin/intercession'),
      ModuleNav("Dead Man's Switch", '/admin/dead-mans-switch'),
    ]),
    SectionNav('Espaces du ministère', [
      // V3.66 — accréditation des sous-domaines.
      ModuleNav('Secrétariat & Trésorerie', '/admin/staff'),
      ModuleNav('Trésorerie (consultation)', '/admin/tresorerie'),
    ]),
    SectionNav('Système', [
      ModuleNav('YouTube Setup', '/admin/youtube-setup'),
      ModuleNav('Stockage GitHub', '/admin/stockage'),
      ModuleNav('Stockage R2', '/admin/r2-test'),
    ]),
  ],
  Espace.secretariat: [
    SectionNav("Vue d'ensemble", [
      ModuleNav('Tableau de bord', '/secretariat/dashboard'),
    ]),
    SectionNav('Ministère', [
      ModuleNav('Demandes de rencontre', '/secretariat/demandes'),
      ModuleNav('Retraites spirituelles', '/secretariat/retraites'),
      ModuleNav('Annonces', '/secretariat/annonces'),
      ModuleNav('Courrier au serviteur', '/secretariat/courrier'),
      // V3.89 — module partagé avec le back-office.
      ModuleNav('Studio Créatif', '/secretariat/studio'),
    ]),
    SectionNav('Documents & gouvernance', [
      ModuleNav('Rapports PDF', '/secretariat/rapports'),
      ModuleNav("Journal d'audit", '/secretariat/audit'),
    ]),
  ],
  Espace.tresorerie: [
    SectionNav("Vue d'ensemble", [
      ModuleNav('Tableau de bord', '/tresorerie/dashboard'),
    ]),
    SectionNav('Comptabilité', [
      ModuleNav('Journal des mouvements', '/tresorerie/transactions'),
      ModuleNav('Donateurs', '/tresorerie/donateurs'),
      ModuleNav('Situation de caisse', '/tresorerie/caisse'),
    ]),
    SectionNav('Documents & gouvernance', [
      ModuleNav('Rapports financiers', '/tresorerie/rapports'),
      ModuleNav("Journal d'audit", '/tresorerie/audit'),
    ]),
  ],
};

/// URL web complète d'un module (page exacte, pour le repli WebView).
String urlWebModule(Espace espace, ModuleNav module) =>
    'https://${espace.sousDomaine}${module.chemin}';
