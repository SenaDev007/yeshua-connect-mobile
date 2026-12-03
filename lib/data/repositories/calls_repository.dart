/// Appels audio/vidéo — signalisation REST `calls/signal` (V3.1/V3.20)
/// + ARBITRAGE MULTIMÉDIA `calls/media` (⭐ V3.21 : LiveKit → Agora → Daily)
/// + DIRECT DE CANAL : lancer/arrêter/publier + upload GITHUB (V2.18.6).
library;

import 'dart:io';

import 'package:dio/dio.dart';

import '../api/api_client.dart';
import '../models/call_model.dart';

/// ⭐ V3.21 — Bundle d'un fournisseur multimédia renvoyé par /calls/media
/// (miroir de la réponse web). `exhausted` = chaîne épuisée.
class MediaBundleModel {
  final String? provider; // livekit | agora | daily | null
  final bool exhausted;
  final String? reason;

  final String? livekitUrl;
  final String? livekitToken;

  final String? agoraAppId;
  final String? agoraToken;
  final String? agoraChannel;
  final int? agoraUid;

  final String? dailyUrl;
  final String? dailyToken;

  const MediaBundleModel({
    this.provider,
    this.exhausted = false,
    this.reason,
    this.livekitUrl,
    this.livekitToken,
    this.agoraAppId,
    this.agoraToken,
    this.agoraChannel,
    this.agoraUid,
    this.dailyUrl,
    this.dailyToken,
  });

  factory MediaBundleModel.fromJson(Map<String, dynamic> json) {
    final lk = json['livekit'] as Map<String, dynamic>?;
    final ag = json['agora'] as Map<String, dynamic>?;
    final dl = json['daily'] as Map<String, dynamic>?;
    return MediaBundleModel(
      provider: json['provider'] as String?,
      exhausted: json['exhausted'] == true,
      reason: json['reason'] as String?,
      livekitUrl: lk?['url'] as String?,
      livekitToken: lk?['token'] as String?,
      agoraAppId: ag?['appId'] as String?,
      agoraToken: ag?['token'] as String?,
      agoraChannel: ag?['channel'] as String?,
      agoraUid: (ag?['uid'] as num?)?.toInt(),
      dailyUrl: dl?['url'] as String?,
      dailyToken: dl?['token'] as String?,
    );
  }
}

class CallsRepository {
  final ApiClient _api = ApiClient.instance;

  CallsRepository();

