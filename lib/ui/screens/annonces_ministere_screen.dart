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
///
/// ⭐ V2.19.1 — LECTEUR VIDÉO VISIBLE (miroir web V4.63) : la miniature du
/// lecteur (poster + bouton de lecture) s'affiche directement dans la
/// carte — on voit d'emblée qu'une vidéo accompagne la publication, sans
/// bouton « Regarder la vidéo ».
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/lien_video.dart';
import '../../core/utils/markdown_texte.dart';
import '../../data/models/contenu_models.dart';
import '../../state/contenu_controller.dart';
import '../widgets/contenu_widgets.dart';
import 'lecteur_video_screen.dart';
import 'lecteur_web_screen.dart';
import 'lecteur_youtube_screen.dart';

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

  @override
  Widget build(BuildContext context) {
    final contenu = ref.watch(contenuProvider);

    if (contenu.jamaisSynchronise) {
      return const _PageAnnonces(enfant: EtatPremiereSync());
    }

    // ⭐ V2.18.8 — publications filtrées par l'onglet actif.
    // ⭐ V2.29.13 — TRI PROFESSIONNEL (parité web V4.58) : urgences < 48 h
    // en tête, puis « à la une » < 48 h, puis TOUT par date décroissante —
    // la dernière publication est toujours la première vue (avant, un
    // vieux « à la une » épinglé repoussait toute nouvelle annonce en
    // deuxième position).
    final publications = contenu.annonces.where((p) {
      if (_onglet == 'tout') return true;
      return p.type == _onglet;
    }).toList()..sort(trierPublicationsMinistere);

    // ⭐ V2.20.0 — HERO INFORMATIF (retour utilisateur : « le hero n'a
    // qu'une couleur de fond, aucune information »). Le bundle ne
    // contient pas encore de ligne hero « annonces » en back-office →
    // replis rédigés ici ; dès que le hero est paramétré côté site, SES
    // textes s'affichent.
    final heroBrut = contenu.hero('annonces');
    final heroEffectif = HeroConfigModele(
      page: 'annonces',
      kicker: heroBrut.kicker.isNotEmpty
          ? heroBrut.kicker
          : 'La voix officielle du ministère',
      titre: heroBrut.titre.isNotEmpty ? heroBrut.titre : 'Annonces',
      accentTitre: heroBrut.accentTitre.isNotEmpty
          ? heroBrut.accentTitre
          : '& Actualités',
      sousTitre: heroBrut.sousTitre.isNotEmpty
          ? heroBrut.sousTitre
          : 'Communiqués du secrétariat, événements et actualités du '
              'Mouvement Christ Libère.',
      imageDeFond: heroBrut.imageDeFond,
    );

    // ⭐ V2.20.0 — le hero DÉFILE avec la liste (fini la bande fixe sous
    // laquelle les publications passaient au scroll) : il est le PREMIER
    // élément du ListView, puis chaque publication.
    return _PageAnnonces(
      onglet: _onglet,
      onChangerOnglet: (v) => setState(() => _onglet = v),
      enfant: publications.isEmpty
          ? ListView(
              children: [
                HeroEnTete(hero: heroEffectif, hauteur: 150),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
                  child: EtatSectionVide(
                    message:
                        'Aucune publication dans cet onglet pour l\'instant — '
                        'les annonces et actualités du secrétariat '
                        'apparaîtront ici dès leur publication.',
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 30),
              itemCount: publications.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return HeroEnTete(hero: heroEffectif, hauteur: 150);
                }
                final publication = publications[i - 1];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _CartePublication(publication: publication),
                );
              },
            ),
    );
  }
}

