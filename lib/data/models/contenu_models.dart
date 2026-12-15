/// ⭐ V2.0 — MODÈLES DU CONTENU PUBLIC (miroir de `GET /api/app/sync`).
///
/// Chaque modèle est le reflet EXACT du JSON renvoyé par la route de
/// synchronisation unifiée du backend (web V4.12). Les instances vivent
/// principalement dans la base SQLite locale (`DbLocal`) : elles sont
/// parsées une fois à la synchronisation puis servies hors ligne.
///
/// Sources côté web :
///   · serviteurs  → table Servant + frises Biography + photos profil
///   · héros       → table HeroSection (back-office /admin/heroes)
///   · témoignages → Testimony (statut CONFIRMED)
///   · enseignements → Teaching
///   · vidéos      → Video (même format que /api/videos : likes, vues…)
///   · vies transformées → CroyantTestimony (statut « publie »)
///   · annonces    → MinistryAnnouncement (secrétariat, publiées)
///   · lives       → LiveStream (EN COURS + programmés)
library;

// ═══════════════════════════════════════════════════════════════════
//  SERVITEURS
// ═══════════════════════════════════════════════════════════════════

/// Jalon de la frise chronologique d'un serviteur (module Biographies).
class JalonBiographique {
  final String id;
  final String date;
  final String titre;
  final String description;
  final String versetRef;
  final String versetTexte;
  final String photoUrl;
  final int ordre;

  const JalonBiographique({
    required this.id,
    required this.date,
    required this.titre,
    required this.description,
    this.versetRef = '',
    this.versetTexte = '',
    this.photoUrl = '',
    this.ordre = 0,
  });

  factory JalonBiographique.fromJson(Map<String, dynamic> json) =>
      JalonBiographique(
        id: json['id'] as String? ?? '',
        date: json['date'] as String? ?? '',
        titre: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        versetRef: json['verseRef'] as String? ?? '',
        versetTexte: json['verseText'] as String? ?? '',
        photoUrl: json['photoUrl'] as String? ?? '',
        ordre: (json['order'] as num?)?.toInt() ?? 0,
      );
}

/// Serviteur de Dieu (Afrika / Pasteur Kongo).
class ServiteurModele {
  final String id;
  final String code; // "afrika" | "kongo"
  final String nomComplet;
  final String nomCourt;
  final String role;
  final String bio;
  final String portraitUrl;
  final String photo;
  final String pays;
  final String ville;
  final List<JalonBiographique> biographies;

  const ServiteurModele({
    required this.id,
    required this.code,
    required this.nomComplet,
    required this.nomCourt,
    required this.role,
    required this.bio,
    this.portraitUrl = '',
    this.photo = '',
    this.pays = '',
    this.ville = '',
    this.biographies = const [],
  });

  /// Photo effective : photo de profil du module /admin/servants en
  /// priorité, sinon le portrait historique (même règle que le web).
  String get photoEffective => photo.isNotEmpty ? photo : portraitUrl;

  factory ServiteurModele.fromJson(Map<String, dynamic> json) =>
      ServiteurModele(
        id: json['id'] as String? ?? '',
        code: json['code'] as String? ?? '',
        nomComplet: json['fullName'] as String? ?? '',
        nomCourt: json['shortName'] as String? ?? '',
        role: json['role'] as String? ?? '',
        bio: json['bio'] as String? ?? '',
        portraitUrl: json['portraitUrl'] as String? ?? '',
        photo: json['photo'] as String? ?? '',
        pays: json['pays'] as String? ?? '',
        ville: json['ville'] as String? ?? '',
        biographies: (json['biographies'] as List<dynamic>? ?? [])
            .map((j) => JalonBiographique.fromJson(j as Map<String, dynamic>))
            .toList(),
      );
}

// ═══════════════════════════════════════════════════════════════════
//  TÉMOIGNAGES & ENSEIGNEMENTS
// ═══════════════════════════════════════════════════════════════════

