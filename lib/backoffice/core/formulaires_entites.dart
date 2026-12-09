/// ⭐ V2.29.7 — FORMULAIRES DE CRÉATION/ÉDITION PAR ENTITÉ.
///
/// La route générique du back-office (`POST/PATCH /admin/api/[entity]`)
/// transmet le corps TEL QUEL à Prisma — les champs ci-dessous sont donc
/// LES NOMS DU MODÈLE (prisma/schema.prisma), reproduits un à un comme
/// les formulaires web : texte, zone de texte, nombre, booléen,
/// sélection (énum Prisma), date/heure.
library;

/// Un champ de formulaire d'entité.
class ConfigChamp {
  final String cle; // nom Prisma exact (envoyé au serveur)
  final String label;
  final String type; // texte | zone | nombre | bool | select | date | heure
  final List<String> options; // pour select (valeurs Prisma)
  final bool requis;

  const ConfigChamp(
    this.cle,
    this.label, {
    this.type = 'texte',
    this.options = const [],
    this.requis = false,
  });
}

/// Configuration d'un formulaire d'entité (création + édition).
class ConfigFormulaire {
  final List<ConfigChamp> champs;
  /// true = la création est supportée en natif (sinon édition seule).
  final bool creation;
  const ConfigFormulaire(this.champs, {this.creation = true});
}

/// Les énums Prisma du schéma, en valeurs exactes.
const kRolesUtilisateur = [
  'SUPER_ADMIN', 'ADMIN', 'MODERATOR', 'ANIMATOR', 'SECRETARY', 'TREASURER', 'MEMBER',
];
const kStatutsTemoignage = ['TO_DISCERN', 'CONFIRMED', 'ARCHIVED'];
const kNiveauxEnseignement = ['DECOUVERTE', 'INTERMEDIAIRE', 'AVANCE'];
const kStatutsLive = ['SCHEDULED', 'LIVE', 'ENDED', 'CANCELLED'];
const kTypesCanal = ['TEXT', 'VOICE', 'VIDEO', 'ANNOUNCEMENT', 'RESTRICTED'];
const kCategoriesIntercession = [
  'general', 'sante', 'famille', 'spiritual', 'urgence', 'action_graces',
];
const kStatutsIntercession = ['ouvert', 'en_priere', 'exauce', 'archive'];
const kPagesHero = [
  'landing', 'afrika', 'pasteur-kongo', 'temoignages', 'enseignements',
  'bibliotheque', 'disperses', 'intercession',
];

