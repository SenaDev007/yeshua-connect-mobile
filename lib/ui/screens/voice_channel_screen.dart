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

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/message_model.dart';
import '../../data/repositories/calls_repository.dart' show DirectStopResult;
import '../../data/repositories/messages_repository.dart';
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
  // ⭐ V2.29.18 — ENREGISTREMENTS PASSÉS (parité web, demande du pasteur :
  // « après le direct, on doit voir les enregistrements passés, et après
  // ça le bouton Lancer un direct ») : les directs ENREGISTRÉS puis
  // publiés sont des messages du canal (AUDIO/VIDEO, fichier stocké dans
  // storage/*/directs du dépôt GitHub) — on les liste ici, audio et
  // vidéo lisibles directement dans l'écran.
  final MessagesRepository _repoMessages = MessagesRepository();
  List<MessageModel> _enregistrements = const [];
  bool _chargeEnreg = false;
  bool _montreEnregistrementsCompacte = false;

  @override
  void initState() {
    super.initState();
    // ⭐ V2.18.5 — surveillance du direct (polling 10 s, même hors connexion) :
    // conditionne « Rejoindre le direct » vs « Aucun direct en cours ».
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(voiceChannelProvider.notifier).surveillerDirects(widget.conversationId);
        _chargerEnregistrements();
      }
    });
  }

  @override
  void dispose() {
    ref.read(voiceChannelProvider.notifier).arreterSurveillance();
    super.dispose();
  }

  bool _estEnregistrementDirect(MessageModel m) {
    final url = m.attachmentUrl;
    if (url == null || url.isEmpty) return false;
    final t = m.type.toUpperCase();
    if (t != 'AUDIO' && t != 'VOICE' && t != 'VIDEO') return false;
    return url.contains('/directs/') || (m.attachmentName ?? '').startsWith('direct-');
  }

  Future<void> _chargerEnregistrements() async {
    setState(() => _chargeEnreg = true);
    try {
      final msgs = await _repoMessages.messages(widget.conversationId, limit: 50);
      final filtres = msgs.where(_estEnregistrementDirect).toList();
      if (mounted) setState(() => _enregistrements = filtres);
    } catch (_) {
      if (mounted) setState(() => _enregistrements = const []);
    } finally {
      if (mounted) setState(() => _chargeEnreg = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final etat = ref.watch(voiceChannelProvider);
    // ⭐ V2.29.18 — dès que le direct s'arrête (ici OU depuis un autre
    // appareil : le polling 10 s le voit), la liste des enregistrements
    // se recharge pour afficher tout de suite ce qui vient d'être publié.
    ref.listen<VoiceChannelState>(voiceChannelProvider, (prev, next) {
      if (prev?.directActif != null && next.directActif == null) {
        _chargerEnregistrements();
      }
    });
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
    // ⭐ V2.29.18 — MÊME WORKFLOW QUE LE WEB : les enregistrements passés
    // s'affichent AVANT le bouton de lancement / rejoindre (demande du
    // pasteur : « on doit voir les enregistrements passés et après ça le
    // bouton Lancer un direct »).
    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 16, 28, 32),
      children: [
        _sectionEnregistrements(compacte: false),
        const SizedBox(height: 18),
        Center(
          child: Column(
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
      ],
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
    // ⭐ V2.29.18 — FIX « Enregistrer ne lance pas le direct » : le canal
    // est passé EXPLICITEMENT (widget.conversationId) — avant, l'état du
    // contrôleur ne le connaissait qu'après rejoindre() → no-op silencieux.
    final nomCanal = ref.read(voiceChannelProvider).nomCanal ?? 'Canal vocal';
    final erreur = await ref.read(voiceChannelProvider.notifier).lancerDirect(
          enregistrer: enregistrer,
          conversationId: widget.conversationId,
          nomCanal: nomCanal,
        );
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
        // ⭐ V2.29.18 — enregistrements passés aussi visibles CONNECTÉ
        // (repliables) : après l'arrêt du direct, l'admin voit tout de
        // suite ce qui a été enregistré sans quitter le canal.
        _sectionEnregistrements(compacte: true),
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
    final res = await ref
        .read(voiceChannelProvider.notifier)
        .arreterDirect(conversationId: widget.conversationId);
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
          conversationId: widget.conversationId,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? 'Récapitulatif du direct publié dans le canal' : 'Publication impossible — réessayez'),
      backgroundColor: ok ? AppColors.pourpre : AppColors.danger,
    ));
    // ⭐ V2.29.18 — l'enregistrement publié apparaît aussitôt dans la
    // liste « Enregistrements passés ».
    if (ok) _chargerEnregistrements();
  }

  // ═════════════════════════════════════════════════════════════════════
  //  ⭐ V2.29.18 — ENREGISTREMENTS PASSÉS : les directs enregistrés puis
  //  publiés (messages AUDIO/VIDEO du canal, fichier dans storage/*/directs
  //  du dépôt GitHub). Visibles AVANT le bouton « Lancer un direct »
  //  (hors connexion) et repliables pendant le direct (connecté).
  // ═════════════════════════════════════════════════════════════════════

  Widget _sectionEnregistrements({required bool compacte}) {
    final liste = _enregistrements;
    final ouvert = !compacte || _montreEnregistrementsCompacte;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: compacte ? 14 : 0, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.nuitClair,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.or.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: compacte
                ? () => setState(() => _montreEnregistrementsCompacte = !_montreEnregistrementsCompacte)
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.library_music, color: AppColors.or, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      liste.isEmpty
                          ? 'Enregistrements passés'
                          : 'Enregistrements passés (${liste.length})',
                      style: const TextStyle(
                        color: AppColors.orPastel,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (_chargeEnreg)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(color: AppColors.or, strokeWidth: 2),
                    )
                  else
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Rafraîchir',
                      icon: const Icon(Icons.refresh, color: AppColors.texteSecondaire, size: 18),
                      onPressed: _chargerEnregistrements,
                    ),
                  if (compacte)
                    Icon(
                      ouvert ? Icons.expand_less : Icons.expand_more,
                      color: AppColors.texteSecondaire,
                      size: 20,
                    ),
                ],
              ),
            ),
          ),
          if (ouvert) ...[
            if (liste.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'Aucun enregistrement pour l\'instant — les directs enregistrés puis publiés apparaîtront ici.',
                  style: TextStyle(color: AppColors.texteSecondaire, fontSize: 11.5, height: 1.45),
                ),
              )
            else
              for (var i = 0; i < liste.length; i++) ...[
                if (i > 0)
                  Divider(height: 18, thickness: 0.6, color: AppColors.or.withValues(alpha: 0.18)),
                _tuileEnregistrement(liste[i]),
              ],
          ],
        ],
      ),
    );
  }

  Widget _tuileEnregistrement(MessageModel m) {
    final estVideo = m.type.toUpperCase() == 'VIDEO';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              estVideo ? Icons.videocam : Icons.headphones,
              color: AppColors.or,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _titreEnregistrement(m),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.texte,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              _dateFrancaise(m.createdAt),
              style: const TextStyle(color: AppColors.texteSecondaire, fontSize: 10.5),
            ),
          ],
        ),
        if (m.content.trim().isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            m.content.trim(),
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.texteSecondaire,
              fontSize: 11.5,
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (estVideo)
          _LecteurVideoDirect(url: m.attachmentUrl!)
        else
          _LecteurAudioDirect(url: m.attachmentUrl!, dureeInitiale: m.voiceDuration),
      ],
    );
  }

  /// Titre affiché : première ligne du contenu (souvent « 🔴 Titre du
  /// direct » publiée en bloc), sinon le nom du fichier.
  String _titreEnregistrement(MessageModel m) {
    final premiere = m.content
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .firstOrNull;
    if (premiere != null && premiere.isNotEmpty) return premiere;
    return m.attachmentName ?? 'Enregistrement du direct';
  }

  String _dateFrancaise(DateTime d) {
    final jour = d.day.toString().padLeft(2, '0');
    final mois = d.month.toString().padLeft(2, '0');
    final minute = d.minute.toString().padLeft(2, '0');
    return '$jour/$mois/${d.year} à ${d.hour}h$minute';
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

// ═══════════════════════════════════════════════════════════════════════
//  ⭐ V2.29.18 — LECTEURS DES ENREGISTREMENTS PASSÉS (audio m4a GitHub +
//  vidéo MP4 GitHub) : lecture DIRECTE dans l'écran du canal vocal —
//  « c'est depuis ce stockage GitHub que nous allons lire les différents
//  fichiers » (directive pasteur, appliquée web et mobile).
// ═══════════════════════════════════════════════════════════════════════

/// Lecteur audio compact (play/pause + progression) pour un enregistrement
/// AUDIO/VOICE publié depuis un direct de canal.
class _LecteurAudioDirect extends StatefulWidget {
  const _LecteurAudioDirect({required this.url, this.dureeInitiale});

  final String url;
  final int? dureeInitiale;

  @override
  State<_LecteurAudioDirect> createState() => _LecteurAudioDirectState();
}

class _LecteurAudioDirectState extends State<_LecteurAudioDirect> {
  final AudioPlayer _player = AudioPlayer();
  Duration _position = Duration.zero;
  Duration _duree = Duration.zero;
  bool _enLecture = false;

  @override
  void initState() {
    super.initState();
    final init = widget.dureeInitiale;
    if (init != null && init > 0) _duree = Duration(seconds: init);
    _player.onDurationChanged.listen((d) {
      if (d > Duration.zero && mounted) setState(() => _duree = d);
    });
    _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _player.onPlayerStateChanged.listen((s) {
      if (mounted) {
        setState(() => _enLecture = s == PlayerState.playing);
      }
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _enLecture = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _basculer() async {
    try {
      if (_enLecture) {
        await _player.pause();
        return;
      }
      if (_duree > Duration.zero && _position >= _duree) {
        await _player.seek(Duration.zero);
      }
      await _player.play(UrlSource(widget.url));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Lecture impossible — vérifiez la connexion'),
          backgroundColor: AppColors.danger,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dureeSec = _duree.inSeconds.clamp(1, 86400);
    final posSec = _position.inSeconds.clamp(0, dureeSec);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.pourpreClair.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: _basculer,
            icon: Icon(
              _enLecture ? Icons.pause_circle : Icons.play_circle,
              color: AppColors.or,
              size: 30,
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
              ),
              child: Slider(
                value: posSec.toDouble(),
                min: 0,
                max: dureeSec.toDouble(),
                activeColor: AppColors.or,
                inactiveColor: AppColors.texteEteint.withValues(alpha: 0.3),
                onChanged: (v) async {
                  final cible = Duration(seconds: v.round());
                  setState(() => _position = cible);
                  try {
                    await _player.seek(cible);
                  } catch (_) {}
                },
              ),
            ),
          ),
          Text(
            _fmtDuree(_position) + ' / ' + _fmtDuree(_duree),
            style: const TextStyle(color: AppColors.texteSecondaire, fontSize: 10),
          ),
        ],
      ),
    );
  }

  String _fmtDuree(Duration d) {
    final s = d.inSeconds;
    final m = s ~/ 60;
    final reste = (s % 60).toString().padLeft(2, '0');
    return '$m:$reste';
  }
}