class TemoignageModele {
  final String id;
  final String titre;
  final String resume;
  final String contenu;
  final List<String> themes;
  final String referenceLivre;
  final String tempsLecture;
  final String publieLe;
  final String serviteur;
  final String nomServiteur;

  const TemoignageModele({
    required this.id,
    required this.titre,
    required this.resume,
    required this.contenu,
    this.themes = const [],
    this.referenceLivre = '',
    this.tempsLecture = '',
    this.publieLe = '',
    this.serviteur = '',
    this.nomServiteur = '',
  });

  factory TemoignageModele.fromJson(Map<String, dynamic> json) =>
      TemoignageModele(
        id: json['id'] as String? ?? '',
        titre: json['title'] as String? ?? '',
        resume: json['short'] as String? ?? '',
        contenu: json['content'] as String? ?? '',
        themes: (json['themes'] as List<dynamic>? ?? [])
            .map((t) => t as String)
            .toList(),
        referenceLivre: json['bookRef'] as String? ?? '',
        tempsLecture: json['readingTime'] as String? ?? '',
        publieLe: json['publishedAt'] as String? ?? '',
        serviteur: json['servant'] as String? ?? '',
        nomServiteur: json['servantName'] as String? ?? '',
      );
}

class EnseignementModele {
  final String id;
  final String titre;
  final String extrait;
  final String contenu;
  final String theme;
  final String livre;
  final String niveau;
  final String tempsLecture;
  final String pdfUrl;
  final String publieLe;
  final String serviteur;
  final String nomServiteur;

  const EnseignementModele({
    required this.id,
    required this.titre,
    required this.extrait,
    required this.contenu,
    this.theme = '',
    this.livre = '',
    this.niveau = '',
    this.tempsLecture = '',
    this.pdfUrl = '',
    this.publieLe = '',
    this.serviteur = '',
    this.nomServiteur = '',
  });

  factory EnseignementModele.fromJson(Map<String, dynamic> json) =>
      EnseignementModele(
        id: json['id'] as String? ?? '',
        titre: json['title'] as String? ?? '',
        extrait: json['excerpt'] as String? ?? '',
        contenu: json['content'] as String? ?? '',
        theme: json['theme'] as String? ?? '',
        livre: json['book'] as String? ?? '',
        niveau: (json['level'] as String? ?? '').toLowerCase(),
        tempsLecture: json['readingTime'] as String? ?? '',
        pdfUrl: json['pdfUrl'] as String? ?? '',
        publieLe: json['publishedAt'] as String? ?? '',
        serviteur: json['servant'] as String? ?? '',
        nomServiteur: json['servantName'] as String? ?? '',
      );
}

// ═══════════════════════════════════════════════════════════════════
//  VIDÉOS (même format que /api/videos)
// ═══════════════════════════════════════════════════════════════════

class VideoModele {
  final String id;
  final String youtubeId;
  final String tiktokId;
  final String? videoUrl;
  final String? tiktokMp4Url;
  final String? hlsUrl;
  final String titre;
  final String description;
  final String duree;
  final int vues;
  final int likes;
  final String publieLe;
  final String categorie;
  final bool estRubrique;
  final String serviteur;
  final String nomServiteur;
  final String miniatureUrl;
  final bool estLive;

  const VideoModele({
    required this.id,
    required this.titre,
    this.youtubeId = '',
    this.tiktokId = '',
    this.videoUrl,
    this.tiktokMp4Url,
    this.hlsUrl,
    this.description = '',
    this.duree = '',
    this.vues = 0,
    this.likes = 0,
    this.publieLe = '',
    this.categorie = '',
    this.estRubrique = false,
    this.serviteur = '',
    this.nomServiteur = '',
    this.miniatureUrl = '',
    this.estLive = false,
  });