/// Formulaires fidèles aux modèles Prisma (l'ordre = l'ordre web).
const Map<String, ConfigFormulaire> kFormulairesEntites = {
  'servants': ConfigFormulaire([
    ConfigChamp('code', 'Code unique (afrika, kongo…)', requis: true),
    ConfigChamp('fullName', 'Nom complet', requis: true),
    ConfigChamp('shortName', 'Nom court', requis: true),
    ConfigChamp('role', 'Rôle', requis: true),
    ConfigChamp('bio', 'Biographie', type: 'zone'),
    ConfigChamp('portraitUrl', 'URL du portrait'),
    ConfigChamp('isActive', 'Actif', type: 'bool'),
    ConfigChamp('pays', 'Pays (code ISO : CI, FR…)'),
    ConfigChamp('ville', 'Ville'),
  ]),
  'biographies': ConfigFormulaire([
    ConfigChamp('servantId', 'Identifiant du serviteur', requis: true),
    ConfigChamp('date', 'Date / période (« Enfance », « 2024-03 »…)',
        requis: true),
    ConfigChamp('title', 'Titre du jalon', requis: true),
    ConfigChamp('description', 'Récit', type: 'zone', requis: true),
    ConfigChamp('verseRef', 'Référence du verset'),
    ConfigChamp('verseText', 'Texte du verset', type: 'zone'),
    ConfigChamp('photoUrl', 'URL de la photo'),
    ConfigChamp('order', 'Ordre d\'affichage', type: 'nombre'),
  ]),
  'testimonies': ConfigFormulaire([
    ConfigChamp('servantId', 'Identifiant du serviteur', requis: true),
    ConfigChamp('title', 'Titre', requis: true),
    ConfigChamp('short', 'Chapeau (résumé court)', requis: true),
    ConfigChamp('content', 'Témoignage complet', type: 'zone', requis: true),
    ConfigChamp('status', 'Statut',
        type: 'select', options: kStatutsTemoignage, requis: true),
    ConfigChamp('themes', 'Thèmes (séparés par des virgules)'),
    ConfigChamp('bookRef', 'Référence biblique'),
    ConfigChamp('readingTime', 'Temps de lecture'),
  ]),
  'teachings': ConfigFormulaire([
    ConfigChamp('servantId', 'Identifiant du serviteur', requis: true),
    ConfigChamp('title', 'Titre', requis: true),
    ConfigChamp('excerpt', 'Extrait', requis: true),
    ConfigChamp('content', 'Enseignement complet', type: 'zone', requis: true),
    ConfigChamp('theme', 'Thème', requis: true),
    ConfigChamp('book', 'Livre biblique', requis: true),
    ConfigChamp('level', 'Niveau',
        type: 'select', options: kNiveauxEnseignement, requis: true),
    ConfigChamp('readingTime', 'Temps de lecture'),
    ConfigChamp('pdfUrl', 'URL du PDF'),
  ]),
  'videos': ConfigFormulaire([
    ConfigChamp('servantId', 'Identifiant du serviteur', requis: true),
    ConfigChamp('title', 'Titre', requis: true),
    ConfigChamp('description', 'Description', type: 'zone'),
    ConfigChamp('videoUrl', 'URL de la vidéo (YouTube / TikTok)', requis: true),
    ConfigChamp('duration', 'Durée (mm:ss)'),
    ConfigChamp('thumbnailUrl', 'URL de la miniature'),
    ConfigChamp('category', 'Rubrique (Adoration, Louanges…)'),
  ]),
  'lives': ConfigFormulaire([
    ConfigChamp('servantId', 'Identifiant du serviteur', requis: true),
    ConfigChamp('title', 'Titre du direct', requis: true),
    ConfigChamp('description', 'Description', type: 'zone'),
    ConfigChamp('scheduledAt', 'Date et heure programmées',
        type: 'date', requis: true),
    ConfigChamp('status', 'Statut',
        type: 'select', options: kStatutsLive, requis: true),
    ConfigChamp('youtubeUrl', 'URL YouTube'),
    ConfigChamp('facebookUrl', 'URL Facebook'),
    ConfigChamp('tiktokUrl', 'URL TikTok'),
    ConfigChamp('thumbnailUrl', 'URL de la miniature'),
    ConfigChamp('category', 'Rubrique'),
  ]),
  'channels': ConfigFormulaire([
    ConfigChamp('communityId', 'Identifiant de la communauté', requis: true),
    ConfigChamp('name', 'Nom du canal', requis: true),
    ConfigChamp('description', 'Description', type: 'zone'),
    ConfigChamp('type', 'Type',
        type: 'select', options: kTypesCanal, requis: true),
    ConfigChamp('avatarUrl', 'URL de l\'avatar'),
    ConfigChamp('videoMode', 'Mode vidéo', type: 'bool'),
    ConfigChamp('isDirect', 'Canal direct', type: 'bool'),
    ConfigChamp('isIntercession', 'Canal intercession', type: 'bool'),
    ConfigChamp('isEncrypted', 'Chiffré', type: 'bool'),
    ConfigChamp('isRestricted', 'Restreint', type: 'bool'),
    ConfigChamp('order', 'Ordre', type: 'nombre'),
  ]),
  'heroes': ConfigFormulaire([
    ConfigChamp('page', 'Page (landing, afrika, pasteur-kongo…)',
        type: 'select', options: kPagesHero, requis: true),
    ConfigChamp('kicker', 'Sur-titre doré'),
    ConfigChamp('title', 'Titre principal'),
    ConfigChamp('titleAccent', 'Partie dorée du titre'),
    ConfigChamp('titleSuffix', 'Texte après la partie dorée'),
    ConfigChamp('subtitle', 'Sous-titre', type: 'zone'),
    ConfigChamp('backgroundImage', 'Image de fond (URL ou data URL)'),
    ConfigChamp('ctaLabel', 'Bouton principal — libellé'),
    ConfigChamp('ctaHref', 'Bouton principal — lien'),
    ConfigChamp('cta2Label', 'Bouton secondaire — libellé'),
    ConfigChamp('cta2Href', 'Bouton secondaire — lien'),
  ]),
  'intercessionrequests': ConfigFormulaire([
    ConfigChamp('auteur', 'Auteur (nom complet)', requis: true),
    ConfigChamp('sujet', 'Sujet', requis: true),
    ConfigChamp('description', 'Description', type: 'zone', requis: true),
    ConfigChamp('categorie', 'Catégorie',
        type: 'select', options: kCategoriesIntercession, requis: true),
    ConfigChamp('isUrgent', 'Urgente', type: 'bool'),
    ConfigChamp('isPublic', 'Publique', type: 'bool'),
    ConfigChamp('statut', 'Statut',
        type: 'select', options: kStatutsIntercession, requis: true),
    ConfigChamp('pays', 'Pays'),
    ConfigChamp('ville', 'Ville'),
    ConfigChamp('telephone', 'Téléphone'),
    ConfigChamp('email', 'Email'),
    ConfigChamp('temoignageExaucement', 'Témoignage d\'exaucement',
        type: 'zone'),
  ]),
};

