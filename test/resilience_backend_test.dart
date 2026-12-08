// ⭐ V2.29.1 — BACKEND PARTAGÉ RAILWAY + SECOURS VERCEL PAR ROUTE.
//
// Le mobile consomme le backend Railway officiel
// (api.mouvementchristlibere.com — le même que le web) comme hôte
// PRIMAIRE, et le déploiement Vercel comme secours pour les routes que
// le backend n'a pas encore (NextAuth, sync du contenu). Vérifié ici :
//   1. page HTML du portail (même en 200) → « serveur injoignable » ;
//   2. 402 (limites/compte — suspension) → « serveur injoignable » ;
//   3. GET : primaire 503 → bascule sur le secours, et le chemin
//      MÉMORISE son hôte gagnant (plus aucun contact du primaire) ;
//   4. après repli d'un chemin, un AUTRE chemin démarre au primaire
//      (mémoire par chemin — Railway reste le primaire des autres routes) ;
//   5. POST : 404 « route absente » du primaire → bascule (une route
//      absente n'a jamais pu traiter la requête — pas de double envoi) ;
//   6. POST : 503 du primaire → PAS de bascule (requête peut-être
//      traitée — pas de double envoi) ;
//   7. /api/auth/* : épinglé sur l'hôte Vercel (cookie de session lié au
//      domaine — Railway n'a ni ce cookie ni le callback NextAuth).
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:yeshua_connect/data/api/api_client.dart';

/// Enregistre (méthode, URL) de chaque requête et sert des réponses par
/// hôte/chemin — AUCUNE vraie requête réseau.
class AdaptateurResilience implements HttpClientAdapter {
  final List<String> journal = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    journal.add('${options.method} ${options.uri}');
    final hote = options.uri.host;
    final chemin = options.uri.path;
    final methode = options.method;
    var statut = 200;
    var type = Headers.jsonContentType;
    var corps = '{"ok":true,"hote":"$hote"}';

    if (hote == 'railway.test') {
      if (chemin == '/api/sync-ok') {
        statut = 503;
        type = 'text/plain';
        corps = 'Service Unavailable';
      } else if (chemin == '/api/suspension-html') {
        type = 'text/html';
        corps = '<!DOCTYPE html><html><body>This deployment was suspended '
            '(DEPLOYMENT_BLOCKED)</body></html>';
      } else if (chemin == '/api/402') {
        statut = 402;
        type = 'text/plain';
        corps = 'Payment Required';
      } else if (chemin == '/api/route-absente') {
        statut = 404;
        type = 'application/json';
        corps = '{"error":"Route non trouvée: $methode $chemin"}';
      }
      // /api/auth/session et /api/live/next → 200 JSON par défaut.
    }
    return ResponseBody.fromString(corps, statut,
        headers: {Headers.contentTypeHeader: [type]});
  }
}

/// Documents de l'app redirigés (path_provider absent des tests).
class CheminsFictifs extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async => '/tmp/yc-resilience';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AdaptateurResilience adaptateur;

  setUp(() {
    PathProviderPlatform.instance = CheminsFictifs();
    adaptateur = AdaptateurResilience();
  });

  Future<void> preparer({bool avecSecours = true}) async {
    await ApiClient.instance.ensureInitialized();
    ApiClient.instance.dio.httpClientAdapter = adaptateur;
    ApiClient.instance.reconfigurerHotes(avecSecours
        ? <String>['https://railway.test', 'https://vercel.app.test']
        : <String>['https://railway.test']);
  }

  test('Page HTML du portail (même en 200) → « serveur injoignable »',
      () async {
    // Hôte UNIQUE : la classification est observable directement (avec un
    // secours, la bascule réussirait — cf. test suivant).
    await preparer(avecSecours: false);
    await expectLater(
      ApiClient.instance.getJson('/api/suspension-html'),
      throwsA(isA<ApiException>()
          .having((e) => e.reseauKO, 'reseauKO', true)
          .having((e) => e.statusCode, 'statut', 200)),
    );
  });

  test('402 (limites/compte — suspension) → « serveur injoignable »',
      () async {
    await preparer(avecSecours: false);
    await expectLater(
      ApiClient.instance.getJson('/api/402'),
      throwsA(isA<ApiException>()
          .having((e) => e.reseauKO, 'reseauKO', true)
          .having((e) => e.statusCode, 'statut', 402)),
    );
  });

  test('GET : primaire suspendu (page HTML) → la réponse vient du secours',
      () async {
    await preparer();
    final data = await ApiClient.instance.getJson('/api/suspension-html');
    expect(data, isA<Map>().having((m) => m['hote'], 'hôte répondant',
        'vercel.app.test'), reason: 'La page HTML n\'arrête pas la bascule');
  });

  test('GET : primaire 503 → bascule sur le secours + chemin mémorisé',
      () async {
    await preparer();
    final data = await ApiClient.instance.getJson('/api/sync-ok');
    expect(data, isA<Map>().having((m) => m['hote'], 'hôte répondant',
        'vercel.app.test'), reason: 'La réponse vient du SECOURS');
    // La requête suivante SUR LE MÊME CHEMIN va directement au secours
    // (mémoire par chemin — pas de re-essai du primaire à chaque appel).
    adaptateur.journal.clear();
    await ApiClient.instance.getJson('/api/sync-ok');
    expect(adaptateur.journal.where((j) => j.contains('railway.test')),
        isEmpty, reason: 'Plus aucun contact du primaire pour ce chemin');
    expect(adaptateur.journal.length, 1);
  });

  test('Mémoire PAR CHEMIN : un autre chemin redémarre au primaire',
      () async {
    await preparer();
    await ApiClient.instance.getJson('/api/sync-ok'); // bascule → secours
    adaptateur.journal.clear();
    // Un chemin jamais vu part du primaire (Railway), comme le veut
    // l'architecture « backend partagé ».
    await ApiClient.instance.getJson('/api/live/next');
    expect(adaptateur.journal.first.contains('railway.test'), isTrue,
        reason: 'Le premier essai du nouveau chemin vise Railway');
  });

  test('POST : 404 « route absente » du primaire → bascule sur le secours',
      () async {
    await preparer();
    final data = await ApiClient.instance
        .postJson('/api/route-absente', body: {'x': 1});
    expect(data, isA<Map>().having((m) => m['hote'], 'hôte répondant',
        'vercel.app.test'),
        reason: 'Une route absente n\'a jamais pu traiter la requête');
  });

  test('POST : le 5xx du primaire n\'est PAS rejoué sur le secours',
      () async {
    await preparer();
    await expectLater(
      ApiClient.instance.postJson('/api/sync-ok', body: {'x': 1}),
      throwsA(isA<ApiException>()
          .having((e) => e.reseauKO, 'reseauKO', true)
          .having((e) => e.statusCode, 'statut', 503)),
    );
    expect(adaptateur.journal.where((j) => j.contains('vercel.app.test')),
        isEmpty, reason: 'Écriture non rejouée (pas de double envoi)');
    expect(adaptateur.journal.length, 1);
  });

  test('/api/auth/* : épinglé sur l\'hôte Vercel dès le premier appel',
      () async {
    await preparer();
    final data = await ApiClient.instance.getJson('/api/auth/session');
    expect(data, isA<Map>().having((m) => m['hote'], 'hôte répondant',
        'vercel.app.test'),
        reason: 'Le cookie de session NextAuth est lié au domaine Vercel');
    expect(adaptateur.journal.where((j) => j.contains('railway.test')),
        isEmpty, reason: 'Aucun contact Railway pour l\'authentification');
  });
}
