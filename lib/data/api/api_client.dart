/// Client HTTP de l'app Christ Libère.
///
/// Gère la session **NextAuth v5 (credentials)** exactement comme le
/// navigateur du web :
///
/// 1. `GET /api/auth/csrf` → jeton CSRF (cookie `authjs.csrf-token`) ;
/// 2. `POST /api/auth/callback/credentials` en form-urlencoded
///    (`csrfToken`, `pseudonyme`, `password`) → pose le cookie de session
///    JWT `authjs.session-token` (persisté dans un `PersistCookieJar`) ;
/// 3. toutes les requêtes `/api/yeshua-connect/*` partent avec ce cookie.
///
/// ⚠️ `userId` et rôle sont TOUJOURS décidés côté serveur — jamais envoyés
/// par le client.
library;

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:meta/meta.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../models/user_model.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  /// ⭐ V1.8 — VRAI si l'échec vient du RÉSEAU/SERVEUR (hors ligne, DNS,
  /// timeout, 5xx, ou déploiement Vercel absent — 404 DEPLOYMENT_NOT_FOUND)
  /// et non d'un refus applicatif (401/403/404 de ressource).
  /// Utilisé par `CacheLocal.getAvecCache` pour décider du repli hors-ligne
  /// (les clés de cache étant spécifiques à la requête, un 404 « ressource
  /// inexistante » ne peut jamais être servi par un cache d'une autre clé).
  final bool reseauKO;

  const ApiException(this.message, [this.statusCode, this.reseauKO = false]);

  @override
  String toString() => message;
}

/// ⭐ V1.8 — Résultat de lecture de session : distingue « pas de session »
/// (utilisateur null, réseau joignable) d'un serveur INJOIGNABLE — ce
/// dernier cas autorise la restauration hors-ligne depuis le cache local.
class ResultatSession {
  final SessionUser? utilisateur;
  final bool reseauInaccessible;

