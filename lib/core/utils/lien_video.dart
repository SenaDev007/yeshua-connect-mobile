/// ⭐ V2.29.16 — ANALYSE DES LIENS VIDÉO (YouTube / TikTok) — miroir Dart
/// de la chaîne web V4.65 (src/lib/video-embed.ts).
///
/// POURQUOI CE FICHIER (retour utilisateur : « Cette vidéo n'a pas pu être
/// chargée » sur les annonces avec un LIEN vidéo joint) : le champ
/// `videoUrl` d'une publication porte soit l'URL d'un FICHIER hébergé
/// (stockage GitHub du ministère), soit le LIEN d'une plateforme. Les
/// analyses locales des écrans ne reconnaissaient pas TOUS les formats —
/// un lien accepté par le back-office web (ex. youtube.com/embed/…,
/// TikTok court vm.tiktok.com/…) mais inconnu de l'app partait dans le
/// lecteur NATIF MP4/HLS (video_player), qui ne peut JAMAIS jouer une
/// page YouTube/TikTok → erreur systématique. Cette analyse UNIQUE et
/// complète est désormais partagée : AUCUN lien de plateforme ne repart
/// plus vers le lecteur natif.
library;

/// Résultat de l'analyse d'un lien vidéo de plateforme.
class AnalyseLienVideo {
  /// « youtube » ou « tiktok ».
  final String genre;

  /// ID YouTube (11 caractères) — toujours renseigné si genre == youtube.
  final String idYoutube;

  /// URL d'embed TikTok (iframe officielle /embed/v2/…) — null pour les
  /// liens COURTS (vm.tiktok.com/…, tiktok.com/t/…) dont l'ID numérique
  /// n'apparaît pas dans l'URL : le lecteur web ouvrira alors le lien brut.
  final String? urlEmbedTiktok;

  /// Lien brut tel que saisi (repli externe « Ouvrir dans l'appli »).
  final String urlBrute;

  const AnalyseLienVideo({
    required this.genre,
    this.idYoutube = '',
    this.urlEmbedTiktok,
    required this.urlBrute,
  });
}

/// ID YouTube : 11 caractères [A-Za-z0-9_-] (formats watch, youtu.be,
/// shorts, embed, live — avec ou sans paramètres ?si=…&feature=…).
const String _idYoutube = '([a-zA-Z0-9_-]{11})';

/// Analyse une URL de vidéo : renvoie les infos de lecture si c'est un
/// lien YouTube ou TikTok (TOUS les formats de partage), sinon null.
///
/// Formes couvertes :
///  · youtube.com/watch?v=ID  (www. / m. / music., params avant ou après v=)
///  · youtu.be/ID             (partage court YouTube, ?si=… toléré)
///  · youtube.com/shorts/ID   (Shorts)
///  · youtube.com/embed/ID    (lecteur intégré copié depuis un site)
///  · youtube.com/live/ID     (direct converti en VOD)
///  · tiktok.com/@user/video/N, tiktok.com/…item_id=N
///  · vm.tiktok.com/XXX, tiktok.com/t/XXX (liens courts — embed impossible,
///    le lecteur web ouvrira le lien brut)
AnalyseLienVideo? analyserLienVideo(String? url) {
  final lien = (url ?? '').trim();
  if (lien.isEmpty || !RegExp(r'^https?://', caseSensitive: false).hasMatch(lien)) {
    return null;
  }

  // ─── YouTube ───
  final m =
      RegExp('youtube\\.com/watch\\?(?:[^#]*&)?v=$_idYoutube', caseSensitive: false)
          .firstMatch(lien) ??
      RegExp('youtu\\.be/$_idYoutube', caseSensitive: false).firstMatch(lien) ??
      RegExp('youtube\\.com/shorts/$_idYoutube', caseSensitive: false)
          .firstMatch(lien) ??
      RegExp('youtube\\.com/embed/$_idYoutube', caseSensitive: false)
          .firstMatch(lien) ??
      RegExp('youtube\\.com/live/$_idYoutube', caseSensitive: false)
          .firstMatch(lien);
  if (m != null) {
    return AnalyseLienVideo(
      genre: 'youtube',
      idYoutube: m.group(1)!,
      urlBrute: lien,
    );
  }

  // ─── TikTok (ID numérique → embed officiel possible) ───
  final tk =
      RegExp(r'tiktok\.com/@[^/]+/video/(\d{6,})', caseSensitive: false)
          .firstMatch(lien) ??
      RegExp(r'tiktok\.com/.*[?&]item_id=(\d{6,})', caseSensitive: false)
          .firstMatch(lien);
  if (tk != null) {
    return AnalyseLienVideo(
      genre: 'tiktok',
      urlEmbedTiktok: 'https://www.tiktok.com/embed/v2/${tk.group(1)}',
      urlBrute: lien,
    );
  }

  // ─── TikTok COURTS (vm.tiktok.com, tiktok.com/t/…) : l'ID numérique
  //     n'est pas dans l'URL → pas d'embed possible côté client. ───
  final tkCourt =
      RegExp(r'vm\.tiktok\.com/([A-Za-z0-9]{3,})', caseSensitive: false)
          .firstMatch(lien) ??
      RegExp(r'tiktok\.com/t/([A-Za-z0-9]{3,})', caseSensitive: false)
          .firstMatch(lien);
  if (tkCourt != null) {
    return AnalyseLienVideo(genre: 'tiktok', urlBrute: lien);
  }

  return null;
}

/// L'URL pointe-t-elle un FICHIER vidéo directement jouable (lecteur
/// natif MP4/HLS) ? Extension média connue ou chemin relatif du stockage
/// du ministère. Utilisée pour ne JAMAIS donner un lien de plateforme
/// (ou une page web quelconque) au lecteur natif — d'où venaient les
/// erreurs « Cette vidéo n'a pas pu être chargée ».
bool estUrlFichierVideo(String? url) {
  final u = (url ?? '').trim();
  if (u.isEmpty) return false;
  if (u.startsWith('/')) return true; // chemin relatif du stockage
  return RegExp(r'\.(mp4|m4v|mov|webm|m3u8|ogg|ogv)(\?|#|$)',
          caseSensitive: false)
      .hasMatch(u);
}

/// Miniature YouTube officielle (1ʳᵉ image de la vidéo) — sert de vignette
/// RÉELLE pour les publications qui portent un LIEN YouTube (le lecteur
/// natif ne peut pas extraire de frame d'une page YouTube). Repli
/// automatique : poster de la publication ou dégradé du ministère.
String miniatureYoutube(String idYoutube) =>
    'https://i.ytimg.com/vi/$idYoutube/hqdefault.jpg';
