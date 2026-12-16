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

import 'dart:convert';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:meta/meta.dart';
import 'package:path_provider/path_provider.dart';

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

  // ⭐ V2.29.18 — pool [Vercel (primaire), Railway (secours)] — cf.
  // AppConfig. Le déploiement Vercel porte TOUT le code actuel (source de
  // vérité du web) ; le backend Express Railway sert un build ancien et
  // ne prend que le REPLI. Chaque CHEMIN mémorise l'hôte qui l'a servi en
  // dernier (_hoteParChemin) ; un échec « serveur injoignable » ou un 404
  // fait essayer l'hôte suivant. Les routes /api/auth/* restent ÉPINGLÉES
  // sur l'hôte Vercel : le cookie de session NextAuth est lié à son
  // domaine — Railway n'a ni ce cookie ni le callback de connexion.
  List<String> _urls = const [];
  int _indexHoteAuthent = 0;
  final Map<String, int> _hoteParChemin = <String, int>{};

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
  }

  /// (Re)construit le pool d'hôtes [primaire, …secours] — normalisé
  /// (sans slash final) — et repère l'hôte porteur de l'authentification
  /// NextAuth (le déploiement Vercel).
  void _reinitialiserHotes() {
    _urls = <String>[AppConfig.apiBaseUrl, ...AppConfig.apiFallbackUrls]
        .map((u) => u.endsWith('/') ? u.substring(0, u.length - 1) : u)
        .toList();
    _indexHoteAuthent = _urls.indexWhere((u) => u.contains('vercel.app'));
    if (_indexHoteAuthent < 0 || _indexHoteAuthent >= _urls.length) {
      // Développement local (une seule API Next.js) → auth sur le primaire.
      _indexHoteAuthent = 0;
    }
    _hoteParChemin.clear();
  }

  /// ⭐ V2.29 — tests : injecte un pool d'hôtes factices (primaire, secours).
  @visibleForTesting
  void reconfigurerHotes(List<String> urls) {
    _urls = urls
        .map((u) => u.endsWith('/') ? u.substring(0, u.length - 1) : u)
        .toList();
    _indexHoteAuthent = _urls.indexWhere((u) => u.contains('vercel.app'));
    if (_indexHoteAuthent < 0 || _indexHoteAuthent >= _urls.length) {
      _indexHoteAuthent = 0;
    }
    _hoteParChemin.clear();
  }

  /// ⭐ V2.29.9 — hôte porteur de l'authent NextAuth (déploiement Vercel).
  /// Sert à afficher l'URI de redirection OAuth à déclarer dans Google
  /// Cloud Console (module YouTube Setup du back-office natif).
  String get hoteAuthent {
    if (_urls.isEmpty) _reinitialiserHotes();
    return _urls[_indexHoteAuthent.clamp(0, _urls.length - 1)];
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
  ///
  /// ⭐ V2.29.1 — passe par le pool : les routes /api/auth/* sont épinglées
  /// sur l'hôte Vercel (le backend Railway n'a ni le callback NextAuth ni
  /// le cookie de domaine).
  Future<SessionUser> login(String pseudonyme, String password) async {
    // 1) Jeton CSRF
    final csrfToken = await _fetchCsrfToken();
    if (csrfToken == null) {
      throw const ApiException('Impossible d\'obtenir le jeton de sécurité — réessayez.');
    }

    // 2) Callback credentials (form-urlencoded, comme le formulaire web)
    await postJson(
      '/api/auth/callback/credentials',
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        followRedirects: true,
        maxRedirects: 5,
      ),
      body: {
        'csrfToken': csrfToken,
        'pseudonyme': pseudonyme,
        'password': password,
        'callbackUrl': '/',
        'json': 'true',
      },
    );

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
    try {
      final data = await getJson('/api/auth/session');
      if (data is! Map || !data.containsKey('user')) return null;
      return SessionUser.fromSessionJson(Map<String, dynamic>.from(data));
    } on ApiException catch (e) {
      if (e.reseauKO) rethrow; // « pas de session » ≠ « serveur injoignable »
      return null;
    } on DioException {
      return null;
    }
  }

  /// ⭐ V1.8 — Session AVEC diagnostic réseau : utilisée par la
  /// restauration au démarrage pour autoriser l'entrée hors-ligne quand
  /// le serveur est injoignable (wifi coupé OU incident Vercel) mais
  /// qu'une session a déjà été ouverte (cache local).
  Future<ResultatSession> fetchSessionDetaillee() async {
    try {
      final data = await getJson('/api/auth/session');
      if (data is! Map || !data.containsKey('user')) {
        return const ResultatSession(null);
      }
      return ResultatSession(
          SessionUser.fromSessionJson(Map<String, dynamic>.from(data)));
    } on ApiException catch (e) {
      // reseauKO → restauration hors-ligne depuis le cache local autorisée.
      return ResultatSession(null, reseauInaccessible: e.reseauKO);
    } on DioException catch (e) {
      return ResultatSession(null, reseauInaccessible: _erreurDio(e).reseauKO);
    }
  }

  /// Ferme la session (jette le cookie JWT).
  Future<void> logout() async {
    String? csrfToken;
    try {
      csrfToken = await _fetchCsrfToken();
    } catch (_) {
      // Déconnexion : on purge même sans jeton CSRF.
    }
    try {
      await postJson(
        '/api/auth/signout',
        options: Options(contentType: Headers.formUrlEncodedContentType),
        body: {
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
      final data = await getJson('/api/auth/csrf');
      if (data is Map) return data['csrfToken'] as String?;
    } on ApiException catch (e) {
      if (e.reseauKO) rethrow;
      return null;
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
  ///
  /// [options] : options dio par requête (contentType form-urlencoded du
  /// callback NextAuth, suivi des redirections…).
  Future<dynamic> postJson(String path, {Object? body, Options? options}) {
    return _executerJson(
      path,
      (url) => dio.post<dynamic>(url, data: body, options: options),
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

  /// ⭐ V2.29.8 — PATCH JSON : méthode des routes d'édition du back-office
  /// (PATCH /admin/api/[entity]/[id], /admin/api/demandes/[id]…) — le web
  /// n'expose QUE PATCH sur ces routes (un PUT renverrait 405).
  Future<dynamic> patchJson(String path, {Object? body}) {
    return _executerJson(
      path,
      (url) => dio.patch<dynamic>(url, data: body),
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

  /// ⭐ V2.29.1 — EXÉCUTEUR UNIFORME + ROUTAGE PAR CHEMIN.
  ///
  /// Chaque requête part de l'hôte MÉMORISÉ POUR CE CHEMIN (défaut :
  /// primaire = Vercel depuis la V2.29.18 — cf. AppConfig) ; l'URL
  /// absolue passée à dio neutralise le baseUrl — même jar de cookies,
  /// mêmes intercepteurs. Un échec « serveur injoignable » ([ApiException.reseauKO]) ou un 404 « route
  /// absente » fait essayer l'hôte suivant :
  ///   · reseauKO sans réponse (connexion/timeout) → toujours routable ;
  ///   · 402/404/page HTML/5xx → routable pour les lectures (GET/DELETE) ;
  ///   · écritures (POST/PUT/multipart) : routable SEULEMENT sans réponse
  ///     ou sur 404 — un 5xx ne prouve pas que la requête n'a PAS été
  ///     traitée (pas de double envoi), mais une ROUTE ABSENTE n'a jamais
  ///     pu la traiter (ex. callback NextAuth sur Railway).
  /// Le succès mémorise l'hôte gagnant pour CE chemin : les routes servies
  /// par Railway (anciennes, toujours vivantes) y restent, les autres
  /// restent sur Vercel. Les hôtes épuisés → la DERNIÈRE [ApiException]
  /// reseauKO (les appelants basculent alors sur leur repli hors-ligne
  /// CacheLocal/SQLite).
  Future<dynamic> _executerJson(
    String path,
    Future<Response<dynamic>> Function(String urlAbsolu) appel, {
    required bool secourir5xx,
  }) async {
    await ensureInitialized();
    if (_urls.isEmpty) _reinitialiserHotes();
    // ⭐ V2.29.1 — /api/auth/* : le cookie de session NextAuth est lié au
    // domaine Vercel (Railway n'a ni ce cookie ni le callback) → épinglé.
    var depart = path.startsWith('/api/auth/')
        ? _indexHoteAuthent
        : (_hoteParChemin[path] ?? 0);
    if (depart < 0 || depart >= _urls.length) depart = 0;
    var derniere = const ApiException('Serveur injoignable', null, true);
    for (var essai = 0; essai < _urls.length; essai++) {
      final i = (depart + essai) % _urls.length;
      try {
        final response = await appel(_urls[i] + path);
        _verifierJson(response);
        _hoteParChemin[path] = i;
        return response.data;
      } on ApiException catch (e) {
        if (!e.reseauKO) rethrow; // refus applicatif → pas de secours
        final routable = e.statusCode == null ||
            secourir5xx ||
            e.statusCode == 404;
        if (!routable) rethrow;
        derniere = e;
      } on DioException catch (e) {
        final a = _erreurDio(e);
        if (!a.reseauKO) throw a; // refus applicatif → converti uniformément
        final routable = e.response == null ||
            secourir5xx ||
            a.statusCode == 404;
        if (!routable) throw a;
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

  /// ⭐ V2.29.9 — PUT binaire d'UN morceau d'upload multipart vers R2
  /// (URL pré-signée absolue) avec progression et retour de l'ETag.
  /// Dio NUD comme [putOctetsVersUrl] ; l'ETag renvoyé par R2 est
  /// exigé par l'assemblage (action « complete » du protocole multipart).
  Future<String> putMorceauEtEtag(
    String url,
    List<int> octets, {
    void Function(int envoyes, int total)? progression,
  }) async {
    final dioNu = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(minutes: 30),
      sendTimeout: const Duration(minutes: 30),
      // PAS de Content-Type explicite : la signature S3 ne le couvre pas.
      validateStatus: (status) => status != null && status >= 200 && status < 300,
    ));
    try {
      final reponse = await dioNu.put<String>(
        url,
        // Corps binaire d'UN morceau (~8 Mo) — dio pose le Content-Length
        // (requis par la signature S3) ; pas de Transfer-Encoding chunked.
        data: octets,
        options: Options(responseType: ResponseType.plain),
        onSendProgress: progression,
      );
      final etag = reponse.headers.value('etag');
      if (etag == null || etag.isEmpty) {
        throw Exception('ETag absent de la réponse R2 (assemblage impossible)');
      }
      return etag;
    } on DioException catch (e) {
      throw _erreurDio(e);
    } finally {
      dioNu.close();
    }
  }

  /// ⭐ V2.29.3 — URL absolue de l'hôte qui SERT réellement [chemin].
  ///
  /// Nécessaire pour les téléchargements SYSTÈMES (flutter_downloader sur
  /// Android) qui reçoivent une URL unique et ne peuvent pas basculer
  /// d'hôte : le backend Railway ne sert pas encore /api/books/* (404
  /// vérifié) alors que l'API Next.js du site si. Sonde légère HEAD :
  /// 404 = route absente de CET hôte → hôte suivant ; 405 = route
  /// présente (méthode refusée) → hôte valide ; 2xx/3xx → hôte valide.
  /// Le résultat est mémorisé comme pour les appels JSON (_hoteParChemin).
  Future<String> urlServante(String chemin) async {
    await ensureInitialized();
    if (_urls.isEmpty) _reinitialiserHotes();
    final memoire = _hoteParChemin[chemin];
    if (memoire != null && memoire >= 0 && memoire < _urls.length) {
      return _urls[memoire] + chemin;
    }
    for (var i = 0; i < _urls.length; i++) {
      try {
        await dio.head<dynamic>(_urls[i] + chemin);
        _hoteParChemin[chemin] = i;
        return _urls[i] + chemin;
      } on DioException catch (e) {
        final s = e.response?.statusCode;
        if (s != null && (s < 400 || s == 405)) {
          _hoteParChemin[chemin] = i;
          return _urls[i] + chemin;
        }
        // 404 (route absente), 5xx, réseau KO → hôte suivant.
      }
    }
    // Aucun hôte ne sert cette route : renvoyer le primaire — l'appelant
    // garde son repli (URL brute du stockage) et l'échec est clair.
    return _urls[0] + chemin;
  }

  /// ⭐ V2.29.3 — TÉLÉCHARGEMENT DE FICHIER avec secours multi-hôtes.
  ///
  /// Même routage que les appels JSON : [chemin] est essayé sur l'hôte
  /// mémorisé pour ce chemin (défaut : primaire Railway), puis sur les
  /// hôtes suivants en cas d'échec réseau ou de 404 « route absente ».
  /// Un refus applicatif (401/403…) reste un échec réel — pas de bascule.
  Future<void> telechargerAvecSecours(
    String chemin,
    String cheminFichier, {
    void Function(int recus, int total)? onProgress,
  }) async {
    await ensureInitialized();
    if (_urls.isEmpty) _reinitialiserHotes();
    var depart = _hoteParChemin[chemin] ?? 0;
    if (depart < 0 || depart >= _urls.length) depart = 0;
    Object derniere = const ApiException('Serveur injoignable', null, true);
    for (var essai = 0; essai < _urls.length; essai++) {
      final i = (depart + essai) % _urls.length;
      try {
        await dio.download(
          _urls[i] + chemin,
          cheminFichier,
          onReceiveProgress: onProgress,
        );
        _hoteParChemin[chemin] = i;
        return;
      } on DioException catch (e) {
        final statut = e.response?.statusCode;
        final echecReseau = e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.badCertificate;
        // Route absente de CET hôte (404) ou réseau KO → hôte suivant ;
        // refus applicatif → échec réel.
        if (!echecReseau && statut != 404) rethrow;
        derniere = e;
      }
    }
    throw derniere;
  }

  /// ⭐ V2.29.7 — POST JSON → OCTETS avec secours multi-hôtes.
  ///
  /// Pour les rapports PDF du staff (POST /secretariat/api/rapports,
  /// POST /tresorerie/api/rapports) : le corps part en JSON, la réponse
  /// est un document binaire (application/pdf). Même routage que les
  /// appels JSON (mémoire par chemin, 404/réseau KO → hôte suivant).
  Future<Uint8List> postOctetsAvecSecours(
    String chemin,
    Object body,
  ) async {
    await ensureInitialized();
    if (_urls.isEmpty) _reinitialiserHotes();
    var depart = _hoteParChemin[chemin] ?? 0;
    if (depart < 0 || depart >= _urls.length) depart = 0;
    Object derniere = const ApiException('Serveur injoignable', null, true);
    for (var essai = 0; essai < _urls.length; essai++) {
      final i = (depart + essai) % _urls.length;
      try {
        final r = await dio.post<List<int>>(
          _urls[i] + chemin,
          data: body,
          options: Options(responseType: ResponseType.bytes),
        );
        _hoteParChemin[chemin] = i;
        return Uint8List.fromList(r.data ?? const <int>[]);
      } on DioException catch (e) {
        final statut = e.response?.statusCode;
        final echecReseau = e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.badCertificate;
        // Erreur applicative JSON (bytes) → message FR du serveur.
        if (!echecReseau && statut != 404) {
          var message = 'Erreur lors de la génération du document.';
          final donnees = e.response?.data;
          if (donnees is Uint8List) {
            try {
              final json = jsonDecode(utf8.decode(donnees));
              if (json is Map && json['error'] is String) {
                message = json['error'] as String;
              }
            } catch (_) {/* corps non JSON */}
          }
          throw ApiException(message, statut, false);
        }
        derniere = e;
      }
    }
    throw derniere;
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
