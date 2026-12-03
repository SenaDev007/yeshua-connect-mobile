/// Racine de l'app : thème nuit/pourpre/or, localisation FR, routeur,
/// détection globale des appels entrants (sonnerie).
library;

import 'dart:async' show StreamSubscription, unawaited;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/push/push_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'state/contenu_controller.dart';
import 'state/incoming_call_controller.dart';
import 'ui/screens/splash_screen.dart' show ShofarIntro;

class ChristLibereApp extends ConsumerWidget {
  const ChristLibereApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Christ Libère',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [
        Locale('fr', 'FR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) =>
          _AnnonceGate(child: _IncomingCallGate(child: child)),
    );
  }
}

/// ⭐ V2.17 — ANNONCES DU MINISTÈRE : pont entre les notifications push
/// (PushService) et l'interface.
///
///   · App AU PREMIER PLAN quand l'annonce est publiée → SnackBar doré
///     « Nouvelle annonce du ministère » avec l'action « Ouvrir » (les
///     notifications système n'apparaissent pas d'elles-mêmes quand
///     l'app est ouverte).
///   · Ouverture d'une notification (app en arrière-plan ou terminée) →
///     navigation vers /app/annonces + resynchronisation immédiate du
///     contenu (l'annonce vient d'être publiée, le miroir SQLite local
///     ne l'a peut-être pas encore).
class _AnnonceGate extends ConsumerStatefulWidget {
  const _AnnonceGate({required this.child});

  final Widget? child;

  @override
  ConsumerState<_AnnonceGate> createState() => _AnnonceGateState();
}

class _AnnonceGateState extends ConsumerState<_AnnonceGate> {
  StreamSubscription<RemoteMessage>? _abonnementRecues;
  StreamSubscription<RemoteMessage>? _abonnementOuvertes;
  StreamSubscription<RemoteMessage>? _abonnementDirectsRecues;
  StreamSubscription<RemoteMessage>? _abonnementDirectsOuvertes;
  StreamSubscription<RemoteMessage>? _abonnementLivesRecues;
  StreamSubscription<RemoteMessage>? _abonnementLivesOuvertes;