  const ResultatSession(this.utilisateur, {this.reseauInaccessible = false});
}

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  Dio? _dio;
  PersistCookieJar? _cookieJar;

  // ⭐ V2.29 — RÉSILIENCE MULTI-HÔTES : primaire (Vercel) + déploiements
  // de secours (AppConfig.apiFallbackUrls — dart-define). L'hôte ACTIF est
  // mémorisé dans SharedPreferences ; au premier échec « serveur
  // injoignable » les hôtes suivants sont essayés automatiquement
  // (cf. _executerJson) — la suspension du primaire n'isole plus l'app.
  List<String> _urls = const [];
  int _indexActif = 0;

  Future<void> ensureInitialized() async {
    if (_dio != null) return;
    final dir = await getApplicationDocumentsDirectory();
    _cookieJar = PersistCookieJar(storage: FileStorage('${dir.path}/.cookies/'));
    _dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      headers: {
        'Accept': 'application/json',
        'User-Agent': 'YeshuaConnect-Mobile/1.1 (Flutter)',
      },
      // NextAuth répond souvent par des 3xx (redirections de callback) —
      // on les suit et on valide le statut final.
      validateStatus: (status) => status != null && status >= 200 && status < 400,
    ))..interceptors.add(CookieManager(_cookieJar!));
    _reinitialiserHotes();
    try {
      final prefs = await SharedPreferences.getInstance();
      final i = prefs.getInt('yc_api_hote_actif') ?? 0;
      _indexActif = (i >= 0 && i < _urls.length) ? i : 0;
    } catch (_) {
      _indexActif = 0;
    }
  }

  /// (Re)construit le pool d'hôtes [primaire, …secours] — normalisé
  /// (sans slash final).
  void _reinitialiserHotes() {
    _urls = <String>[AppConfig.apiBaseUrl, ...AppConfig.apiFallbackUrls]
        .map((u) => u.endsWith('/') ? u.substring(0, u.length - 1) : u)
        .toList();
    if (_indexActif >= _urls.length) _indexActif = 0;
  }

  /// ⭐ V2.29 — tests : injecte un pool d'hôtes factices (primaire, secours).
  @visibleForTesting
  void reconfigurerHotes(List<String> urls) {
    _urls = urls
        .map((u) => u.endsWith('/') ? u.substring(0, u.length - 1) : u)
        .toList();
    _indexActif = 0;
  }

  /// Mémorise l'hôte qui vient de répondre (reprise directe au prochain
  /// appel — pas de re-essai du primaire mort à chaque requête).
  Future<void> _memoriserHoteActif(int i) async {
    _indexActif = i;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('yc_api_hote_actif', i);
    } catch (_) {/* la bascule reste active en mémoire */}
  }

  Dio get dio {
    final d = _dio;
    if (d == null) {
      throw StateError("ApiClient non initialisé — appeler ensureInitialized() d'abord");
    }
    return d;
  }

  // ═════════════════════════════════════════════════════════════════
  //  AUTHENTIFICATION
  // ═════════════════════════════════════════════════════════════════

  /// Ouvre la session NextAuth (credentials). Retourne l'utilisateur.
  Future<SessionUser> login(String pseudonyme, String password) async {
    await ensureInitialized();

    // 1) Jeton CSRF
    final csrfToken = await _fetchCsrfToken();
    if (csrfToken == null) {
      throw const ApiException('Impossible d\'obtenir le jeton de sécurité — réessayez.');
    }

    // 2) Callback credentials (form-urlencoded, comme le formulaire web)
    try {
      await dio.post<dynamic>(
        '/api/auth/callback/credentials',
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          followRedirects: true,
          maxRedirects: 5,
        ),
        data: {
          'csrfToken': csrfToken,
          'pseudonyme': pseudonyme,
          'password': password,
          'callbackUrl': '/',
          'json': 'true',
        },
      );
    } on DioException catch (e) {
      throw _erreurDio(e);
    }

    // 3) Vérifie la session réellement posée
    final user = await fetchSession();
    if (user == null) {
      throw const ApiException(
        'Pseudonyme ou mot de passe incorrect — ou compte en attente de validation '
        'par un administrateur.',
      );
    }
    return user;
  }

  /// Lit la session courante (null si expirée/inexistante).
  Future<SessionUser?> fetchSession() async {
    await ensureInitialized();
    try {
      final response = await dio.get<dynamic>('/api/auth/session');
      if (response.statusCode != 200) return null;
      final data = response.data;
      if (data is! Map || !data.containsKey('user')) return null;
      return SessionUser.fromSessionJson(Map<String, dynamic>.from(data));
    } on DioException {
      return null;
    }
  }

  /// ⭐ V1.8 — Session AVEC diagnostic réseau : utilisée par la
  /// restauration au démarrage pour autoriser l'entrée hors-ligne quand
  /// le serveur est injoignable (wifi coupé OU incident Vercel) mais
  /// qu'une session a déjà été ouverte (cache local).
  Future<ResultatSession> fetchSessionDetaillee() async {
    await ensureInitialized();
    try {
      final response = await dio.get<dynamic>('/api/auth/session');
      if (response.statusCode != 200) {
        return const ResultatSession(null, reseauInaccessible: true);
      }
      final data = response.data;
      // ⭐ V2.29 — une réponse qui n'est PAS une Map JSON (page HTML du
      // portail d'erreur Vercel…) signifie « backend indisponible » : on
      // autorise la restauration hors-ligne depuis le cache local au lieu
      // de conclure à une absence de session.
      if (data is! Map || !data.containsKey('user')) {
        return ResultatSession(null, reseauInaccessible: data is! Map);
      }
      return ResultatSession(
          SessionUser.fromSessionJson(Map<String, dynamic>.from(data)));
    } on DioException catch (e) {
      return ResultatSession(null, reseauInaccessible: _erreurDio(e).reseauKO);
    }
  }

  /// Ferme la session (jette le cookie JWT).
  Future<void> logout() async {
    await ensureInitialized();
    final csrfToken = await _fetchCsrfToken();
    try {
      await dio.post<dynamic>(
        '/api/auth/signout',
        options: Options(contentType: Headers.formUrlEncodedContentType),
        data: {
          'csrfToken': csrfToken ?? '',
          'callbackUrl': '/',
          'json': 'true',
        },
      );
    } catch (_) {
      // Même en échec réseau : on purge localement.
    }
    await _cookieJar?.deleteAll();
  }

  Future<String?> _fetchCsrfToken() async {
    try {
      final response = await dio.get<dynamic>('/api/auth/csrf');
      final data = response.data;
      if (response.statusCode == 200 && data is Map) {
        return data['csrfToken'] as String?;
      }
    } on DioException {
      return null;
    }
    return null;
  }

  // ═════════════════════════════════════════════════════════════════
  //  REQUÊTES JSON UNIFORMES (+ SECOURS MULTI-HÔTES V2.29)
  // ═════════════════════════════════════════════════════════════════

  /// GET JSON avec message d'erreur FR uniforme.
  Future<dynamic> getJson(String path, {Map<String, dynamic>? queryParameters}) {
    return _executerJson(
      path,
      (url) => dio.get<dynamic>(url, queryParameters: queryParameters),
      secourir5xx: true,
    );
  }

  /// POST JSON avec message d'erreur FR uniforme.
  Future<dynamic> postJson(String path, {Object? body}) {
    return _executerJson(
      path,
      (url) => dio.post<dynamic>(url, data: body),
      secourir5xx: false,
    );
  }

  /// ⭐ V3.21 — PUT JSON (modification de message).
  Future<dynamic> putJson(String path, {Object? body}) {
    return _executerJson(
      path,
      (url) => dio.put<dynamic>(url, data: body),
      secourir5xx: false,
    );
  }

  /// ⭐ V3.21 — DELETE JSON (suppression de message).
  Future<dynamic> deleteJson(String path, {Map<String, dynamic>? queryParameters}) {
    return _executerJson(
      path,
      (url) => dio.delete<dynamic>(url, queryParameters: queryParameters),
      secourir5xx: true,
    );
  }

  /// ⭐ V3.21 — POST multipart (pièces jointes / notes vocales).
  Future<dynamic> postFormJson(String path, FormData formData) {
    return _executerJson(
      path,
      (url) => dio.post<dynamic>(url, data: formData),
      secourir5xx: false,
    );
  }

  /// ⭐ V2.29 — EXÉCUTEUR UNIFORME + BASCULE AUTOMATIQUE D'HÔTE.
  ///
  /// Parcourt le pool d'hôtes en commençant par l'hôte ACTIF (mémorisé) ;
  /// l'URL absolue passée à dio neutralise le baseUrl — même jar de
  /// cookies, mêmes intercepteurs. Un échec « serveur injoignable »
  /// ([ApiException.reseauKO]) fait essayer l'hôte suivant : suspension
  /// Vercel (402/404/page HTML), panne 5xx, réseau coupé… Le succès
  /// mémorise l'hôte gagnant. Épuisés, tous les hôtes → la DERNIÈRE
  /// [ApiException] reseauKO (les appelants basculent alors sur leur
  /// repli hors-ligne CacheLocal/SQLite, inchangé).
  ///
  /// [secourir5xx] : false pour les ÉCRITURES (POST/PUT/multipart) — un
  /// 5xx ne prouve pas que la requête n'a PAS été traitée, on ne la
  /// rejoue donc PAS sur un autre déploiement (pas de double envoi) ;
  /// seul un échec sans réponse (connexion/timeout) y est secouru.
  Future<dynamic> _executerJson(
    String path,
    Future<Response<dynamic>> Function(String urlAbsolu) appel, {
    required bool secourir5xx,
  }) async {
    await ensureInitialized();
    if (_urls.isEmpty) _reinitialiserHotes();
    var derniere = const ApiException('Serveur injoignable', null, true);
    for (var essai = 0; essai < _urls.length; essai++) {
      final i = (_indexActif + essai) % _urls.length;
      try {
        final response = await appel(_urls[i] + path);
        _verifierJson(response);
        if (i != _indexActif) await _memoriserHoteActif(i);
        return response.data;
      } on ApiException catch (e) {
        if (!e.reseauKO) rethrow; // refus applicatif → pas de secours
        final sansReponse = e.statusCode == null;
        if (!sansReponse && !secourir5xx) rethrow;
        derniere = e;
      } on DioException catch (e) {
        final a = _erreurDio(e);
        if (!a.reseauKO) throw a; // refus applicatif → converti uniformément
        final sansReponse = e.response == null;
        if (!sansReponse && !secourir5xx) throw a;
        derniere = a;
      }
    }
    throw derniere;
  }

  /// ⭐ V2.29 — DÉTECTION DE SUSPENSION DU BACKEND.
  ///
  /// Une suspension Vercel ne coupe pas toujours la connexion : le domaine
  /// peut répondre NORMALEMENT avec une page d'erreur (portail HTML « This
  /// deployment was suspended », codes DEPLOYMENT_NOT_FOUND /
  /// DEPLOYMENT_BLOCKED / ACCOUNT_SUSPENDED…) — parfois même en HTTP 200.
  /// Sans détection, l'app croyait le serveur sain : écrans vides au lieu
  /// du mode hors-ligne (incident « l'app ne fonctionne plus quand Vercel
  /// suspend le web »). Ces marqueurs → « serveur injoignable ».
  static bool _pageSuspension(Object? corps) {
    if (corps is! String) return false;
    return corps.contains('<!DOCTYPE') ||
        corps.contains('<html') ||
        corps.contains('DEPLOYMENT_') ||
        corps.contains('SUSPENDED');
  }

  /// ⭐ V2.29 — garde-fou JSON : une réponse qui n'est PAS du JSON (page
  /// HTML du portail d'erreur) devient une [ApiException] reseauKO au lieu
  /// d'un String silencieux que les dépôts liraient comme « réponse vide ».
  void _verifierJson(Response<dynamic> response) {
    final d = response.data;
    if (d == null || d is Map || d is List || d is num || d is bool) return;
    if (d is String && _pageSuspension(d)) {
      throw ApiException(
        'Le serveur est momentanément indisponible.',
        response.statusCode,
        true,
      );
    }
  }

  /// ⭐ V2.18 — PUT d'OCTETS vers une URL ABSOLUE pré-signée (R2).
  ///
  /// Utilisé par l'upload DIRECT des notes vocales des témoignages :
  ///   1. `postJson('/api/temoignages-croyants/audio-presign')` →
  ///      { uploadUrl, publicUrl, key } ;
  ///   2. CETTE méthode uploade le fichier audio DIRECTEMENT vers
  ///      Cloudflare R2 (URL absolue) — l'audio ne transite jamais par
  ///      le serveur Next.js, donc AUCUNE limite de durée ni de taille ;
  ///   3. `postJson('/api/temoignages-croyants')` avec l'URL publique.
  ///
  /// Dio NUD : pas de cookies (inutiles vers R2), pas de baseUrl (URL
  /// absolue), receiveTimeout généreux (vocaux longs sur réseau lent).
  Future<void> putOctetsVersUrl(
    String url,
    List<int> octets,
    String contentType,
  ) async {
    final dioNu = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      // Vocaux de durée illimitée : on laisse le temps au réseau.
      receiveTimeout: const Duration(minutes: 30),
      sendTimeout: const Duration(minutes: 30),
      headers: {
        'Content-Type': contentType,
        'Accept': '*/*',
      },
      validateStatus: (status) => status != null && status >= 200 && status < 300,
    ));
    try {
      // Dio envoie un List<int> tel quel en corps binaire.
      await dioNu.put<void>(url, data: octets);
    } on DioException catch (e) {
      throw _erreurDio(e);
    } finally {
      dioNu.close();
    }
  }

  /// ⭐ V1.8 — Erreur Dio → `ApiException` avec flag `reseauKO` (échec
  /// réseau/serveur) : la base du repli hors-ligne.
  ///
  /// ⚠️ V1.8.1 — SYNTAXE CORRIGÉE : dans une *expression* switch Dart 3,
  /// plusieurs valeurs d'un même cas se combinent avec le motif logique
  /// `||` (`case A, B, C:` n'existe que dans les *instructions* switch —
  /// d'où les erreurs « Expected '=>' before this » lignes 264-266).
  ApiException _erreurDio(DioException e) {
    final echecReseau = switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.connectionError => true,
      DioExceptionType.badResponse => false, // statut HTTP décide plus bas
      _ => false,
    };
    final reseauKO = echecReseau ||
        _statutReseau(e.response?.statusCode) ||
        _pageSuspension(e.response?.data);
    return ApiException(_messageDio(e), e.response?.statusCode, reseauKO);
  }

  /// 5xx (panne serveur), 402 (limites/compte — suspension Vercel) et 404
  /// (déploiement absent / route disparue lors d'un incident Vercel) sont
  /// assimilés à « serveur injoignable ».
  bool _statutReseau(int? status) {
    if (status == null) return false;
    return status >= 500 || status == 404 || status == 402;
  }

  String _messageDio(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['error'] is String && (data['error'] as String).isNotEmpty) {
      return data['error'] as String;
    }
    if (data is String) {
      final m = RegExp(r'"error"\s*:\s*"([^"]+)"').firstMatch(data);
      if (m != null) return m.group(1)!;
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'Le serveur ne répond pas — vérifiez votre connexion.';
      case DioExceptionType.connectionError:
        return 'Connexion impossible — vérifiez votre accès internet.';
      default:
        break;
    }
    final status = e.response?.statusCode;
    if (status == 401) return 'Session expirée — reconnectez-vous.';
    if (status == 403) return 'Accès refusé.';
    if (status == 404) return 'Introuvable.';
    if (status != null && status >= 500) return 'Erreur serveur ($status) — réessayez.';
    return 'Erreur réseau inattendue.';
  }
}
