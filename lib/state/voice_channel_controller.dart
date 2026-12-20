/// ⭐⭐ CANAUX VOCAUX PERSISTANTS (mobile) — miroir du web ⭐⭐
/// ============================================================================
/// Même mécanique que MessagingView.joinVoiceChannel (V2.7/V2.9/V3.21) :
///
///   1. GET  voice-mode → mode du canal (AUDIO ou VIDÉO — décision ADMIN,
///      « mode WhatsApp » : quand l'admin bascule, tout le monde suit).
///   2. POST /calls/media { action: "join-voice", conversationId } → le
///      SERVEUR arbitre le fournisseur (LiveKit → Agora → Daily) et renvoie
///      le bundle — tous les participants rejoignent le MÊME réseau.
///   3. Connexion native LiveKit (participants, orateurs, métadonnées du
///      canal → bascule du mode À CHAUD) ou Agora ; Daily = navigateur.
///   4. Déconnexion en cours de canal → failover-voice automatique : le
///      serveur avance au fournisseur suivant et on rejoint SANS action
///      de l'utilisateur.
///
/// La room `yeshua-voice-<convId>` est PERSISTANTE : partir/revenir ne
/// la détruit pas (les autres restent connectés — comme Telegram).
/// ============================================================================
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app/au_premier_plan.dart';
import '../data/repositories/calls_repository.dart';
import 'call_media_controller.dart'
    show MediaApiException, MediaParticipant, MediaProviderNom;

/// État d'un canal vocal.
class VoiceChannelState {
  final String? conversationId;
  final String? nomCanal;

  /// Connecté au canal (room rejointe).
  final bool connecte;

  /// Fournisseur actif de la chaîne (badge « Réseau : … »).
  final MediaProviderNom fournisseur;

  /// Bascule automatique en cours (bandeau doré).
  final bool basculeEnCours;

  /// Mode du canal décidé par l'ADMIN (audio pur ou audio + vidéo).
  final bool videoMode;

  /// Participants distants normalisés.
  final List<MediaParticipant> participants;

  final bool microCoupe;
  final bool cameraActive;

  final bool chargement;
  final String? erreur;

  /// ⭐ V2.18.5 — Direct intra-canal ACTIF (polling GET /direct ~10 s) :
  /// null = aucun direct lancé → « Rejoindre » reste caché et les membres
  /// voient « Aucun direct en cours » (demande du pasteur).
  final DirectCanalModel? directActif;

  const VoiceChannelState({
    this.conversationId,
    this.nomCanal,
    this.connecte = false,
    this.fournisseur = MediaProviderNom.aucun,
    this.basculeEnCours = false,
    this.videoMode = false,
    this.participants = const [],
    this.microCoupe = false,
    this.cameraActive = false,
    this.chargement = false,
    this.erreur,
    this.directActif,
  });

  VoiceChannelState copyWith({
    String? conversationId,
    String? nomCanal,
    bool? connecte,
    MediaProviderNom? fournisseur,
    bool? basculeEnCours,
    bool? videoMode,
    List<MediaParticipant>? participants,
    bool? microCoupe,
    bool? cameraActive,
    bool? chargement,
    bool clearErreur = false,
    String? erreur,
    bool clearDirectActif = false,
    DirectCanalModel? directActif,
  }) =>
      VoiceChannelState(
        conversationId: conversationId ?? this.conversationId,
        nomCanal: nomCanal ?? this.nomCanal,
        connecte: connecte ?? this.connecte,
        fournisseur: fournisseur ?? this.fournisseur,
        basculeEnCours: basculeEnCours ?? this.basculeEnCours,
        videoMode: videoMode ?? this.videoMode,
        participants: participants ?? this.participants,
        microCoupe: microCoupe ?? this.microCoupe,
        cameraActive: cameraActive ?? this.cameraActive,
        chargement: chargement ?? this.chargement,
        erreur: clearErreur ? null : (erreur ?? this.erreur),
        directActif: clearDirectActif ? null : (directActif ?? this.directActif),
      );
}