  /// URL de lecture directe exploitable par le lecteur NATIF de l'app
  /// (copie R2 TikTok, MP4 hébergé, HLS) — une URL brute YouTube/TikTok
  /// (page watch, lien court…) n'en fait PAS partie : elle exige le
  /// lecteur web embarqué (iframe officielle).
  String? get urlLectureDirecte {
    final u = tiktokMp4Url ?? videoUrl ?? hlsUrl;
    if (u == null || u.isEmpty) return null;
    if (u.contains('youtube.com/') ||
        u.contains('youtu.be/') ||
        u.contains('tiktok.com/')) {
      return null;
    }
    return u;
  }

  /// Vrai si lisible DANS l'app — la lecture exige Internet (choix
  /// assumé du pasteur). Toute vidéo possédant notre copie MP4 (y
  /// compris les TikTok répliqués sur R2) joue dans le lecteur natif.
  bool get lisibleDansLapp => urlLectureDirecte != null;

  /// ⭐ V2.7 — SCISION ENSEIGNEMENTS ↔ ADORATION & LOUANGES (miroir de
  /// `estCategorieAdoration` du web, src/lib/video-rubrics.ts V3.79) :
  /// les chants d'Afrika des catégories « Adoration » / « Louanges »
  /// vivent UNIQUEMENT sur la page dédiée Adoration & Louanges — jamais
  /// dans la médiathèque Vidéos & Lives (enseignements vidéo et direct),
  /// et réciproquement.
  bool get estChantAdoration =>
      categorie == 'Adoration' || categorie == 'Louanges';

  factory VideoModele.fromJson(Map<String, dynamic> json) => VideoModele(
        id: json['id'] as String? ?? '',
        youtubeId: json['youtubeId'] as String? ?? '',
        tiktokId: json['tiktokId'] as String? ?? '',
        videoUrl: json['videoUrl'] as String?,
        tiktokMp4Url: json['tiktokMp4Url'] as String?,
        hlsUrl: json['hlsUrl'] as String?,
        titre: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        duree: json['duration'] as String? ?? '',
        vues: (json['views'] as num?)?.toInt() ?? 0,
        likes: (json['likes'] as num?)?.toInt() ?? 0,
        publieLe: json['publishedAt'] as String? ?? '',
        categorie: json['category'] as String? ?? '',
        estRubrique: json['isRubric'] as bool? ?? false,
        serviteur: json['servant'] as String? ?? '',
        nomServiteur: json['servantName'] as String? ?? '',
        miniatureUrl: json['thumbnailUrl'] as String? ?? '',
        estLive: json['isLive'] as bool? ?? false,
      );
}

// ═══════════════════════════════════════════════════════════════════
//  VIES TRANSFORMÉES · ANNONCES · LIVES
// ═══════════════════════════════════════════════════════════════════

/// Témoignage d'un croyant (« Vies transformées » — validé par un super
/// admin avant publication ; aucune donnée personnelle exposée).
class VieTransformeeModele {
  final String id;
  final String nom;
  final String pays;
  final String ville;
  final String profession;
  final String eglise;
  final String categorie;
  final String titre;
  final String contenu;
  final String publieLe;

  const VieTransformeeModele({
    required this.id,
    required this.nom,
    required this.titre,
    required this.contenu,
    this.pays = '',
    this.ville = '',
    this.profession = '',
    this.eglise = '',
    this.categorie = '',
    this.publieLe = '',
  });

  factory VieTransformeeModele.fromJson(Map<String, dynamic> json) =>
      VieTransformeeModele(
        id: json['id'] as String? ?? '',
        nom: json['nom'] as String? ?? '',
        pays: json['pays'] as String? ?? '',
        ville: json['ville'] as String? ?? '',
        profession: json['profession'] as String? ?? '',
        eglise: json['eglise'] as String? ?? '',
        categorie: json['categorie'] as String? ?? '',
        titre: json['titre'] as String? ?? '',
        contenu: json['contenu'] as String? ?? '',
        publieLe: json['publishedAt'] as String? ?? '',
      );
}

