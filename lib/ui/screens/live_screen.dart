/// ⭐ V1.5 — ÉCRAN VIEWER DU LIVE PUBLIC (parité web V3.22 — mode YouTube).
///
/// Le spectateur regarde le direct depuis l'app mobile EXACTEMENT comme
/// depuis le site : flux HLS prioritaire (le viewer ne rejoint AUCUNE room
/// — LiveKit ne compte et ne facture que le diffuseur), replis WebRTC /
/// Agora audience / Daily si le studio bascule la chaîne. Pause, chat
/// public, réactions et compteur de viewers identiques au web.
library;

import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
// ⭐ V2.29.14 — lecteur YouTube intégré du direct (mode `youtube`) :
// WebView embed comme le site web — « suivre le live sans aller forcément
// sur YouTube ».
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart'
    show AndroidWebViewController;

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/api/api_client.dart';
import '../../data/models/live_model.dart';
import '../../data/repositories/live_repository.dart';
import '../../state/auth_controller.dart';
import '../../state/live_viewer_controller.dart';
import '../widgets/avatar_widget.dart';
import '../widgets/contenu_widgets.dart';
// ⭐ V2.29.14 — replay du direct terminé : lecteur YouTube du module
// Vidéos (lecture intégrée, même lecteur que les vidéos du catalogue).
import 'lecteur_youtube_screen.dart';

class LiveScreen extends ConsumerStatefulWidget {
  const LiveScreen({super.key, this.liveId});

  /// null → suit le live ACTIF automatiquement.
  final String? liveId;

