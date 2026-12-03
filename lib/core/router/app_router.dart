/// ⭐ V2.0 — Navigation : splash → accueil public (landing + tiroir) ;
/// Yeshua Connect (shell à onglets) sous `/app/connect` — connexion
/// requise ; pages de contenu du ministère PUBLIQUES (aucune connexion
/// requise, lisibles hors ligne depuis la base SQLite locale).
///
/// Le routeur est exposé via un [Provider] : il peut ÉCOUTER l'état
/// d'authentification (Riverpod) et déclencher ses `redirect` via un
/// `refreshListenable` (GoRouter exige un Listenable pur).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/auth_controller.dart';
import '../theme/app_theme.dart';
import '../../ui/screens/accueil_screen.dart';
import '../../ui/screens/annonces_ministere_screen.dart';
// ⭐ V2.18.9 — Galerie photos du ministère (web V4.54, défilement 5 s).
import '../../ui/screens/galerie_screen.dart';
import '../../ui/screens/annonces_screen.dart';
import '../../ui/screens/adoration_screen.dart';
import '../../ui/screens/bible_screen.dart';
import '../../ui/screens/bloques_screen.dart';
import '../../ui/screens/calendar_screen.dart';
import '../../ui/screens/call_screen.dart';
import '../../ui/screens/chat_screen.dart';
import '../../ui/screens/contribuer_screen.dart';
import '../../ui/screens/conversations_screen.dart';
import '../../ui/screens/disperses_screen.dart';
import '../../ui/screens/enseignements_screen.dart';
import '../../ui/screens/bibliotheque_screen.dart';
import '../../ui/screens/espaces_screen.dart';
import '../../ui/screens/espace_web_screen.dart';
import '../../ui/screens/home_shell.dart';
import '../../ui/screens/intercession_screen.dart';
import '../../ui/screens/incoming_call_screen.dart';
import '../../ui/screens/live_screen.dart';
import '../../ui/screens/login_screen.dart';
import '../../ui/screens/members_screen.dart';
import '../../ui/screens/profile_screen.dart';
// ⭐ V4.21 — import programmes_screen.dart SUPPRIMÉ (messagerie programmée
// retirée de la plateforme — réveil permanent de la base Neon, V4.21 web).
import '../../ui/screens/rendezvous_screen.dart';
import '../../ui/screens/register_screen.dart';
// ⭐ V4.43 — retraite spirituelle (demande de séjour → espace Secrétariat).
import '../../ui/screens/retraite_spirituelle_screen.dart';
import '../../ui/screens/search_screen.dart';
import '../../ui/screens/serviteur_screen.dart';
import '../../ui/screens/splash_screen.dart';
import '../../ui/screens/temoignages_screen.dart';
import '../../ui/screens/videos_screen.dart';
import '../../ui/screens/voice_channel_screen.dart';

/// Cache du statut d'auth — pont Riverpod → Listenable GoRouter.
class _AuthStatusCache extends ChangeNotifier {
  AuthStatus value = AuthStatus.unknown;

  /// Mise à jour publique (notifyListeners est protégé → encapsulé).
  void update(AuthStatus status) {
    if (value == status) return;
    value = status;
    notifyListeners();
  }
}

/// ⭐ V2.0 — Préfixes protégés (connexion requise) : uniquement la
/// COMMUNAUTÉ (messagerie, appels, recherche, profil) — tout le contenu
/// du ministère (témoignages, enseignements, vidéos, adoration, Bible,
/// calendrier, annonces, rendez-vous…) est PUBLIC, comme sur le site.
const _prefixesProteges = [
  '/app/connect',
  '/app/recherche',
  '/app/profil',
  '/app/appel',
];