/// Publication du ministère (secrétariat) — ⭐ V2.18.8 : ANNONCE ou
/// ACTUALITÉ (back-office « rédaction », même source que le site web).
/// Champs média complets : image de couverture, VIDÉO (annonces vidéo
/// uploadées du back-office → stockage GitHub), chapeau, auteur affiché,
/// mise en avant — alimentés par /api/app/sync (web V4.53).
class AnnonceMinistereModele {
  final String id;
  final String titre;
  final String contenu;
  final String categorie; // generale | live | evenement | urgence
  final String publieLe;

  /// ⭐ V2.18.8 — type de publication : « annonce » (défaut, anciens
  /// bundles) ou « actualite ». Une seule table côté serveur, deux types.
  final String type;

  /// Chapeau rédactionnel (sous-titre affiché sous le titre).
  final String chapeau;

  /// Image de couverture (stockage GitHub du ministère).
  final String imageUrl;

  /// Fichier vidéo de la publication (annonces vidéo) — stockage GitHub.
  final String videoUrl;

  /// Nom de l'auteur affiché (style média : « Secrétariat du Mouvement »).
  final String auteur;

  /// Mise en avant : passe en tête du registre et du bandeau d'accueil.
  final bool aLaUne;

  const AnnonceMinistereModele({
    required this.id,
    required this.titre,
    required this.contenu,
    this.categorie = 'generale',
    this.publieLe = '',
    this.type = 'annonce',
    this.chapeau = '',
    this.imageUrl = '',
    this.videoUrl = '',
    this.auteur = '',
    this.aLaUne = false,
  });

  factory AnnonceMinistereModele.fromJson(Map<String, dynamic> json) =>
      AnnonceMinistereModele(
        id: json['id'] as String? ?? '',
        titre: json['title'] as String? ?? '',
        contenu: json['content'] as String? ?? '',
        categorie: json['category'] as String? ?? 'generale',
        publieLe: json['publishedAt'] as String? ?? '',
        type: json['type'] as String? ?? 'annonce',
        chapeau: json['lead'] as String? ?? '',
        imageUrl: json['imageUrl'] as String? ?? '',
        videoUrl: json['videoUrl'] as String? ?? '',
        auteur: json['authorName'] as String? ?? '',
        aLaUne: json['isFeatured'] == true,
      );

  bool get estUrgente => categorie == 'urgence';

  /// ⭐ V2.18.8 — est-ce une ACTUALITÉ (et non une annonce classique) ?
  bool get estActualite => type == 'actualite';

  /// Date de publication parsée (null si absente ou illisible).
  DateTime? get datePublication => DateTime.tryParse(publieLe);
}

/// ⭐ V2.29.13 — TRI PROFESSIONNEL DES PUBLICATIONS (parité web V4.58,
/// directive du pasteur : « lorsqu'on fait une annonce, la dernière annonce
/// ou la dernière actualité doit être vue en premier ; à la une et urgent
/// doivent JOUER leur rôle ») :
///   · 1re zone — MISE EN AVANT TEMPORAIRE (48 h) : les URGENTES
///     (catégorie « urgence ») puis les À LA UNE (aLaUne) publiées depuis
///     moins de 48 h, date décroissante dans chaque groupe ;
///   · 2de zone — TOUT LE RESTE, date décroissante : la dernière
///     publication est TOUJOURS la première vue.
/// Après 48 h, une mise en avant retombe dans le fil chronologique :
/// aucune vieille « une » ne masque plus une publication fraîche (avant,
/// un vieux « à la une » épinglé repoussait toute nouvelle annonce en
/// deuxième position). Partagé par la page Annonces et le bandeau d'accueil.
const DureeMiseAvantPublication = Duration(hours: 48);

int trierPublicationsMinistere(
    AnnonceMinistereModele a, AnnonceMinistereModele b) {
  final maintenant = DateTime.now();
  int rang(AnnonceMinistereModele p) {
    final date = p.datePublication;
    if (date == null) return 3;
    final age = maintenant.difference(date);
    if (age.isNegative || age >= DureeMiseAvantPublication) return 3;
    if (p.estUrgente) return 0;
    if (p.aLaUne) return 1;
    return 2;
  }

  final rangA = rang(a);
  final rangB = rang(b);
  if (rangA != rangB) return rangA - rangB;
  return b.publieLe.compareTo(a.publieLe);
}