class VoiceChannelController extends Notifier<VoiceChannelState> {
  final CallsRepository _repo = CallsRepository();

  Room? _room;
  RtcEngine? _agora;
  bool _detruit = false;
  bool _basculeEnVol = false;
  bool _cameraAutorisee = false; // ⭐ V2.29.18 — permission caméra du dernier join
  Timer? _gardeFou;
  Timer? _pollDirects;
  final Set<String> _parleurs = {};
  final Set<int> _idsAgora = {};

  // ⭐ V2.18.6 — ENREGISTREMENT LOCAL DU DIRECT : le micro de CET appareil
  // (le diffuseur) est capté pendant le direct dans un m4a temporaire, puis
  // envoyé vers le STOCKAGE GITHUB du ministère à l'arrêt — demande du
  // pasteur : « c'est dans notre stockage GitHub qu'il faut stocker les
  // fichiers, et c'est depuis ce stockage GitHub que nous allons lire les
  // différents fichiers » (PLUS DE R2, PLUS D'EGRESS SERVEUR).
  final AudioRecorder _enregistreur = AudioRecorder();
  String? _cheminEnregistrement;
  bool _enregistrementEnCours = false;

  @override
  VoiceChannelState build() {
    ref.onDispose(_couperSync);
    return const VoiceChannelState();
  }

  // ═══════════════════════════════════════════════════════════════════
  //  ⭐ V2.18.5 — SURVEILLANCE DU DIRECT (polling GET /direct ~10 s)
  // ═══════════════════════════════════════════════════════════════════

  /// L'écran (même hors connexion) demande la surveillance d'un canal :
  /// tant qu'un direct est actif dans CE canal, l'état le reflète — c'est
  /// ce qui conditionne « Rejoindre le direct » vs « Aucun direct en cours ».
  void surveillerDirects(String conversationId) {
    _pollDirects?.cancel();
    Future<void> sonder() async {
      // ⭐ V2.29.19 — PORTE D'ACTIVITÉ (audit sommeil Neon/Railway) : app en
      // arrière-plan → tick SILENCIEUX, ZÉRO requête. C'était LE SEUL poll
      // réseau du mobile encore non branché sur AuPremierPlan (V2.11) :
      // l'écran canal vocal laissé à l'écran puis l'app mise en fond
      // réveillait la base toutes les 10 s (Railway + Neon jamais endormis).
      // Au retour au premier plan, le tick suivant (≤ 10 s) resynchronise.
      if (!AuPremierPlan.instance.actif) return;
      try {
        final directs = await _repo.directsActifs();
        DirectCanalModel? actif;
        for (final d in directs) {
          if (d.channelId == conversationId) actif = d;
        }
        state = actif == null
            ? state.copyWith(clearDirectActif: true)
            : state.copyWith(directActif: actif);
      } catch (_) {/* best effort — l'UI garde l'état courant */}
    }
    sonder();
    _pollDirects = Timer.periodic(const Duration(seconds: 10), (_) => sonder());
  }

  /// L'écran est quitté : la surveillance s'arrête (le provider reste).
  void arreterSurveillance() {
    _pollDirects?.cancel();
    _pollDirects = null;
  }

  // ═══════════════════════════════════════════════════════════════════
  //  REJOINDRE / QUITTER
  // ═══════════════════════════════════════════════════════════════════