  /// Lance un appel (bouton 📞/🎥 d'une conversation).
  Future<StartedCallModel> demarrer(String conversationId, {bool video = false}) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/calls/signal',
      body: {
        'action': 'start',
        'conversationId': conversationId,
        'type': video ? 'video' : 'audio',
      },
    );
    if (data is Map) {
      return StartedCallModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException('Impossible de lancer l\'appel.');
  }

  /// Appels qui SONNENT pour moi (polling 3 s) — ⭐ V3.20 : chaque entrée
  /// porte `isDirect` + `initiatorName`/`initiatorAvatarUrl`, la base du
  /// correctif V1.1 (titre = l'APPELANT sur un privé).
  Future<List<IncomingCallModel>> entrants() async {
    final data = await _api.getJson(
      '/api/yeshua-connect/calls/signal',
      queryParameters: {'incoming': '1'},
    );
    if (data is Map && data['incoming'] is List) {
      return (data['incoming'] as List)
          .map((c) => IncomingCallModel.fromJson(Map<String, dynamic>.from(c as Map)))
          .toList();
    }
    return const [];
  }

  /// Statut distant d'un appel (polling 2 s pendant l'appel).
  Future<CallStatusModel> statut(String callId) async {
    final data = await _api.getJson(
      '/api/yeshua-connect/calls/signal',
      queryParameters: {'callId': callId},
    );
    if (data is Map) {
      return CallStatusModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException('Appel introuvable.');
  }

  /// Décroche.
  Future<void> accepter(String callId) async {
    await _api.postJson('/api/yeshua-connect/calls/signal', body: {
      'action': 'accept',
      'callId': callId,
    });
  }

  /// Refuse (termine l'appel sur un DIRECT — signalisation serveur).
  Future<void> refuser(String callId) async {
    await _api.postJson('/api/yeshua-connect/calls/signal', body: {
      'action': 'decline',
      'callId': callId,
    });
  }

  /// Raccroche / annule.
  Future<void> raccrocher(String callId) async {
    await _api.postJson('/api/yeshua-connect/calls/signal', body: {
      'action': 'end',
      'callId': callId,
    });
  }

  // ═══════════════════════════════════════════════════════════════════
  // ⭐ V3.21 — ARBITRAGE MULTIMÉDIA (LiveKit → Agora → Daily)
  // ═══════════════════════════════════════════════════════════════════

  /// Bundle du fournisseur ARBITRÉ pour cet appel (l'appelant et le
  /// destinataire rejoignent le MÊME réseau, même après un failover).
  Future<MediaBundleModel> rejoindreMedia(String callId) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/calls/media',
      body: {'action': 'join', 'callId': callId},
    );
    if (data is Map) {
      return MediaBundleModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException('Arbitrage multimédia indisponible.');
  }

  /// Signale l'échec d'un fournisseur → le serveur fait AVANCER l'appel au
  /// suivant (Agora après LiveKit, Daily après Agora) et renvoie le bundle.
  Future<MediaBundleModel> signalerEchecMedia(
    String callId,
    String fromProvider,
    String raison,
  ) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/calls/media',
      body: {'action': 'failover', 'callId': callId, 'from': fromProvider, 'reason': raison},
    );
    if (data is Map) {
      return MediaBundleModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException('Failover multimédia indisponible.');
  }

  // ═══════════════════════════════════════════════════════════════════
  // ⭐ CANAUX VOCAUX PERSISTANTS (join-voice / failover-voice / voice-mode)
  // ═══════════════════════════════════════════════════════════════════

  /// Bundle du fournisseur ARBITRÉ d'un CANAL VOCAL (room persistante
  /// `yeshua-voice-<convId>` — sans CallSignal, arbitrage VoiceMediaProvider).
  Future<MediaBundleModel> rejoindreMediaCanal(String conversationId) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/calls/media',
      body: {'action': 'join-voice', 'conversationId': conversationId},
    );
    if (data is Map) {
      return MediaBundleModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException('Arbitrage du canal vocal indisponible.');
  }

  /// Signale l'échec d'un fournisseur sur un CANAL VOCAL → le serveur
  /// avance au suivant (Agora, puis Daily) et renvoie le bundle.
  Future<MediaBundleModel> signalerEchecMediaCanal(
    String conversationId,
    String fromProvider,
    String raison,
  ) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/calls/media',
      body: {
        'action': 'failover-voice',
        'conversationId': conversationId,
        'from': fromProvider,
        'reason': raison,
      },
    );
    if (data is Map) {
      return MediaBundleModel.fromJson(Map<String, dynamic>.from(data));
    }
    throw const ApiException('Failover du canal vocal indisponible.');
  }

  /// Mode courant d'un canal vocal — GET voice-mode → { videoMode }.
  /// (L'ADMINISTRATEUR décide du mode : « audio » ou « vidéo » — quand il
  /// bascule, TOUT LE MONDE voit le changement — V2.7 web.)
  Future<bool> modeCanalVocal(String conversationId) async {
    final data = await _api.getJson(
      '/api/yeshua-connect/conversations/$conversationId/voice-mode',
    );
    if (data is Map) {
      return data['videoMode'] as bool? ?? false;
    }
    return false;
  }

  /// Bascule le mode d'un canal vocal (ADMIN uniquement — 403 sinon) :
  /// POST voice-mode { mode: "audio" | "video" } → propagation temps réel
  /// aux participants via les métadonnées de la room LiveKit.
  Future<void> basculerModeCanalVocal(String conversationId, {required bool video}) async {
    await _api.postJson(
      '/api/yeshua-connect/conversations/$conversationId/voice-mode',
      body: {'mode': video ? 'video' : 'audio'},
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // ⭐ V2.18.5 — DIRECT INTRA-CANAL (miroir du web V4.51) :
  // lancer (admin, avec ou sans enregistrement), arrêter (→ fichier),
  // état (polling), publication en bloc (titre/objet/corps/versets).
  // ═══════════════════════════════════════════════════════════════════

  /// Canaux vocaux actuellement EN DIRECT (polling ~10 s, même endpoint
  /// que le web GET /api/yeshua-connect/direct).
  Future<List<DirectCanalModel>> directsActifs() async {
    final data = await _api.getJson('/api/yeshua-connect/direct');
    if (data is Map && data['directs'] is List) {
      return (data['directs'] as List)
          .map((d) => DirectCanalModel.fromJson(Map<String, dynamic>.from(d as Map)))
          .toList();
    }
    return const [];
  }

  /// ADMIN — lance le direct du canal. [enregistrer] : demande posée au
  /// diffuseur (« faut-il enregistrer ? ») — ⭐ V2.18.6 l'enregistrement est
  /// fait PAR CET APPAREIL (micro capté pendant le direct) puis envoyé vers
  /// le stockage GITHUB à l'arrêt (plus de R2 ni d'egress serveur).
  Future<DirectStopResult> lancerDirect(String conversationId, {required bool enregistrer}) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/direct',
      body: {'conversationId': conversationId, 'action': 'start', 'record': enregistrer},
    );
    if (data is Map) {
      return DirectStopResult(recordError: data['recordError'] as String?);
    }
    throw const ApiException('Impossible de lancer le direct.');
  }

  /// ADMIN — arrête le direct (côté serveur). Le fichier, lui, est arrêté
  /// puis envoyé vers GitHub PAR LE CONTRÔLEUR (capture locale) — voir
  /// VoiceChannelController.arreterDirect.
  Future<DirectStopResult> arreterDirect(String conversationId) async {
    final data = await _api.postJson(
      '/api/yeshua-connect/direct',
      body: {'conversationId': conversationId, 'action': 'stop'},
    );
    if (data is Map) {
      return DirectStopResult(
        recordingUrl: data['recordingUrl'] as String?,
        recordingAudioOnly: data['recordingAudioOnly'] == true,
      );
    }
    throw const ApiException("Impossible d'arrêter le direct.");
  }

  /// ⭐ V2.18.6 — envoie le fichier du direct (m4a capté localement) vers le
  /// stockage GITHUB du ministère via /api/yeshua-connect/direct/upload —
  /// demande du pasteur : « c'est dans notre stockage GitHub qu'il faut
  /// stocker les fichiers, et c'est depuis ce stockage GitHub que nous
  /// allons lire les différents fichiers » (PLUS DE R2).
  /// Retourne l'URL publique de lecture (raw.githubusercontent.com ou
  /// github.com/…/releases/download/… pour les directs > 75 Mo).
  Future<String> uploadEnregistrementDirect(
    String cheminFichier, {
    required String conversationId,
  }) async {
    final nom = cheminFichier.split(Platform.pathSeparator).last;
    final form = FormData.fromMap({
      'conversationId': conversationId,
      'audioOnly': 'true',
      'ext': 'm4a',
      'file': await MultipartFile.fromFile(cheminFichier, filename: nom),
    });
    final data = await _api.postFormJson('/api/yeshua-connect/direct/upload', form);
    if (data is Map && data['url'] is String) {
      return data['url'] as String;
    }
    throw const ApiException("Échec de l'envoi de l'enregistrement vers le stockage GitHub.");
  }

  /// Publie le récapitulatif du direct EN BLOC : titre, objet, corps et
  /// versets partent en UN message du canal, avec le fichier enregistré.
  Future<void> publierDirect(
    String conversationId, {
    required String titre,
    required String objet,
    required String corps,
    required List<Map<String, String>> versets,
    String? recordingUrl,
    bool recordingAudioOnly = false,
  }) async {
    await _api.postJson(
      '/api/yeshua-connect/direct/publish',
      body: {
        'conversationId': conversationId,
        'titre': titre,
        'objet': objet,
        'corps': corps,
        'versets': versets,
        if (recordingUrl != null) 'recordingUrl': recordingUrl,
        'recordingAudioOnly': recordingAudioOnly,
      },
    );
  }
}

/// ⭐ V2.18.5 — Un canal vocal actuellement en direct (polling).
class DirectCanalModel {
  final String channelId;
  final String by;
  final String? byAvatar;

  const DirectCanalModel({required this.channelId, required this.by, this.byAvatar});

  factory DirectCanalModel.fromJson(Map<String, dynamic> json) => DirectCanalModel(
        channelId: (json['channelId'] ?? '').toString(),
        by: (json['by'] ?? 'Membre').toString(),
        byAvatar: json['byAvatar'] as String?,
      );
}

/// ⭐ V2.18.5 — Résultat du lancement / de l'arrêt du direct.
class DirectStopResult {
  /// Lancement : message d'échec de l'enregistrement (le direct démarre
  /// quand même) — null si tout est parti normalement.
  final String? recordError;

  /// Arrêt : fichier du direct (si enregistré) + audio pur ou vidéo.
  final String? recordingUrl;
  final bool recordingAudioOnly;

  const DirectStopResult({this.recordError, this.recordingUrl, this.recordingAudioOnly = false});

  bool get enregistre => recordingUrl != null;
}