/// ⭐ V2.18.9 — PHOTO DE LA GALERIE du ministère (web V4.54) : chaque
/// photo porte SON TEXTE ACCOMPAGNANT (légende) paramétré au back-office
/// au moment de l'ajout — « les photos défilent chaque 5 secondes avec
/// des textes qui accompagnent » (directive du pasteur). Source unique :
/// bundle /api/app/sync (clé « galerie »), même registre que le site.
class PhotoGalerieModele {
  final String id;
  final String imageUrl;
  final String titre;
  final String legende;
  final int ordre;

  const PhotoGalerieModele({
    required this.id,
    required this.imageUrl,
    this.titre = '',
    this.legende = '',
    this.ordre = 0,
  });

  factory PhotoGalerieModele.fromJson(Map<String, dynamic> json) =>
      PhotoGalerieModele(
        id: json['id'] as String? ?? '',
        imageUrl: json['imageUrl'] as String? ?? '',
        titre: json['titre'] as String? ?? '',
        legende: json['legende'] as String? ?? '',
        ordre: json['ordre'] is num ? (json['ordre'] as num).toInt() : 0,
      );
}

/// ⭐ V2.18.9 — CONTACT DE DON (web V4.54) : nom + numéro WhatsApp —
/// ÉDITABLES au back-office (/admin/parametres → SiteSetting). La page
/// Contribuer du mobile affiche ces contacts ; plus jamais codés en dur.
class ContactDonModele {
  final String nom;
  final String telephone;

  const ContactDonModele({this.nom = '', this.telephone = ''});

  factory ContactDonModele.fromJson(Map<String, dynamic> json) =>
      ContactDonModele(
        nom: json['nom'] as String? ?? '',
        telephone: json['telephone'] as String? ?? '',
      );

  /// Lien WhatsApp (wa.me) — chiffres seuls ; null si trop court.
  String? get lienWa {
    final chiffres = telephone.replaceAll(RegExp(r'\D'), '');
    return chiffres.length >= 6 ? 'https://wa.me/$chiffres' : null;
  }
}

/// Les deux contacts de don (Sœur Reine / Sœur Afrika). Défauts = affiche
/// officielle « DONATION » — utilisés si le bundle n'a pas encore la clé
/// « contacts » (ancienne version web) ou si un contact est vide.
class ContactsDonModele {
  final ContactDonModele reine;
  final ContactDonModele afrika;

  const ContactsDonModele({
    this.reine = const ContactDonModele(
      nom: 'Sœur Reine',
      telephone: '+225 07 88 88 03 53',
    ),
    this.afrika = const ContactDonModele(
      nom: 'Sœur Afrika',
      telephone: '+225 01 42 76 20 17',
    ),
  });

  factory ContactsDonModele.fromJson(Map<String, dynamic> json) {
    final defauts = const ContactsDonModele();
    final contact = (dynamic v, ContactDonModele defaut) {
      if (v is! Map) return defaut;
      final c = ContactDonModele.fromJson(Map<String, dynamic>.from(v));
      return c.telephone.isEmpty ? defaut : c;
    };
    return ContactsDonModele(
      reine: contact(json['reine'], defauts.reine),
      afrika: contact(json['afrika'], defauts.afrika),
    );
  }

  /// Les deux contacts sous forme de liste (cartes de la page Contribuer).
  List<ContactDonModele> get tous => [reine, afrika];
}

/// ⭐ V2.19.0 — PHOTO DE LA COMMUNAUTÉ (web V4.55) : les photos de la
/// section « Communauté » du site DÉFILENT et BASCULENT avec leur
/// libellé — paramétrées au back-office (/admin/communaute). Source
/// unique : bundle /api/app/sync (clé « communaute »).
class PhotoCommunauteModele {
  final String id;
  final String imageUrl;
  final String libelle;
  final int ordre;

