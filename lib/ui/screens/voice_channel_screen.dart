/// ⭐ ÉCRAN DÉDIÉ — Canal vocal persistant (parité web : VoiceChannelPanel
/// + joinVoiceChannel V2.7/V2.9/V3.21) :
///
///   • Rejoindre / quitter la room `yeshua-voice-<convId>` (persistante) ;
///   • participants connectés (micro, parole — orateur mis en avant) ;
///   • micro local, caméra SI l'admin a activé le mode vidéo ;
///   • ADMIN : bascule Audio ↔ Vidéo du canal (propagée à tous à chaud) ;
///   • badge « Réseau : LiveKit/Agora/Daily » + bandeau de bascule
///     automatique (chaîne de repli du serveur — directive pasteur).
///
/// ⭐ V2.18.5 — DIRECT INTRA-CANAL (parité web V4.51, demande du pasteur) :
///   • « Rejoindre le canal vocal » n'apparaît PLUS si aucun direct n'est
///     lancé (polling GET /direct 10 s) ;
///   • ADMIN : bouton « Lancer un direct » — la question « enregistrer ? »
///     est posée avant le lancement (enregistrement SERVEUR egress → R2) ;
///   • à l'arrêt d'un direct enregistré : formulaire de publication EN BLOC
///     (titre, objet, corps, versets) → un message du canal avec le fichier ;
///   • bandeau vert « Direct en cours » pour tous les membres.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/repositories/calls_repository.dart' show DirectStopResult;
import '../../state/auth_controller.dart';
import '../../state/call_media_controller.dart'
    show MediaParticipant, MediaProviderNomX;
import '../../state/conversations_controller.dart';
import '../../state/voice_channel_controller.dart';
import '../widgets/avatar_widget.dart';

class VoiceChannelScreen extends ConsumerStatefulWidget {
  const VoiceChannelScreen({super.key, required this.conversationId});

  final String conversationId;

  static const _rolesAdmin = {'SUPER_ADMIN', 'ADMIN', 'MODERATOR', 'ANIMATOR'};

  @override
  ConsumerState<VoiceChannelScreen> createState() => _VoiceChannelScreenState();
}

