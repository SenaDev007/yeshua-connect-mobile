/// ⭐ V2.29.8 — FORMULAIRES DE CRÉATION/ÉDITION PAR ENTITÉ (conformes web).
///
/// La route générique du back-office (`POST/PATCH /admin/api/[entity]`)
/// transmet le corps TEL QUEL à Prisma — les champs ci-dessous reproduisent
/// UN À UN les formulaires AdminForm du web (pages /admin/<entite>/new et
/// modals edit-*), dans le même ordre :
///  · type 'ref' : sélecteur alimenté par UNE AUTRE entité de la même API
///    (ex. servantId → liste /admin/api/servants, libellé shortName) —
///    comme le `type: "select"` du web alimenté par db.servant.findMany ;
///  · type 'select' : énums Prisma et options exactes du web
///    (RUBRIQUE_OPTIONS, statuts, types de canal, types de fête…) ;
///  · les champs booléens/nombres/dates correspondent aux checkbox/number/
///    datetime-local du web.
library;

/// Un champ de formulaire d'entité.
class ConfigChamp {
  final String cle; // nom Prisma exact (envoyé au serveur)
  final String label;
  final String type; // texte | zone | nombre | bool | select | ref | date
  final List<String> options; // pour select (valeurs exactes du web)
  final bool requis;
  /// Pour type 'ref' : entité dont charger les options via
  /// GET /admin/api/<refEntity> (même ENTITY_MAP que le web).
  final String refEntity;
  /// Pour type 'ref' : clé affichée dans le sélecteur (ex. shortName).
  final String refLabel;

  const ConfigChamp(
    this.cle,
    this.label, {
    this.type = 'texte',
    this.options = const [],
    this.requis = false,
    this.refEntity = '',
    this.refLabel = 'shortName',
  });
}

/// Configuration d'un formulaire d'entité (création + édition).
class ConfigFormulaire {
  final List<ConfigChamp> champs;
  /// true = la création est supportée en natif (sinon édition seule).
  final bool creation;
  const ConfigFormulaire(this.champs, {this.creation = true});
}

/// RUBRIQUE_OPTIONS du web (src/lib/video-rubrics.ts) — valeurs exactes,
/// chaîne vide = « Automatique (mots-clés du titre) ».
const List<String> kRubriquesVideo = [
  '',
  'Saint-Esprit réponds-moi',
  'Rhema du matin',
  'Rhema du soir',
  'Adoration',
  'Louanges',
  'Paroles & Exhortations',
  'Lives & Directs',
  'Prière & Délivrance',
  'Enseignements & Prédications',
  'Retraite spirituelle',
  'Témoignages & Visions',
  'Fêtes & Shabbat',
  'Discernement Spirituel',
  'Vie Pastorale',
  'Général Afrika',
  'Général Kongo',
];

/// Les énums Prisma / options du web, en valeurs exactes.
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
const kTypesFete = ['SPRING_FEAST', 'FALL_FEAST', 'SHABBAT', 'NEW_MOON', 'OTHER'];
const kCategoriesLivre = ['Enseignements', 'Témoignages', 'Biographie'];

