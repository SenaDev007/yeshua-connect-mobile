// ⭐ REPRODUCTION / NON-RÉGRESSION — page live publique mobile (parité web).
//
// Retour utilisateur (après V2.27.1) : « sur la page live, on ne voit pas
// l'écran, on ne voit pas la miniature, on ne voit pas la zone de
// commentaire — rien de la version web n'est sur mobile ».
//
// Cause : l'entrée SANS id (`/app/live` — menu tiroir, notification sans
// liveId) ne résolvait QUE le live EN COURS. Avec un live simple PROGRAMMÉ
// (cas réel : "Temps de prière et d'exhortation" du 9 décembre), l'écran
// restait sur la vue nue « Aucun direct en cours » — ni écran vidéo 16/9,
// ni miniature, ni compte à rebours, ni chat. Le web, lui, ouvre TOUJOURS
// la page complète (/live/[id] via upcoming-live-float).
//
// Ce test monte le VRAI LiveScreen avec les VRAIES réponses de l'API
// (payloads capturés sur le serveur de production) et vérifie que les deux
// entrées (avec id / sans id) affichent la page complète.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yeshua_connect/data/api/api_client.dart';
import 'package:yeshua_connect/ui/screens/live_screen.dart';

const String _idLive = 'cmx7wa8hf0001ky073wygpjli';

// Miniature 1×1 PNG réelle (comme les data-URLs compressées du serveur).
const String _miniatureData =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';
const String _portraitData =
    'data:image/jpeg;base64,/9j/4AAQSkZJRgABAQEAYABgAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAACf/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AVN//2Q==';

Map<String, dynamic> _liveReel() => <String, dynamic>{
      'id': _idLive,
      'title': "Temps de prière et d'exhortation",
      'description': 'Une soirée de prière et d\'exhortation avec le serviteur.',
      // ⭐ FIX V2.29.3 — date ANCRÉE LOIN DANS LE FUTUR : la fixture
      // portait « aujourd'hui + 6 j » (écrite le 03/12/2026 → 09/12/2026
      // 21:30Z) et le test a cassé le jour où la date réelle l'a rattrapée.
      // Un test de page « live programmé » doit rester programmé pour
      // toujours → 2030, quel que soit le jour de l'exécution.
      'scheduledAt': '2030-01-20T18:30:00.000Z',
      'startedAt': '2026-12-03T18:40:35.446Z',
      'endedAt': '2026-12-03T18:43:35.412Z',
      'status': 'SCHEDULED',
      'servantName': 'Afrika',
      'servantCode': 'afrika',
      'servantPortraitUrl': _portraitData,
      'thumbnailUrl': _miniatureData,
      'youtubeUrl': null,
      'facebookUrl': null,
      'tiktokUrl': null,
      'isPaused': false,
      'pausedAt': null,
      'viewerCount': 0,
    };