/// ⭐ V2.18.8 — carte d'une publication : couverture, badges (type,
/// catégorie, À LA UNE, VIDÉO), chapeau, contenu markdown, auteur —
/// et lecture directe de la vidéo dans l'app (LecteurVideoScreen).
/// ⭐ V2.19.1 — avec vidéo, le lecteur VISIBLE (miniature + bouton de
/// lecture) remplace la simple image de couverture en tête de carte.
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
    // ⭐ V2.29.13 — À LA UNE / URGENT JOUENT LEUR RÔLE (parité web V4.58) :
    // la carte d'une urgence porte un LISERÉ ROUGE plus épais, celle d'une
    // mise en avant un LISERÉ OR — visible d'un coup d'œil dans la liste,
    // en complément des badges et du tri professionnel.
    final liseresPublication = publication.estUrgente
        ? const [
            Color(0xCCB3452E), // rouge urgence 80 %
            Color(0x99B3452E), // rouge urgence 60 %
          ]
        : publication.aLaUne
            ? const [
                Color(0xCCC9A227), // or sacré 80 %
                Color(0x99C9A227), // or sacré 60 %
              ]
            : null;

    return CarteContenu(
      padding: const EdgeInsets.all(15),
      liseres: liseresPublication,
      epaisseurLiseret: liseresPublication != null ? 1.8 : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── ⭐ V2.19.1 — TÊTE DE CARTE ──
          // Avec vidéo : le lecteur VISIBLE (poster = couverture) remplace
          // la simple image — la vidéo se voit d'emblée, sans cliquer.
          // Sans vidéo : image de couverture comme avant.
          if (publication.videoUrl.isNotEmpty) ...[
            _MiniatureVideo(publication: publication),
            const SizedBox(height: 10),
          ] else if (publication.imageUrl.isNotEmpty) ...[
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
            const SizedBox(height: 10),
          ],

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

/// ⭐ V2.19.1 — LECTEUR VIDÉO VISIBLE dans la carte (miroir web V4.63) :
/// miniature 16:9 avec commande de lecture et bandeau « Vidéo de cette
/// publication ». La vidéo se voit d'emblée — plus de bouton « Regarder la
/// vidéo ». Un appui ouvre le lecteur adapté à la nature du média
/// (V2.18.10 : lien YouTube → LecteurYoutubeScreen, lien TikTok →
/// LecteurWebScreen, fichier hébergé → LecteurVideoScreen) : la lecture
/// reste dans l'app, connexion requise (exigence du pasteur).
///
/// ⭐ V2.20.0 — VRAIE MINIATURE (retour utilisateur : « on ne voit pas la
/// miniature réelle des vidéos, juste des dégradés violets/noirs »). La
/// première image de la vidéo elle-même est extraite avec video_player
/// (contrôleur initialisé EN PAUSE à 0 — la frame s'affiche) : la miniature
/// est celle de la vidéo, TELLE QUE la vidéo est. L'image de couverture
/// sert de vignette pendant le chargement ; le dégradé du ministère reste
/// le repli si la vidéo est indisponible. (Miroir web : le navigateur rend
/// lui-même la première frame de `<video preload="metadata">`.)
class _MiniatureVideo extends StatefulWidget {
  final AnnonceMinistereModele publication;

  const _MiniatureVideo({required this.publication});

  @override
  State<_MiniatureVideo> createState() => _MiniatureVideoState();
}

class _MiniatureVideoState extends State<_MiniatureVideo> {
  VideoPlayerController? _controleur;
  bool _prete = false;

  /// ⭐ V2.29.16 — vignette RÉELLE des publications à LIEN YouTube : la
  /// 1ʳᵉ image officielle servie par i.ytimg.com (le lecteur natif ne peut
  /// pas extraire une frame d'une page YouTube — avant, ces cartes
  /// n'affichaient qu'un poster/dégradé).
  String? _vignetteYoutube;

  @override
  void initState() {
    super.initState();
    _preparer();
  }

  /// Initialise le contrôleur vidéo EN PAUSE : seule la première frame est
  /// rendue comme miniature (aucun son, aucune lecture).
  Future<void> _preparer() async {
    final url = widget.publication.videoUrl;
    if (url.isEmpty) return;
    // ⭐ V2.29.16 — LIEN de plateforme (YouTube/TikTok) : pas de contrôleur
    // video_player (aucun flux MP4 exploitable) — l'appui routera vers le
    // lecteur dédié via l'analyse PARTAGÉE (lib/core/utils/lien_video.dart,
    // miroir web src/lib/video-embed.ts) : TOUS les formats de partage sont
    // reconnus (watch, youtu.be, shorts, EMBED, live, TikTok courts…).
    final analyse = analyserLienVideo(url);
    if (analyse != null) {
      if (analyse.genre == 'youtube' && analyse.idYoutube.isNotEmpty) {
        if (mounted) {
          setState(() => _vignetteYoutube = miniatureYoutube(analyse.idYoutube));
        }
      }
      return;
    }
    // ⭐ V2.29.16 — tout autre LIEN (ni plateforme, ni fichier média) : le
    // lecteur natif ne peut rien en tirer — l'appui ouvrira le lecteur web.
    if (!estUrlFichierVideo(url)) return;
    final ctl = VideoPlayerController.networkUrl(Uri.parse(url));
    _controleur = ctl;
    try {
      await ctl.initialize();
      // « !identical » = l'écran a été détruit pendant l'attente (dispose()
      // a déjà libéré le contrôleur) → ne pas double-disposer.
      final toujoursMien = identical(_controleur, ctl);
      if (!mounted || !toujoursMien) {
        if (toujoursMien) await ctl.dispose();
        return;
      }
      await ctl.seekTo(Duration.zero);
      await ctl.pause();
      if (mounted) setState(() => _prete = true);
    } catch (_) {
      // Vidéo indisponible (hors-ligne, URL morte…) → repli visuel.
      if (!identical(_controleur, ctl)) return;
      _controleur = null;
      try {
        await ctl.dispose();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _controleur?.dispose();
    _controleur = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aPoster = widget.publication.imageUrl.isNotEmpty;
    // Frame exploitable seulement si la vidéo a des dimensions (une vidéo
    // sans flux vidéo — audio seul — n'en a pas → repli poster/dégradé).
    final taille = _controleur?.value.size ?? Size.zero;
    final frameOk = _prete && _controleur != null && taille.width > 0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: GestureDetector(
        onTap: () {
          // ⭐ V2.29.16 — routage par nature du média via l'analyse PARTAGÉE
          // (lib/core/utils/lien_video.dart) — miroir web V4.65 :
          //   · lien YouTube (watch, youtu.be, shorts, EMBED, live, m./music.)
          //     → LecteurYoutubeScreen (lecteur officiel youtube_player_iframe) ;
          //   · lien TikTok avec ID numérique → LecteurWebScreen (embed officiel v2) ;
          //   · lien TikTok COURT (vm.tiktok.com, t/) / autre lien web
          //     → LecteurWebScreen (lien brut dans la webview) ;
          //   · fichier hébergé → LecteurVideoScreen (MP4/HLS natif).
          // AVANT : les formats non reconnus partaient au lecteur natif qui
          // échouait TOUJOURS — « Cette vidéo n'a pas pu être chargée ».
          final urlMedia = widget.publication.videoUrl;
          final analyse = analyserLienVideo(urlMedia);
          if (analyse != null) {
            if (analyse.genre == 'youtube' && analyse.idYoutube.isNotEmpty) {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LecteurYoutubeScreen(
                    videoId: analyse.idYoutube,
                    titre: widget.publication.titre,
                  ),
                ),
              );
            } else {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LecteurWebScreen(
                    url: analyse.urlEmbedTiktok ?? analyse.urlBrute,
                    titre: widget.publication.titre,
                    // Dernier recours si l'embed est bloqué : la page réelle.
                    lienTiktok: analyse.urlBrute,
                  ),
                ),
              );
            }
            return;
          }
          if (estUrlFichierVideo(urlMedia)) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LecteurVideoScreen(
                  url: urlMedia,
                  titre: widget.publication.titre,
                ),
              ),
            );
          } else {
            // ⭐ V2.29.16 — repli élégant : le lecteur WEB ouvre le lien
            // (au lieu du lecteur natif qui échouait systématiquement sur
            // une page web).
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LecteurWebScreen(
                  url: urlMedia,
                  titre: widget.publication.titre,
                ),
              ),
            );
          }
        },
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // ⭐ V2.20.0 — ① la VRAIE première frame de la vidéo une fois
              // le contrôleur prêt (BoxFit.contain → l'image de la vidéo
              // est montrée entière, exactement « telle que la vidéo est »).
              if (frameOk)
                FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: taille.width,
                    height: taille.height,
                    child: VideoPlayer(_controleur!),
                  ),
                )
              // ⭐ V2.29.16 — ② LIEN YouTube : la VRAIE miniature officielle
              // de la vidéo (i.ytimg.com) — repli sur le poster/dégradé si
              // l'image est indisponible.
              else if (_vignetteYoutube != null)
                Image.network(
                  _vignetteYoutube!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => aPoster
                      ? Image.network(
                          widget.publication.imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const _FondVideo(),
                        )
                      : const _FondVideo(),
                )
              // ③ pendant le chargement ou si la vidéo est indisponible :
              // image de couverture si définie, sinon dégradé du ministère.
              else if (aPoster)
                Image.network(
                  widget.publication.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const _FondVideo(),
                )
              else
                const _FondVideo(),
              // Voile léger pour faire ressortir la commande de lecture.
              ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
              // Commande de lecture centrale.
              const Center(
                child: Icon(
                  Icons.play_circle_fill_rounded,
                  size: 56,
                  color: Colors.white70,
                ),
              ),
              // Bandeau bas : la vidéo est annoncée, lecture à l'appui.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.55),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.videocam_outlined,
                        size: 14,
                        color: AppColors.or,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Vidéo de cette publication — touchez pour lire',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fond de repli du lecteur (aucune couverture ou image indisponible) :
/// dégradé violet du ministère.
class _FondVideo extends StatelessWidget {
  const _FondVideo();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.violetRoyal, Colors.black],
        ),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.videocam_outlined,
        size: 34,
        color: Colors.white24,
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