class _VoiceChannelScreenState extends ConsumerState<VoiceChannelScreen> {
  @override
  void initState() {
    super.initState();
    // ⭐ V2.18.5 — surveillance du direct (polling 10 s, même hors connexion) :
    // conditionne « Rejoindre le direct » vs « Aucun direct en cours ».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(voiceChannelProvider.notifier).surveillerDirects(widget.conversationId);
      }
    });
  }

  @override
  void dispose() {
    ref.read(voiceChannelProvider.notifier).arreterSurveillance();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final etat = ref.watch(voiceChannelProvider);
    final conv = ref.watch(conversationsProvider).conversations
        .where((c) => c.id == widget.conversationId)
        .firstOrNull;
    final nom = etat.nomCanal ?? conv?.name ?? 'Canal vocal';
    final monRole = ref.watch(authProvider).user?.role;
    final estAdmin = VoiceChannelScreen._rolesAdmin.contains(monRole ?? '');

    return Scaffold(
      backgroundColor: AppColors.nuit,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Canal vocal', style: TextStyle(fontSize: 17)),
            Text(
              nom,
              style: const TextStyle(
                color: AppColors.texteSecondaire,
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          if (etat.connecte)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Chip(
                backgroundColor: AppColors.pourpreClair,
                visualDensity: VisualDensity.compact,
                label: Text(
                  'Réseau : ${etat.fournisseur.libelle}',
                  style: const TextStyle(color: AppColors.orPastel, fontSize: 11.5),
                ),
                avatar: Icon(
                  Icons.network_check,
                  size: 14,
                  color: etat.fournisseur.libelle == 'LiveKit'
                      ? AppColors.enLigne
                      : AppColors.or,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Bandeau de bascule automatique (chaîne de repli serveur).
          if (etat.basculeEnCours)
            Container(
              width: double.infinity,
              color: AppColors.or.withValues(alpha: 0.16),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 14),
              child: const Row(
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(color: AppColors.or, strokeWidth: 2),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Bascule automatique vers le réseau de secours…',
                      style: TextStyle(color: AppColors.orPastel, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: etat.connecte
                ? _vueConnecte(context, ref, etat, estAdmin)
                : _vueHorsLigne(context, ref, etat, estAdmin),
          ),
        ],
      ),
    );
  }

  // ─── Vue non connecté : direct actif → rejoindre ; admin → lancer ───

  Widget _vueHorsLigne(BuildContext context, WidgetRef ref, VoiceChannelState etat, bool estAdmin) {
    if (etat.chargement) {
      return const Center(child: CircularProgressIndicator(color: AppColors.or));
    }
    final direct = etat.directActif;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.pourpre,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.or.withValues(alpha: 0.4)),
              ),
              child: const Icon(Icons.graphic_eq, color: AppColors.or, size: 42),
            ),
            const SizedBox(height: 20),
            const Text(
              'Canal vocal de la communauté',
              style: TextStyle(
                color: AppColors.texte,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              direct != null
                  ? '🔴 Un direct est en cours — animé par ${direct.by}.\n'
                      'Rejoignez pour écouter la diffusion en temps réel.'
                  : 'Ce canal diffuse uniquement lorsqu\u2019un direct est lancé.\n'
                      'Vous serez prévenu sur votre téléphone quand un direct démarre.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.texteSecondaire, height: 1.5, fontSize: 13),
            ),
            if (etat.erreur != null) ...[
              const SizedBox(height: 14),
              Text(
                etat.erreur!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 24),
            if (direct != null)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.or,
                  foregroundColor: AppColors.nuit,
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                ),
                onPressed: () => ref
                    .read(voiceChannelProvider.notifier)
                    .rejoindre(
                      conversationId: widget.conversationId,
                      nomCanal: etat.nomCanal ?? 'Canal vocal',
                    ),
                icon: const Icon(Icons.podcasts),
                label: const Text('Rejoindre le direct', style: TextStyle(fontWeight: FontWeight.w800)),
              )
            else if (estAdmin)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.pourpreClair,
                  foregroundColor: AppColors.orPastel,
                  side: const BorderSide(color: AppColors.or),
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                ),
                onPressed: () => _demanderLancement(context, ref),
                icon: const Icon(Icons.podcasts),
                label: const Text('Lancer un direct dans le canal', style: TextStyle(fontWeight: FontWeight.w800)),
              )
            else
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.nuitClair,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.or.withValues(alpha: 0.25)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.podcasts, color: AppColors.texteEteint, size: 28),
                    SizedBox(height: 8),
                    Text(
                      'Aucun direct en cours',
                      style: TextStyle(
                        color: AppColors.texte,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Le bouton « Rejoindre » apparaîtra dès qu\u2019un\nadministrateur lancera un direct dans ce canal.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.texteSecondaire, fontSize: 11.5, height: 1.4),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// ⭐ V2.18.5 — demande du pasteur : la question « faut-il enregistrer ? »
  /// est posée AVANT le lancement du direct. ⭐ V2.18.6 : le SON est capté
  /// par CET appareil puis envoyé vers le STOCKAGE GITHUB à l'arrêt (plus
  /// de R2 ni d'egress serveur).
  Future<void> _demanderLancement(BuildContext context, WidgetRef ref) async {
    final enregistrer = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.pourpre,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Enregistrer ce direct ?',
          style: TextStyle(color: AppColors.texte, fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Le SON du direct sera enregistré par votre téléphone puis sauvegardé '
          'dans le stockage GitHub du ministère, et publiable EN BLOC — titre, '
          'objet, corps et versets — à la fin du direct.',
          style: const TextStyle(color: AppColors.texteSecondaire, fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Non, sans enregistrement', style: TextStyle(color: AppColors.texteSecondaire, fontSize: 12.5)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.or, foregroundColor: AppColors.nuit),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Oui, enregistrer'),
          ),
        ],
      ),
    );
    if (enregistrer == null || !context.mounted) return;
    final erreur = await ref.read(voiceChannelProvider.notifier).lancerDirect(enregistrer: enregistrer);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(erreur ?? 'Direct lancé — vous diffusez dans le canal'),
      backgroundColor: erreur != null ? AppColors.danger : AppColors.pourpre,
    ));
  }

  // ─── Vue connectée : participants + contrôles + direct ───────────────

  Widget _vueConnecte(BuildContext context, WidgetRef ref, VoiceChannelState etat, bool estAdmin) {
    final moi = ref.watch(authProvider).user;
    final controller = ref.read(voiceChannelProvider.notifier);
    final direct = etat.directActif;
    final moiDiffuse = direct != null &&
        (moi?.name == direct.by ||
            (moi?.name == null && direct.by == 'Membre'));
    final tuiles = <Widget>[
      // Moi en tête.
      MediaMoi(
        nom: moi?.name ?? 'Moi',
        microCoupe: etat.microCoupe,
        cameraActive: etat.cameraActive,
      ).carte(context),
      for (final p in etat.participants) MediaDistant(participant: p).carte(context),
    ];

    return Column(
      children: [
        // ⭐ V2.18.5 — bandeau du direct (parité web) + arrêt (admin).
        if (direct != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.enLigne.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.enLigne.withValues(alpha: 0.55)),
            ),
            child: Row(
              children: [
                const Icon(Icons.podcasts, color: AppColors.enLigne, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        moiDiffuse ? 'Vous êtes en direct' : 'Diffusion de ${direct.by}',
                        style: const TextStyle(color: AppColors.texte, fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                      const Text(
                        'Votre audio/vidéo est diffusé aux membres du canal',
                        style: TextStyle(color: AppColors.texteSecondaire, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                if (estAdmin)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: AppColors.danger, padding: const EdgeInsets.symmetric(horizontal: 8)),
                    onPressed: () => _arreterEtPublier(context, ref),
                    icon: const Icon(Icons.stop_circle, size: 18),
                    label: const Text('Arrêter', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            itemCount: tuiles.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) => tuiles[i],
          ),
        ),
        // ADMIN — bascule du mode du canal (audio ↔ vidéo, propagée à chaud).
        if (estAdmin)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.pourpre,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SwitchListTile(
              value: etat.videoMode,
              activeColor: AppColors.or,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Mode vidéo du canal',
                style: TextStyle(color: AppColors.texte, fontSize: 14),
              ),
              subtitle: const Text(
                'Administrateur : tout le monde suit à chaud',
                style: TextStyle(color: AppColors.texteSecondaire, fontSize: 11.5),
              ),
              onChanged: (v) => controller.basculerModeCanal(video: v),
            ),
          ),
        if (etat.erreur != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Text(
              etat.erreur!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.danger, fontSize: 12),
            ),
          ),
        // Contrôles : micro · caméra (si mode vidéo) · quitter.
        Container(
          color: AppColors.pourpre,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _boutonControle(
                actif: !etat.microCoupe,
                icone: etat.microCoupe ? Icons.mic_off : Icons.mic,
                libelle: etat.microCoupe ? 'Réactivé' : 'Micro',
                onTap: controller.basculerMicro,
              ),
              if (etat.videoMode)
                _boutonControle(
                  actif: etat.cameraActive,
                  icone: Icons.videocam,
                  libelle: etat.cameraActive ? 'Caméra' : 'Caméra off',
                  onTap: controller.basculerCamera,
                ),
              _boutonControle(
                actif: false,
                danger: true,
                icone: Icons.logout,
                libelle: 'Quitter',
                onTap: controller.quitter,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// ⭐ V2.18.5 — arrêt du direct par l'admin : si le direct était
  /// ENREGISTRÉ, le formulaire de publication EN BLOC s'ouvre aussitôt
  /// (titre, objet, corps, versets + fichier → un message du canal).
  Future<void> _arreterEtPublier(BuildContext context, WidgetRef ref) async {
    final res = await ref.read(voiceChannelProvider.notifier).arreterDirect();
    if (!context.mounted) return;
    if (res == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Impossible d\u2019arrêter le direct'),
        backgroundColor: AppColors.danger,
      ));
      return;
    }
    if (!res.enregistre) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Direct arrêté'),
        backgroundColor: AppColors.pourpre,
      ));
      return;
    }
    await _formulairePublication(context, ref, res);
  }

  /// ⭐ V2.18.5 — formulaire de publication EN BLOC (demande du pasteur) :
  /// titre, objet, corps et versets (une ligne par verset au format
  /// « Référence | Texte ») partent en UN message du canal AVEC le fichier.
  Future<void> _formulairePublication(BuildContext context, WidgetRef ref, DirectStopResult res) async {
    final formKey = GlobalKey<FormState>();
    final titreCtrl = TextEditingController();
    final objetCtrl = TextEditingController();
    final corpsCtrl = TextEditingController();
    final versetsCtrl = TextEditingController();
    final envoye = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogue) => AlertDialog(
          backgroundColor: AppColors.pourpre,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'Publier le récapitulatif du direct',
            style: TextStyle(color: AppColors.texte, fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '🎧 Fichier du direct (${res.recordingAudioOnly ? "audio" : "vidéo"}) joint automatiquement.',
                    style: const TextStyle(color: AppColors.texteSecondaire, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: titreCtrl,
                    decoration: const InputDecoration(hintText: 'Titre du direct'),
                    style: const TextStyle(color: AppColors.texte, fontSize: 13.5),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: objetCtrl,
                    decoration: const InputDecoration(hintText: 'Objet'),
                    style: const TextStyle(color: AppColors.texte, fontSize: 13.5),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: corpsCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(hintText: 'Corps du message'),
                    style: const TextStyle(color: AppColors.texte, fontSize: 13.5),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: versetsCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Versets — une ligne par verset :\nJean 3:16 | Car Dieu a tant aimé…',
                    ),
                    style: const TextStyle(color: AppColors.texte, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuler', style: TextStyle(color: AppColors.texteSecondaire)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.or, foregroundColor: AppColors.nuit),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Publier dans le canal'),
            ),
          ],
        ),
      ),
    );
    if (envoye != true || !context.mounted) return;
    final versets = versetsCtrl.text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) {
          final morceaux = l.split('|');
          final ref = (morceaux.isNotEmpty ? morceaux.first : '').trim();
          final texte = morceaux.length > 1 ? morceaux.sublist(1).join('|').trim() : '';
          return <String, String>{'ref': ref, 'texte': texte};
        })
        .toList();
    final ok = await ref.read(voiceChannelProvider.notifier).publierDirect(
          titre: titreCtrl.text.trim(),
          objet: objetCtrl.text.trim(),
          corps: corpsCtrl.text.trim(),
          versets: versets,
          recordingUrl: res.recordingUrl,
          recordingAudioOnly: res.recordingAudioOnly,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? 'Récapitulatif du direct publié dans le canal' : 'Publication impossible — réessayez'),
      backgroundColor: ok ? AppColors.pourpre : AppColors.danger,
    ));
  }

  Widget _boutonControle({
    required bool actif,
    required IconData icone,
    required String libelle,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 26,
          backgroundColor: danger
              ? AppColors.danger.withValues(alpha: 0.18)
              : actif
                  ? AppColors.or.withValues(alpha: 0.2)
                  : AppColors.nuitClair,
          child: IconButton(
            icon: Icon(
              icone,
              color: danger ? AppColors.danger : (actif ? AppColors.or : AppColors.texteSecondaire),
              size: 24,
            ),
            onPressed: onTap,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          libelle,
          style: const TextStyle(color: AppColors.texteSecondaire, fontSize: 11),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  TUILES PARTICIPANTS
// ═══════════════════════════════════════════════════════════════════════

/// Ligne « moi ».
class MediaMoi {
  final String nom;
  final bool microCoupe;
  final bool cameraActive;

  const MediaMoi({required this.nom, required this.microCoupe, required this.cameraActive});

  Widget carte(BuildContext context) => _tuile(
        nom: '$nom (vous)',
        microActif: !microCoupe,
        cameraActive: cameraActive,
        parle: !microCoupe,
      );
}

/// Ligne participant distant (normalisée — LiveKit/Agora).
class MediaDistant {
  final MediaParticipant participant;

  const MediaDistant({required this.participant});

  Widget carte(BuildContext context) => _tuile(
        nom: participant.name ?? participant.identity,
        microActif: participant.microActif,
        cameraActive: participant.cameraActive,
        parle: participant.parle,
      );
}

Widget _tuile({
  required String nom,
  required bool microActif,
  required bool cameraActive,
  required bool parle,
}) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: parle ? AppColors.or.withValues(alpha: 0.14) : AppColors.pourpreClair.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: parle ? Border.all(color: AppColors.or.withValues(alpha: 0.45)) : null,
      ),
      child: Row(
        children: [
          AvatarWidget(photoUrl: null, name: nom, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              nom,
              style: TextStyle(
                color: parle ? AppColors.or : AppColors.texte,
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
              ),
            ),
          ),
          if (cameraActive)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(Icons.videocam, color: AppColors.orPastel, size: 18),
            ),
          Icon(
            microActif ? Icons.mic : Icons.mic_off,
            color: microActif ? AppColors.texteSecondaire : AppColors.danger,
            size: 18,
          ),
        ],
      ),
    );