  /// Rejoint le canal vocal : mode (admin) → arbitrage serveur → connexion
  /// native → boucle de repli (failover-voice) en cas d'échec.
  /// ⭐ V2.29.18 — MICRO OBLIGATOIRE, caméra OPTIONNELLE : le micro refusé
  /// donne un message clair (la connexion native sans micro pouvait
  /// fermer l'application sur certains appareils Android) ; la caméra
  /// refusée ne bloque PAS le canal (on continue en audio).
  Future<void> rejoindre({required String conversationId, required String nomCanal}) async {
    if (state.connecte && state.conversationId == conversationId) return;
    _detruit = false;
    state = state.copyWith(
      conversationId: conversationId,
      nomCanal: nomCanal,
      chargement: true,
      clearErreur: true,
    );
    final perms = await [Permission.microphone, Permission.camera].request();
    final microAutorise = perms[Permission.microphone]?.isGranted == true;
    final cameraAutorisee = perms[Permission.camera]?.isGranted == true;
    _cameraAutorisee = cameraAutorisee;
    if (!microAutorise) {
      state = state.copyWith(
        chargement: false,
        connecte: false,
        erreur:
            'Le micro n\'est pas autorisé — accordez-le aux réglages du téléphone pour rejoindre le canal vocal.',
      );
      return;
    }

    try {
      // 1. Mode du canal (décision ADMIN — la caméra ne s'allume QUE
      //    si l'admin a activé le mode vidéo).
      bool videoMode = false;
      try {
        videoMode = await _repo.modeCanalVocal(conversationId);
      } catch (_) {/* best effort — audio par défaut */}
      state = state.copyWith(videoMode: videoMode);

      // 2. Arbitrage serveur + boucle de repli.
      var bundle = await _repo.rejoindreMediaCanal(conversationId);
      if (bundle.exhausted || bundle.provider == null) {
        throw const MediaApiException(
            'Aucun réseau disponible (LiveKit → Agora → Daily).');
      }
      for (var essai = 0; essai < 3; essai++) {
        try {
          await _connecterFournisseur(conversationId, bundle);
          state = state.copyWith(chargement: false, connecte: true);
          return;
        } catch (e) {
          if (_detruit || state.conversationId != conversationId) return;
          final suivant = await _repo.signalerEchecMediaCanal(
            conversationId,
            bundle.provider!,
            'mobile: $e',
          );
          if (suivant.exhausted || suivant.provider == null) {
            state = state.copyWith(
              chargement: false,
              erreur: suivant.reason ?? 'Réseau indisponible — réessayez.',
            );
            throw const MediaApiException('Chaîne du canal vocal épuisée.');
          }
          bundle = suivant;
        }
      }
      state = state.copyWith(chargement: false, erreur: 'Réseau indisponible — réessayez.');
    } catch (e) {
      state = state.copyWith(
        chargement: false,
        connecte: false,
        erreur: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  /// Quitte le canal (la room PERSISTE pour les autres participants).
  Future<void> quitter() async {
    final convId = state.conversationId;
    await _couperInterne();
    state = VoiceChannelState(
      conversationId: convId,
      nomCanal: state.nomCanal,
      directActif: state.directActif,
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  ⭐ V2.18.6 — ENREGISTREMENT LOCAL DU DIRECT → STOCKAGE GITHUB
  // ═══════════════════════════════════════════════════════════════════

  /// Démarre la capture du micro de CET appareil (le diffuseur) — le son du
  /// direct est gardé dans un m4a temporaire, envoyé vers GitHub à l'arrêt.
  /// L'enregistrement est OPTIONNEL : en cas d'échec (micro refusé,
  /// simultanéité RTC…), le direct démarre quand même et l'erreur est
  /// affichée — même contrat que l'ancien egress serveur.
  Future<void> _demarrerEnregistrementLocal() async {
    try {
      if (!await _enregistreur.hasPermission()) {
        state = state.copyWith(
          erreur:
              'Enregistrement impossible : le micro n\u2019est pas autorisé. Le direct démarre sans enregistrement.',
        );
        return;
      }
      final dir = await getTemporaryDirectory();
      final chemin =
          '${dir.path}/direct-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _enregistreur.start(
        // ⭐ V2.29.18 — source MIC explicite (par défaut, la config pourrait
        // choisir voiceCommunication, capté différemment selon les appareils
        // quand LiveKit tient déjà le micro) + AdaptiveRecord : le fichier
        // 0 octet venait d'une capture démarrée sans source fiable.
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          androidConfig: AndroidRecordConfig(audioSource: AndroidAudioSource.mic),
        ),
        path: chemin,
      );
      _cheminEnregistrement = chemin;
      _enregistrementEnCours = true;
    } catch (e) {
      _enregistrementEnCours = false;
      _cheminEnregistrement = null;
      state = state.copyWith(
        erreur:
            'Enregistrement du direct impossible sur cet appareil (${e.toString().replaceFirst('Exception: ', '')}). Le direct démarre sans enregistrement.',
      );
    }
  }

  /// Stoppe la capture puis envoie le fichier vers le STOCKAGE GITHUB
  /// (raw.githubusercontent.com ou releases/download > 75 Mo). Retourne
  /// l'URL publique de lecture — null si rien n'était enregistré ou si
  /// l'envoi a échoué (le direct s'arrête quand même ; le m4a reste sur
  /// l'appareil pour ne rien perdre).
  Future<String?> _arreterEtUploaderEnregistrement({String? conversationId}) async {
    if (!_enregistrementEnCours) return null;
    _enregistrementEnCours = false;
    String? chemin;
    try {
      // stop() finalise le fichier m4a et renvoie son chemin (comme les
      // notes vocales d'intercession).
      chemin = await _enregistreur.stop() ?? _cheminEnregistrement;
    } catch (_) {
      chemin = _cheminEnregistrement;
    }
    _cheminEnregistrement = null;
    if (chemin == null) return null;
    final fichier = File(chemin);
    try {
      if (!await fichier.exists()) return null;
      // ⭐ V2.29.18 — fichier VIDE : on l'explique au lieu de disparaître
      // en silence (cas observé : micro mobilisé par la diffusion RTC).
      if (await fichier.length() == 0) {
        state = state.copyWith(
          erreur:
              'L\'enregistrement est vide (le micro était mobilisé par la diffusion) — le récapitulatif partira sans fichier. Réessayez sans mode vidéo.',
        );
        return null;
      }
    } catch (_) {
      return null;
    }
    final convId = state.conversationId;
    if (convId == null) return null;
    try {
      final url = await _repo.uploadEnregistrementDirect(chemin, conversationId: convId);
      // Fichier parti dans GitHub → on libère le stockage temporaire.
      try {
        await fichier.delete();
      } catch (_) {}
      return url;
    } catch (e) {
      state = state.copyWith(
        erreur:
            'Direct arrêté — l\u2019envoi du fichier au stockage GitHub a échoué (${e.toString().replaceFirst('Exception: ', '')}). Le son reste sur l\u2019appareil : $chemin',
      );
      return null;
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  //  ⭐ V2.18.5 — DIRECT INTRA-CANAL (miroir du web) : lancer / arrêter /
  //  publier — mêmes endpoints /api/yeshua-connect/direct[/publish].
  // ═══════════════════════════════════════════════════════════════════

  /// ADMIN — lance le direct (question « enregistrer ? » posée par l'écran),
  /// puis rejoint automatiquement le canal pour diffuser (comme le web).
  /// ⭐ V2.18.6 : si [enregistrer], la capture du micro démarre sur CET
  /// appareil — le fichier partira vers le stockage GITHUB à l'arrêt.
  /// ⭐ V2.29.18 — FIX « Enregistrer ne lance rien » : [conversationId] est
  /// passé par l'écran (avant, l'état ne le connaissait qu'après
  /// `rejoindre` — hors connexion il était null → no-op silencieux et
  /// faux message « Direct lancé », la push FCM aux membres ne partait
  /// jamais depuis le mobile). Le canal est mémorisé DÈS LE LANCEMENT :
  /// même si la connexion échoue ensuite, l'arrêt + l'upload + la
  /// publication restent possibles.
  Future<String?> lancerDirect({
    required bool enregistrer,
    required String conversationId,
    String? nomCanal,
  }) async {
    final convId = conversationId;
    final nom = nomCanal ?? state.nomCanal;
    state = state.copyWith(
      conversationId: convId,
      nomCanal: nom,
      clearErreur: true,
    );
    try {
      final res = await _repo.lancerDirect(convId, enregistrer: enregistrer);
      // On rejoint le canal pour diffuser (comme le web : auto-join).
      if (!state.connecte) {
        await rejoindre(conversationId: convId, nomCanal: nom ?? 'Canal vocal');
      }
      // ⭐ V2.18.6 — capture locale du son du direct (fichier → GitHub).
      if (enregistrer) {
        await _demarrerEnregistrementLocal();
      }
      return res.recordError;
    } catch (e) {
      state = state.copyWith(erreur: e.toString().replaceFirst('Exception: ', ''));
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  /// ADMIN — arrête le direct. Si le direct était ENREGISTRÉ sur cet
  /// appareil, le m4a est envoyé vers le stockage GitHub puis le formulaire
  /// de publication EN BLOC s'ouvre avec [DirectStopResult.recordingUrl]
  /// (URL GitHub — lue ensuite depuis GitHub, web comme mobile).
  /// ⭐ V2.29.18 — [conversationId] peut être passé par l'écran (l'état ne
  /// le connaît pas toujours si la connexion initiale avait échoué).
  Future<DirectStopResult?> arreterDirect({String? conversationId}) async {
    final convId = conversationId ?? state.conversationId;
    if (convId == null) return null;
    try {
      // ① Le serveur arrête le direct pour tout le monde (immédiat).
      final res = await _repo.arreterDirect(convId);
      // ② La capture locale s'arrête et le fichier part vers GitHub.
      final url = await _arreterEtUploaderEnregistrement(conversationId: convId);
      if (url != null) {
        return DirectStopResult(recordingUrl: url, recordingAudioOnly: true);
      }
      // Rien n'était enregistré (ou envoi en échec — l'erreur est dans
      // [VoiceChannelState.erreur]) : le formulaire partira sans fichier.
      return DirectStopResult(recordingAudioOnly: true);
    } catch (e) {
      state = state.copyWith(erreur: e.toString().replaceFirst('Exception: ', ''));
      return null;
    }
  }

  /// ADMIN — publie le récapitulatif du direct (titre/objet/corps/versets +
  /// fichier) : devient UN message du canal, visible web + mobile.
  Future<bool> publierDirect({
    required String titre,
    required String objet,
    required String corps,
    required List<Map<String, String>> versets,
    String? recordingUrl,
    bool recordingAudioOnly = false,
    String? conversationId,
  }) async {
    final convId = conversationId ?? state.conversationId;
    if (convId == null) return false;
    try {
      await _repo.publierDirect(
        convId,
        titre: titre,
        objet: objet,
        corps: corps,
        versets: versets,
        recordingUrl: recordingUrl,
        recordingAudioOnly: recordingAudioOnly,
      );
      return true;
    } catch (e) {
      state = state.copyWith(erreur: e.toString().replaceFirst('Exception: ', ''));
      return false;
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  //  CONTRÔLES LOCAUX
  // ═══════════════════════════════════════════════════════════════════

  Future<void> basculerMicro() async {
    final prochainCoupe = !state.microCoupe;
    final room = _room;
    if (room != null) {
      await room.localParticipant?.setMicrophoneEnabled(!prochainCoupe);
    } else if (_agora != null) {
      await _agora!.muteLocalAudioStream(prochainCoupe);
    }
    state = state.copyWith(microCoupe: prochainCoupe);
  }

  /// Caméra — uniquement si l'ADMIN a activé le mode vidéo du canal.
  Future<void> basculerCamera() async {
    if (!state.videoMode) {
      state = state.copyWith(erreur: 'Mode vidéo désactivé par l\u2019administrateur du canal.');
      return;
    }
    final prochaineActive = !state.cameraActive;
    final room = _room;
    if (room != null) {
      await room.localParticipant?.setCameraEnabled(prochaineActive);
    } else if (_agora != null) {
      await _agora!.muteLocalVideoStream(!prochaineActive);
    }
    state = state.copyWith(cameraActive: prochaineActive, clearErreur: true);
  }

  /// ADMIN — bascule le mode du canal (audio ↔ vidéo) : persisté en base +
  /// propagé à chaud à tous les participants (métadonnées room LiveKit).
  /// Le serveur renvoie 403 aux non-admins (même règle que le web).
  Future<void> basculerModeCanal({required bool video}) async {
    final convId = state.conversationId;
    if (convId == null) return;
    try {
      await _repo.basculerModeCanalVocal(convId, video: video);
      state = state.copyWith(videoMode: video, cameraActive: video ? state.cameraActive : false, clearErreur: true);
      if (!video) {
        // Caméras coupées immédiatement côté local aussi.
        final room = _room;
        await room?.localParticipant?.setCameraEnabled(false);
        await _agora?.muteLocalVideoStream(true);
        state = state.copyWith(cameraActive: false);
      }
    } catch (e) {
      state = state.copyWith(erreur: e.toString().replaceFirst('Exception: ', ''));
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  //  CONNEXION PAR FOURNISSEUR
  // ═══════════════════════════════════════════════════════════════════

  Future<void> _connecterFournisseur(String conversationId, MediaBundleModel bundle) async {
    switch (bundle.provider) {
      case 'livekit':
        await _connecterLiveKit(conversationId, bundle);
      case 'agora':
        await _connecterAgora(conversationId, bundle);
      case 'daily':
        await _ouvrirDaily(bundle);
      default:
        throw MediaApiException('Fournisseur inconnu : ${bundle.provider}');
    }
    state = state.copyWith(
      fournisseur: _nomDepuis(bundle.provider),
      microCoupe: false,
      cameraActive: false,
      clearErreur: true,
    );
  }

  // ─── LiveKit (source de vérité) ─────────────────────────────────────

  Future<void> _connecterLiveKit(String conversationId, MediaBundleModel bundle) async {
    if (bundle.livekitUrl == null || bundle.livekitToken == null) {
      throw const MediaApiException('Identifiants LiveKit manquants.');
    }
    await _couperInterne();
    final room = Room(
      roomOptions: const RoomOptions(adaptiveStream: true, dynacast: true),
    );
    _room = room;

    room.events
      ..on<ParticipantConnectedEvent>((_) => _emitParticipants())
      ..on<ParticipantDisconnectedEvent>((_) => _emitParticipants())
      ..on<TrackSubscribedEvent>((_) => _emitParticipants())
      ..on<TrackUnsubscribedEvent>((_) => _emitParticipants())
      ..on<TrackMutedEvent>((_) => _emitParticipants())
      ..on<TrackUnmutedEvent>((_) => _emitParticipants())
      ..on<ActiveSpeakersChangedEvent>((e) {
        _parleurs
          ..clear()
          ..addAll(e.speakers.map((s) => s.identity));
        _emitParticipants();
      })
      // ⭐ V2.7 — L'ADMIN a basculé le mode : TOUT LE MONDE suit à chaud
      // (métadonnées de room poussées par le serveur).
      ..on<RoomMetadataChangedEvent>((e) {
        _appliquerMetadata(e.metadata);
      })
      // ⭐ V3.21 — Déconnexion LiveKit en cours de canal → FAILOVER
      // AUTOMATIQUE (failover-voice) vers Agora puis Daily, sans action
      // de l'utilisateur — la room persiste, on revient.
      ..on<RoomDisconnectedEvent>((_) {
        if (_detruit || !state.connecte) return;
        _relancerApresDeconnexion();
      });

    _gardeFou?.cancel();
    _gardeFou = Timer(const Duration(seconds: 12), () {});
    try {
      await room.connect(bundle.livekitUrl!, bundle.livekitToken!);
      // ⭐ V2.29.18 — publication micro et caméra ISOLÉES : un échec de
      // capture natif (micro occupé, caméra refusée…) ne fait plus tomber
      // toute la connexion — le canal reste rejoignable.
      try {
        await room.localParticipant?.setMicrophoneEnabled(true);
      } catch (e) {
        state = state.copyWith(
          erreur:
              'Canal rejoint — le micro n\'a pas pu être activé (${e.toString()}). Vérifiez qu\'aucune autre application ne l\'utilise.',
        );
      }
      // Caméra UNIQUEMENT si l'admin a activé le mode vidéo du canal
      // (et si la permission caméra a été accordée — sinon on reste en audio).
      if (state.videoMode && _cameraAutorisee) {
        try {
          await room.localParticipant?.setCameraEnabled(true);
        } catch (_) {/* caméra indisponible — on reste en audio */}
      }
    } catch (e) {
      await _couperInterne();
      throw MediaApiException('LiveKit : $e');
    } finally {
      _gardeFou?.cancel();
      _gardeFou = null;
    }
    _appliquerMetadata(room.metadata);
    _emitParticipants();
    final local = room.localParticipant;
    state = state.copyWith(
      microCoupe: !(local?.isMicrophoneEnabled() ?? false),
      cameraActive: local?.isCameraEnabled() ?? false,
    );
  }

  /// Métadonnées de la room : { videoMode, updatedAt, updatedBy }.
  void _appliquerMetadata(String? metadata) {
    if (metadata == null || metadata.isEmpty) return;
    try {
      final map = jsonDecode(metadata);
      if (map is Map<String, dynamic> && map['videoMode'] is bool) {
        final video = map['videoMode'] as bool;
        if (video != state.videoMode) {
          state = state.copyWith(videoMode: video);
          if (!video) {
            _room?.localParticipant?.setCameraEnabled(false);
            state = state.copyWith(cameraActive: false);
          }
        }
      }
    } catch (_) {/* métadonnées non JSON — ignorées */}
  }

  /// Déconnexion en cours de canal → chaîne de repli serveur puis reconnexion.
  Future<void> _relancerApresDeconnexion() async {
    if (_basculeEnVol) return;
    final convId = state.conversationId;
    if (convId == null) return;
    _basculeEnVol = true;
    state = state.copyWith(basculeEnCours: true);
    try {
      await _couperInterne();
      final bundle = await _repo.signalerEchecMediaCanal(
        convId,
        'livekit',
        'déconnexion du canal',
      );
      if (!bundle.exhausted && bundle.provider != null) {
        await _connecterFournisseur(convId, bundle);
        state = state.copyWith(connecte: true, basculeEnCours: false);
      } else {
        state = state.copyWith(connecte: false, basculeEnCours: false);
      }
    } catch (_) {
      state = state.copyWith(connecte: false, basculeEnCours: false);
    } finally {
      _basculeEnVol = false;
      state = state.copyWith(basculeEnCours: false);
    }
  }

  void _emitParticipants() {
    final room = _room;
    if (room == null) return;
    final distants = room.remoteParticipants.values.map((p) {
      return MediaParticipant(
        identity: p.identity,
        name: p.name.isEmpty ? null : p.name,
        microActif: p.isMicrophoneEnabled(),
        cameraActive: p.isCameraEnabled(),
        parle: _parleurs.contains(p.identity),
      );
    }).toList();
    state = state.copyWith(participants: distants);
  }

  // ─── Agora (repli n°1) ───────────────────────────────────────────────

  Future<void> _connecterAgora(String conversationId, MediaBundleModel bundle) async {
    if (bundle.agoraAppId == null ||
        bundle.agoraChannel == null ||
        bundle.agoraToken == null ||
        bundle.agoraUid == null) {
      throw const MediaApiException('Identifiants Agora manquants.');
    }
    await _couperInterne();
    final engine = createAgoraRtcEngine();
    await engine.initialize(RtcEngineContext(appId: bundle.agoraAppId!));
    _agora = engine;

    engine.registerEventHandler(RtcEngineEventHandler(
      onJoinChannelSuccess: (connection, elapsed) => _emitAgoraParticipants(),
      onUserJoined: (connection, uid, elapsed) {
        _idsAgora.add(uid);
        _emitAgoraParticipants();
      },
      onUserOffline: (connection, uid, reason) {
        _idsAgora.remove(uid);
        _emitAgoraParticipants();
      },
      onUserMuteAudio: (connection, uid, muted) => _emitAgoraParticipants(),
      onUserMuteVideo: (connection, uid, muted) => _emitAgoraParticipants(),
    ));

    await engine.enableAudio();
    await engine.setChannelProfile(ChannelProfileType.channelProfileCommunication);
    await engine.joinChannel(
      token: bundle.agoraToken!,
      channelId: bundle.agoraChannel!,
      uid: bundle.agoraUid!,
      options: const ChannelMediaOptions(
        publishCameraTrack: false,
        publishMicrophoneTrack: true,
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
      ),
    );
    _emitAgoraParticipants();
  }

  void _emitAgoraParticipants() {
    if (_agora == null) return;
    final distants = _idsAgora
        .map((uid) => MediaParticipant(
              identity: 'agora-$uid',
              name: null,
              microActif: true,
              cameraActive: false,
            ))
        .toList();
    state = state.copyWith(participants: distants);
  }

  // ─── Daily (repli n°2 — room prebuilt navigateur) ────────────────────

  Future<void> _ouvrirDaily(MediaBundleModel bundle) async {
    if (bundle.dailyUrl == null || bundle.dailyToken == null) {
      throw const MediaApiException('Identifiants Daily manquants.');
    }
    await _couperInterne();
    final uri = Uri.parse('${bundle.dailyUrl!}?t=${bundle.dailyToken!}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      throw const MediaApiException("Impossible d'ouvrir la room Daily.");
    }
    state = state.copyWith(participants: const []);
  }

  // ═══════════════════════════════════════════════════════════════════
  //  NETTOYAGE
  // ═══════════════════════════════════════════════════════════════════

  Future<void> _couperInterne() async {
    _gardeFou?.cancel();
    _gardeFou = null;
    final room = _room;
    // ⭐ V2.29.18 — la room est neutralisée AVANT la coupure : les events
    // qui fusent pendant le disconnect ne retouchent plus l'état.
    _room = null;
    if (room != null) {
      try {
        await room.disconnect();
      } catch (_) {}
      // ⭐ V2.29.18 — DISPOSE du Room : libère les ressources natives
      // WebRTC. Sans lui, les rooms s'accumulaient à chaque
      // rejoindre/quitter et pouvaient fermer l'application au join
      // suivant (crash natif Android).
      try {
        await room.dispose();
      } catch (_) {}
    }
    final agora = _agora;
    if (agora != null) {
      try {
        await agora.leaveChannel();
        await agora.release();
      } catch (_) {}
      _agora = null;
    }
    _parleurs.clear();
    _idsAgora.clear();
    state = state.copyWith(participants: const [], connecte: false, fournisseur: MediaProviderNom.aucun);
  }

  void _couperSync() {
    _detruit = true;
    _pollDirects?.cancel();
    _pollDirects = null;
    final room = _room;
    _room = null;
    try {
      room?.disconnect();
      // ⭐ V2.29.18 — dispose au teardown aussi (le natif doit être libéré).
      room?.dispose();
      _agora?.leaveChannel();
      _agora?.release();
    } catch (_) {}
    _gardeFou?.cancel();
    _agora = null;
    _enregistrementEnCours = false;
    _cheminEnregistrement = null;
  }

  MediaProviderNom _nomDepuis(String? nom) {
    switch (nom) {
      case 'livekit':
        return MediaProviderNom.livekit;
      case 'agora':
        return MediaProviderNom.agora;
      case 'daily':
        return MediaProviderNom.daily;
      default:
        return MediaProviderNom.aucun;
    }
  }
}

/// ⭐ Provider Riverpod du canal vocal (un seul canal rejoint à la fois).
final voiceChannelProvider =
    NotifierProvider<VoiceChannelController, VoiceChannelState>(
  VoiceChannelController.new,
);
