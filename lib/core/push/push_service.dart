/// ⭐ V1.4 — Notifications push (FCM) de l'app Christ Libère.
///
/// L'application est prévenue — MÊME FERMÉE ou en arrière-plan — quand :
///   • quelqu'un l'appelle en privé (notification haute priorité) ;
///   • elle reçoit un message privé.
///
/// ARCHITECTURE (identique au web, zéro secret dans l'APK) :
///   • Les identifiants Firebase PUBLICS arrivent par `--dart-define`
///     (FIREBASE_API_KEY, FIREBASE_APP_ID, FIREBASE_SENDER_ID,
///     FIREBASE_PROJECT_ID) — construisables sur la machine du pasteur SANS
///     google-services.json ;
///   • Le token FCM de l'appareil est envoyé au backend du projet mère
///     (POST /api/yeshua-connect/devices) qui seul détient la clé privée
///     du compte de service (Vercel) et déclenche les envois ;
///   • Sans identifiants fournis : le push se désactive PROPREMENT (aucune
///     erreur, tout le reste de l'app fonctionne à l'identique).
///
/// Android : les notifications envoyées par le serveur (payload
/// `notification`) s'affichent automatiquement dans le bac système quand
/// l'app est en arrière-plan/fermée — aucun plugin d'affichage requis.
/// iOS : nécessite APNs configuré côté Firebase (voir
/// deploy/push-notifications/README.md du dépôt web).
library;

import 'dart:async' show StreamController;
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
// ⭐ V2.19.0 — canal Android « annonces_ministere » (importance MAX +
// sonnerie) : la notification d'annonce/actualité SONNE même quand
// l'application est fermée (directive du pasteur : « une push
// notification avec une sonnerie, exactement comme WhatsApp »).
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../data/api/api_client.dart';

/// Identifiants Firebase publics injectés au build :
/// flutter build apk --release --dart-define=FIREBASE_API_KEY=... etc.
const String _kApiKey = String.fromEnvironment('FIREBASE_API_KEY');
const String _kAppId = String.fromEnvironment('FIREBASE_APP_ID');
const String _kSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
const String _kProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

/// Le push est-il activé sur CE build ?
bool get pushConfigured =>
    _kApiKey.isNotEmpty &&
    _kAppId.isNotEmpty &&
    _kSenderId.isNotEmpty &&
    _kProjectId.isNotEmpty;

/// Handler d'arrière-plan (doit être une fonction de HAUT NIVEAU).
/// Les messages avec payload `notification` sont affichés par le système
/// AVANT même ce handler ; il sert aux messages data et au maintien du
/// canal FCM ouvert.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Rien à faire localement : la sonnerie d'appel et le badge de messages
  // sont repris par le polling au lancement de l'app.
}

/// État mutable du service (séparé de la classe pour permettre un
/// constructeur `const` — exigé par le linter `prefer_const_constructors`).
class _PushState {
  FirebaseMessaging? messaging;
  String? lastToken;
  bool registered = false;
}

final _PushState _state = _PushState();

// ═════════════════════════════════════════════════════════════════
//  ⭐ V2.17 — ANNONCES DU MINISTÈRE (directive du pasteur : « quand
//  une annonce est publiée, les utilisateurs reçoivent la
//  notification sur leur mobile »).
//
//  Le backend (Mouvement-Christ-Libere V3.120) envoie un push FCM à
//  chaque publication — data: { type: 'annonce_ministere' }.
//  · App fermée / arrière-plan → notification SYSTÈME automatique
//    (payload `notification`) ; l'ouverture émet sur [annoncesOuvertes].
//  · App AU PREMIER PLAN → pas de notification système : le message
//    émet sur [annoncesRecues] (SnackBar « Nouvelle annonce »).
// ═════════════════════════════════════════════════════════════════

/// Messages d'annonce reçus alors que l'app est AU PREMIER PLAN
/// (affichage : SnackBar avec action « Ouvrir » — cf. app.dart).
final StreamController<RemoteMessage> _annoncesRecues =
    StreamController<RemoteMessage>.broadcast();

/// Ouvertures de notification d'annonce (tap sur la notification
/// système, app en arrière-plan ou TERMINÉE) → navigation vers
/// /app/annonces (cf. app.dart).
final StreamController<RemoteMessage> _annoncesOuvertes =
    StreamController<RemoteMessage>.broadcast();

/// ⭐ V2.18.5 — DIRECTS DE CANAUX : « lorsqu'un direct est lancé, ça doit
/// sonner sur le téléphone des autres ». Le serveur envoie un push FCM
/// `data.type = "direct_canal"` à tous les membres du canal ; ici on
/// différencie le premier plan (SnackBar + shofar, app.dart) des ouvertures
/// de notification (navigation vers le canal).
final StreamController<RemoteMessage> _directsRecues =
    StreamController<RemoteMessage>.broadcast();
final StreamController<RemoteMessage> _directsOuvertes =
    StreamController<RemoteMessage>.broadcast();