/// Adaptateur dio : sert les MÊMES réponses que le serveur de production
/// (captées par curl avant le fix) — aucune vraie requête réseau.
class AdaptateurApiFictif implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    // ⭐ V2.29 — le client API passe des URL ABSOLUES (secours multi-hôtes)
    // : le chemin réel se lit sur options.uri.path.
    final chemin = options.uri.path;
    final methode = options.method;
    String corps;
    if (chemin.startsWith('/api/auth/')) {
      corps = '{}';
    } else if (chemin == '/api/live/active') {
      corps = '{"live":null}';
    } else if (chemin == '/api/live/next') {
      corps = jsonEncode({'live': _liveReel()});
    } else if (chemin == '/api/live/$_idLive/stream') {
      corps =
          '{"mode":"off","reason":"Le live n\'est pas en cours"}';
    } else if (chemin == '/api/live/$_idLive/chat') {
      corps = '{"messages":[]}';
    } else if (chemin == '/api/live/$_idLive/viewers') {
      corps = methode == 'GET' ? '{"count":0}' : '{}';
    } else if (chemin == '/api/live/$_idLive/like') {
      corps = methode == 'GET' ? '{"likes":3}' : '{"success":true,"likes":4}';
    } else {
      debugPrint('── ADAPTATEUR : chemin non apparié : "$chemin" (méthode $methode)');
      corps = '{}';
    }
    return ResponseBody.fromString(
      corps,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

/// Documents de l'app redirigés vers un dossier temporaire (le client API
/// y stocke son cookie jar — path_provider est absent des tests).
class CheminsFictifs extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async => '/tmp/yc-live-tests';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Les Formatters (intl) utilisent la locale fr — données absentes des
    // tests sans cette initialisation.
    await initializeDateFormatting('fr');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PathProviderPlatform.instance = CheminsFictifs();
  });

  Future<ProviderContainer> pomper(WidgetTester tester,
      {String? liveId}) async {
    // Fenêtre PORTRAIT de téléphone réel (par défaut les tests font du
    // paysage 800×600 → overflow artificiel de la Column du corps).
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final conteneur = ProviderContainer();
    await ApiClient.instance.ensureInitialized();
    ApiClient.instance.dio.httpClientAdapter = AdaptateurApiFictif();
    await tester.pumpWidget(UncontrolledProviderScope(
      container: conteneur,
      child: MaterialApp(
        home: liveId == null ? const LiveScreen() : LiveScreen(liveId: liveId),
      ),
    ));
    return conteneur;
  }

  /// Fait tourner l'horloge de test pour laisser les pollings résoudre,
  /// collecte la PREMIÈRE exception éventuelle.
  Future<String> tourner(WidgetTester tester, int ms, {String? jusquA}) async {
    var exception = '';
    const pas = Duration(milliseconds: 250);
    for (var t = 0; t < ms; t += 250) {
      await tester.pump(pas);
      final e = tester.takeException();
      if (e != null && exception.isEmpty) exception = '$e';
      // ⭐ FIX V2.29.8 — sortie dès que l'écran attendu est affiché : la
      // chaîne async (cookie jar sur le système de fichiers RÉEL + dio)
      // ne se résout pas toujours dans un budget de pumps fixes quand la
      // suite complète tourne en parallèle (flakiness constatée).
      if (jusquA != null && find.text(jusquA).evaluate().isNotEmpty) break;
      // ⭐ Fenêtre runAsync : le cookie jar écrit de VRAIS fichiers (I/O
      // système) — sous FakeAsync, ces futures ne se résolvent que si le
      // vrai event loop avance. Une courte fenêtre toutes les ~1 s de
      // pumps rend le test déterministe, y compris au tout premier run
      // à froid (cache pub + compilation) de la suite complète.
      if (t % 1000 == 0) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
      }
    }
    final textes = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? t.textSpan?.toPlainText())
        .where((s) => s != null && s.trim().isNotEmpty)
        .toSet()
        .toList();
    debugPrint('── TEXTES AFFICHÉS (${textes.length}) : $textes');
    return exception;
  }

  void attendrePageComplete(WidgetTester tester) {
    // La page complète du live (parité web) :
    expect(find.text('LIVE PROGRAMMÉ'), findsOneWidget,
        reason: 'Écran « live programmé » (l\'écran attendu)');
    expect(find.text('CHAT EN DIRECT'), findsOneWidget,
        reason: 'Zone de commentaires');
    expect(find.text("Temps de prière et d'exhortation"), findsWidgets,
        reason: 'Titre du live dans le corps de page');
    expect(find.text('Pré-inscription →'), findsWidgets,
        reason: 'Action pré-inscription (web)');
    expect(find.text('Aucun direct en cours'), findsNothing,
        reason: 'Jamais l\'écran nu quand un live existe');
    // Le compte à rebours (pastille or) est présent sous une forme ou
    // une autre (« 3 j … »).
    expect(
        find.byWidgetPredicate((w) =>
            w is Text &&
            w.data != null &&
            RegExp(r'^\d+ j \d+ h$').hasMatch(w.data!)),
        findsOneWidget,
        reason: 'Compte à rebours du live programmé');
  }

  testWidgets('Entrée SANS id + live PROGRAMMÉ → page complète (fix)',
      (tester) async {
    final conteneur = await pomper(tester);
    addTearDown(conteneur.dispose);

    final exception = await tourner(tester, 15000, jusquA: 'LIVE PROGRAMMÉ');
    if (exception.isNotEmpty) debugPrint('EXCEPTION : $exception');
    expect(exception, isEmpty);
    attendrePageComplete(tester);
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('Entrée AVEC id → page complète (non-régression)',
      (tester) async {
    final conteneur = await pomper(tester, liveId: _idLive);
    addTearDown(conteneur.dispose);

    final exception = await tourner(tester, 15000, jusquA: 'LIVE PROGRAMMÉ');
    if (exception.isNotEmpty) debugPrint('EXCEPTION : $exception');
    expect(exception, isEmpty);
    attendrePageComplete(tester);
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 2)));
}
