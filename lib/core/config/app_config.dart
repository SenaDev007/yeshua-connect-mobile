/// Configuration centrale de l'app Christ Libère.
///
/// ⭐ V2.29.18 — INVERSION DES HÔTES : le déploiement VERCEL du site est
/// désormais l'hôte PRIMAIRE (source de vérité du web — mêmes routes, mêmes
/// sémantiques, à chaque déploiement). Le backend Express Railway
/// (`api.mouvementchristlibere.com`) passe en SECOURS : il sert un build
/// ANCIEN qui ignore les routes récentes (direct de canal, delete-bulk,
/// filtrage MessageDeletion des messages supprimés-pour-moi…) — le mobile
/// y recevait des comportements périmés sans bascule possible. Quand ce
/// backend sera resynchronisé avec le code actuel, il redeviendra un
/// relais de repli utile — sans changer une ligne ici.
///
/// Les URLs sont surchargeables SANS toucher au code :
///
/// ```sh
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
/// flutter build apk --release  # → production (défaut) sans dart-define
/// ```
library;

class AppConfig {
  AppConfig._();

  /// ⭐ V2.29.18 — HÔTE PRIMAIRE : le déploiement Vercel (API Next.js du
  /// site web). Il porte TOUT le code actuel : messagerie (suppression
  /// pour moi / pour tous, sélection multiple), direct de canal
  /// (`/api/yeshua-connect/direct*`), live, sync du contenu — et le cookie
  /// de session NextAuth est lié à ce domaine (comme le web).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://mouvement-christ-libere.vercel.app',
  );

  /// ⭐ V2.29.18 — HÔTES DE SECOURS : le backend Express Railway
  /// (`api.mouvementchristlibere.com`) en premier repli si Vercel est
  /// injoignable ou suspendu (les routes qu'il connaît — anciennes —
  /// continuent), puis tout autre miroir déclaré.
  ///
  /// Surchargable SANS toucher au code (plusieurs URLs séparées par des
  /// virgules ; sans slash final) :
  ///   flutter build apk --release \
  ///     --dart-define=API_FALLBACK_URLS=https://autre-copie.exemple.org
  static const String apiFallbackUrlsBruts = String.fromEnvironment(
    'API_FALLBACK_URLS',
    defaultValue:
        'https://api.mouvementchristlibere.com',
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