  const PhotoCommunauteModele({
    required this.id,
    required this.imageUrl,
    this.libelle = '',
    this.ordre = 0,
  });

  factory PhotoCommunauteModele.fromJson(Map<String, dynamic> json) =>
      PhotoCommunauteModele(
        id: json['id'] as String? ?? '',
        imageUrl: json['imageUrl'] as String? ?? '',
        libelle: json['libelle'] as String? ?? '',
        ordre: json['ordre'] is num ? (json['ordre'] as num).toInt() : 0,
      );
}

/// Live programmé à venir.
class LiveAVenirModele {
  final String id;
  final String titre;
  final String nomServiteur;
  final DateTime? programmeLe;
  final String miniatureUrl;

  const LiveAVenirModele({
    required this.id,
    required this.titre,
    this.nomServiteur = '',
    this.programmeLe,
    this.miniatureUrl = '',
  });

  factory LiveAVenirModele.fromJson(Map<String, dynamic> json) =>
      LiveAVenirModele(
        id: json['id'] as String? ?? '',
        titre: json['title'] as String? ?? '',
        nomServiteur: json['servantName'] as String? ?? '',
        programmeLe: DateTime.tryParse(json['scheduledAt'] as String? ?? ''),
        miniatureUrl: json['thumbnailUrl'] as String? ?? '',
      );
}

/// Live EN COURS (bandeau DIRECT de l'accueil).
class LiveEnCoursModele {
  final String id;
  final String titre;
  final String nomServiteur;
  final String youtubeUrl;
  final String hlsUrl;
  final DateTime? demarreLe;

  const LiveEnCoursModele({
    required this.id,
    required this.titre,
    this.nomServiteur = '',
    this.youtubeUrl = '',
    this.hlsUrl = '',
    this.demarreLe,
  });

  factory LiveEnCoursModele.fromJson(Map<String, dynamic> json) =>
      LiveEnCoursModele(
        id: json['id'] as String? ?? '',
        titre: json['title'] as String? ?? '',
        nomServiteur: json['servantName'] as String? ?? '',
        youtubeUrl: json['youtubeUrl'] as String? ?? '',
        hlsUrl: json['hlsUrl'] as String? ?? '',
        demarreLe: DateTime.tryParse(json['startedAt'] as String? ?? ''),
      );
}

// ═══════════════════════════════════════════════════════════════════
//  SECTION HERO (bannières paramétrables du back-office)
// ═══════════════════════════════════════════════════════════════════

/// Configuration d'une bannière de page (table HeroSection, module
/// /admin/heroes du back-office — textes + image + boutons).
class HeroConfigModele {
  final String page;
  final String kicker;
  final String titre;
  final String accentTitre;
  final String suffixeTitre;
  final String sousTitre;
  final String imageDeFond;
  final String ctaLabel;
  final String ctaHref;
  final String cta2Label;
  final String cta2Href;
  final Map<String, dynamic> data;

  const HeroConfigModele({
    required this.page,
    this.kicker = '',
    this.titre = '',
    this.accentTitre = '',
    this.suffixeTitre = '',
    this.sousTitre = '',
    this.imageDeFond = '',
    this.ctaLabel = '',
    this.ctaHref = '',
    this.cta2Label = '',
    this.cta2Href = '',
    this.data = const {},
  });

  /// Titre complet (accent en or + suffixe) : « <titre> <accent> <suffixe> ».
  String get titreComplet {
    final parties = <String>[
      if (titre.isNotEmpty) titre,
      if (accentTitre.isNotEmpty) accentTitre,
      if (suffixeTitre.isNotEmpty) suffixeTitre,
    ];
    return parties.join(' ');
  }