  @override
  void initState() {
    super.initState();

    // Annonce reçue AU PREMIER PLAN → SnackBar (pas de navigation
    // forcée : l'utilisateur poursuit sa lecture, il ouvre s'il veut).
    _abonnementRecues = PushService.annoncesRecues.listen(_afficherSnackBar);

    // Ouverture d'une notification d'annonce → annonces du ministère.
    _abonnementOuvertes = PushService.annoncesOuvertes.listen((_) {
      if (mounted) _ouvrirAnnonces();
    });

    // ⭐ V2.18.5 — DIRECT DE CANAL lancé (demande du pasteur : « ça doit
    // sonner sur le téléphone des autres ») : premier plan → shofar +
    // SnackBar avec action Rejoindre ; notification ouverte → le canal.
    _abonnementDirectsRecues =
        PushService.directsRecues.listen(_afficherSnackBarDirect);
    _abonnementDirectsOuvertes = PushService.directsOuvertes.listen((m) {
      if (mounted) _ouvrirDirect(m);
    });

    // ⭐ V2.22 — LIVES DU MINISTÈRE (demande du pasteur : bande défilante
    // mobile + push) : premier plan → SnackBar avec action « Rejoindre » ;
    // notification ouverte → la page du live (lecture seule + chat + likes,
    // exactement comme le web).
    _abonnementLivesRecues =
        PushService.livesRecues.listen(_afficherSnackBarLive);
    _abonnementLivesOuvertes = PushService.livesOuvertes.listen((m) {
      if (mounted) _ouvrirLive(m);
    });

    // App lancée DEPUIS une notification (elle était terminée) : le flux
    // a peut-être émis avant l'abonnement → cache consommé au démarrage.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && PushService.prendreAnnonceInitiale() != null) {
        _ouvrirAnnonces();
      }
      // ⭐ V2.18.5 — cache direct consommé UNE fois (le getter remet null).
      final directInitial = PushService.prendreDirectInitial();
      if (mounted && directInitial != null) {
        _ouvrirDirect(directInitial);
      }
      // ⭐ V2.22 — cache live consommé UNE fois (le getter remet null).
      final liveInitial = PushService.prendreLiveInitial();
      if (mounted && liveInitial != null) {
        _ouvrirLive(liveInitial);
      }
    });
  }

  @override
  void dispose() {
    _abonnementRecues?.cancel();
    _abonnementOuvertes?.cancel();
    _abonnementDirectsRecues?.cancel();
    _abonnementDirectsOuvertes?.cancel();
    _abonnementLivesRecues?.cancel();
    _abonnementLivesOuvertes?.cancel();
    super.dispose();
  }

  void _ouvrirAnnonces() {
    final router = GoRouter.of(context);
    final loc = router.routerDelegate.currentConfiguration.uri.toString();
    // Jamais au beau milieu d'un appel (même garde que l'appel entrant).
    if (loc == '/app/appel-entrant' || loc == '/app/appel') return;

    // L'annonce vient d'être publiée : on resynchronise le miroir local
    // pour qu'elle apparaisse immédiatement (best-effort, hors ligne le
    // contenu existant s'affiche et la synchro reprendra plus tard).
    unawaited(ref.read(contenuProvider.notifier).synchroniser());

    router.go('/app/annonces');
  }

  /// ⭐ V2.18.5 — ouvre le CANAL VOCAL du direct (notification ouverte ou
  /// action « Rejoindre » du SnackBar).
  void _ouvrirDirect(RemoteMessage message) {
    final router = GoRouter.of(context);
    final loc = router.routerDelegate.currentConfiguration.uri.toString();
    // Jamais au beau milieu d'un appel.
    if (loc == '/app/appel-entrant' || loc == '/app/appel') return;
    final conversationId = message.data['conversationId'];
    if (conversationId == null || conversationId.isEmpty) return;
    router.push('/app/connect/chat/$conversationId/canal-vocal');
  }

  /// ⭐ V2.22 — ouvre la PAGE DU LIVE du ministère (notification ouverte ou
  /// action « Rejoindre » du SnackBar). Le live est PUBLIC (comme la page
  /// /live/[id] du site) : lecture + chat + likes sans compte.
  void _ouvrirLive(RemoteMessage message) {
    final router = GoRouter.of(context);
    final loc = router.routerDelegate.currentConfiguration.uri.toString();
    // Jamais au beau milieu d'un appel.
    if (loc == '/app/appel-entrant' || loc == '/app/appel') return;
    final liveId = message.data['liveId'];
    if (liveId == null || liveId.isEmpty) {
      // Pas d'id exploitable → l'écran suit lui-même le live actif.
      router.push('/app/live');
      return;
    }
    router.push('/app/live/$liveId');
  }

  /// ⭐ V2.22 — live du ministère reçu AU PREMIER PLAN : SnackBar pourpre
  /// avec action « Rejoindre » (pas de shofar — réservé aux directs de
  /// canal vocal de la communauté).
  void _afficherSnackBarLive(RemoteMessage message) {
    if (!mounted) return;
    final titre = message.notification?.title ??
        (message.data['type'] == 'live_en_cours'
            ? '🔴 Le live est en cours'
            : '🔴 Live programmé');
    final corps = message.notification?.body;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.pourpre,
        duration: const Duration(seconds: 8),
        behavior: SnackBarBehavior.floating,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.orPastel,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            if (corps != null && corps.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                corps,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.texteSecondaire,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
        action: SnackBarAction(
          label: 'Rejoindre',
          textColor: AppColors.or,
          onPressed: () => _ouvrirLive(message),
        ),
      ),
    );
  }

  /// ⭐ V2.18.5 — direct de canal reçu AU PREMIER PLAN : le shofar sonne
  /// (sauf mode muet global — la sonnerie des notifications système prend
  /// le relais en arrière-plan) + SnackBar doré avec action « Rejoindre ».
  Future<void> _afficherSnackBarDirect(RemoteMessage message) async {
    await ShofarIntro.jouer();
    if (!mounted) return;
    final titre = message.notification?.title ?? '🔴 Direct lancé dans un canal';
    final corps = message.notification?.body;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.pourpre,
        duration: const Duration(seconds: 8),
        behavior: SnackBarBehavior.floating,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.orPastel,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            if (corps != null && corps.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                corps,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.texteSecondaire,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
        action: SnackBarAction(
          label: 'Rejoindre',
          textColor: AppColors.or,
          onPressed: () => _ouvrirDirect(message),
        ),
      ),
    );
  }

  void _afficherSnackBar(RemoteMessage message) {
    if (!mounted) return;
    final titre = message.notification?.title ?? 'Annonce du ministère';
    final corps = message.notification?.body;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.pourpre,
        duration: const Duration(seconds: 6),
        behavior: SnackBarBehavior.floating,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.orPastel,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            if (corps != null && corps.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                corps,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.texteSecondaire,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
        action: SnackBarAction(
          label: 'Ouvrir',
          textColor: AppColors.or,
          onPressed: _ouvrirAnnonces,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox.shrink();
}

/// Surveille les appels entrants POUR MOI (polling `?incoming=1`) et
/// ouvre l'écran de sonnerie plein écran dès qu'un appel sonne.
///
/// ⭐ L'écran affiche le nom de L'APPELANT (V1.1) — voir
/// `IncomingCallModel.displayTitle`.
class _IncomingCallGate extends ConsumerWidget {
  const _IncomingCallGate({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<IncomingCallState>(incomingCallProvider, (previous, next) {
      final appel = next.actuel;
      if (appel == null) return;

      final router = GoRouter.of(context);
      final loc = router.routerDelegate.currentConfiguration.uri.toString();
      // Une seule sonnerie à la fois : on n'écrase pas les écrans d'appel.
      if (loc == '/app/appel-entrant' || loc == '/app/appel') return;
      router.go('/app/appel-entrant');
    });

    return child ?? const SizedBox.shrink();
  }
}