/// Formulaires fidèles aux pages /new et modals edit-* du web.
const Map<String, ConfigFormulaire> kFormulairesEntites = {
  // /admin/servants/new (AdminForm) + edit-servant-modal (mêmes champs ;
  // pays attendu en MAJUSCULES côté web — hint du champ).
  'servants': ConfigFormulaire([
    ConfigChamp('code', 'Code unique (afrika, kongo…)', requis: true),
    ConfigChamp('fullName', 'Nom complet', requis: true),
    ConfigChamp('shortName', 'Nom court', requis: true),
    ConfigChamp('role', 'Rôle', requis: true),
    ConfigChamp('bio', 'Biographie', type: 'zone'),
    ConfigChamp('portraitUrl', 'URL du portrait'),
    ConfigChamp('isActive', 'Actif', type: 'bool'),
    ConfigChamp('pays', 'Pays (code ISO en majuscules : CI, FR…)'),
    ConfigChamp('ville', 'Ville'),
  ]),
  // /admin/biographies/new → BiographyAutoModal : servantId (sélecteur),
  // date, title, description, verset, photo, ordre.
  'biographies': ConfigFormulaire([
    ConfigChamp('servantId', 'Serviteur',
        type: 'ref', refEntity: 'servants', refLabel: 'shortName', requis: true),
    ConfigChamp('date', 'Date / période (« Enfance », « 2024-03 »…)',
        requis: true),
    ConfigChamp('title', 'Titre du jalon', requis: true),
    ConfigChamp('description', 'Récit', type: 'zone', requis: true),
    ConfigChamp('verseRef', 'Référence du verset'),
    ConfigChamp('verseText', 'Texte du verset', type: 'zone'),
    ConfigChamp('photoUrl', 'URL de la photo'),
    ConfigChamp('order', 'Ordre d\'affichage', type: 'nombre'),
  ]),
  // /admin/testimonies/new (AdminForm).
  'testimonies': ConfigFormulaire([
    ConfigChamp('servantId', 'Serviteur',
        type: 'ref', refEntity: 'servants', refLabel: 'shortName', requis: true),
    ConfigChamp('title', 'Titre', requis: true),
    ConfigChamp('short', 'Chapeau (résumé court)', type: 'zone'),
    ConfigChamp('content', 'Témoignage complet', type: 'zone'),
    ConfigChamp('themes', 'Thèmes (séparés par des virgules)'),
    ConfigChamp('bookRef', 'Référence biblique'),
    ConfigChamp('readingTime', 'Temps de lecture'),
    ConfigChamp('status', 'Statut',
        type: 'select', options: kStatutsTemoignage, requis: true),
  ]),
  // /admin/teachings/new (AdminForm).
  'teachings': ConfigFormulaire([
    ConfigChamp('servantId', 'Serviteur',
        type: 'ref', refEntity: 'servants', refLabel: 'shortName', requis: true),
    ConfigChamp('title', 'Titre', requis: true),
    ConfigChamp('excerpt', 'Extrait', type: 'zone'),
    ConfigChamp('content', 'Contenu', type: 'zone'),
    ConfigChamp('theme', 'Thème (Prière, Prophétie…)'),
    ConfigChamp('book', 'Livre biblique (Genèse…)'),
    ConfigChamp('level', 'Niveau',
        type: 'select', options: kNiveauxEnseignement, requis: true),
    ConfigChamp('readingTime', 'Temps de lecture'),
    ConfigChamp('pdfUrl', 'URL PDF (optionnel)'),
  ]),
  // /admin/videos/new (AdminForm) — ordre et champs du web, y compris
  // hlsUrl, vues initiales et « En direct maintenant ».
  'videos': ConfigFormulaire([
    ConfigChamp('servantId', 'Serviteur',
        type: 'ref', refEntity: 'servants', refLabel: 'shortName', requis: true),
    ConfigChamp('category', 'Rubrique',
        type: 'select', options: kRubriquesVideo),
    ConfigChamp('title', 'Titre', requis: true),
    ConfigChamp('description', 'Description', type: 'zone'),
    ConfigChamp('duration', 'Durée (1:24:30 ou EN DIRECT)'),
    ConfigChamp('videoUrl', 'URL vidéo (https://…)'),
    ConfigChamp('hlsUrl', 'URL HLS (streaming)'),
    ConfigChamp('thumbnailUrl', 'Miniature de la vidéo (URL)'),
    ConfigChamp('views', 'Vues initiales', type: 'nombre'),
    ConfigChamp('isLive', 'En direct maintenant', type: 'bool'),
  ]),
  // /admin/lives/new (AdminForm) — rtmpUrl/hlsUrl/instagramUrl inclus.
  'lives': ConfigFormulaire([
    ConfigChamp('servantId', 'Serviteur',
        type: 'ref', refEntity: 'servants', refLabel: 'shortName', requis: true),
    ConfigChamp('category', 'Rubrique',
        type: 'select', options: kRubriquesVideo),
    ConfigChamp('title', 'Titre du direct', requis: true),
    ConfigChamp('description', 'Description', type: 'zone'),
    ConfigChamp('scheduledAt', 'Date et heure programmées',
        type: 'date', requis: true),
    ConfigChamp('status', 'Statut',
        type: 'select', options: kStatutsLive, requis: true),
    ConfigChamp('rtmpUrl', 'URL RTMP entrant'),
    ConfigChamp('hlsUrl', 'URL HLS sortant'),
    ConfigChamp('youtubeUrl', 'URL YouTube'),
    ConfigChamp('facebookUrl', 'URL Facebook'),
    ConfigChamp('tiktokUrl', 'URL TikTok'),
    ConfigChamp('instagramUrl', 'URL Instagram'),
    ConfigChamp('thumbnailUrl', 'URL de la miniature'),
  ]),
  // channel-form-modal.tsx — ordre du web + canaux directs/intercession.
  'channels': ConfigFormulaire([
    ConfigChamp('communityId', 'Communauté',
        type: 'ref', refEntity: 'communities', refLabel: 'name', requis: true),
    ConfigChamp('name', 'Nom du canal', requis: true),
    ConfigChamp('description', 'Description', type: 'zone'),
    ConfigChamp('type', 'Type',
        type: 'select', options: kTypesCanal, requis: true),
    ConfigChamp('isEncrypted', 'Chiffré', type: 'bool'),
    ConfigChamp('isRestricted', 'Restreint', type: 'bool'),
    ConfigChamp('order', 'Ordre', type: 'nombre'),
    ConfigChamp('avatarUrl', 'URL de l\'avatar'),
    ConfigChamp('videoMode', 'Mode vidéo', type: 'bool'),
    ConfigChamp('isDirect', 'Canal direct', type: 'bool'),
    ConfigChamp('isIntercession', 'Canal intercession', type: 'bool'),
  ]),
  // /admin/heroes (heroes-admin-client : POST { page, ...body }, PATCH).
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
  // /admin/intercession (intercession-actions : PATCH du statut).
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
  // /admin/calendar/new (AdminForm) — Calendrier liturgique.
  'calendar': ConfigFormulaire([
    ConfigChamp('name', 'Nom (translittération)', requis: true),
    ConfigChamp('nameFr', 'Nom en français', requis: true),
    ConfigChamp('nameHe', 'Nom en hébreu (optionnel)'),
    ConfigChamp('type', 'Type',
        type: 'select', options: kTypesFete, requis: true),
    ConfigChamp('description', 'Description', type: 'zone'),
    ConfigChamp('startDate', 'Début', type: 'date', requis: true),
    ConfigChamp('endDate', 'Date de fin (optionnel)', type: 'date'),
    ConfigChamp('color', 'Couleur (hex : #C9A227)'),
    ConfigChamp('isShabbat', 'Marquer comme shabbat', type: 'bool'),
  ]),
  // Bibliothèque (bibliotheque-admin-client : FORM_VIDE exact, POST/PATCH
  // /admin/api/books + DELETE /admin/api/books/[id]).
  'books': ConfigFormulaire([
    ConfigChamp('title', 'Titre', requis: true),
    ConfigChamp('author', 'Auteur'),
    ConfigChamp('description', 'Description', type: 'zone'),
    ConfigChamp('category', 'Catégorie',
        type: 'select', options: kCategoriesLivre),
    ConfigChamp('coverUrl', 'URL de la couverture'),
    ConfigChamp('fileUrl', 'URL du fichier PDF', requis: true),
    ConfigChamp('pageCount', 'Nombre de pages', type: 'nombre'),
    ConfigChamp('language', 'Langue'),
    ConfigChamp('publishedYear', 'Année de publication', type: 'nombre'),
    ConfigChamp('isbn', 'ISBN'),
    ConfigChamp('editeur', 'Éditeur'),
    ConfigChamp('tags', 'Tags (séparés par des virgules)'),
  ]),
};

