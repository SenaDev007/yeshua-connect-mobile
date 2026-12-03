/// ⭐ V2.19.0 — PAGE « CONTRIBUER » REFONDUE (web V4.55, directive du
/// pasteur : « je ne veux plus voir l'ancien héros ni le formulaire de
/// don — il ne reste que ce que nous avons fait avec l'affiche »).
///
/// Cette page ne contient PLUS :
///   · l'ancien héros (HeroEnTete) — supprimé ;
///   · le formulaire de don (type, montants, nom/email) et TOUTE la
///     stack de paiement en ligne (FedaPay / Paystack, /api/dons/initier)
///     — supprimés définitivement.
///
/// Elle contient UNIQUEMENT :
///   · l'AFFICHE « DONATION » — image ÉDITABLE au back-office du site
///     (/admin/parametres → SiteSetting « affiche_donation », reçue par
///     le bundle /api/app/sync) ;
///   · les contacts WhatsApp du secrétariat — ÉDITABLES au back-office
///     (/admin/parametres) avec l'ICÔNE OFFICIELLE de WhatsApp ;
///   · les textes exacts de l'affiche.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../widgets/icone_whatsapp.dart';
import '../widgets/contenu_widgets.dart' show resoudreUrl;
import '../../state/contenu_controller.dart';

/// ⭐ V2.22.1 — RESYNCHRONISATION À L'OUVERTURE : l'affiche « DONATION »
/// et les contacts viennent du réglage back-office (Paramètres dons) —
/// JAMAIS codés en dur. La sync court déjà au démarrage de l'app et au
/// retour du réseau ; ce refresh ajoute l'ouverture de la page elle-même
/// (retour pasteur : « je ne vois pas l'image que j'ai uploadée ») —
/// remplacer l'image au back-office se voit immédiatement sur la page,
/// sans relancer l'app.
class ContribuerScreen extends ConsumerStatefulWidget {
  const ContribuerScreen({super.key});

  @override
  ConsumerState<ContribuerScreen> createState() => _ContribuerScreenState();
}

class _ContribuerScreenState extends ConsumerState<ContribuerScreen> {
  @override
  void initState() {
    super.initState();
    // La page s'ouvre sur le cache local (instantané, marche hors-ligne),
    // puis la resync remplace l'affiche/contacts si le réglage a changé.
    unawaited(ref.read(contenuProvider.notifier).synchroniser());
  }

  @override
  Widget build(BuildContext context) {
    final contenu = ref.watch(contenuProvider);

    // Cartes WhatsApp (défauts = affiche officielle), jamais de lien invalide.
    final cartes = contenu.contacts.tous
        .where((c) => c.lienWa != null)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.fond,
      appBar: AppBar(
        backgroundColor: AppColors.fond,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.or),
        title: const Text(
          'Contribuer',
          style: TextStyle(
              color: AppColors.encre, fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── En-tête : les EXACTS textes de l'affiche ──
            const Text(
              'ARISE AFRIKA · ÉSAÏE 61 — MOUVEMENT CHRIST LIBÉRÉ',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.orFonce,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'DONATION',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                height: 1.05,
                foreground: Paint()
                  ..shader = const LinearGradient(
                    colors: [Color(0xFFDDBE55), Color(0xFFC9A227), Color(0xFFA3821C)],
                  ).createShader(const Rect.fromLTWH(0, 0, 240, 44)),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Pour tous vos dons et soutiens pour l\'œuvre de Dieu.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.encreSecondaire,
                fontSize: 13.5,
                fontStyle: FontStyle.italic,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),

            // ── L'AFFICHE (image éditable au back-office) ──
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF3D1A54), Color(0xFF2A0E3D), Color(0xFF1A0826)],
                ),
                border: Border.all(color: AppColors.or, width: 1.6),
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.all(10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                // ⭐ V2.20.0 — URL RÉSOLUE (retour utilisateur : « l'image
                // sur la page contribuer ne s'affiche pas ») : le réglage
                // back-office renvoie un chemin RELATIF (ex.
                // /affiche-donation.jpg) qui marche sur le site mais pas
                // dans l'app — resoudreUrl le reconstruit sur l'API de base.
                child: contenu.afficheDonation.isNotEmpty
                    ? Image.network(
                        resoudreUrl(contenu.afficheDonation),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            const _AfficheIndisponible(),
                      )
                    : const _AfficheIndisponible(),
              ),
            ),
            const SizedBox(height: 16),

            // ── Contacts WhatsApp (logo officiel — éditables au back-office) ──
            for (final contact in cartes) ...[
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final lien = Uri.parse(contact.lienWa!);
                  if (await canLaunchUrl(lien)) {
                    await launchUrl(lien, mode: LaunchMode.externalApplication);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAF3DC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.or, width: 1.3),
                  ),
                  child: Row(
                    children: [
                      const IconeWhatsApp(taille: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              contact.telephone,
                              style: const TextStyle(
                                color: AppColors.pourpre,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              '${contact.nom} · WhatsApp',
                              style: const TextStyle(
                                color: AppColors.orFonce,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded,
                          size: 16, color: AppColors.orFonce),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            const SizedBox(height: 8),
            const Text(
              '« Ensemble, soutenons l\'œuvre de Dieu ! »',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.orFonce,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              '« Que chacun donne comme il l\'a résolu en son cœur, sans '
              'tristesse ni contrainte ; car Dieu aime celui qui donne avec '
              'joie. » — 2 Corinthiens 9:7',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.encreSecondaire,
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Affiche indisponible (hors-ligne) — cadre décoratif, jamais de zone blanche.
class _AfficheIndisponible extends StatelessWidget {
  const _AfficheIndisponible();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.nuitRoyale,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          size: 44,
          color: Color(0x85FFFFFF),
        ),
      ),
    );
  }
}
