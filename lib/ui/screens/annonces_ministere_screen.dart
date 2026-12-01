/// ⭐ V2.0 — ANNONCES DU MINISTÈRE (miroir de la page /annonces, V3.67 web).
/// ⭐ V2.18.8 — ANNONCES & ACTUALITÉS (web V4.53) : le back-office fonctionne
/// comme une rédaction — chaque publication porte un TYPE (annonce ou
/// actualité), une image de couverture, une VIDÉO (annonces vidéo uploadées
/// depuis le back-office → stockage GitHub), un chapeau et un auteur affiché.
/// La page présente les publications par onglet (Tout / Annonces /
/// Actualités) — LA MÊME SOURCE que le site : le bundle /api/app/sync.
///
/// Les publications PLANIFIÉES basculent automatiquement à leur échéance
/// côté serveur (même comportement que la page publique).
///
/// HORS-LIGNE : publications depuis la base SQLite locale — mises en avant
/// puis urgences en tête, date décroissante. Seule la VIDÉO exige le réseau
/// (LecteurVideoScreen, exigence explicite du pasteur).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/markdown_texte.dart';
import '../../data/models/contenu_models.dart';
import '../../state/contenu_controller.dart';
import '../widgets/contenu_widgets.dart';
import 'lecteur_video_screen.dart';

class AnnoncesMinistereScreen extends ConsumerStatefulWidget {
  const AnnoncesMinistereScreen({super.key});

  static const _iconesCategories = {
    'generale': Icons.campaign_outlined,
    'live': Icons.sensors,
    'evenement': Icons.calendar_month_outlined,
    'urgence': Icons.warning_amber_rounded,
  };

  static const _libellesCategories = {
    'generale': 'Communiqué',
    'live': 'Live',
    'evenement': 'Événement',
    'urgence': 'URGENT',
  };

  @override
  ConsumerState<AnnoncesMinistereScreen> createState() =>
      _AnnoncesMinistereScreenState();
}

