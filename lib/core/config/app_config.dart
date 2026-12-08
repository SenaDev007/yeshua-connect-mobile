/// Configuration centrale de l'app Christ Libère.
///
/// ⭐ MÊME BACKEND QUE LE WEB — le dépôt GitHub du mobile est séparé
/// (`yeshua-connect-mobile`) mais l'application consomme le backend
/// RAILWAY de la plateforme (`api.mouvementchristlibere.com`, V3.72),
/// exactement comme le web quand `NEXT_PUBLIC_USE_BACKEND=true`. Les
/// routes encore absentes de ce backend (NextAuth, sync du contenu)
/// sont servies par l'hôte de secours Vercel — cf. `apiBaseUrl` /
/// `apiFallbackUrls` plus bas. Le tout sans stockage local propre :
/// PostgreSQL du backend, rien d'autre.
///
/// Les URLs sont surchargeables SANS toucher au code pour brancher un
/// backend local de développement :
///
/// ```sh
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
/// flutter build apk --release  # → production (défaut) sans dart-define
/// ```
library;

class AppConfig {
  AppConfig._();

  /// ⭐ V2.29.1 — BACKEND PARTAGÉ : l'URL PRIMAIRE est le backend Railway
  /// officiel de la plateforme (V3.72 « mouvement-christ-libere-backend »),
  /// le MÊME que celui du web (`NEXT_PUBLIC_API_URL` sur Vercel) :
  /// https://api.mouvementchristlibere.com
  ///
  /// Il sert en direct (vérifié au curl le 08/12/2026) : live
  /// (`/api/live/active`, `/api/live/next`), messagerie
  /// (`/api/yeshua-connect/conversations[/:id/messages]`), santé et relais
  /// email. Les routes qu'il ne sert PAS ENCORE (callback NextAuth
  /// `/api/auth/callback`, sync du contenu `/api/app/*`, `/api/lives`…)
  /// basculent automatiquement sur l'hôte de secours — et quand le backend
  /// les ajoutera, le mobile les utilisera SANS changer une ligne.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.mouvementchristlibere.com',
  );

  /// ⭐ V2.29.1 — HÔTE DE SECOURS par défaut : le déploiement Vercel (API
  /// Next.js du site). Il sert les routes absentes du backend Railway
  /// (authentification NextAuth, sync du contenu public, listes de lives) ;
  /// l'authentification y est TOUJOURS envoyée — le cookie de session
  /// NextAuth est lié au domaine Vercel, le backend Railway n'a ni ce
  /// cookie ni le callback de connexion. Si un jour Vercel suspend, les
  /// routes servies par Railway continuent et le reste passe en mode
  /// hors-ligne (cache SQLite + session mémorisée).
  ///
  /// Surchargable SANS toucher au code (plusieurs URLs séparées par des
  /// virgules ; sans slash final) :
  ///   flutter build apk --release \
  ///     --dart-define=API_FALLBACK_URLS=https://autre-copie.exemple.org
  static const String apiFallbackUrlsBruts = String.fromEnvironment(
    'API_FALLBACK_URLS',
    defaultValue: 'https://mouvement-christ-libere.vercel.app',
  );

  /// Liste des hôtes de secours (URLs séparées par des virgules).
  static List<String> get apiFallbackUrls => apiFallbackUrlsBruts
      .split(',')
      .map((u) => u.trim())
      .where((u) => u.isNotEmpty)
      .toList();

  /// Clé SharedPreferences pour savoir si une session a déjà été ouverte.
  static const String kSessionFlagKey = 'yc_session_flag';

  // ── Polling (secondes) — même cadence que le web ──
  /// Rafraîchissement de la liste des conversations (≈ heartbeat présence).
  static const int conversationsPollSeconds = 10;

  /// Nouveaux messages d'un chat ouvert.
  static const int chatPollSeconds = 4;

  /// Détection des appels entrants (sonnerie).
  static const int incomingCallPollSeconds = 3;

  /// Statut d'un appel en cours (décroché / raccroché à distance).
  static const int callStatusPollSeconds = 2;
}