bool _estProtege(String loc) {
  // ⭐ V2.22 — LE LIVE EST PUBLIC (demande du pasteur : « la page va
  // s'ouvrir… exactement comme on l'a fait au niveau de la version web »).
  // Lecture, chat public et likes ne requièrent pas de compte côté serveur
  // — un fidèle non connecté peut suivre le direct ; le reste de la
  // communauté (messagerie, appels, profil) reste protégé.
  if (loc == '/app/live' || loc.startsWith('/app/live/')) return false;
  if (loc == '/app/connect/live' || loc.startsWith('/app/connect/live/')) {
    return false;
  }
  // Les routes tab du shell vivent sous /app/connect/* — les autres
  // préfixes couvrent les accès directs historiques.
  return _prefixesProteges.any((p) => loc == p || loc.startsWith('$p/'));
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final cache = _AuthStatusCache();
  ref.listen<AuthState>(authProvider, (previous, next) {
    cache.update(next.status);
  });
  ref.onDispose(cache.dispose);

  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        // ⭐ V2.18.4 — SOUS-THÈME NUIT : le thème global « pattern landing »
        // (V4.47) a des champs à fond blanc ; sur ces écrans à charte nuit
        // le texte saisi clair devenait invisible (blanc sur blanc). Le
        // sous-thème redonne aux champs le fond nuitClair avec indices/
        // labels lisibles — voir AppTheme.themeNuit.
        builder: (context, state) => Theme(
          data: AppTheme.themeNuit,
          child: LoginScreen(emailInitial: state.extra as String?),
        ),
      ),
      // ⭐ V2.10 — INSCRIPTION (parité web /register) : publique, comme
      // la connexion. `extra` véhicule l'email après inscription pour le
      // pré-remplissage du champ de connexion.
      GoRoute(
        path: '/register',
        // ⭐ V2.18.4 — sous-thème nuit (même bug de champs que /login).
        builder: (context, state) => Theme(
          data: AppTheme.themeNuit,
          child: const RegisterScreen(),
        ),
      ),

      // ═════════════════════════════════════════════════════════════
      //  ⭐ V2.22 — LIVE PUBLIC du ministère (hors shell communautaire,
      //  comme la page /live/[id] du site) : ouverte par la bande défilante
      //  de l'accueil et par les push de live (live_annonce / live_en_cours
      //  → data.liveId). Sans connexion : lecture + chat public + likes.
      // ═════════════════════════════════════════════════════════════
      GoRoute(
        path: '/app/live',
        builder: (context, state) => Theme(
          data: AppTheme.themeNuit,
          child: const LiveScreen(),
        ),
        routes: [
          GoRoute(
            path: ':id',
            builder: (context, state) => Theme(
              data: AppTheme.themeNuit,
              child: LiveScreen(liveId: state.pathParameters['id']),
            ),
          ),
        ],
      ),

      // ═════════════════════════════════════════════════════════════
      //  ⭐ V2.0 — ACCUEIL PUBLIC (landing) + PAGES DU MINISTÈRE
      //  (aucune connexion requise — contenu servi par SQLite locale)
      // ═════════════════════════════════════════════════════════════
      GoRoute(
        path: '/app',
        builder: (context, state) => const AccueilScreen(),
        routes: [
          GoRoute(
            path: 'serviteur/:code',
            builder: (context, state) =>
                ServiteurScreen(code: state.pathParameters['code'] ?? 'afrika'),
          ),
          GoRoute(
            path: 'temoignages',
            // ⭐ V4.47 — deux espaces distincts : ?onglet=vie ouvre
            // directement « Vie transformée » (témoignages des croyants).
            builder: (context, state) => TemoignagesScreen(
              ongletVie:
                  state.uri.queryParameters['onglet'] == 'vie',
            ),
          ),
          GoRoute(
            path: 'enseignements',
            builder: (context, state) => const EnseignementsScreen(),
          ),
          // ⭐ V4.38 — Bibliothèque documentaire (livres gratuits)
          // ⭐ V4.42 — ?espace=kongo|afrika|collectif ouvre directement
          // l'espace demandé ; ⭐ V4.44 — sans paramètre, TOUTE la
          // bibliothèque s'affiche (tous les ouvrages + compteurs totaux).
          GoRoute(
            path: 'bibliotheque',
            // ⭐ V2.18.4 — sous-thème nuit (champs nuitClair lisibles).
            builder: (context, state) => Theme(
              data: AppTheme.themeNuit,
              child: BibliothequeScreen(
                espaceInitiale: espaceDepuisTexte(
                  state.uri.queryParameters['espace'],
                ),
              ),
            ),
          ),
          GoRoute(
            path: 'videos',
            builder: (context, state) => const VideosScreen(),
          ),
          GoRoute(
            path: 'adoration',
            builder: (context, state) => const AdorationScreen(),
          ),
          // Bible & calendrier : PUBLIQUES aussi sur le web — mêmes écrans
          // que les onglets de la communauté, servis ici SANS connexion.
          GoRoute(
            path: 'bible',
            builder: (context, state) => const BibleScreen(),
          ),
          GoRoute(
            path: 'calendrier',
            builder: (context, state) => const CalendarScreen(),
          ),
          GoRoute(
            path: 'intercession',
            builder: (context, state) => const IntercessionScreen(),
          ),
          GoRoute(
            path: 'disperses',
            builder: (context, state) => const DispersesScreen(),
          ),
          GoRoute(
            path: 'contribuer',
            builder: (context, state) => const ContribuerScreen(),
          ),
          GoRoute(
            path: 'annonces',
            builder: (context, state) => const AnnoncesMinistereScreen(),
          ),
          // ⭐ V2.18.9 — Galerie photos (web V4.54) : les photos défilent
          // chaque 5 secondes avec leur texte accompagnant (même source
          // que la slide Galerie du site — bundle /api/app/sync).
          GoRoute(
            path: 'galerie',
            builder: (context, state) => const GalerieScreen(),
          ),
          GoRoute(
            path: 'rendez-vous',
            builder: (context, state) => const RendezVousScreen(),
          ),
          // ⭐ V4.43 — Retraite spirituelle : demande de séjour sur le lieu
          // aménagé (identité + durée + pièce d'identité + preuve de
          // paiement) → atterrit dans l'espace Secrétariat.
          GoRoute(
            path: 'retraite',
            builder: (context, state) => const RetraiteSpirituelleScreen(),
          ),
          // ⭐ V2.16 — ESPACES PRIVÉS : bouton « Espace » du tiroir →
          // hub Back-office / Secrétariat / Trésorerie (sous-domaines
          // officiels encapsulés en WebView, session persistante).
          GoRoute(
            path: 'espaces',
            builder: (context, state) => const EspacesScreen(),
            routes: [
              GoRoute(
                path: 'web',
                builder: (context, state) {
                  final params = state.extra;
                  return EspaceWebScreen(
                    params: params is EspaceWebParams
                        ? params
                        : const EspaceWebParams(
                            titre: 'Espace',
                            url: 'https://admin.mouvementchristlibere.com/',
                            hote: 'admin.mouvementchristlibere.com',
                          ),
                  );
                },
              ),
            ],
          ),
        ],
      ),

      // ═════════════════════════════════════════════════════════════
      //  YESHUA CONNECT — communauté (connexion requise)
      // ═════════════════════════════════════════════════════════════
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: [
          // ── Onglet Discussions (+ chat, membres, appels) ──
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/app/connect',
                builder: (context, state) => const ConversationsScreen(),
                routes: [
                  // ⭐ V1.5 — Live public (viewer, mode YouTube V3.22).
                  GoRoute(
                    path: 'live',
                    // ⭐ V2.18.4 — sous-thème nuit (champs nuitClair).
                    builder: (context, state) => Theme(
                      data: AppTheme.themeNuit,
                      child: const LiveScreen(),
                    ),
                    routes: [
                      GoRoute(
                        path: ':id',
                        // ⭐ V2.18.4 — sous-thème nuit (champs nuitClair).
                        builder: (context, state) => Theme(
                          data: AppTheme.themeNuit,
                          child:
                              LiveScreen(liveId: state.pathParameters['id']),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'chat/:id',
                    // ⭐ V2.18.4 — sous-thème nuit : les champs de message
                    // (texte clair explicite) étaient invisibles sur le
                    // fill blanc hérité du thème global.
                    builder: (context, state) => Theme(
                      data: AppTheme.themeNuit,
                      child:
                          ChatScreen(conversationId: state.pathParameters['id']!),
                    ),
                    routes: [
                      GoRoute(
                        path: 'membres',
                        // ⭐ V2.18.5 — sous-thème nuit (l'écran est sur la
                        // charte nuit : le CTA « Réessayer » pourpre du thème
                        // clair se confondait au fond).
                        builder: (context, state) => Theme(
                          data: AppTheme.themeNuit,
                          child: MembersScreen(
                            conversationId: state.pathParameters['id']!,
                          ),
                        ),
                      ),
                      // ⭐ Canaux vocaux persistants — écran dédié.
                      GoRoute(
                        path: 'canal-vocal',
                        // ⭐ V2.18.5 — sous-thème nuit (champs nuitClair des
                        // dialogues enregistrement / publication du direct).
                        builder: (context, state) => Theme(
                          data: AppTheme.themeNuit,
                          child: VoiceChannelScreen(
                            conversationId: state.pathParameters['id']!,
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'appel',
                    builder: (context, state) => const CallScreen(),
                  ),
                  GoRoute(
                    path: 'appel-entrant',
                    builder: (context, state) => const IncomingCallScreen(),
                  ),
                ],
              ),
            ],
          ),
          // ── Onglet Bible — écran dédié (parité web V2.6) ──
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/app/connect/bible',
                builder: (context, state) => const BibleScreen(),
              ),
            ],
          ),
          // ── Onglet Calendrier biblique + Shofar (parité web V3.6) ──
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/app/connect/calendrier',
                builder: (context, state) => const CalendarScreen(),
              ),
            ],
          ),
          // ── Onglet Recherche ──
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/app/connect/recherche',
                builder: (context, state) => const SearchScreen(),
              ),
            ],
          ),
          // ── Onglet Profil (moi + fiches membres) ──
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/app/connect/profil',
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  // ⭐ V1.5 — Routes statiques AVANT :userId (priorité de
                  // correspondance GoRouter = ordre de déclaration).
                  GoRoute(
                    path: 'bloques',
                    builder: (context, state) => const BloquesScreen(),
                  ),
                  GoRoute(
                    path: 'annonces',
                    // ⭐ V2.18.4 — sous-thème nuit (champs nuitClair).
                    builder: (context, state) => Theme(
                      data: AppTheme.themeNuit,
                      child: const AnnoncesScreen(),
                    ),
                  ),
                  // ⭐ V4.21 — route 'programmes' SUPPRIMÉE (messagerie
                  // programmée retirée de la plateforme).
                  GoRoute(
                    path: ':userId',
                    builder: (context, state) =>
                        ProfileScreen(userId: state.pathParameters['userId']),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
    redirect: (context, state) {
      final status = cache.value;
      final loc = state.uri.toString();

      // Session pas encore restaurée : on laisse le splash travailler.
      // ⭐ V2.18.5 — SAUF pendant le TRAITEMENT d'une connexion/inscription :
      // AuthController.login() pose status=loading le temps de la requête ;
      // sans cette exception, le routeur renvoyait vers le splash DÈS LE
      // CLIC, l'écran de connexion était démonté (loading « statique ») et
      // l'erreur « identifiant ou mot de passe incorrect » n'apparaissait
      // qu'après avoir re-cliqué sur « Se connecter ».
      if (status == AuthStatus.unknown || status == AuthStatus.loading) {
        if (loc == '/login' || loc == '/register') return null;
        return loc == '/' ? null : '/';
      }

      final connecte = status == AuthStatus.authenticated;

      // Contenu du ministère : PUBLIC — jamais de redirection forcée.
      // ⭐ V2.4 — la connexion mémorise la DESTINATION visée (?next=) :
      // après login on y retourne, on ne tombe plus « par défaut » dans
      // la messagerie sans possibilité de revenir aux autres modules.
      if (_estProtege(loc) && !connecte) {
        return '/login?next=${Uri.encodeComponent(loc)}';
      }
      // Un visiteur déjà connecté sur l'écran de connexion (ou
      // d'inscription) nu est renvoyé à l'accueil (avec ?next= le login
      // reste affiché le temps de la redirection post-formulaire).
      if (connecte && loc == '/login') return '/app';
      if (connecte && loc == '/register') return '/app';
      if (connecte && loc == '/') return '/app';
      return null;
    },
    refreshListenable: cache,
  );
});