class _AnnoncesMinistereScreenState
    extends ConsumerState<AnnoncesMinistereScreen> {
  /// ⭐ V2.18.8 — onglet affiché : tout | annonce | actualite.
  String _onglet = 'tout';

  /// Tri commun : mise en avant → urgence → date décroissante.
  static int _tri(AnnonceMinistereModele a, AnnonceMinistereModele b) {
    if (a.aLaUne != b.aLaUne) return a.aLaUne ? -1 : 1;
    if (a.estUrgente != b.estUrgente) return a.estUrgente ? -1 : 1;
    return b.publieLe.compareTo(a.publieLe);
  }

  @override
  Widget build(BuildContext context) {
    final contenu = ref.watch(contenuProvider);

    if (contenu.jamaisSynchronise) {
      return const _PageAnnonces(enfant: EtatPremiereSync());
    }

    // ⭐ V2.18.8 — publications filtrées par l'onglet actif.
    final publications = contenu.annonces.where((p) {
      if (_onglet == 'tout') return true;
      return p.type == _onglet;
    }).toList()..sort(_AnnoncesMinistereScreen._tri);

    return _PageAnnonces(
      onglet: _onglet,
      onChangerOnglet: (v) => setState(() => _onglet = v),
      enfant: Column(
        children: [
          HeroEnTete(hero: contenu.hero('annonces'), hauteur: 150),
          Expanded(
            child: publications.isEmpty
                ? const EtatSectionVide(
                    message:
                        'Aucune publication dans cet onglet pour l\'instant — '
                        'les annonces et actualités du secrétariat '
                        'apparaîtront ici dès leur publication.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                    itemCount: publications.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) =>
                        _CartePublication(publication: publications[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

/// ⭐ V2.18.8 — carte d'une publication : couverture, badges (type,
/// catégorie, À LA UNE, VIDÉO), chapeau, contenu markdown, auteur —
/// et lecture directe de la vidéo dans l'app (LecteurVideoScreen).
class _CartePublication extends StatelessWidget {
  final AnnonceMinistereModele publication;

  const _CartePublication({required this.publication});

  @override
  Widget build(BuildContext context) {
    final icone = AnnoncesMinistereScreen._iconesCategories[publication.categorie] ??
        Icons.campaign_outlined;
    final libelle = AnnoncesMinistereScreen._libellesCategories[publication.categorie] ??
        'Communiqué';
    final date = DateTime.tryParse(publication.publieLe);
    final estActualite = publication.estActualite;
    final couleurType = estActualite ? AppColors.violetHalo : AppColors.or;

    return CarteContenu(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Image de couverture (stockage GitHub) ──
          if (publication.imageUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                publication.imageUrl,
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          if (publication.imageUrl.isNotEmpty) const SizedBox(height: 10),

          // ── Badges : type · catégorie · à la une · vidéo ──
          Row(
            children: [
              Icon(icone, size: 17, color: couleurType),
              const SizedBox(width: 7),
              _Badge(
                libelle: estActualite ? 'Actualité' : 'Annonce',
                couleur: couleurType,
              ),
              const SizedBox(width: 6),
              _Badge(libelle: libelle, couleur: publication.estUrgente ? AppColors.danger : AppColors.or),
              if (publication.aLaUne) ...[
                const SizedBox(width: 6),
                _Badge(libelle: 'À LA UNE', couleur: AppColors.or, etoile: true),
              ],
              if (publication.videoUrl.isNotEmpty) ...[
                const SizedBox(width: 6),
                _Badge(libelle: 'VIDÉO', couleur: AppColors.violetRoyal),
              ],
              const Spacer(),
              if (date != null)
                Text(
                  Formatters.jour(date),
                  style: const TextStyle(color: AppColors.encreEteinte, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // ── Chapeau rédactionnel ──
          if (publication.chapeau.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                publication.chapeau,
                style: const TextStyle(
                  color: AppColors.orFonce,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  fontStyle: FontStyle.italic,
                  height: 1.35,
                ),
              ),
            ),

          // ── Titre + contenu markdown ──
          Text(
            publication.titre,
            style: const TextStyle(
              color: AppColors.encre,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 7),
          // ⭐ V2.3 — contenu au rendu markdown professionnel (gras,
          // italique, titres, listes — plus d'astérisques visibles).
          TexteMarkdown(publication.contenu, tailleCorps: 13.5),

          // ── Vidéo : lecture intégrée (connexion requise) ──
          if (publication.videoUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            _BoutonVideo(publication: publication),
          ],

          // ── Auteur affiché (style média) ──
          if (publication.auteur.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(
                'Publié par ${publication.auteur}',
                style: const TextStyle(
                  color: AppColors.encreEteinte,
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Petit badge coloré réutilisable des cartes.
class _Badge extends StatelessWidget {
  final String libelle;
  final Color couleur;
  final bool etoile;

  const _Badge({required this.libelle, required this.couleur, this.etoile = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (etoile) ...[
            Icon(Icons.star_rounded, size: 12, color: couleur),
            const SizedBox(width: 2),
          ],
          Text(
            libelle,
            style: TextStyle(
              color: couleur == AppColors.or ? AppColors.orPastel : couleur,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bouton « Regarder la vidéo » — ouvre le lecteur intégré du ministère.
class _BoutonVideo extends StatelessWidget {
  final AnnonceMinistereModele publication;

  const _BoutonVideo({required this.publication});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.violetRoyal,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 11),
        ),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => LecteurVideoScreen(
                url: publication.videoUrl,
                titre: publication.titre,
              ),
            ),
          );
        },
        icon: const Icon(Icons.play_circle_fill_rounded, size: 20),
        label: const Text(
          'Regarder la vidéo de cette publication',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Scaffold commun — ⭐ V2.18.8 : retitré + onglets Tout / Annonces /
/// Actualités (même page publique que le web).
class _PageAnnonces extends StatelessWidget {
  final Widget enfant;
  final String onglet;
  final ValueChanged<String>? onChangerOnglet;

  const _PageAnnonces({
    required this.enfant,
    this.onglet = 'tout',
    this.onChangerOnglet,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fond,
      appBar: AppBar(
        backgroundColor: AppColors.fond,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.or),
        title: const Text(
          'Annonces & Actualités',
          style: TextStyle(color: AppColors.encre, fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          // ⭐ V2.18.8 — SegmentedButton des trois onglets (masqué pendant
          // la première synchronisation : rien à filtrer avant le contenu).
          if (onChangerOnglet != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'tout', label: Text('Tout')),
                    ButtonSegment(value: 'annonce', label: Text('Annonces')),
                    ButtonSegment(value: 'actualite', label: Text('Actualités')),
                  ],
                  selected: {onglet},
                  onSelectionChanged: (s) => onChangerOnglet!(s.first),
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    textStyle: WidgetStatePropertyAll<TextStyle>(
                      const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                    ),
                    foregroundColor: WidgetStateProperty.resolveWith<Color>(
                      (s) => s.contains(WidgetState.selected)
                          ? Colors.white
                          : AppColors.encreSecondaire,
                    ),
                    backgroundColor: WidgetStateProperty.resolveWith<Color>(
                      (s) => s.contains(WidgetState.selected)
                          ? AppColors.pourpre
                          : Colors.transparent,
                    ),
                    side: WidgetStatePropertyAll(
                      BorderSide(color: AppColors.or.withValues(alpha: 0.45)),
                    ),
                  ),
                ),
              ),
            ),
          Expanded(child: enfant),
        ],
      ),
    );
  }
}