  factory HeroConfigModele.fromJson(String page, Map<String, dynamic> json) =>
      HeroConfigModele(
        page: json['page'] as String? ?? page,
        kicker: json['kicker'] as String? ?? '',
        titre: json['title'] as String? ?? '',
        accentTitre: json['titleAccent'] as String? ?? '',
        suffixeTitre: json['titleSuffix'] as String? ?? '',
        sousTitre: json['subtitle'] as String? ?? '',
        imageDeFond: json['backgroundImage'] as String? ?? '',
        ctaLabel: json['ctaLabel'] as String? ?? '',
        ctaHref: json['ctaHref'] as String? ?? '',
        cta2Label: json['cta2Label'] as String? ?? '',
        cta2Href: json['cta2Href'] as String? ?? '',
        data: (json['data'] as Map<String, dynamic>? ?? {})
            .cast<String, dynamic>(),
      );
}

// ═══════════════════════════════════════════════════════════════════
//  ÉTAT DE SYNCHRONISATION (snapshot complet)
// ═══════════════════════════════════════════════════════════════════

/// ⭐ V2.4 — DISPERSÉ POSITIONNÉ : un membre exact sur la carte mondiale
/// (miroir de `disperses.membres` de /api/app/sync V4.14 — positions
/// arrondies à 0.1° côté serveur, même anonymat que la carte web).
class MembreDisperseModele {
  final String id;
  final String pseudonyme;
  final String pays;
  final String ville;
  final double latitude;
  final double longitude;
  final String langue;

  /// Niveau spirituel : pasteur | disciple | croyant | chercheur.
  final String niveau;
  final String message;

  const MembreDisperseModele({
    required this.id,
    required this.pseudonyme,
    required this.pays,
    this.ville = '',
    required this.latitude,
    required this.longitude,
    this.langue = '',
    this.niveau = 'chercheur',
    this.message = '',
  });

  factory MembreDisperseModele.fromJson(Map<String, dynamic> json) =>
      MembreDisperseModele(
        id: json['id'] as String? ?? '',
        pseudonyme: json['pseudonyme'] as String? ?? 'Membre',
        pays: json['pays'] as String? ?? '',
        ville: json['ville'] as String? ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
        langue: json['langue'] as String? ?? '',
        niveau: json['niveau'] as String? ?? 'chercheur',
        message: json['message'] as String? ?? '',
      );
}

/// Couleur (ARGB) du niveau spirituel — mêmes teintes que la carte web
/// (NIVEAU_COULEURS de carte-disperses.tsx). Entiers purs : ce fichier de
/// modèles ne dépend pas de Flutter (Color(x) côté rendu).
const couleursNiveauDisperse = <String, int>{
  'pasteur': 0xFFC9A227,
  'disciple': 0xFF8C5FA8,
  'croyant': 0xFF5B7052,
  'chercheur': 0xFF8A8378,
};

/// Libellé français du niveau spirituel (NIVEAU_LABELS web).
const libellesNiveauDisperse = <String, String>{
  'pasteur': 'Pasteur',
  'disciple': 'Disciple',
  'croyant': 'Croyant',
  'chercheur': 'Chercheur',
};

/// Photo figée de TOUT le contenu local — ce que voient les écrans.
class ContenuState {
  final List<ServiteurModele> serviteurs;
  final Map<String, HeroConfigModele> heroes;
  final List<TemoignageModele> temoignages;
  final List<EnseignementModele> enseignements;
  final List<VideoModele> videos;
  final List<VieTransformeeModele> viesTransformees;
  final List<AnnonceMinistereModele> annonces;

  /// ⭐ V2.18.9 — photos de la GALERIE du ministère (web V4.54) : slide
  /// Hero du site, carrousel d'accueil et écran galerie — même source.
  final List<PhotoGalerieModele> galerie;

  /// ⭐ V2.18.9 — contacts de don éditables (/admin/parametres) : la page
  /// Contribuer affiche ces numéros — plus jamais codés en dur.
  final ContactsDonModele contacts;