RemoteMessage? _directInitiale;

/// ⭐ V2.22 — LIVES DU MINISTÈRE (demande du pasteur : « lorsque le live
/// est programmé, ils doivent avoir une push notification… et pour les
/// lives en cours aussi »). Le serveur envoie `data.type = "live_annonce"`
/// (live programmé / reprogrammé / annulé — relay V3.36) ou
/// `"live_en_cours"` (le direct démarre — /api/live/start) avec
/// `data.liveId` ; l'app ouvre la page du live au tap.
final StreamController<RemoteMessage> _livesRecues =
    StreamController<RemoteMessage>.broadcast();
final StreamController<RemoteMessage> _livesOuvertes =
    StreamController<RemoteMessage>.broadcast();
RemoteMessage? _liveInitial;

/// Message initial mémorisé (app ouverte depuis une notification alors
/// qu'elle était TERMINÉE — le flux broadcast pourrait émettre avant
/// tout abonnement ; la racine de l'app consomme ce cache au démarrage).
RemoteMessage? _annonceInitiale;

class PushService {
  const PushService._();

  static const PushService instance = PushService._();

  bool get isAvailable => _state.messaging != null;

  /// Ce message FCM est-il une ANNONCE DU MINISTÈRE ?
  static bool _estAnnonce(RemoteMessage message) =>
      message.data['type'] == 'annonce_ministere';

  /// ⭐ V2.18.5 — Ce message FCM est-il le lancement d'un DIRECT de canal ?
  static bool _estDirectCanal(RemoteMessage message) =>
      message.data['type'] == 'direct_canal';

  /// ⭐ V2.22 — Ce message FCM est-il une annonce de LIVE du ministère ?
  /// (programmée, reprogrammée, annulée ou EN COURS.)
  static bool _estLive(RemoteMessage message) =>
      message.data['type'] == 'live_annonce' ||
      message.data['type'] == 'live_en_cours';

  /// Lives du ministère reçus AU PREMIER PLAN (SnackBar — app.dart).
  static Stream<RemoteMessage> get livesRecues => _livesRecues.stream;

  /// Ouvertures de notification de live (navigation — app.dart).
  static Stream<RemoteMessage> get livesOuvertes => _livesOuvertes.stream;

  /// Live d'ouverture mémorisé au lancement (app terminée) — consommé
  /// UNE fois au démarrage par la racine de l'app, puis null.
  static RemoteMessage? prendreLiveInitial() {
    final m = _liveInitial;
    _liveInitial = null;
    return m;
  }

  /// Directs reçus AU PREMIER PLAN (SnackBar + sonnerie — app.dart s'abonne).
  static Stream<RemoteMessage> get directsRecues => _directsRecues.stream;

  /// Ouvertures de notification de direct (navigation — app.dart s'abonne).
  static Stream<RemoteMessage> get directsOuvertes => _directsOuvertes.stream;

  /// Direct d'ouverture mémorisé au lancement (app terminée) — consommé
  /// UNE fois au démarrage par la racine de l'app, puis null.
  static RemoteMessage? prendreDirectInitial() {
    final m = _directInitiale;
    _directInitiale = null;
    return m;
  }

  /// Annonces reçues AU PREMIER PLAN (SnackBar — app.dart s'abonne).
  static Stream<RemoteMessage> get annoncesRecues => _annoncesRecues.stream;

  /// Ouvertures de notification d'annonce (navigation — app.dart s'abonne).
  static Stream<RemoteMessage> get annoncesOuvertes => _annoncesOuvertes.stream;

  /// Annonce d'ouverture mémorisée au lancement (app terminée) — à
  /// consommer UNE fois au démarrage par la racine de l'app, puis null.
  static RemoteMessage? prendreAnnonceInitiale() {
    final m = _annonceInitiale;
    _annonceInitiale = null;
    return m;
  }