/// Formulaire UTILISATEUR — édition (role, vérification, coordonnées).
/// La CRÉATION passe par la route dédiée /admin/api/users/create-admin
/// (name, email, password ≥ 8, role, bio) — cf. ModalEditionEntite.
const ConfigFormulaire kFormulaireUtilisateur = ConfigFormulaire([
  ConfigChamp('name', 'Nom'),
  ConfigChamp('role', 'Rôle', type: 'select', options: kRolesUtilisateur),
  ConfigChamp('bio', 'Biographie', type: 'zone'),
  ConfigChamp('avatarUrl', 'URL de l\'avatar'),
  ConfigChamp('country', 'Pays'),
  ConfigChamp('city', 'Ville'),
  ConfigChamp('phone', 'Téléphone'),
  ConfigChamp('isVerified', 'Compte vérifié', type: 'bool'),
]);

/// Formulaire de création d'un compte staff (create-admin).
const ConfigFormulaire kFormulaireCreationAdmin = ConfigFormulaire([
  ConfigChamp('name', 'Nom', requis: true),
  ConfigChamp('email', 'Email', requis: true),
  ConfigChamp('password', 'Mot de passe (8 caractères minimum)',
      requis: true),
  ConfigChamp('role', 'Rôle',
      type: 'select',
      options: ['SUPER_ADMIN', 'ADMIN', 'MODERATOR', 'ANIMATOR', 'SECRETARY', 'TREASURER'],
      requis: true),
  ConfigChamp('bio', 'Biographie', type: 'zone'),
], creation: true);

/// Normalise les valeurs saisies avant envoi au serveur : chaîne vide →
/// null (Prisma n'accepte pas '' pour les champs optionnels typés), bool
/// déjà propre, nombre parsé, thème/comma pour Testimony.themes…
Map<String, dynamic> normaliserCorps(
    List<ConfigChamp> champs, Map<String, String> saisie) {
  final corps = <String, dynamic>{};
  for (final c in champs) {
    final brut = saisie[c.cle]?.trim() ?? '';
    switch (c.type) {
      case 'bool':
        corps[c.cle] = brut == 'true';
        break;
      case 'nombre':
        if (brut.isNotEmpty) corps[c.cle] = int.tryParse(brut) ?? 0;
        break;
      case 'date':
        if (brut.isNotEmpty) {
          // Le champ datetime local → ISO 8601 UTC (Prisma DateTime).
          final d = DateTime.tryParse(brut);
          if (d != null) corps[c.cle] = d.toUtc().toIso8601String();
        }
        break;
      default:
        if (brut.isNotEmpty) {
          // themes String[] : « sante, famille » → ['sante','famille']
          if (c.cle == 'themes') {
            corps[c.cle] = brut
                .split(',')
                .map((t) => t.trim())
                .where((t) => t.isNotEmpty)
                .toList();
          } else {
            corps[c.cle] = brut;
          }
        }
    }
  }
  return corps;
}