  /// ⭐ V2.19.0 — AFFICHE « DONATION » éditable (/admin/parametres →
  /// SiteSetting) : la page Contribuer affiche cette image — repli =
  /// affiche officielle embarquée.
  final String afficheDonation;

  /// ⭐ V2.19.0 — photos de la COMMUNAUTÉ (web V4.55) : carrousel
  /// d'accueil — photos qui basculent avec leur libellé.
  final List<PhotoCommunauteModele> communaute;
  final LiveEnCoursModele? liveEnCours;
  final List<LiveAVenirModele> livesAVenir;
  final int dispersesTotal;
  final Map<String, int> dispersesParPays;

  /// ⭐ V2.4 — membres positionnés (carte précise : zoom + courbes +
  /// épingles par membre, comme le site web).
  final List<MembreDisperseModele> dispersesMembres;

  /// ⭐ V2.4 — VRAI pendant une synchronisation en cours (indicateur de
  /// chargement visible sur l'accueil et le menu, plus jamais d'écran
  /// figé sans explication).
  final bool enCours;

  /// Dernière synchronisation réussie (null = jamais synchronisé →
  /// l'app n'a encore AUCUN contenu local).
  final DateTime? synchroniseLe;

  const ContenuState({
    this.serviteurs = const [],
    this.heroes = const {},
    this.temoignages = const [],
    this.enseignements = const [],
    this.videos = const [],
    this.viesTransformees = const [],
    this.annonces = const [],
    this.galerie = const [],
    this.contacts = const ContactsDonModele(),
    this.afficheDonation = '',
    this.communaute = const [],
    this.liveEnCours,
    this.livesAVenir = const [],
    this.dispersesTotal = 0,
    this.dispersesParPays = const {},
    this.dispersesMembres = const [],
    this.enCours = false,
    this.synchroniseLe,
  });

  bool get jamaisSynchronise => synchroniseLe == null;

  HeroConfigModele hero(String page) =>
      heroes[page] ?? HeroConfigModele(page: page);

  ContenuState copyWith({
    List<ServiteurModele>? serviteurs,
    Map<String, HeroConfigModele>? heroes,
    List<TemoignageModele>? temoignages,
    List<EnseignementModele>? enseignements,
    List<VideoModele>? videos,
    List<VieTransformeeModele>? viesTransformees,
    List<AnnonceMinistereModele>? annonces,
    List<PhotoGalerieModele>? galerie,
    ContactsDonModele? contacts,
    String? afficheDonation,
    List<PhotoCommunauteModele>? communaute,
    LiveEnCoursModele? liveEnCours,
    bool effacerLiveEnCours = false,
    List<LiveAVenirModele>? livesAVenir,
    int? dispersesTotal,
    Map<String, int>? dispersesParPays,
    List<MembreDisperseModele>? dispersesMembres,
    bool? enCours,
    DateTime? synchroniseLe,
  }) =>
      ContenuState(
        serviteurs: serviteurs ?? this.serviteurs,
        heroes: heroes ?? this.heroes,
        temoignages: temoignages ?? this.temoignages,
        enseignements: enseignements ?? this.enseignements,
        videos: videos ?? this.videos,
        viesTransformees: viesTransformees ?? this.viesTransformees,
        annonces: annonces ?? this.annonces,
        galerie: galerie ?? this.galerie,
        contacts: contacts ?? this.contacts,
        afficheDonation: afficheDonation ?? this.afficheDonation,
        communaute: communaute ?? this.communaute,
        liveEnCours:
            effacerLiveEnCours ? null : (liveEnCours ?? this.liveEnCours),
        livesAVenir: livesAVenir ?? this.livesAVenir,
        dispersesTotal: dispersesTotal ?? this.dispersesTotal,
        dispersesParPays: dispersesParPays ?? this.dispersesParPays,
        dispersesMembres: dispersesMembres ?? this.dispersesMembres,
        enCours: enCours ?? this.enCours,
        synchroniseLe: synchroniseLe ?? this.synchroniseLe,
      );
}