  /// Initialise Firebase + FCM si les identifiants sont fournis au build.
  /// À appeler UNE fois au démarrage (main) — silencieux si non configuré.
  Future<void> init() async {
    if (!pushConfigured) {
      // Pas d'identifiants → build sans push : tout le reste fonctionne.
      return;
    }
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _kApiKey,
          appId: _kAppId,
          messagingSenderId: _kSenderId,
          projectId: _kProjectId,
        ),
      );
      final messaging = FirebaseMessaging.instance;
      _state.messaging = messaging;

      // Messages reçus en arrière-plan (fonction de haut niveau).
      FirebaseMessaging.onBackgroundMessage(
          _firebaseMessagingBackgroundHandler);

      // ⭐ V2.17 — ANNONCES DU MINISTÈRE au premier plan : pas de
      // notification système quand l'app est ouverte — on émet pour que
      // la racine affiche un SnackBar (app.dart).
      FirebaseMessaging.onMessage.listen((message) {
        if (_estAnnonce(message)) _annoncesRecues.add(message);
        // ⭐ V2.18.5 — lancement d'un direct de canal au premier plan.
        if (_estDirectCanal(message)) _directsRecues.add(message);
        // ⭐ V2.22 — live du ministère (programmée / en cours).
        if (_estLive(message)) _livesRecues.add(message);
      });

      // ⭐ V2.17 — Ouverture d'une notification d'annonce (app en
      // arrière-plan) → navigation vers les annonces.
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        if (_estAnnonce(message)) _annoncesOuvertes.add(message);
        if (_estDirectCanal(message)) _directsOuvertes.add(message);
        // ⭐ V2.22 — ouverture d'une notification de live → page du live.
        if (_estLive(message)) _livesOuvertes.add(message);
      });

      // ⭐ V2.17 — Ouverture depuis une notification alors que l'app
      // était TERMINÉE : mémorisé + diffusé (selon qui arrive en premier).
      messaging.getInitialMessage().then((message) {
        if (message != null && _estAnnonce(message)) {
          _annonceInitiale = message;
          _annoncesOuvertes.add(message);
        }
        if (message != null && _estDirectCanal(message)) {
          _directInitiale = message;
          _directsOuvertes.add(message);
        }
        // ⭐ V2.22 — live du ministère (page du live ouverte au démarrage).
        if (message != null && _estLive(message)) {
          _liveInitial = message;
          _livesOuvertes.add(message);
        }
      });

      // ⭐ V2.19.0 — CRÉATION DU CANAL « annonces_ministere » (Android 8+)
      // : importance MAX + sonnerie — le serveur référence ce canal dans
      // le payload FCM (android.channel_id) ; la notification d'une
      // annonce ou d'une actualité publiée SOUNE alors même app fermée
      // (affichage système automatique, comme WhatsApp).
      try {
        const canalAnnonces = AndroidNotificationChannel(
          'annonces_ministere',
          'Annonces & Actualités du ministère',
          description:
              'Nouvelle annonce ou actualité publiée par le Mouvement Christ Libère.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        );
        // flutter_local_notifications 17.x : le constructeur n'est PAS
        // const — instanciation directe (correctif compilation release).
        await FlutterLocalNotificationsPlugin()
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(canalAnnonces);
      } catch (_) {
        // Canal déjà créé / plateforme non Android : best-effort.
      }

      // ⭐ V2.22 — CANAL « directs_ministere » : le serveur référence ce
      // canal dans les payloads de LIVE (programmée, reprogrammée, annulée
      // ou en cours) — importance MAX + sonnerie pour ne rater aucun
      // direct du ministère.
      try {
        final canalDirects = AndroidNotificationChannel(
          'directs_ministere',
          'Lives du ministère',
          description:
              'Lives programmés et directs en cours du Mouvement Christ Libère.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        );
        await FlutterLocalNotificationsPlugin()
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(canalDirects);
      } catch (_) {
        // Canal déjà créé / plateforme non Android : best-effort.
      }

      // Rotation du token → ré-enregistrement au backend.
      messaging.onTokenRefresh.listen((_) {
        _state.registered = false;
        _state.lastToken = null;
        // Si une session est déjà ouverte, on ré-enregistre immédiatement.
        registerIfAuthenticated();
      });
    } catch (_) {
      // Firebase indisponible sur CET appareil/build → push désactivé,
      // aucune conséquence sur le reste de l'application.
      _state.messaging = null;
    }
  }

  /// Demande la permission de notification (Android 13+, iOS) puis
  /// enregistre le token au backend. À appeler APRÈS une connexion
  /// réussie (le serveur associe le token à l'utilisateur de la SESSION).
  Future<void> registerIfAuthenticated() async {
    final messaging = _state.messaging;
    if (messaging == null) return;

    try {
      // Permission (nécessaire Android 13+ / iOS) — si refusée, on n'insiste
      // pas : l'utilisateur pourra l'activer dans les réglages du téléphone.
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }

      final token = await messaging.getToken();
      if (token == null || token == _state.lastToken) return;
      _state.lastToken = token;

      // Enregistrement auprès du backend partagé (userId = session serveur,
      // JAMAIS envoyé depuis le mobile — même règle que partout).
      await ApiClient.instance.postJson(
        '/api/yeshua-connect/devices',
        body: {
          'token': token,
          'platform': Platform.isIOS ? 'ios' : 'android',
        },
      );
      _state.registered = true;
    } on ApiException {
      // Session expirée / réseau : retenté à la prochaine connexion.
    } catch (_) {
      // Best effort — jamais bloquant.
    }
  }

  /// Désactive l'appareil au backend (déconnexion volontaire : plus aucune
  /// notification envoyée jusqu'à la prochaine connexion).
  Future<void> unregister() async {
    final token = _state.lastToken;
    if (token == null || !_state.registered) return;
    try {
      await ApiClient.instance.deleteJson(
        '/api/yeshua-connect/devices',
        queryParameters: {'token': token},
      );
    } catch (_) {
      // Best effort.
    } finally {
      _state.registered = false;
    }
  }
}
