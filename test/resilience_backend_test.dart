// ⭐ V2.29 — RÉSILIENCE BACKEND (incident « Vercel suspend le web »).
//
// L'app mobile consomme le backend Next.js de l'app web (Vercel). Quand
// Vercel SUSPEND ce déploiement, le domaine peut répondre normalement
// (402 « Payment Required », page HTML du portail d'erreur, voire 200
// HTML) : sans détection, l'app croyait le serveur sain — écrans vides,
// session non restaurée, repli hors-ligne jamais déclenché. Et sans
// secours, aucun hôte de remplacement n'était possible.
//
// Vérifié ici :
//   1. page HTML (même en 200) → ApiException reseauKO (repli hors-ligne) ;
//   2. 402 → ApiException reseauKO ;
//   3. GET : le primaire 503 → BASCULE automatique sur l'hôte de secours,
//      hôte gagnant mémorisé (pas de re-essai du primaire mort) ;
//   4. POST : un 5xx du primaire n'est PAS rejoué sur le secours (pas de
//      double envoi — l'écriture reste en échec « serveur injoignable »).
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    var statut = 200;
    var type = Headers.jsonContentType;
    var corps = '{"ok":true,"hote":"$hote"}';
    if (hote == 'primaire.test' && chemin == '/api/sync-ok') {
      statut = 503;
      type = 'text/plain';
      corps = 'Service Unavailable';
    } else if (hote == 'primaire.test' && chemin == '/api/suspension-html') {
      type = 'text/html';
      corps = '<!DOCTYPE html><html><body>This deployment was suspended '
          '(DEPLOYMENT_BLOCKED)</body></html>';
    } else if (hote == 'primaire.test' && chemin == '/api/402') {
      statut = 402;
      type = 'text/plain';
      corps = 'Payment Required';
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
    SharedPreferences.setMockInitialValues({});
    PathProviderPlatform.instance = CheminsFictifs();
    adaptateur = AdaptateurResilience();
  });

  Future<void> preparer({bool avecSecours = true}) async {
    await ApiClient.instance.ensureInitialized();
    ApiClient.instance.dio.httpClientAdapter = adaptateur;
    ApiClient.instance.reconfigurerHotes(avecSecours
        ? <String>['https://primaire.test', 'https://secours.test']
        : <String>['https://primaire.test']);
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
        'secours.test'), reason: 'La page HTML n\'arrête pas la bascule');
  });

  test('GET : primaire 503 → bascule sur le secours + hôte mémorisé',
      () async {
    await preparer();
    final data = await ApiClient.instance.getJson('/api/sync-ok');
    expect(data, isA<Map>().having((m) => m['hote'], 'hôte répondant',
        'secours.test'), reason: 'La réponse vient du SECOURS');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('yc_api_hote_actif'), 1,
        reason: 'L\'hôte gagnant est mémorisé');
    // La requête suivante va DIRECTEMENT au secours (pas de re-essai du
    // primaire mort à chaque appel).
    adaptateur.journal.clear();
    await ApiClient.instance.getJson('/api/sync-ok');
    expect(adaptateur.journal.where((j) => j.contains('primaire.test')),
        isEmpty, reason: 'Plus aucun contact du primaire');
    expect(adaptateur.journal.length, 1);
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
    expect(adaptateur.journal.where((j) => j.contains('secours.test')),
        isEmpty, reason: 'Écriture non rejouée (pas de double envoi)');
    expect(adaptateur.journal.length, 1);
  });
}