/// Lecteur vidéo inline (MP4 du stockage GitHub) pour un enregistrement
/// VIDEO publié depuis un direct de canal en mode vidéo.
class _LecteurVideoDirect extends StatefulWidget {
  const _LecteurVideoDirect({required this.url});

  final String url;

  @override
  State<_LecteurVideoDirect> createState() => _LecteurVideoDirectState();
}

class _LecteurVideoDirectState extends State<_LecteurVideoDirect> {
  late final VideoPlayerController _ctrl;
  bool _pret = false;
  bool _echec = false;

  @override
  void initState() {
    super.initState();
    _ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _ctrl.initialize().then((_) {
      if (mounted) setState(() => _pret = true);
    }).catchError((_) {
      if (mounted) setState(() => _echec = true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_echec) {
      return Container(
        height: 96,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.nuitClair,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'Vidéo indisponible — vérifiez la connexion',
          style: TextStyle(color: AppColors.texteSecondaire, fontSize: 11.5),
        ),
      );
    }
    if (!_pret) {
      return Container(
        height: 96,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.nuitClair,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const CircularProgressIndicator(color: AppColors.or, strokeWidth: 2),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: _ctrl.value.aspectRatio == 0 ? 16 / 9 : _ctrl.value.aspectRatio,
          child: VideoPlayer(_ctrl),
        ),
        Row(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() {
                _ctrl.value.isPlaying ? _ctrl.pause() : _ctrl.play();
              }),
              icon: Icon(
                _ctrl.value.isPlaying ? Icons.pause_circle : Icons.play_circle,
                color: AppColors.or,
                size: 28,
              ),
            ),
            Expanded(
              child: VideoProgressIndicator(
                _ctrl,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: AppColors.or,
                  backgroundColor: AppColors.texteEteint,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