  @override
  ConsumerState<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends ConsumerState<LiveScreen> {
  final TextEditingController _saisieChat = TextEditingController();
  final ScrollController _scrollChat = ScrollController();
  final LiveRepository _repoLive = LiveRepository();

  String? _liveIdResolu;
  bool _demarre = false;
  VideoPlayerController? _lecteurEcoute;
  Timer? _ticDuree;
  bool _sonCoupe = false;

  // ⭐ V2.26 — description repliable (parité web : line-clamp 2 ↔ déplié).
  bool _descriptionOuverte = false;

  // ⭐ V1.6 — PARITÉ WEB V3.39 : bouton J'aime persistant.
  // Compteur initial via GET /like, état « aimé » du viewer mémorisé
  // dans SharedPreferences (équivalent mobile du localStorage web).
  int _nbLikes = 0;
  bool _aime = false;
  bool _likeEnCours = false;
  String? _liveIdCharges;

  // ⭐ V2.22 — PAGE PUBLIQUE : identifiant anonyme PERSISTANT du viewer
  // sans compte (compteur de viewers réel, équivalent du sessionId du web).
  // Chargé au initState depuis SharedPreferences ; null tant que pas prêt.
  String? _idAnonyme;

  @override
  void initState() {
    super.initState();
    _chargerIdAnonyme();
    // L'horloge du direct tourne côté écran (figée pendant la pause).
    _ticDuree = Timer.periodic(const Duration(seconds: 1), (_) {
      final id = _liveIdResolu;
      if (id == null) return;
      if (mounted && !ref.read(liveViewerProvider(id)).enPause) {
        setState(() {});
      }
    });
  }

  Future<void> _chargerIdAnonyme() async {
    final prefs = await SharedPreferences.getInstance();
    final existant = prefs.getString('yc_live_anonyme_id');
    if (existant != null) {
      if (mounted) setState(() => _idAnonyme = existant);
      return;
    }
    final nouveau =
        'anon-${DateTime.now().millisecondsSinceEpoch}-${DateTime.now().microsecondsSinceEpoch % 999999}';
    await prefs.setString('yc_live_anonyme_id', nouveau);
    if (mounted) setState(() => _idAnonyme = nouveau);
  }

  @override
  void dispose() {
    _ticDuree?.cancel();
    _lecteurEcoute?.removeListener(_surChangementLecteur);
    _saisieChat.dispose();
    _scrollChat.dispose();
    super.dispose();
  }

  void _surChangementLecteur() {
    if (mounted) setState(() {});
  }

  // ═══════════════════════════════════════════════════════
  // ⭐ V1.6 — J'AIME DU LIVE (parité web V3.39)
  // ═════════════════════════════════════════════════════

  static const String _prefixeLike = 'yc_live_like_';

  /// Compteur initial + état « aimé » de l'appareil (persistance
  /// SharedPreferences = équivalent du localStorage web).
  Future<void> _chargerLikes(String liveId) async {
    final prefs = await SharedPreferences.getInstance();
    final aime = prefs.getBool('$_prefixeLike$liveId') ?? false;
    final nb = await _repoLive.lireLikes(liveId);
    if (mounted) setState(() {
      _aime = aime;
      _nbLikes = nb;
    });
  }

  /// Like/unlike : POST atomique serveur + mémorisation appareil.
  /// Double protection anti double-tap (_likeEnCours).
  Future<void> _basculerLike() async {
    final liveId = _liveIdResolu;
    if (liveId == null || _likeEnCours) return;
    _likeEnCours = true;
    final etaitAime = _aime;
    if (mounted) setState(() => _aime = !etaitAime); // optimiste
    try {
      final nb = await _repoLive.aimer(liveId, unlike: etaitAime);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_prefixeLike$liveId', !etaitAime);
      if (mounted) setState(() => _nbLikes = nb);
    } catch (_) {
      // échec réseau → retour à l'état précédent (comme le web)
      if (mounted) setState(() => _aime = etaitAime);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d\'envoyer le J\'aime')),
        );
      }
    } finally {
      _likeEnCours = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // ── Résolution du live : paramètre > live actif ──
    final idParam = widget.liveId;
    if (idParam != null && idParam != _liveIdResolu) {
      _liveIdResolu = idParam;
    }
    if (idParam == null && _liveIdResolu == null) {
      final actif = ref.watch(liveActifProvider);
      // ⭐ V2.26 — valueOrNull : pendant le re-polling, la DERNIÈRE valeur
      // reste visible (fini l'écran qui clignote à chaque cycle).
      final live = actif.valueOrNull;
      // ⭐ FIX V2.28 — PARITÉ WEB : la page publique du live est TOUJOURS
      // la page complète du live — EN COURS ou PROGRAMMÉ. Le web n'a pas
      // d'écran « aucun direct » : sa barre flottante renvoie vers
      // /live/[id] du prochain live (upcoming-live-float.tsx), c'est-à-dire
      // l'écran vidéo 16/9 + miniature + compte à rebours + chat. Avant,
      // l'entrée SANS id (menu tiroir « Direct », notification sans
      // liveId — app.dart) ne résolvait QUE le live en cours : avec un
      // simple live PROGRAMMÉ, l'utilisateur tombait sur l'écran nu
      // « Aucun direct en cours » — ni écran, ni miniature, ni zone de
      // commentaire (anomalie « rien de la version web n'est sur mobile »).
      // Comme le web : on ouvre le viewer sur le live programmé.
      LiveStreamModel? cible = (live != null && live.estEnCours) ? live : null;
      if (cible == null) {
        final suivant = ref.watch(liveSuivantProvider).valueOrNull;
        final statut = suivant?.status ?? '';
        if (statut == 'SCHEDULED' || suivant?.estEnCours == true) {
          cible = suivant;
        }
      }
      if (cible != null) {
        final idCible = cible.id;
        // après le build courant — setState pendant le build est interdit.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _liveIdResolu == null) {
            setState(() => _liveIdResolu = idCible);
          }
        });
      }
    }

    // ── Démarrage du viewer (une seule fois) ──
    // ⭐ V2.22 — PUBLIC COMME LE WEB : un fidèle NON connecté peut suivre
    // le direct (lecture, chat public, likes — le serveur les autorise
    // sans compte). Identifiant anonyme persistant pour le compteur.
    final session = ref.watch(authProvider).user;
    final liveId = _liveIdResolu;
    if (liveId != null && !_demarre && (session != null || _idAnonyme != null)) {
      _demarre = true;
      final userId = session?.id ?? _idAnonyme!;
      final nomAffiche = session?.name ?? 'Fidèle';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(liveViewerProvider(liveId).notifier)
            .demarrer(userId: userId, nomAffiche: nomAffiche);
      });
    }

    // ── ⭐ V1.6 — J'aime : chargement initial (une fois par live) ──
    if (liveId != null && _liveIdCharges != liveId) {
      _liveIdCharges = liveId;
      WidgetsBinding.instance.addPostFrameCallback((_) => _chargerLikes(liveId));
    }

    return Scaffold(
      backgroundColor: AppColors.nuit,
      appBar: AppBar(
        title: const Text('Direct — Mouvement Christ Libère'),
        // ⭐ V2.22 — page publique : un visiteur non connecté suit le
        // direct ; l'accès à son compte reste disponible en un tap
        // (retour automatique sur cette page après connexion via ?next).
        actions: session == null
            ? [
                TextButton(
                  onPressed: () => context.push('/login', extra: '/app/live'),
                  child: const Text('Se connecter'),
                ),
              ]
            : null,
      ),
      body: liveId == null
          ? _vueSansDirect()
          : _corps(ref.watch(liveViewerProvider(liveId))),
    );
  }

  // ═════════════════════════════════════════════════════════════════
  //  CORPS : vidéo + en-tête + réactions + chat
  // ═════════════════════════════════════════════════════════════════

  Widget _corps(LiveViewerState etat) {
    final programme =
        etat.mode == LiveViewerMode.eteint && (etat.live?.status ?? '') == 'SCHEDULED';
    return Column(
      children: [
        // ⭐ FIX V2.28 — ZONE VIDÉO TOUJOURS 16/9 (parité web : conteneur
        // `aspect-video` du viewer, quel que soit l'état). AVANT : le Stack
        // de _zoneVideo (enfants UNIQUEMENT positionnés) était monté
        // directement dans cette Column → contraintes de hauteur NON
        // BORNÉES → RenderStack taille à constraints.biggest = ∞ →
        // « A Stack requires bounded constraints » DÈS LE PREMIER FRAME
        // (mode chargement) → en release, TOUTE la page restait nue sous
        // l'AppBar : ni écran vidéo, ni miniature, ni compte à rebours,
        // ni zone de commentaires (anomalie « rien de la version web n'est
        // sur mobile »). Le 16/9 fixé borne le Stack comme le web.
        AspectRatio(
          aspectRatio: 16 / 9,
          child: programme ? _vueProgramme(etat) : _zoneVideo(etat),
        ),
        _enteteLive(etat),
        _rangeeReactions(),
        _zoneChat(etat),
      ],
    );
  }

  // ═════════════════════════════════════════════════════════════════
  //  ZONE VIDÉO — mode décidé par l'arbitrage serveur V3.22
  // ═════════════════════════════════════════════════════════════════

  /// ⭐ V2.26 — le flux vidéo EST-il affiché à l'écran ? (pour le badge de
  /// durée et les fonds d'attente — parité des états avec le viewer web).
  bool _fluxAffiche(LiveViewerState etat) {
    switch (etat.mode) {
      case LiveViewerMode.youtube:
        return etat.urlYoutube != null;
      case LiveViewerMode.hls:
        return etat.controleurHls != null;
      case LiveViewerMode.webrtc:
        return etat.pisteVideoLiveKit != null;
      case LiveViewerMode.agora:
        return etat.uidAgora != null;
      default:
        return false;
    }
  }

  Widget _zoneVideo(LiveViewerState etat) {
    // ⭐ FIX V2.28 — le Stack est BORNÉ par l'AspectRatio 16/9 du _corps
    // (parité web aspect-video) : plus de contraintes non bornées.
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: Container(color: Colors.black, child: _contenuVideo(etat)),
        ),
        // ── Badges (au-dessus de la vidéo) ──
        Positioned(top: 8, left: 8, child: _badgeDirect(etat)),
        // ⭐ V2.26 — badge durée top-centre (web : « EN DIRECT · h:mm:ss »
        // rouge, « PAUSE · h:mm:ss » or) — visible dès que le flux s'affiche.
        if (_fluxAffiche(etat) || etat.enPause)
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(child: _badgeDuree(etat)),
          ),
        // ⭐ V2.26 — coin haut-droit : viewers + mode (web : compteur dans
        // les contrôles + pill mode top-2 right-2).
        Positioned(
          top: 8,
          right: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _badgeViewers(etat),
              if (etat.mode != LiveViewerMode.chargement) ...[
                const SizedBox(height: 4),
                _badgeMode(etat),
              ],
            ],
          ),
        ),
        // ── Pause persistée : visible par TOUS les modes (comme YouTube) ──
        if (etat.enPause)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.66),
              alignment: Alignment.center,
              child: const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.pause_circle_outline,
                        size: 52, color: AppColors.or),
                    SizedBox(height: 8),
                    Text(
                      'Pause — le direct est momentanément interrompu',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.texte,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _contenuVideo(LiveViewerState etat) {
    switch (etat.mode) {
      case LiveViewerMode.chargement:
        // ⭐ V2.26 — écran « Le live est en cours » avec MINIATURE en fond
        // (web L1082) : radio rouge pulsante + connexion au direct.
        return _AttenteLive(live: etat.live, demarrage: true);
      // ⭐ V2.29.14 — MODE YOUTUBE : direct YouTube INTÉGRÉ (WebView) —
      // lancé depuis YouTube Studio OU multistream back-office. Le fidèle
      // suit le live DANS l'app, sans aller sur YouTube (demande du
      // pasteur), avec le chat et les réactions de l'écran du live.
      case LiveViewerMode.youtube:
        return etat.urlYoutube == null
            ? _AttenteLive(live: etat.live, demarrage: false)
            : _LecteurYoutubeLive(
                urlYoutube: etat.urlYoutube!,
                titre: etat.live?.title ?? 'Live du ministère',
              );
      case LiveViewerMode.hls:
        return etat.controleurHls == null
            ? _AttenteLive(live: etat.live, demarrage: false)
            : _videoHls(etat);
      case LiveViewerMode.webrtc:
        return etat.pisteVideoLiveKit == null
            ? _AttenteLive(live: etat.live, demarrage: false)
            : _videoWebRtc(etat);
      case LiveViewerMode.agora:
        return etat.uidAgora == null
            ? _AttenteLive(live: etat.live, demarrage: false)
            : _videoAgora(etat);
      case LiveViewerMode.daily:
        return _vueDaily();
      case LiveViewerMode.eteint:
        // ⭐ V2.23 — un live SCHEDULED ouvre l'écran « Live programmé »
        // (compte à rebours), copie du viewer web — plus d'écran « éteint »
        // générique quand on touche la bande d'un live à venir.
        return (etat.live?.status ?? '') == 'SCHEDULED'
            ? _vueProgramme(etat)
            : _vueEteinte(etat);
      case LiveViewerMode.erreur:
        return _vueErreur(etat);
    }
  }

  /// ⭐ MODE YOUTUBE — lecteur HLS natif (ExoPlayer / AVPlayer) : aucune
  /// room rejointe, 0 participant LiveKit côté viewer, audio inclus.
  Widget _videoHls(LiveViewerState etat) {
    final lecteur = etat.controleurHls;
    if (lecteur == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.or),
      );
    }
    if (_lecteurEcoute != lecteur) {
      _lecteurEcoute?.removeListener(_surChangementLecteur);
      _lecteurEcoute = lecteur;
      lecteur.addListener(_surChangementLecteur);
    }
    final ratio =
        lecteur.value.aspectRatio <= 0 ? 16 / 9 : lecteur.value.aspectRatio;
    return Stack(
      alignment: Alignment.center,
      children: [
        Center(
          child: AspectRatio(aspectRatio: ratio, child: VideoPlayer(lecteur)),
        ),
        // Contrôles locaux minimaux (lecture/pause + son) — le direct
        // continue côté serveur, comme la pause locale de YouTube.
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(
                lecteur.value.isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white,
              ),
              onPressed: () {
                if (lecteur.value.isPlaying) {
                  lecteur.pause();
                } else {
                  lecteur.play();
                }
              },
            ),
            IconButton(
              icon: Icon(
                _sonCoupe ? Icons.volume_off : Icons.volume_up,
                color: Colors.white,
              ),
              onPressed: () async {
                await lecteur.setVolume(_sonCoupe ? 1.0 : 0.0);
                setState(() => _sonCoupe = !_sonCoupe);
              },
            ),
          ],
        ),
      ],
    );
  }

  /// Repli WebRTC LiveKit (spectateur — token serveur sans publication).
  Widget _videoWebRtc(LiveViewerState etat) {
    final piste = etat.pisteVideoLiveKit;
    if (piste == null) {
      return const Center(
        child: Text(
          'Connexion au flux…',
          style: TextStyle(color: AppColors.texteSecondaire, fontSize: 13),
        ),
      );
    }
    return VideoTrackRenderer(piste);
  }

  /// Repli Agora — rôle AUDIENCE (reçoit, n'interagit jamais).
  Widget _videoAgora(LiveViewerState etat) {
    final uid = etat.uidAgora;
    final canal = etat.bundle?.agoraChannel;
    final engine =
        ref.read(liveViewerProvider(_liveIdResolu!).notifier).engineAgora;
    if (uid == null || engine == null || canal == null) {
      return const Center(
        child: Text(
          'Réception du flux Agora…',
          style: TextStyle(color: AppColors.texteSecondaire, fontSize: 13),
        ),
      );
    }
    return AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: engine,
        canvas: VideoCanvas(uid: uid),
        connection: RtcConnection(channelId: canal),
      ),
    );
  }

  /// Dernier repli : room Daily prebuilt dans le navigateur.
  Widget _vueDaily() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.open_in_new, size: 40, color: AppColors.or),
            const SizedBox(height: 10),
            const Text(
              'Retransmission via Daily (dernier secours)',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.texteSecondaire, fontSize: 13),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.or),
              onPressed: () => ref
                  .read(liveViewerProvider(_liveIdResolu!).notifier)
                  .ouvrirDaily(),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Ouvrir le direct'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _vueEteinte(LiveViewerState etat) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off,
                size: 44, color: AppColors.texteEteint),
            const SizedBox(height: 10),
            Text(
              // ⭐ V2.23 — mêmes libellés que l'écran ENDED du viewer web.
              etat.raison ??
                  'Ce live est terminé — le replay sera disponible '
                      'prochainement.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.texteSecondaire, fontSize: 13.5),
            ),
            const SizedBox(height: 14),
            // ⭐ V2.29.14 — REPLAY AUTOMATIQUE : dès que l'enregistrement
            // YouTube est finalisé côté serveur (V4.59 web — même processus
            // que les lives du back-office), l'URL du direct devient le
            // replay et est offerte ICI, en lecture intégrée dans l'app
            // (LecteurYoutubeScreen = lecteur du module Vidéos).
            if (etat.urlReplay != null) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.or,
                  foregroundColor: Colors.black,
                ),
                onPressed: () {
                  final id = _idYoutubeDe(etat.urlReplay!);
                  if (id == null) return;
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => LecteurYoutubeScreen(
                      videoId: id,
                      titre: etat.live?.title ?? 'Replay du live',
                    ),
                  ));
                },
                icon: const Icon(Icons.play_circle_fill, size: 20),
                label: const Text(
                  'Revoir le replay',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.or),
              onPressed: () {
                ref.invalidate(liveActifProvider);
                ref
                    .read(liveViewerProvider(_liveIdResolu!).notifier)
                    .reessayer();
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Actualiser'),
            ),
            const SizedBox(height: 10),
            // ⭐ V2.26 — lien replay/accueil (web : liens « Vidéos » + «/»).
            TextButton.icon(
              style:
                  TextButton.styleFrom(foregroundColor: AppColors.orPastel),
              onPressed: () => context.go('/app'),
              icon: const Icon(Icons.home_outlined, size: 16),
              label: const Text('Retour à l\'accueil'),
            ),
          ],
        ),
      ),
    );
  }

  /// ⭐ V2.23 — ÉCRAN « LIVE PROGRAMMÉ » — copie conforme de l'écran
  /// SCHEDULED du viewer web (live-viewer-client.tsx) : fond violet→nuit,
  /// miniature en voile 30 %, icône calendrier or, kicker « LIVE
  /// PROGRAMMÉ », date FR complète, compte à rebours or/violet rafraîchi
  /// chaque seconde. Le fidèle est prévenu par notification (push V2.22)
  /// — équivalent mobile de la « pré-inscription » web.
  Widget _vueProgramme(LiveViewerState etat) {
    final live = etat.live;
    final date = live?.scheduledAt;
    final miniature = live?.thumbnailUrl ?? '';
    return Stack(
      fit: StackFit.expand,
      children: [
        // from-[#2A0E3D] to-[#1A0826] — même dégradé que le web.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2A0E3D), Color(0xFF1A0826)],
            ),
          ),
        ),
        if (miniature.isNotEmpty)
          Opacity(
            opacity: 0.30,
            child: Image.network(
              resoudreUrl(miniature),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        // ⭐ FIX V2.27 — dégradé vertical PAR-DESSUS la miniature, exact
        // web (`bg-gradient-to-t from-[#2A0E3D] via-[#2A0E3D]/60
        // to-[#2A0E3D]/40`) : le bas reste lisible pour le compte à
        // rebours et les actions.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                Color(0xFF2A0E3D),
                Color(0x992A0E3D), // /60
                Color(0x662A0E3D), // /40
              ],
              stops: [0.0, 0.5, 1.0],
            ),
          ),
        ),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.calendar_month,
                    size: 44, color: AppColors.or),
                const SizedBox(height: 10),
                const Text(
                  'LIVE PROGRAMMÉ',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 4,
                    fontWeight: FontWeight.w800,
                    color: AppColors.or,
                  ),
                ),
                if (date != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _dateFr(date),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.texte,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _CompteAReboursPill(programmeLe: date),
                const SizedBox(height: 10),
                const Text(
                  'Revenez à l\'heure du direct — vous serez prévenu '
                  'par notification.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.texteSecondaire, fontSize: 12),
                ),
                // ⭐ FIX V2.27 — PRÉ-INSCRIPTION (parité web : bouton
                // « Pré-inscription → » → LiveJoinModal) : le fidèle
                // s'inscrit au live (membre compté, nom pour le chat).
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: live == null
                      ? null
                      : () => unawaited(_ouvrirPreInscription(live)),
                  icon: const Icon(Icons.person_add_alt_1,
                      size: 16, color: AppColors.or),
                  label: const Text(
                    'Pré-inscription →',
                    style: TextStyle(
                      color: AppColors.or,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// ⭐ V2.27 — PRÉ-INSCRIPTION au live (parité web LiveJoinModal mode
  /// « quick ») : bottom sheet avec le prénom → POST /api/live-members/
  /// register {sessionId, firstName, lastName:null, country:null,
  /// city:null, contact:null} (route publique — testée). Le fidèle est
  /// membre du live comme sur le site ; l'inscription est mémorisée par
  /// live pour ne pas re-demander, et le prénom devient le nom du chat.
  ///
  /// ⭐ V2.29.15 — ZÉRO FORMULAIRE DE NOM POUR QUELQU'UN D'IDENTIFIÉ (parité
  /// web V4.61) : l'utilisateur CONNECTÉ (l'admin qui a lancé le direct
  /// comme tout membre) est inscrit SILENCIEUSEMENT sous son nom de
  /// compte — le formulaire « Votre prénom » ne s'affiche plus. Il reste
  /// réservé au visiteur réellement anonyme. Déjà inscrit → simple
  /// confirmation, sans redemander quoi que ce soit.
  Future<void> _ouvrirPreInscription(LiveStreamModel live) async {
    final prefs = await SharedPreferences.getInstance();
    final dejaInscrit = prefs.getBool('yc_live_inscrit_${live.id}') ?? false;
    final sessionId =
        _idAnonyme ?? 'anon-${DateTime.now().millisecondsSinceEpoch}';
    final nomConnecte = ref.read(authProvider).user?.name ?? '';

    // Déjà inscrit → confirmation légère, aucun formulaire.
    if (dejaInscrit) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Vous êtes déjà inscrit(e) au direct — vous serez prévenu(e) '
                'par notification au démarrage.'),
          ),
        );
      }
      return;
    }

    // Utilisateur connecté → inscription SILENCIEUSE sous son nom de
    // compte : pas de sheet, pas de saisie de nom.
    if (nomConnecte.isNotEmpty) {
      try {
        await ApiClient.instance.dio.post(
          '/api/live-members/register',
          data: <String, dynamic>{
            'sessionId': sessionId,
            'firstName': nomConnecte,
            'lastName': null,
            'country': null,
            'city': null,
            'contact': null,
          },
        );
        await prefs.setBool('yc_live_inscrit_${live.id}', true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Inscription confirmée — $nomConnecte. Vous serez prévenu(e) '
                  'par notification au démarrage.'),
            ),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Inscription impossible — vérifiez internet.')),
          );
        }
      }
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.pourpre,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        final controleurNom =
            TextEditingController(text: nomConnecte.isNotEmpty ? nomConnecte : '');
        bool enCours = false;
        String? erreur;
        bool ok = dejaInscrit;
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            Future<void> inscrire() async {
              final prenom = controleurNom.text.trim();
              if (prenom.isEmpty || enCours) return;
              setSheetState(() {
                enCours = true;
                erreur = null;
              });
              try {
                await ApiClient.instance.dio.post(
                  '/api/live-members/register',
                  data: <String, dynamic>{
                    'sessionId': sessionId,
                    'firstName': prenom,
                    'lastName': null,
                    'country': null,
                    'city': null,
                    'contact': null,
                  },
                );
                await prefs.setBool('yc_live_inscrit_${live.id}', true);
                setSheetState(() {
                  enCours = false;
                  ok = true;
                });
              } catch (e) {
                setSheetState(() {
                  enCours = false;
                  erreur = 'Inscription impossible — vérifiez internet.';
                });
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 18, 20, 18 + MediaQuery.of(sheetContext).viewInsets.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.event_available,
                          size: 18, color: AppColors.or),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ok
                              ? 'Inscription confirmée'
                              : 'Pré-inscription — ${live.title}',
                          maxLines: 2,
                          style: const TextStyle(
                            color: AppColors.texte,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (ok) ...[
                    const Icon(Icons.check_circle_outline,
                        size: 40, color: AppColors.succes),
                    const SizedBox(height: 8),
                    const Text(
                      'Vous êtes inscrit(e) au direct. Vous serez prévenu(e) '
                      'par notification à l\'heure du démarrage.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.texteSecondaire, fontSize: 12.5),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.or,
                        foregroundColor: AppColors.nuit,
                      ),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.done, size: 17),
                      label: const Text('C\'est noté'),
                    ),
                  ] else ...[
                    TextField(
                      controller: controleurNom,
                      maxLength: 40,
                      style: const TextStyle(color: AppColors.texte),
                      decoration: InputDecoration(
                        labelText: 'Votre prénom',
                        labelStyle:
                            const TextStyle(color: AppColors.texteSecondaire),
                        prefixIcon: const Icon(Icons.person_outline,
                            size: 18, color: AppColors.orPastel),
                        filled: true,
                        fillColor: AppColors.nuit.withValues(alpha: 0.55),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                              color: AppColors.or.withValues(alpha: 0.4)),
                        ),
                      ),
                      onSubmitted: (_) => inscrire(),
                    ),
                    if (erreur != null) ...[
                      const SizedBox(height: 8),
                      Text(erreur!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: AppColors.danger, fontSize: 12)),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.or,
                        foregroundColor: AppColors.nuit,
                      ),
                      onPressed: enCours ? null : inscrire,
                      icon: enCours
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppColors.nuit))
                          : const Icon(Icons.check, size: 17),
                      label: const Text('S\'inscrire au live'),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Comme sur le site : votre prénom servira de nom dans '
                      'le chat du direct.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.texteEteint, fontSize: 11),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _vueErreur(LiveViewerState etat) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 42, color: AppColors.danger),
            const SizedBox(height: 10),
            Text(
              etat.erreur ?? 'Flux indisponible.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.texteSecondaire, fontSize: 13),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.or),
              onPressed: () => ref
                  .read(liveViewerProvider(_liveIdResolu!).notifier)
                  .reessayer(),
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════
  //  EN-TÊTE : titre, serviteur, durée, badge mode
  // ═════════════════════════════════════════════════════════════════

  Widget _enteteLive(LiveViewerState etat) {
    final live = etat.live;
    final titre = live?.title ?? 'Direct';
    final serviteur = (live?.servantName ?? '').isNotEmpty
        ? live!.servantName!
        : 'Direct';
    final portrait = resoudreUrl(live?.servantPortraitUrl);
    final description = (live?.description ?? '').trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Titre (web : h1 text-lg md:text-xl font-bold).
          Text(
            titre,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: AppColors.texte,
                fontSize: 16.5,
                fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          // ⭐ V2.26 — BARRE CHAÎNE du viewer web : avatar rond bordé de
          // l'accent, nom + « N spectateurs en direct », J'aime, Partager.
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: AppColors.or.withValues(alpha: 0.6), width: 1.5),
                ),
                child: ClipOval(
                  child: AvatarWidget(
                    photoUrl: portrait.isNotEmpty ? portrait : null,
                    name: serviteur,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      serviteur,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.texte,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${etat.nbViewers} spectateurs en direct',
                      style: const TextStyle(
                          color: AppColors.texteSecondaire, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              _boutonAime(),
              const SizedBox(width: 6),
              _boutonPartage(titre),
            ],
          ),
          // ⭐ V2.26 — description repliable + « Regarder sur » (web).
          if (description.isNotEmpty || _liensRegarder(live).isNotEmpty) ...[
            const SizedBox(height: 8),
            _carteDescription(etat, description),
          ],
        ],
      ),
    );
  }

  /// ⭐ V2.26 — bouton Partager (web : ShareButton) — lien du live public.
  Widget _boutonPartage(String titre) {
    return GestureDetector(
      onTap: () async {
        final liveId = _liveIdResolu;
        if (liveId == null) return;
        try {
          await Share.share(
              '🔴 $titre — regardez le direct du ministère : '
              'https://www.mouvementchristlibere.com/live/$liveId');
        } catch (_) {}
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.share, size: 12, color: Colors.white),
            SizedBox(width: 4),
            Text('Partager',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  // ── ⭐ V2.26 — DESCRIPTION REPLIABLE + « Regarder sur » (parité web) ──

  Widget _carteDescription(LiveViewerState etat, String description) {
    final liens = _liensRegarder(etat.live);
    return GestureDetector(
      onTap: description.isNotEmpty
          ? () => setState(() => _descriptionOuverte = !_descriptionOuverte)
          : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.pourpreClair.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.bordure),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (description.isNotEmpty)
              Text(
                description,
                maxLines: _descriptionOuverte ? null : 2,
                overflow: _descriptionOuverte
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.texteSecondaire,
                    fontSize: 12.5,
                    height: 1.4),
              ),
            if (liens.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [for (final l in liens) _chipPlateforme(l)],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// ⭐ V2.26 — liens « Regarder sur » du live (web L1333 : chips YouTube /
  /// Facebook / TikTok sous la description), dans l'ordre du viewer web.
  List<_LienPlateforme> _liensRegarder(LiveStreamModel? live) {
    final liens = <_LienPlateforme>[];
    void ajouter(String? url, String nom) {
      final u = url?.trim() ?? '';
      if (u.isNotEmpty) liens.add(_LienPlateforme(nom, u));
    }

    ajouter(live?.youtubeUrl, 'YouTube');
    ajouter(live?.facebookUrl, 'Facebook');
    ajouter(live?.tiktokUrl, 'TikTok');
    return liens;
  }

  Widget _chipPlateforme(_LienPlateforme lien) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final uri = Uri.tryParse(lien.url);
        if (uri == null) return;
        try {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } catch (_) {}
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.pourpreClair,
          borderRadius: BorderRadius.circular(12),
          border:
              Border.all(color: AppColors.or.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.open_in_new, size: 11, color: AppColors.or),
            const SizedBox(width: 4),
            Text(
              'Regarder sur ${lien.nom}',
              style: const TextStyle(
                  color: AppColors.orPastel,
                  fontSize: 11,
                  fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  /// ⭐ V1.6 — Bouton J'aime : cœur animé + compteur persistant
  /// (POST /api/live/[id]/like { action } — parité web V3.39 : le like
  /// SURVIT au rechargement/à la réouverture de l'app).
  Widget _boutonAime() {
    return GestureDetector(
      onTap: _basculerLike,
      child: AnimatedScale(
        scale: _aime ? 1.12 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: _aime
                ? AppColors.or
                : Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _aime ? Icons.favorite : Icons.favorite_border,
                size: 12,
                color: _aime ? AppColors.nuit : Colors.white,
              ),
              const SizedBox(width: 4),
              Text(
                '$_nbLikes',
                style: TextStyle(
                  color: _aime ? AppColors.nuit : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badgeDirect(LiveViewerState etat) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: etat.enPause ? AppColors.or : AppColors.danger,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            etat.enPause ? 'PAUSE' : 'DIRECT',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _badgeViewers(LiveViewerState etat) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.visibility, size: 11, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            '${etat.nbViewers}',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  /// ⭐ V2.26 — badge durée top-centre (web : « EN DIRECT · 1:02:15 » rouge
  /// / « PAUSE · 1:02:15 » or). La durée se FIGE pendant la pause
  /// (pausedAt - startedAt via dureeSecondes du modèle, comme le web).
  Widget _badgeDuree(LiveViewerState etat) {
    final duree = Formatters.chrono(etat.live?.dureeSecondes ?? 0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: etat.enPause ? AppColors.or : AppColors.danger,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: etat.enPause ? 0.85 : 1),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '${etat.enPause ? "PAUSE" : "EN DIRECT"} · $duree',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4),
          ),
        ],
      ),
    );
  }

  /// Badge mode discret (YouTube / WebRTC / Agora / Daily) — comme le web.
  Widget _badgeMode(LiveViewerState etat) {
    if (etat.mode == LiveViewerMode.chargement) {
      return const SizedBox.shrink();
    }
    final secours = etat.mode != LiveViewerMode.hls;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.pourpreClair,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: secours ? AppColors.or.withValues(alpha: 0.6) : AppColors.orFonce,
        ),
      ),
      child: Text(
        etat.mode.libelle,
        style: TextStyle(
          color: secours ? AppColors.or : AppColors.texteSecondaire,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════
  //  RÉACTIONS RAPIDES (chat public type reaction — comme le web)
  // ═════════════════════════════════════════════════════════════════

  Widget _rangeeReactions() {
    // ⭐ V2.26 — même jeu d'emojis que les LiveReactions du web.
    const emojis = ['❤️', '👍', '🔥', '🙏', '🎉', '✨'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          for (final e in emojis)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => ref
                    .read(liveViewerProvider(_liveIdResolu!).notifier)
                    .reagir(e),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.pourpre,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(e, style: const TextStyle(fontSize: 16)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════
  //  CHAT PUBLIC (visiteurs anonymes côté web — nom de session ici)
  // ═════════════════════════════════════════════════════════════════

  Widget _zoneChat(LiveViewerState etat) {
    final monNom = ref.watch(authProvider).user?.name;
    return Expanded(
      child: Column(
        children: [
          const Divider(height: 1, color: AppColors.pourpreClair),
          // ⭐ V2.26 — en-tête du chat (web : « Chat en direct » + état).
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: etat.mode == LiveViewerMode.eteint
                        ? AppColors.texteEteint
                        : AppColors.succes,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'CHAT EN DIRECT',
                  style: TextStyle(
                    color: AppColors.texteSecondaire,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: etat.messages.isEmpty
                ? const Center(
                    child: Text(
                      'Soyez le premier à écrire…',
                      style: TextStyle(
                          color: AppColors.texteEteint, fontSize: 12.5),
                    ),
                  )
                : _listeAutoScroll(etat, monNom),
          ),
          _barreChat(etat),
        ],
      ),
    );
  }

  /// Liste qui suit automatiquement le bas (comme le chat du live web).
  Widget _listeAutoScroll(LiveViewerState etat, String? monNom) {
    final nb = etat.messages.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollChat.hasClients) {
        _scrollChat.jumpTo(_scrollChat.position.maxScrollExtent);
      }
    });
    return ListView.builder(
      controller: _scrollChat,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      itemCount: nb,
      itemBuilder: (context, i) => _ligneChat(etat.messages[i], monNom),
    );
  }

  Widget _ligneChat(LiveChatMessageModel m, String? monNom) {
    // Les réactions : une ligne emoji compacte.
    if (m.estReaction) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            '${m.emoji} ${m.userName}',
            style: const TextStyle(
                color: AppColors.texteEteint, fontSize: 11.5),
          ),
        ),
      );
    }
    final aMoi = monNom != null && m.userName == monNom;
    return Align(
      alignment: aMoi ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        constraints: const BoxConstraints(maxWidth: 290),
        decoration: BoxDecoration(
          color: aMoi ? AppColors.bulleMoi : AppColors.bulleAutre,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.userName,
              style: const TextStyle(
                  color: AppColors.orPastel,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              m.content,
              style: const TextStyle(
                  color: AppColors.texte, fontSize: 13.5, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barreChat(LiveViewerState etat) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _saisieChat,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _envoyerChat(etat),
                decoration:
                    const InputDecoration(hintText: 'Écrire un message…'),
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.send,
                color:
                    etat.envoiChatEnCours ? AppColors.texteEteint : AppColors.or,
              ),
              onPressed:
                  etat.envoiChatEnCours ? null : () => _envoyerChat(etat),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _envoyerChat(LiveViewerState etat) async {
    final texte = _saisieChat.text.trim();
    if (texte.isEmpty || _liveIdResolu == null) return;
    _saisieChat.clear();
    await ref
        .read(liveViewerProvider(_liveIdResolu!).notifier)
        .envoyerChat(texte);
  }

  // ═════════════════════════════════════════════════════════════════
  //  AUCUN DIRECT EN COURS
  // ═════════════════════════════════════════════════════════════════

  Widget _vueSansDirect() {
    final actif = ref.watch(liveActifProvider);
    final suivant = ref.watch(liveSuivantProvider);
    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        const Icon(Icons.videocam_off_outlined,
            size: 60, color: AppColors.texteEteint),
        const SizedBox(height: 14),
        const Text(
          'Aucun direct en cours',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: AppColors.texte,
              fontSize: 17,
              fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 26),
        _carteProchainDirect(suivant.asData?.value),
        const SizedBox(height: 22),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.or),
          onPressed: () {
            ref.invalidate(liveActifProvider);
            ref.invalidate(liveSuivantProvider);
          },
          icon: const Icon(Icons.refresh, size: 16),
          label: actif.isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppColors.or),
                )
              : const Text('Actualiser'),
        ),
      ],
    );
  }

  Widget _carteProchainDirect(LiveStreamModel? live) {
    if (live == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pourpre,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.or.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PROCHAIN DIRECT',
            style: TextStyle(
                color: AppColors.or,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1),
          ),
          const SizedBox(height: 6),
          Text(
            live.title,
            style: const TextStyle(
                color: AppColors.texte,
                fontSize: 15,
                fontWeight: FontWeight.w700),
          ),
          if (live.scheduledAt != null) ...[
            const SizedBox(height: 4),
            Text(
              '${Formatters.jour(live.scheduledAt!)} à ${Formatters.heure(live.scheduledAt!)}',
              style: const TextStyle(
                  color: AppColors.texteSecondaire, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  ⭐ V2.23 — COMPTE À REBOURS « LIVE PROGRAMMÉ » — même pastille que le
//  viewer web (bg or #C9A227, texte violet #1E0F2B, horloge), rafraîchie
//  chaque seconde ; « À venir » quand la date est dépassée.
// ═══════════════════════════════════════════════════════════════════

class _CompteAReboursPill extends StatefulWidget {
  final DateTime? programmeLe;

  const _CompteAReboursPill({this.programmeLe});

  @override
  State<_CompteAReboursPill> createState() => _CompteAReboursPillState();
}

class _CompteAReboursPillState extends State<_CompteAReboursPill> {
  Timer? _chrono;

  @override
  void initState() {
    super.initState();
    _chrono = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant _CompteAReboursPill old) {
    super.didUpdateWidget(old);
    if (widget.programmeLe != old.programmeLe && mounted) setState(() {});
  }

  @override
  void dispose() {
    _chrono?.cancel();
    super.dispose();
  }

  String get _texte {
    final cible = widget.programmeLe;
    if (cible == null) return 'À venir';
    final diff = cible.difference(DateTime.now());
    if (diff.isNegative) return 'À venir';
    final jours = diff.inDays;
    final heures = diff.inHours % 24;
    final minutes = diff.inMinutes % 60;
    final secondes = diff.inSeconds % 60;
    // Format héros web : « 2j 5h » / « 5h 12min » / « 48min » ; sous la
    // minute, les secondes rendent l'attente lisible.
    if (jours > 0) return '$jours j $heures h';
    if (heures > 0) return '$heures h $minutes min';
    if (minutes > 0) return '$minutes min';
    return '${secondes}s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFC9A227),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule, size: 15, color: Color(0xFF1E0F2B)),
          const SizedBox(width: 6),
          Text(
            _texte,
            style: const TextStyle(
              color: Color(0xFF1E0F2B),
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Date FR complète du viewer web : « vendredi 5 décembre à 19:30 ».
const _joursFr = [
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
];
const _moisFr = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

String _dateFr(DateTime d) =>
    '${_joursFr[d.weekday - 1]} ${d.day} ${_moisFr[d.month - 1]} '
    'à ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Lien « Regarder sur … » (YouTube / Facebook / TikTok) — chips du viewer
/// web, ouverts dans le navigateur externe.
class _LienPlateforme {
  final String nom;
  final String url;
  const _LienPlateforme(this.nom, this.url);
}

/// ⭐ V2.26 — ÉCRAN D'ATTENTE DE LA ZONE VIDÉO, copie du viewer web :
/// miniature en voile + dégradé violet #2A0E3D → #1A0826, radio pulsante
/// (rouge « Le live est en cours » à l'ouverture, or « En attente du
/// diffuseur… » quand le mode est choisi mais le flux pas encore reçu —
/// web L1046/L1082), 3 points or rebondissants (animate-bounce 0/150/300 ms).
class _AttenteLive extends StatefulWidget {
  final LiveStreamModel? live;

  /// true = ouverture (radio ROUGE, « Le live est en cours ») ;
  /// false = mode connu, flux pas encore reçu (radio OR, halo).
  final bool demarrage;

  const _AttenteLive({required this.live, required this.demarrage});

  @override
  State<_AttenteLive> createState() => _AttenteLiveState();
}

class _AttenteLiveState extends State<_AttenteLive>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final miniature = resoudreUrl(widget.live?.thumbnailUrl ?? '');
    final couleurRadio =
        widget.demarrage ? AppColors.danger : AppColors.or;
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: const Color(0xFF1A0826)),
        if (miniature.isNotEmpty)
          Positioned.fill(
            child: Opacity(
              opacity: widget.demarrage ? 0.40 : 0.20,
              child: ImageUniverselle(
                url: miniature,
                fit: BoxFit.cover,
              ),
            ),
          ),
        // Dégradé violet (web : from-[#2A0E3D] to-[#1A0826]).
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF2A0E3D).withValues(alpha: 0.55),
                  const Color(0xFF1A0826).withValues(alpha: 0.85),
                ],
              ),
            ),
          ),
        ),
        Center(
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, _) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Halo pulsant autour de la radio (web animate-ping).
                  Container(
                    width: 74,
                    height: 74,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: couleurRadio.withValues(
                            alpha: 0.35 + 0.4 * (1 - _pulse.value)),
                        width: 2,
                      ),
                    ),
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: couleurRadio
                            .withValues(alpha: 0.18 + 0.10 * _pulse.value),
                      ),
                      child: Icon(Icons.wifi_tethering,
                          size: 26, color: couleurRadio),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.demarrage
                        ? 'Le live est en cours'
                        : 'En attente du diffuseur…',
                    style: const TextStyle(
                        color: AppColors.texte,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.demarrage
                        ? 'Connexion au direct…'
                        : 'Le flux arrive — quelques secondes',
                    style: const TextStyle(
                        color: AppColors.texteSecondaire, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  // 3 points or rebondissants (web animate-bounce).
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 3; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Opacity(
                            opacity: 0.30 +
                                0.70 *
                                    (1.0 -
                                        (_pulse.value * 3 - i)
                                            .abs()
                                            .clamp(0.0, 1.0)),
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.or,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  ⭐ V2.29.14 — LECTEUR YOUTUBE INTÉGRÉ DU DIRECT (mode `youtube`)
// ============================================================================
// Le direct YouTube — lancé depuis YouTube Studio (aucune room LiveKit) OU
// multistream d'un live back-office — est regardé ICI, dans l'écran du
// live : le fidèle suit le direct DANS l'app (chat, réactions, viewers),
// sans être renvoyé sur YouTube (demande du pasteur). Même approche que le
// lecteur du module Vidéos (page_video_screen.dart) : WebView sur l'URL
// embed, UA Chrome mobile, sonde d'erreur .ytp-error, « Ouvrir sur
// YouTube » en dernier recours.
// ============================================================================

/// Extrait l'identifiant YouTube (11 caractères) d'une URL watch/embed/
/// youtu.be/live/shorts — miroir Dart d'extractYoutubeId (web).
String? _idYoutubeDe(String url) {
  final match = RegExp(
    r'(?:youtube\.com/(?:watch\?v=|embed/|shorts/|live/)|youtu\.be/)([A-Za-z0-9_-]{11})',
  ).firstMatch(url);
  return match?.group(1);
}

class _LecteurYoutubeLive extends StatefulWidget {
  final String urlYoutube;
  final String titre;

  const _LecteurYoutubeLive({
    required this.urlYoutube,
    required this.titre,
  });

  @override
  State<_LecteurYoutubeLive> createState() => _LecteurYoutubeLiveState();
}

class _LecteurYoutubeLiveState extends State<_LecteurYoutubeLive> {
  WebViewController? _controleur;
  bool _erreur = false;
  bool _chargement = true;
  Timer? _garde;
  Timer? _sonde;
  int _tentative = 0;

  static const _uaChromeMobile =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36';

  @override
  void initState() {
    super.initState();
    _controleur = _creer();
  }

  @override
  void dispose() {
    _garde?.cancel();
    _sonde?.cancel();
    super.dispose();
  }

  String get _urlEmbed {
    final videoId = _idYoutubeDe(widget.urlYoutube);
    // videoId garanti par le contrôleur (le mode youtube n'est appliqué
    // qu'avec une URL YouTube valide) — repli défensif sur l'URL brute.
    if (videoId == null) return widget.urlYoutube;
    return 'https://www.youtube.com/embed/$videoId'
        '?autoplay=1&rel=0&modestbranding=1&playsinline=1&hl=fr';
  }

  WebViewController _creer() {
    final controleur = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _garde?.cancel();
            if (mounted) setState(() => _chargement = false);
            _armerSonde();
          },
          onWebResourceError: (e) {
            if (e.isForMainFrame == true && mounted) {
              setState(() => _erreur = true);
            }
          },
        ),
      )
      // UA CHROME MOBILE : YouTube doit voir un vrai navigateur — l'UA
      // générique des WebViews déclenche ses écrans d'erreur (V2.9).
      ..setUserAgent(_uaChromeMobile);
    if (controleur.platform is AndroidWebViewController) {
      (controleur.platform as AndroidWebViewController)
          .setMediaPlaybackRequiresUserGesture(false);
    }
    controleur.loadRequest(
      Uri.parse(_tentative == 0 ? _urlEmbed : '$_urlEmbed&_r=$_tentative'),
    );
    _armerGarde();
    return controleur;
  }

  /// Garde 25 s : si la page embed ne charge pas du tout → état d'erreur.
  void _armerGarde() {
    _garde?.cancel();
    _garde = Timer(const Duration(seconds: 25), () {
      if (mounted && _chargement) setState(() => _erreur = true);
    });
  }

  /// Sonde JS : l'écran d'erreur YouTube (.ytp-error) n'émet AUCUN signal
  /// WebView — on interroge la page (même origine) toutes les 2,5 s
  /// pendant ~75 s (comme le lecteur du module Vidéos).
  void _armerSonde() {
    _sonde?.cancel();
    var essais = 0;
    _sonde = Timer.periodic(const Duration(milliseconds: 2500), (t) async {
      essais++;
      if (!mounted || essais > 30) {
        t.cancel();
        return;
      }
      if (essais == 1) return; // laisser le lecteur s'initialiser
      try {
        final c = _controleur;
        if (c == null) return;
        final brut = await c.runJavaScriptReturningResult(
          '(function(){return document.querySelector(".ytp-error") != null'
          ' ? "1" : "0";})()',
        );
        if (brut.toString().contains('1')) {
          t.cancel();
          if (mounted) setState(() => _erreur = true);
        }
      } catch (_) {
        // Page en transition — sonde suivante.
      }
    });
  }

  /// « Réessayer » : remonte complètement le lecteur (nouvelle WebView).
  void _reessayer() {
    setState(() {
      _erreur = false;
      _chargement = true;
      _tentative++;
      _controleur = _creer();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_erreur) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 36, color: AppColors.or),
            const SizedBox(height: 10),
            const Text(
              'Impossible d’afficher le direct intégré.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.texte, fontSize: 13),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.or,
                  ),
                  onPressed: _reessayer,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Réessayer'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.orPastel,
                  ),
                  onPressed: () {
                    final uri = Uri.parse(widget.urlYoutube);
                    launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('YouTube'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _controleur!),
        if (_chargement)
          Container(
            color: Colors.black,
            alignment: Alignment.center,
            child: const CircularProgressIndicator(color: AppColors.or),
          ),
      ],
    );
  }
}
