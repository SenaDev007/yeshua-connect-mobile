/// ⭐ V2.18.9 — GALERIE PHOTOS DU MINISTÈRE (web V4.54).
///
/// « La même chose » que la slide Galerie du Hero du site : les photos
/// défilent automatiquement chaque 5 SECONDES, chacune avec SON TEXTE
/// ACCOMPAGNANT (légende paramétrée au back-office /admin/galerie au
/// moment de l'ajout). L'utilisateur peut aussi balayer à la main — le
/// défilement automatique reprend ensuite depuis la photo courante.
///
/// ⭐ V2.22.2 — TIRER POUR RAFRAÎCHIR : une suppression (unitaire ou
/// multiple) faite au back-office web est reflétée automatiquement par
/// la resync (hash /api/app/content ≤ 60 s) — ce geste permet de FORCER
/// la resynchronisation immédiatement (appelle synchroniser(), qui
/// réécrit les clés « galerie » ET « communaute » de la base locale).
///
/// HORS-LIGNE : photos depuis la base SQLite locale (miroir du bundle
/// /api/app/sync — la MÊME source que le site). La lecture des images
/// exige le réseau (seule fonction du ministère dans ce cas, comme les
/// vidéos — exigence explicite du pasteur).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/contenu_models.dart';
import '../../state/contenu_controller.dart';
import '../widgets/contenu_widgets.dart' show resoudreUrl;
import '../widgets/visionneuse_photo.dart';

class GalerieScreen extends ConsumerStatefulWidget {
  const GalerieScreen({super.key});

  @override
  ConsumerState<GalerieScreen> createState() => _GalerieScreenState();
}