/// Formulaire UTILISATEUR — STRICTEMENT le modal edit-user-modal.tsx :
/// PATCH /admin/api/users/[id] { role, isVerified, avatarUrl (si changé) }.
const ConfigFormulaire kFormulaireUtilisateur = ConfigFormulaire([
  ConfigChamp('role', 'Rôle', type: 'select', options: kRolesUtilisateur),
  ConfigChamp('isVerified', 'Compte vérifié', type: 'bool'),
  ConfigChamp('avatarUrl', 'URL de l\'avatar'),
], creation: false);

/// Formulaire de création d'un compte admin (web : /admin/users/new via
/// /admin/api/users/create-admin ; password ≥ 8).
const ConfigFormulaire kFormulaireCreationAdmin = ConfigFormulaire([
  ConfigChamp('name', 'Nom', requis: true),
  ConfigChamp('email', 'Email', requis: true),
  ConfigChamp('password', 'Mot de passe (8 caractères minimum)', requis: true),
  ConfigChamp('role', 'Rôle',
      type: 'select',
      options: ['SUPER_ADMIN', 'ADMIN', 'MODERATOR', 'ANIMATOR', 'SECRETARY', 'TREASURER'],
      requis: true),
  ConfigChamp('bio', 'Biographie', type: 'zone'),
], creation: true);

/// Normalise les valeurs saisies avant envoi au serveur : chaîne vide →
/// absent (Prisma n'accepte pas '' pour les champs optionnels typés),
/// booléen propre, nombre parsé, date ISO 8601 UTC, themes/tags en tableau.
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
          final d = DateTime.tryParse(brut);
          if (d != null) corps[c.cle] = d.toUtc().toIso8601String();
        }
        break;
      default:
        if (brut.isNotEmpty) {
          if (c.cle == 'themes' || c.cle == 'tags') {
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