class _GalerieScreenState extends ConsumerState<GalerieScreen> {
  final PageController _controleur = PageController();
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    _demarrerDefilement();
  }

  /// Défilement automatique : UNE PHOTO toutes les 5 SECONDES (directive
  /// du pasteur). Redémarré après un balayage manuel (notification au
  /// PageController via onPageChanged → resynchronise le Timer).
  void _demarrerDefilement() {
    _minuteur?.cancel();
    _minuteur = Timer.periodic(const Duration(seconds: 5), (_) {
      final photos = ref.read(contenuProvider).galerie;
      if (photos.length < 2 || !mounted) return;
      final courant = _controleur.hasClients
          ? (_controleur.page?.round() ?? 0)
          : 0;
      final suivant = (courant + 1) % photos.length;
      _controleur.animateToPage(
        suivant,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    _controleur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(contenuProvider).galerie;

    return Scaffold(
      backgroundColor: AppColors.fond,
      appBar: AppBar(
        backgroundColor: AppColors.fond,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.or),
        title: const Text(
          'Galerie du ministère',
          style: TextStyle(
            color: AppColors.encre,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          // Compteur discret des photos.
          if (photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                child: Text(
                  '${photos.length} photo${photos.length > 1 ? 's' : ''}',
                  style: const TextStyle(
                    color: AppColors.encreEteinte,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        // ⭐ V2.22.2 — tirer pour rafraîchir : resynchronise le contenu
        // (galerie + communauté) depuis /api/app/sync. La PageView ne
        // consomme que les drags HORIZONTAUX, le geste vertical atteint
        // donc bien le RefreshIndicator.
        color: AppColors.or,
        backgroundColor: AppColors.pourpre,
        onRefresh: () =>
            ref.read(contenuProvider.notifier).synchroniser(),
        child: photos.isEmpty
            ? ListView(
                // Scrollable minimal pour que le geste « tirer »
                // fonctionne aussi sur l'état vide.
                children: const <Widget>[
                  SizedBox(height: 140),
                  _GalerieVide(),
                ],
              )
            : PageView.builder(
              controller: _controleur,
              itemCount: photos.length,
              onPageChanged: (_) => _demarrerDefilement(),
              itemBuilder: (context, i) {
                final photo = photos[i];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                  child: Column(
                    children: [
                      // ── ⭐ V2.20.0 — La photo ENTIÈRE (son orientation
                      //    d'origine, jamais recadrée : portrait vu en
                      //    portrait, paysage vu en paysage) — pincement
                      //    pour zoomer ICI même, appui → visionneuse plein
                      //    écran. (Avant : BoxFit.cover qui découpait les
                      //    bords des images paysage.) ──
                      Expanded(
                        child: GestureDetector(
                          onTap: () => ouvrirVisionneusePhoto(
                            context,
                            url: resoudreUrl(photo.imageUrl),
                            titre: photo.titre,
                            legende: photo.legende,
                          ),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.or.withValues(alpha: 0.45),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.or.withValues(alpha: 0.14),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(15),
                              child: Container(
                                // Fond nuit derrière l'image : les bandes
                                // « letterbox » (image entière ≠ ratio du
                                // cadre) sont volontaires et élégantes.
                                color: AppColors.nuit,
                                alignment: Alignment.center,
                                child: photo.imageUrl.isNotEmpty
                                    ? InteractiveViewer(
                                        panEnabled: true,
                                        scaleEnabled: true,
                                        minScale: 1.0,
                                        maxScale: 5.0,
                                        boundaryMargin:
                                            const EdgeInsets.all(24),
                                        child: Image.network(
                                          resoudreUrl(photo.imageUrl),
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) =>
                                              const _GalerieIndisponible(),
                                        ),
                                      )
                                    : const _GalerieIndisponible(),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // ── Le TEXTE ACCOMPAGNANT la photo (paramétrable au
                      //    back-office) + compteur ──
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.carte,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.or.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.photo_library_outlined,
                                  size: 14,
                                  color: AppColors.or,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${i + 1} / ${photos.length}',
                                  style: const TextStyle(
                                    color: AppColors.orFonce,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const Spacer(),
                                // Points de pagination (une photo par point).
                                Row(
                                  children: List.generate(
                                    photos.length.clamp(0, 12),
                                    (p) => Container(
                                      width: p == i ? 16 : 6,
                                      height: 6,
                                      margin:
                                          const EdgeInsets.only(left: 3.5),
                                      decoration: BoxDecoration(
                                        color: p == i
                                            ? AppColors.or
                                            : AppColors.encreEteinte,
                                        borderRadius:
                                            BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (photo.titre.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                photo.titre,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.encre,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  height: 1.25,
                                ),
                              ),
                            ],
                            if (photo.legende.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                photo.legende,
                                style: const TextStyle(
                                  color: AppColors.encreSecondaire,
                                  fontSize: 13,
                                  fontStyle: FontStyle.italic,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
      ),
      floatingActionButton: photos.isEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.or,
              foregroundColor: AppColors.pourpre,
              // Le retour direct vers l'accueil reste le geste principal.
              onPressed: () => context.go('/app'),
              icon: const Icon(Icons.home_outlined),
              label: const Text(
                'Accueil',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
    );
  }
}

/// État vide (première synchronisation ou galerie vide côté back-office).
/// ⭐ V2.22.2 : plus de `Center` — posé dans la ListView (scrollable) pour
/// que « tirer pour rafraîchir » fonctionne aussi sur l'état vide.
class _GalerieVide extends StatelessWidget {
  const _GalerieVide();

  @override
  Widget build(BuildContext context) {
    return Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 52,
              color: AppColors.encreEteinte.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 14),
            const Text(
              'Aucune photo pour le moment',
              style: TextStyle(
                color: AppColors.encre,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Les photos ajoutées depuis le back-office du ministère '
              'défileront ici — et dans la slide Galerie du site.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.encreSecondaire,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
  }
}

/// Image indisponible (hors-ligne) — fond pourpre + icône, jamais de
/// zone blanche.
class _GalerieIndisponible extends StatelessWidget {
  const _GalerieIndisponible();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.nuitRoyale,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.photo_outlined,
          size: 42,
          color: Color(0x85FFFFFF),
        ),
      ),
    );
  }
}
