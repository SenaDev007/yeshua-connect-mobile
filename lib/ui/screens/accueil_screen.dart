/// ⭐ V2.0 — ÉCRAN D'ACCUEIL DU MINISTÈRE (landing).
///
/// Reproduit la page d'accueil du site public : grande bannière hero
/// pilotée par le back-office (/admin/heroes → « landing »), bandeau
/// DIRECT si un live est en cours, les deux serviteurs côte à côte,
/// grille des sections du ministère, et menu hamburger (tiroir) qui
/// déroule TOUTE la structure du site — Serviteurs / Parole / Média /
/// Communauté — exactement comme la barre du web.
///
/// HORS-LIGNE : l'écran est rendu depuis la base SQLite locale — aucune
/// connexion requise une fois le contenu téléchargé.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/contenu_models.dart';
import '../../state/auth_controller.dart';
import '../../state/contenu_controller.dart';
import '../widgets/avatar_widget.dart';
import '../widgets/contenu_widgets.dart';
import '../widgets/ornements.dart';
import '../widgets/visionneuse_photo.dart';
// ⭐ V2.29.20 — Widget WhatsApp public (bouton flottant coin droit + choix
// du correspondant : Sœur Afrika / Pasteur KONGO → wa.me) — parité web V4.69.
import '../widgets/widget_whatsapp.dart';
import 'menu_tiroir.dart';

class AccueilScreen extends ConsumerWidget {
  const AccueilScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contenu = ref.watch(contenuProvider);
    final auth = ref.watch(authProvider);
    final connecte = auth.status == AuthStatus.authenticated;
    final session = auth.user;
    final hero = contenu.hero('landing');

    return Scaffold(
      backgroundColor: AppColors.fond,
      drawer: const MenuTiroir(),
      // ⭐ V2.29.20 — widget WhatsApp PUBLIC en surimpression (coin droit,
      // parité exacte avec le site web V4.69).
      body: Stack(
        children: [
          CustomScrollView(
        slivers: [
          // ── En-tête : logo + bouton menu ──
          SliverAppBar(
            backgroundColor: AppColors.fond,
            surfaceTintColor: Colors.transparent,
            floating: true,
            leading: Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu, color: AppColors.or),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
            title: const Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                      text: 'Christ ', style: TextStyle(color: AppColors.or)),
                  TextSpan(
                      text: 'Libère', style: TextStyle(color: AppColors.encre)),
                ],
              ),
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            centerTitle: false,
            actions: [
              // ⭐ V2.4 — PHOTO DU COMPTE CONNECTÉ (plus jamais une icône
              // générique) : l'avatar réel de la session, sinon l'icône.
              // ⭐ V2.8 — pendant le PREMIER TÉLÉCHARGEMENT, le bouton de
              // connexion n'apparaît pas non plus : « que le logo et le
              // texte informatif seuls » à l'écran (il revient dès que le
              // contenu est téléchargé).
              if (!(connecte || contenu.jamaisSynchronise))
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: IconButton(
                    tooltip: 'Se connecter',
                    icon: const Icon(
                      Icons.login,
                      color: AppColors.encreSecondaire,
                    ),
                    onPressed: () => context.push('/login'),
                  ),
                )
              else if (connecte)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => context.push('/app/connect/profil'),
                    child: AvatarWidget(
                      photoUrl: session?.image,
                      name: session?.name ?? 'Membre',
                      size: 34,
                    ),
                  ),
                ),
            ],
          ),

          // ── ⭐ V2.4 — Barre dorée « mise à jour en cours » (fine, sous
          // l'en-tête) : la synchronisation ne fige PLUS jamais l'écran. ──
          if (contenu.enCours && !contenu.jamaisSynchronise)
            const SliverToBoxAdapter(
              child: LinearProgressIndicator(
                minHeight: 2.5,
                backgroundColor: Colors.transparent,
                color: AppColors.or,
              ),
            ),

          // ── Hero landing (back-office) ──
          // ⭐ V2.2 — correctif pasteur : les boutons ne chevauchent PLUS
          // le texte (marge réservée sous le bloc texte + dégradé porteur)
          // et le 2ᵉ bouton n'est plus transparent (fond nuit semi-opaque).
          // ⭐ V2.8 — PREMIER TÉLÉCHARGEMENT (demande pasteur) : pendant le
          // téléchargement initial du contenu, AUCUN bouton de choix — le
          // logo et le texte informatif seuls occupent le milieu de l'écran
          // (EtatPremiereSync). Le hero et ses boutons CTA (« Yeshua
          // Connect »…) n'apparaissent qu'une fois le contenu téléchargé.
          if (!contenu.jamaisSynchronise)
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  HeroEnTete(hero: hero, hauteur: 300, margeBas: 108),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _BandeauBoutonsHero(hero: hero),
                  ),
                ],
              ),
            ),

          // ── Bandeau DIRECT (live en cours) ──
          // (⭐ V2.8 — rien avant le premier téléchargement : pas de live
          // connu tant que la première synchronisation n'est pas faite.)
          if (contenu.liveEnCours != null && !contenu.jamaisSynchronise)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: _BandeauLive(live: contenu.liveEnCours!),
              ),
            ),

          // ── ⭐ V2.22 — BANDE DÉFILANTE « LIVE PROGRAMMÉ » (demande du
          // pasteur, parité avec la bande défilante du site) : quand aucun
          // direct n'est en cours mais qu'un live est programmé, une bande
          // dorée fait défiler l'annonce — un appui ouvre la page du live
          // (publique, comme le web). ──
          if (contenu.liveEnCours == null &&
              contenu.livesAVenir.isNotEmpty &&
              !contenu.jamaisSynchronise)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: _BandeauLiveAVenir(live: contenu.livesAVenir.first),
              ),
            ),

          // ── ⭐ V2.18.8 — BANDEAU « ANNONCES & ACTUALITÉS » : les
          // dernières publications du back-office (même source que le
          // site, web V4.53) défilent horizontalement — image de
          // couverture, type (Annonce/Actualité), date. Un appui ouvre
          // la page complète des publications. ──
          if (!contenu.jamaisSynchronise && contenu.annonces.isNotEmpty)
            const SliverToBoxAdapter(child: _BandeauPublications()),

          // ── ⭐ V2.18.9 — CARROUSEL « GALERIE » (web V4.54) : les photos
          // du ministère défilent automatiquement chaque 5 SECONDES avec
          // leur texte accompagnant (légende paramétrée au back-office) —
          // même source que la slide Galerie du site (bundle sync). Un
          // appui ouvre l'écran galerie complet. ──
          if (!contenu.jamaisSynchronise && contenu.galerie.isNotEmpty)
            const SliverToBoxAdapter(child: _CarrouselGalerie()),

          // ── ⭐ V2.19.0 — CARROUSEL « COMMUNAUTÉ » (web V4.55) : les
          // photos de la communauté défilent et BASCULENT automatiquement
          // (toutes les 6 secondes) avec leur LIBELLÉ — paramétrables au
          // back-office /admin/communaute, même source que le site. ──
          if (!contenu.jamaisSynchronise && contenu.communaute.isNotEmpty)
            const SliverToBoxAdapter(child: _CarrouselCommunaute()),

          // ── Contenu principal ──
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            sliver: contenu.jamaisSynchronise
                ? const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EtatPremiereSync(),
                  )
                : SliverList(
                    delegate: SliverChildListDelegate([
                      _SectionServiteurs(serviteurs: contenu.serviteurs),
                      const SizedBox(height: 22),
                      _GrilleSections(videosTotal: contenu.videos.length),
                      const SizedBox(height: 22),
                      _ApercuViesTransformees(vies: contenu.viesTransformees),
                      const SizedBox(height: 14),
                      _ApercuRendezVous(),
                    ]),
                  ),
          ),
          ],
          ),
          // ⭐ V2.29.20 — bouton flottant WhatsApp au-dessus du contenu.
          const WidgetWhatsApp(),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  BOUTONS DU HERO
// ═══════════════════════════════════════════════════════════════════

/// Traduit une route du SITE WEB vers la route équivalente de l'app.
/// Renvoie null si la cible n'existe pas dans l'app (lien externe,
/// page inconnue) — l'appelant fournit alors sa destination par défaut.
String? _routeApp(String? hrefWeb) {
  final h = hrefWeb?.trim() ?? '';
  if (h.isEmpty || h.startsWith('http')) return null;
  final cle = h.split('#').first;
  const correspondances = {
    '/': '/app',
    '/afrika': '/app/serviteur/afrika',
    '/pasteur-kongo': '/app/serviteur/kongo',
    '/temoignages': '/app/temoignages',
    '/enseignements': '/app/enseignements',
    '/bibliotheque': '/app/bibliotheque',
    '/videos': '/app/videos',
    '/adoration': '/app/adoration',
    '/intercession': '/app/intercession',
    '/disperses': '/app/disperses',
    '/contribuer': '/app/contribuer',
    '/rendez-vous': '/app/rendez-vous',
    // ⭐ V4.43 — retraite spirituelle (formulaire natif de l'app).
    '/retraite-spirituelle': '/app/retraite',
    // ⭐ V2.10 — /register a désormais son écran NATIF dans l'app
    // (avant : repli vers /login faute de formulaire d'inscription).
    '/register': '/register',
    '/login': '/login',
  };
  return correspondances[cle] ??
      correspondances[cle.replaceAll(RegExp(r'/+$'), '')];
}

class _BandeauBoutonsHero extends StatelessWidget {
  final HeroConfigModele hero;

  const _BandeauBoutonsHero({required this.hero});

  @override
  Widget build(BuildContext context) {
    final principal =
        hero.ctaLabel.isNotEmpty ? hero.ctaLabel : 'Messagerie';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 26, 14, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.nuit.withValues(alpha: 0.0),
            AppColors.nuit.withValues(alpha: 0.82),
            AppColors.nuit.withValues(alpha: 0.95),
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          // ── Bouton principal — ⭐ V2.17 pilule d'OR ENFLAMMÉ (dégradé
          //    or → flamme + halo braise) : l'action qui brille. ──
          BoutonDore(
            libelle: principal,
            onPressed: () {
              final cible = _routeApp(hero.ctaHref) ?? '/app/connect';
              context.push(cible);
            },
          ),
          // ── Bouton secondaire — ⭐ V2.17 VIOLET ROYAL (dégradé violet
          //    → nuit, liseré or) sur fond nuit semi-opaque. ──
          if (hero.cta2Label.isNotEmpty)
            BoutonPourpre(
              libelle: hero.cta2Label,
              onPressed: () {
                final cible = _routeApp(hero.cta2Href) ?? '/app/rendez-vous';
                context.push(cible);
              },
            ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  TEXTE DÉFILANT (⭐ V2.22 — bande défilante des lives, parité avec la
//  LiveAnnouncementBar du site) : le texte entre par la droite et sort à
//  gauche en boucle continue, sans dépendance externe.
// ═══════════════════════════════════════════════════════════════════

class _TexteDefilant extends StatefulWidget {
  final String texte;
  final TextStyle style;

  const _TexteDefilant({required this.texte, required this.style});

  @override
  State<_TexteDefilant> createState() => _TexteDefilantState();
}

class _TexteDefilantState extends State<_TexteDefilant>
    with SingleTickerProviderStateMixin {
  AnimationController? _controleur;
  double _largeurTexte = 0;

  /* ⭐ V2.29.13 — la mesure a besoin du context (échelle de police
     système) : elle est donc toujours faite DANS le build. Si le texte ou
     le style change, on demande une nouvelle mesure au prochain build au
     lieu de mesurer hors build (l'ancienne didUpdateWidget mesurait sans
     textScaler → largeur fausse sur les téléphones où la police système
     est agrandie → texte coupé). */
  bool _mesureARefaire = false;

  // ⭐ V2.26 — MARQUEE CONTINU, copie du CSS web `liveMarquee` :
  // entrée par la droite, sortie à gauche, boucle linéaire infinie.
  // Le texte ENTRE par la droite (hors écran) et sort à gauche — dès que
  // sa queue quitte l'écran, sa tête ré-entre à droite : AUCUN temps mort.
  // ⭐ V2.29.13 — VITESSE RÉDUITE (~35 px/s, parité web V4.58 — retour
  // utilisateur : « la vitesse est trop élevée, ça joue sur les yeux ») :
  // la durée s'adapte à la LONGUEUR du texte pour rester lisible quel que
  // soit le message — le titre COMPLET défile toujours.
  @override
  void didUpdateWidget(covariant _TexteDefilant ancien) {
    super.didUpdateWidget(ancien);
    // Le texte ou le style a changé (nouveau live / nouvelle date) →
    // mesure refaite au prochain build + redémarrage propre de l'anim.
    if (ancien.texte != widget.texte || ancien.style != widget.style) {
      _mesureARefaire = true;
    }
  }

  @override
  void dispose() {
    _controleur?.dispose();
    super.dispose();
  }

  /// Mesure la largeur INTRINSÈQUE du texte avec l'échelle de police
  /// système (textScaler) — sinon la largeur mesurée diffère de la largeur
  /// rendue sur les appareils où la police est agrandie, et le Text est
  /// coupé à la largeur de la bande (troncature).
  double _mesurer(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: widget.texte, style: widget.style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: double.infinity);
    return painter.width;
  }

  @override
  Widget build(BuildContext context) {
    if (_controleur == null || _mesureARefaire) {
      _largeurTexte = _mesurer(context);
      _mesureARefaire = false;
    }
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, contraintes) {
          final vmax = contraintes.maxWidth;
          // Distance totale : bord droit → bord gauche (style web).
          final piste = vmax + _largeurTexte;
          final duree = Duration(
              milliseconds: (piste / 35 * 1000).round().clamp(12000, 90000));
          // Le contrôleur est créé ici (la durée dépend des contraintes) ;
          // un changement de largeur d'écran met juste à jour la durée.
          if (_controleur == null) {
            _controleur =
                AnimationController(vsync: this, duration: duree)..repeat();
          } else if (_controleur!.duration != duree) {
            _controleur!.duration = duree;
          }
          return AnimatedBuilder(
            animation: _controleur!,
            builder: (context, _) {
              // x : de +vmax (texte entièrement à droite, invisible) à
              // -largeurTexte (queue du texte sortie à gauche) — le texte
              // complet traverse l'écran, sans jamais s'arrêter.
              final x = vmax - _controleur!.value * piste;
              // ⭐ FIX V2.29.13 — TRONCATURE CORRIGÉE : constrainedAxis
              // Axis.VERTICAL (et non horizontal). `constrainedAxis`
              // désigne l'axe qui RESTE contraint : avec Axis.horizontal
              // (V2.27.1) la largeur restait bornée à celle de la bande →
              // tout texte plus long que la bande était COUPÉ (softWrap
              // false, sans ellipsis) — c'était exactement la troncature
              // signalée. Avec Axis.vertical, la largeur est LIBRE
              // (largeur intrinsèque du texte, jamais coupée) et la
              // hauteur reste bornée à celle de la bande (aucun risque
              // d'infini dans un SliverToBoxAdapter — l'erreur V2.27 de
              // l'OverflowBox ne peut pas se reproduire). ClipRect (au-
              // dessus) garde le rôle de masque pendant la translation.
              return UnconstrainedBox(
                constrainedAxis: Axis.vertical,
                alignment: Alignment.centerLeft,
                child: Transform.translate(
                  offset: Offset(x, 0),
                  child: Text(
                    widget.texte,
                    maxLines: 1,
                    softWrap: false,
                    style: widget.style,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  BANDES « LIVE » — ⭐ V2.23 : palette STRICTEMENT celle du héros de la
//  landing web (components/live/upcoming-live-float.tsx), retour pasteur :
//  « respecte rigoureusement la même palette de couleurs et le même
//  style ». Carte sombre #1A0826 à liseré or #C9A227/30, halo pulsant
//  VERT (en cours) ou ROUGE (programmé), badge animé (livePulse /
//  badgeSlide), pastille d'état + pastille d'action (« Rejoindre » vert /
//  compte à rebours or). Les deux états sont désormais aussi distincts
//  que sur le site — fini le doré-sur-crème illisible.
// ═══════════════════════════════════════════════════════════════════

/// Couleurs EXACTES du héros web (équivalents Tailwind : green-600/500/400,
/// red-600/500/400, carte #1A0826, or #C9A227, violet #1E0F2B).
const _kHeroVert = Color(0xFF16A34A); // green-600 — badge & action « Rejoindre »
const _kHeroVertHalo = Color(0xFF22C55E); // green-500 — halo & point pulsant
const _kHeroVertTexte = Color(0xFF4ADE80); // green-400 — texte de pastille
const _kHeroRouge = Color(0xFFDC2626); // red-600 — badge programmé
const _kHeroRougeHalo = Color(0xFFEF4444); // red-500 — liseré de pastille
const _kHeroRougeTexte = Color(0xFFF87171); // red-400 — texte de pastille
const _kHeroCarte = Color(0xFF1A0826); // fond de carte du héros
const _kHeroOr = Color(0xFFC9A227); // action « compte à rebours » + liseré carte
const _kHeroViolet = Color(0xFF1E0F2B); // texte sur l'or

/// Bande « live » commune aux deux états — réplique Flutter de la carte du
/// héros web : halo pulsant `livePulse 2 s` (opacité 0.5→0.9), badge Radio
/// (pulse si en cours, `badgeSlide 3 s` ±6 px si programmé), pastille
/// d'état, titre défilant, pastille d'action. Le clic ouvre la page du
/// live `/app/live/[id]`, exactement comme le `Link → /live/[id]` du web.
class _BandeLiveHero extends StatefulWidget {
  const _BandeLiveHero({
    required this.enCours,
    required this.titreDefilant,
    required this.onOuverture,
    this.programmeLe,
  });

  /// true = « EN COURS » (vert) ; false = « LIVE À VENIR » (rouge).
  final bool enCours;
  final String titreDefilant;
  final VoidCallback onOuverture;
  final DateTime? programmeLe;

  @override
  State<_BandeLiveHero> createState() => _BandeLiveHeroState();
}

class _BandeLiveHeroState extends State<_BandeLiveHero>
    with SingleTickerProviderStateMixin {
  // livePulse (web : 2 s ease-in-out, opacity 0.5→0.9, scale 1→1.06).
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  )..repeat(reverse: true);

  // badgeSlide (web : 3 s — 0 → +6 px → −6 px → 0).
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  )..repeat();

  late final Animation<double> _slideX = TweenSequence<double>([
    TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 6.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25),
    TweenSequenceItem(
        tween: Tween(begin: 6.0, end: -6.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50),
    TweenSequenceItem(
        tween: Tween(begin: -6.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25),
  ]).animate(_slide);

  // Compte à rebours 1 s (état « programmé », comme le héros web).
  Timer? _chrono;
  String _compteARebours = '';

  @override
  void initState() {
    super.initState();
    if (!widget.enCours) {
      _majCompteARebours();
      _chrono = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) _majCompteARebours();
      });
    }
  }

  @override
  void didUpdateWidget(covariant _BandeLiveHero old) {
    super.didUpdateWidget(old);
    if (widget.programmeLe != old.programmeLe) _majCompteARebours();
  }

  @override
  void dispose() {
    _chrono?.cancel();
    _pulse.dispose();
    _slide.dispose();
    super.dispose();
  }

  // Format EXACT du héros web : « 2j 5h » / « 5h 12min » / « 48min » /
  // « À venir » quand la date est dépassée.
  void _majCompteARebours() {
    final cible = widget.programmeLe;
    if (cible == null) {
      _compteARebours = '';
      return;
    }
    final diff = cible.difference(DateTime.now());
    if (diff.isNegative) {
      _compteARebours = 'À venir';
    } else {
      final jours = diff.inDays;
      final heures = diff.inHours % 24;
      final minutes = diff.inMinutes % 60;
      if (jours > 0) {
        _compteARebours = '$jours j $heures h';
      } else if (heures > 0) {
        _compteARebours = '$heures h $minutes min';
      } else {
        _compteARebours = '$minutes min';
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final halo = widget.enCours ? _kHeroVertHalo : _kHeroRougeHalo;
    final badge = widget.enCours ? _kHeroVert : _kHeroRouge;
    final texteEtat =
        widget.enCours ? _kHeroVertTexte : _kHeroRougeTexte;

    return GestureDetector(
      onTap: widget.onOuverture,
      child: AnimatedBuilder(
        animation: Listenable.merge([_pulse, _slide]),
        builder: (context, _) {
          final t = _pulse.value; // 0→1 (reverse) — courbe livePulse
          final opaciteHalo =
              (widget.enCours ? 0.40 : 0.30) * (0.5 + 0.5 * t) / 0.9;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              // bg-[#1A0826]/80 — carte sombre du héros (jamais crème).
              color: _kHeroCarte.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: _kHeroOr.withValues(alpha: 0.30)), // border-[#C9A227]/30
              // Halo pulsatile (livePulse) : vert si en cours, rouge sinon.
              boxShadow: [
                BoxShadow(
                  color: halo.withValues(alpha: opaciteHalo.clamp(0.0, 1.0)),
                  blurRadius: 16,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                // Badge 30 px animé : pulse (en cours) / slide (programmé).
                Transform.translate(
                  offset: Offset(widget.enCours ? 0 : _slideX.value, 0),
                  child: Opacity(
                    opacity: widget.enCours ? 0.5 + 0.5 * t : 1,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: badge,
                        boxShadow: widget.enCours
                            ? [
                                BoxShadow(
                                  color: halo
                                      .withValues(alpha: 0.6 * (0.5 + 0.5 * t)),
                                  blurRadius: 10,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: const Icon(Icons.wifi_tethering,
                          size: 17, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                // Pastille d'état (pill) — mêmes couleurs que le web.
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badge.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: halo.withValues(alpha: 0.30)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.enCours)
                        // Point vert pulsant (animate-pulse du web).
                        Opacity(
                          opacity: 0.5 + 0.5 * t,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _kHeroVertHalo,
                            ),
                          ),
                        )
                      else
                        Icon(Icons.wifi_tethering,
                            size: 10, color: texteEtat),
                      const SizedBox(width: 4),
                      Text(
                        widget.enCours ? 'EN COURS' : 'LIVE À VENIR',
                        style: TextStyle(
                          color: texteEtat,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _TexteDefilant(
                    texte: widget.titreDefilant,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                // Pastille d'action : « Rejoindre » (vert) / compte à
                // rebours (or) — exactement le pied de la carte web.
                if (widget.enCours)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _kHeroVert,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow, size: 13, color: Colors.white),
                        SizedBox(width: 4),
                        Text('Rejoindre',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _kHeroOr,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.schedule,
                            size: 13, color: _kHeroViolet),
                        const SizedBox(width: 4),
                        Text(
                          _compteARebours.isEmpty
                              ? 'À venir'
                              : _compteARebours,
                          style: const TextStyle(
                              color: _kHeroViolet,
                              fontSize: 10,
                              fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ); // ⚠️ fix V2.25 : « ; » et non « , » — return Container(...) est une
             // instruction return dans le builder, pas un élément de liste
        },
      ),
    );
  }
}

class _BandeauLiveAVenir extends StatelessWidget {
  final LiveAVenirModele live;

  const _BandeauLiveAVenir({required this.live});

  @override
  Widget build(BuildContext context) {
    // ⭐ V2.26 — format EXACT de la LiveAnnouncementBar web :
    // « {titre} — {serviteur} • {jour} à {heure} » + « (aujourd'hui) ».
    final date = live.programmeLe;
    final qui = live.nomServiteur.isNotEmpty ? ' — ${live.nomServiteur}' : '';
    String quand = '';
    if (date != null) {
      final aujourdhui = date.year == DateTime.now().year &&
          date.month == DateTime.now().month &&
          date.day == DateTime.now().day;
      quand =
          ' • ${Formatters.jour(date)} à ${Formatters.heure(date)}${aujourdhui ? " (aujourd'hui)" : ""}';
    }
    final texte = '${live.titre}$qui$quand';
    return _BandeLiveHero(
      enCours: false,
      programmeLe: date,
      titreDefilant: texte,
      onOuverture: () => context.push('/app/live/${live.id}'),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  BANDEAU LIVE EN COURS — variante VERTE du héros web (badge green-600
//  pulsant, pastille « EN COURS », action « Rejoindre ») ; le clic ouvre
//  la page DU live (/app/live/[id]), comme le Link web vers /live/[id].
// ═══════════════════════════════════════════════════════════════════

class _BandeauLive extends StatelessWidget {
  final LiveEnCoursModele live;

  const _BandeauLive({required this.live});

  @override
  Widget build(BuildContext context) {
    // ⭐ V2.26 — format EXACT de la LiveAnnouncementBar web :
    // « {titre} — {serviteur} est en direct maintenant ! »
    final qui = live.nomServiteur.isNotEmpty ? live.nomServiteur : 'Le serviteur';
    return _BandeLiveHero(
      enCours: true,
      titreDefilant: '${live.titre} — $qui est en direct maintenant !',
      onOuverture: () => context.push('/app/live/${live.id}'),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  SECTION SERVITEURS (« Un même appel, deux serviteurs »)
// ═══════════════════════════════════════════════════════════════════

class _SectionServiteurs extends StatelessWidget {
  final List<ServiteurModele> serviteurs;

  const _SectionServiteurs({required this.serviteurs});

  @override
  Widget build(BuildContext context) {
    if (serviteurs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'UN MÊME APPEL, DEUX SERVITEURS',
          style: TextStyle(
            color: AppColors.or,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
        // ⭐ V2.17 — trait lumineux or → flamme → violet sous le titre.
        const TraitLumineux(largeur: 130, epaisseur: 2),
        const SizedBox(height: 12),
        Row(
          children: serviteurs
              .map((s) => Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: s == serviteurs.last ? 0 : 10,
                      ),
                      child: CarteContenu(
                        onTap: () => context.push('/app/serviteur/${s.code}'),
                        child: Column(
                          children: [
                            // ⭐ V2.17 — ANNEAU LUMINEUX (or → flamme →
                            //    violet) : le visage du serviteur porte
                            //    le sceau du ministère.
                            Center(
                              child: AnneauLumineux(
                                taille: 84,
                                epaisseur: 2.6,
                                child: ImageUniverselle(
                                  url: resoudreUrl(s.photoEffective),
                                  fit: BoxFit.cover,
                                  width: 84,
                                  height: 84,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              s.nomCourt,
                              style: const TextStyle(
                                color: AppColors.encre,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              s.role,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.orPastel,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ))
              .toList(),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  GRILLE DES SECTIONS DU MINISTÈRE
// ═══════════════════════════════════════════════════════════════════

class _GrilleSections extends StatelessWidget {
  final int videosTotal;

  const _GrilleSections({required this.videosTotal});

  @override
  Widget build(BuildContext context) {
    final sections = <_TuileSection>[
      const _TuileSection(
        titre: 'Témoignages',
        sousTitre: 'Visites du ciel, chofar, délivrances',
        icone: Icons.auto_awesome,
        route: '/app/temoignages',
      ),
      const _TuileSection(
        titre: 'Enseignements',
        sousTitre: 'Doctrine, fêtes, marche chrétienne',
        icone: Icons.school_outlined,
        route: '/app/enseignements',
      ),
      const _TuileSection(
        titre: 'Vidéos & Lives',
        sousTitre: 'Médiathèque complète',
        icone: Icons.play_circle_outline,
        route: '/app/videos',
      ),
      const _TuileSection(
        titre: 'Adoration & Louanges',
        sousTitre: 'Chants d\'Afrika, chantre de l\'Éternel',
        icone: Icons.music_note_outlined,
        route: '/app/adoration',
      ),
      const _TuileSection(
        titre: 'Bible',
        sousTitre: '6 versions, Strong, hébreu',
        icone: Icons.menu_book_outlined,
        route: '/app/bible',
      ),
      const _TuileSection(
        titre: 'Calendrier 364',
        sousTitre: 'Fêtes de l\'Éternel, shofar',
        icone: Icons.calendar_month_outlined,
        route: '/app/calendrier',
      ),
      const _TuileSection(
        titre: 'Intercession',
        sousTitre: 'Déposer une demande de prière',
        icone: Icons.volunteer_activism,
        route: '/app/intercession',
      ),
      const _TuileSection(
        titre: 'Dispersés d\'Isolélé',
        sousTitre: 'La carte mondiale des dispersés',
        icone: Icons.public,
        route: '/app/disperses',
      ),
      // ⭐ V2.18.8 — retitré (web V4.53) : le back-office publie des
      // annonces ET des actualités, même page, mêmes médias (image, vidéo).
      const _TuileSection(
        titre: 'Annonces & Actualités',
        sousTitre: 'La voix officielle du ministère',
        icone: Icons.campaign_outlined,
        route: '/app/annonces',
      ),
      const _TuileSection(
        titre: 'Contribuer',
        sousTitre: 'Soutenir la mission',
        icone: Icons.favorite_outline,
        route: '/app/contribuer',
      ),
      const _TuileSection(
        titre: 'Messagerie',
        sousTitre: 'La communauté, les canaux, les appels',
        icone: Icons.forum_outlined,
        route: '/app/connect',
      ),
      const _TuileSection(
        titre: 'Rendez-vous',
        sousTitre: 'Demander à rencontrer un serviteur',
        icone: Icons.event_available_outlined,
        route: '/app/rendez-vous',
      ),
      // ⭐ V4.43 — retraite spirituelle : lieu aménagé en Côte d'Ivoire.
      const _TuileSection(
        titre: 'Retraite spirituelle',
        sousTitre: 'Demander un séjour au lieu de retraite',
        icone: Icons.self_improvement_outlined,
        route: '/app/retraite',
      ),
    ];

    // ⭐ V2.17 — GRILLE EN LUMIÈRE : chaque tuile porte SA couleur du
    // sceau (or → flamme → violet, en rotation) — médaillon dégradé +
    // halo, liseré lumineux assorti, chevron doré. Le fond blanc/crème
    // du site reste intact : la lumière vient des filets et médaillons.
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.52,
      children: sections
          .asMap()
          .entries
          .map((entree) => _TuileLumineuse(
                section: entree.value,
                theme: _themesTuile[entree.key % _themesTuile.length],
              ))
          .toList(),
    );
  }
}

/// ⭐ V2.17 — les trois lumières du sceau, en rotation sur la grille :
/// or (médaillon d'or), flamme (médaillon braise), violet (médaillon
/// royal). Liseré et halo suivent la couleur de la tuile.
class _ThemeTuile {
  final List<Color> liseres;
  final List<Color> medaillon;

  const _ThemeTuile(this.liseres, this.medaillon);
}

const List<_ThemeTuile> _themesTuile = [
  _ThemeTuile(
    [Color(0xD9C9A227), Color(0xB39A7A1E)], // or
    [AppColors.orPastel, AppColors.or],
  ),
  _ThemeTuile(
    [Color(0xD9C2410C), Color(0xB39A2E0C)], // flamme
    [AppColors.flammeVive, AppColors.flamme],
  ),
  _ThemeTuile(
    [Color(0xD94C1D95), Color(0xB32A0E3D)], // violet
    [AppColors.violetHalo, AppColors.violetRoyal],
  ),
];

/// Tuile de section « en lumière » — carte blanche, liseré dégradé de SA
/// couleur, médaillon dégradé + halo, chevron doré en coin.
class _TuileLumineuse extends StatelessWidget {
  final _TuileSection section;
  final _ThemeTuile theme;

  const _TuileLumineuse({required this.section, required this.theme});

  @override
  Widget build(BuildContext context) {
    return CarteLumineuse(
      onTap: () => context.push(section.route),
      liseres: theme.liseres,
      epaisseurLiseret: 1.3,
      rayon: 16,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MedaillonLumineux(
                icone: section.icone,
                taille: 34,
                rayon: 11,
                gradient: theme.medaillon,
              ),
              const Spacer(),
              Icon(
                Icons.arrow_forward_ios,
                size: 11,
                color: AppColors.or.withValues(alpha: 0.75),
              ),
            ],
          ),
          const Spacer(),
          Text(
            section.titre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.encre,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            section.sousTitre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.encreSecondaire,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _TuileSection {
  final String titre;
  final String sousTitre;
  final IconData icone;
  final String route;

  const _TuileSection({
    required this.titre,
    required this.sousTitre,
    required this.icone,
    required this.route,
  });
}

// ═══════════════════════════════════════════════════════════════════
//  APERÇUS BAS DE PAGE
// ═══════════════════════════════════════════════════════════════════

class _ApercuViesTransformees extends StatelessWidget {
  final List<VieTransformeeModele> vies;

  const _ApercuViesTransformees({required this.vies});

  @override
  Widget build(BuildContext context) {
    if (vies.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'VIES TRANSFORMÉES',
                style: TextStyle(
                  color: AppColors.or,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.push('/app/temoignages?onglet=vie'),
              child: const Text('Tout voir',
                  style: TextStyle(color: AppColors.or, fontSize: 12)),
            ),
          ],
        ),
        // ⭐ V2.17 — trait lumineux or → flamme → violet sous le titre.
        const Align(
          alignment: Alignment.centerLeft,
          child: TraitLumineux(largeur: 130, epaisseur: 2),
        ),
        const SizedBox(height: 8),
        ...vies.take(2).map(
              (v) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CarteContenu(
                  onTap: () => context.push('/app/temoignages?onglet=vie'),
                  child: Row(
                    children: [
                      const Icon(Icons.format_quote,
                          color: AppColors.or, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.titre,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.encre,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${v.nom}${v.ville.isNotEmpty ? ' · ${v.ville}' : ''}',
                              style: const TextStyle(
                                color: AppColors.encreSecondaire,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _ApercuRendezVous extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.or.withValues(alpha: 0.55)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.pourpre, AppColors.nuit],
        ),
        // ⭐ V2.17 — halo violet royal : la carte-sceau de l'accueil.
        boxShadow: [
          BoxShadow(
            color: AppColors.violetRoyal.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          // ⭐ V2.17 — médaillon d'or enflammé à la place de l'icône plate.
          const MedaillonLumineux(
            icone: Icons.event_available_outlined,
            taille: 40,
            gradient: AppColors.feuOr,
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'Rencontrer Afrika ou le Pasteur Kongo ?'
              '\nPassez par le secrétariat.',
              style: TextStyle(
                color: AppColors.carte,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 10),
          // ⭐ V2.17 — pilule d'or enflammé (dégradé or → flamme + halo).
          BoutonDore(
            libelle: 'Demander',
            onPressed: () => context.push('/app/rendez-vous'),
          ),
        ],
      ),
    );
  }
}

/// ⭐ V2.18.8 — BANDEAU « ANNONCES & ACTUALITÉS » (web V4.53) : les
/// dernières publications du back-office défilent horizontalement sur
/// l'accueil — image de couverture (ou médaillon du type), badge
/// Annonce/Actualité, date. La source est UNIQUE : /api/app/sync (miroir
/// SQLite), donc le contenu affiché est le même que sur le site web.
class _BandeauPublications extends ConsumerWidget {
  const _BandeauPublications();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contenu = ref.watch(contenuProvider);

    // ⭐ V2.29.13 — TRI PROFESSIONNEL (parité web V4.58) : urgences < 48 h
    // en tête, puis « à la une » < 48 h, puis TOUT par date décroissante —
    // la dernière publication est toujours la première vue du bandeau.
    final publications = [...contenu.annonces]
      ..sort(trierPublicationsMinistere);
    final huit = publications.take(8).toList();
    if (huit.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 2),
          child: Row(
            children: [
              const Icon(Icons.campaign_outlined, size: 18, color: AppColors.or),
              const SizedBox(width: 8),
              const Text(
                'Annonces & Actualités',
                style: TextStyle(
                  color: AppColors.encre,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => context.push('/app/annonces'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 32),
                ),
                child: const Text(
                  'Tout voir',
                  style: TextStyle(
                    color: AppColors.or,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 186,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: huit.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final p = huit[i];
              final date = DateTime.tryParse(p.publieLe);
              final estActualite = p.estActualite;
              // ⭐ V2.29.13 — URGENT / À LA UNE jouent leur rôle : liseré
              // coloré (rouge pour une urgence, or pour une mise en avant)
              // + pastille posée sur l'image de couverture.
              final couleurLiseret = p.estUrgente
                  ? AppColors.danger
                  : p.aLaUne
                      ? AppColors.or
                      : (estActualite ? AppColors.violetHalo : AppColors.or);
              return GestureDetector(
                onTap: () => context.push('/app/annonces'),
                child: Container(
                  width: 240,
                  decoration: BoxDecoration(
                    color: AppColors.carte,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: couleurLiseret.withValues(
                        alpha: (p.estUrgente || p.aLaUne) ? 0.85 : 0.4,
                      ),
                      width: (p.estUrgente || p.aLaUne) ? 1.6 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.or.withValues(alpha: 0.12),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Couverture ou médaillon du type (annonce = or,
                        // actualité = violet) — jamais de zone vide.
                        // ⭐ V2.29.13 — pastille URGENT / À LA UNE posée sur
                        // l'image (coin haut-gauche) : le rôle de la mise
                        // en avant se voit d'un coup d'œil, même en balayage.
                        SizedBox(
                          height: 92,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              p.imageUrl.isNotEmpty
                                  ? Image.network(
                                      p.imageUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _FondTypePublication(
                                              estActualite: estActualite),
                                    )
                                  : _FondTypePublication(
                                      estActualite: estActualite),
                              if (p.estUrgente || p.aLaUne)
                                Positioned(
                                  left: 8,
                                  top: 8,
                                  child: _PastilleMiseAvant(
                                    libelle: p.estUrgente
                                        ? 'URGENT'
                                        : 'À LA UNE',
                                    couleur: p.estUrgente
                                        ? AppColors.danger
                                        : AppColors.or,
                                    icone: p.estUrgente
                                        ? Icons.warning_amber_rounded
                                        : Icons.star_rounded,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    estActualite
                                        ? Icons.newspaper_outlined
                                        : Icons.campaign_outlined,
                                    size: 12,
                                    color: estActualite
                                        ? AppColors.violetHalo
                                        : AppColors.or,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    estActualite ? 'ACTUALITÉ' : 'ANNONCE',
                                    style: TextStyle(
                                      color: estActualite
                                          ? AppColors.violetHalo
                                          : AppColors.orFonce,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (date != null)
                                    Text(
                                      Formatters.jour(date),
                                      style: const TextStyle(
                                        color: AppColors.encreEteinte,
                                        fontSize: 10,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Expanded(
                                child: Text(
                                  p.titre,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.encre,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              if (p.videoUrl.isNotEmpty)
                                const Row(
                                  children: [
                                    Icon(Icons.play_circle_fill_rounded,
                                        size: 13, color: AppColors.violetRoyal),
                                    SizedBox(width: 3),
                                    Text(
                                      'Vidéo disponible',
                                      style: TextStyle(
                                        color: AppColors.violetRoyal,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Fond décoratif d'une publication SANS image de couverture : dégradé
/// du type (annonce = or enflammé, actualité = violet royal) + icône.
class _FondTypePublication extends StatelessWidget {
  final bool estActualite;

  const _FondTypePublication({required this.estActualite});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        // feuOr / nuitRoyale sont des List<Color> du thème (V2.17).
        gradient: LinearGradient(
          colors: estActualite ? AppColors.nuitRoyale : AppColors.feuOr,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          estActualite ? Icons.newspaper_outlined : Icons.campaign_outlined,
          size: 36,
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

/// ⭐ V2.29.13 — pastille « URGENT » / « À LA UNE » posée sur l'image de
/// couverture des cartes compactes du bandeau d'accueil : pilule opaque
/// lisible sur n'importe quelle photo (fond blanc 92 %, icône + libellé
/// dans la couleur de la mise en avant). C'est ce qui rend le rôle de la
/// mise en avant VISIBLE d'un coup d'œil, au lieu d'un drapeau muet.
class _PastilleMiseAvant extends StatelessWidget {
  final String libelle;
  final Color couleur;
  final IconData icone;

  const _PastilleMiseAvant({
    required this.libelle,
    required this.couleur,
    required this.icone,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: couleur.withValues(alpha: 0.8), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 11, color: couleur),
          const SizedBox(width: 3),
          Text(
            libelle,
            style: TextStyle(
              color: couleur == AppColors.or ? AppColors.orFonce : couleur,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

/// ⭐ V2.18.9 — CARROUSEL « GALERIE » de l'accueil (web V4.54) : les
/// photos du ministère défilent automatiquement chaque 5 SECONDES avec
/// leur TEXTE ACCOMPAGNANT (légende paramétrée au back-office
/// /admin/galerie) — la même expérience que la slide Galerie du Hero du
/// site. Source unique : bundle /api/app/sync (miroir SQLite).
class _CarrouselGalerie extends ConsumerStatefulWidget {
  const _CarrouselGalerie();

  @override
  ConsumerState<_CarrouselGalerie> createState() => _CarrouselGalerieState();
}

class _CarrouselGalerieState extends ConsumerState<_CarrouselGalerie> {
  final PageController _controleur = PageController();
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    // Défilement automatique : UNE PHOTO toutes les 5 SECONDES
    // (directive du pasteur) — boucle infinie, plus de pause possible
    // en balayant (le Timer reprend à la page courante).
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
    if (photos.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // En-tête « Galerie » + bouton « Tout voir » (même style que le
        // bandeau des publications).
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 2),
          child: Row(
            children: [
              const Icon(Icons.photo_library_outlined,
                  size: 18, color: AppColors.or),
              const SizedBox(width: 8),
              const Text(
                'Galerie',
                style: TextStyle(
                  color: AppColors.encre,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => context.push('/app/galerie'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 32),
                ),
                child: const Text(
                  'Tout voir',
                  style: TextStyle(
                    color: AppColors.or,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 252,
          child: PageView.builder(
            controller: _controleur,
            itemCount: photos.length,
            itemBuilder: (context, i) {
              final photo = photos[i];
              return GestureDetector(
                // ⭐ V2.20.0 — appui sur la photo → VISIONNEUSE plein écran
                // (image entière, orientation d'origine, zoom pincement).
                onTap: () => ouvrirVisionneusePhoto(
                  context,
                  url: resoudreUrl(photo.imageUrl),
                  titre: photo.titre,
                  legende: photo.legende,
                ),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.or.withValues(alpha: 0.45),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.or.withValues(alpha: 0.14),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // ── ⭐ V2.20.0 — La photo ENTIÈRE dans SON
                        //    orientation d'origine (BoxFit.contain — fini
                        //    le recadrage des images paysage) + zoomable
                        //    par pincement directement dans la slide. ──
                        Container(
                          color: AppColors.nuit,
                          alignment: Alignment.center,
                          child: photo.imageUrl.isNotEmpty
                              ? InteractiveViewer(
                                  panEnabled: true,
                                  scaleEnabled: true,
                                  minScale: 1.0,
                                  maxScale: 5.0,
                                  boundaryMargin: const EdgeInsets.all(24),
                                  child: Image.network(
                                    resoudreUrl(photo.imageUrl),
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) =>
                                        _FondGalerieVide(),
                                  ),
                                )
                              : _FondGalerieVide(),
                        ),

                        // ── Dégradé de lecture + TEXTES accompagnant ──
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 34, 14, 12),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Color(0xB31E0F2B),
                                  Color(0xE61E0F2B),
                                ],
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.photo_library_outlined,
                                      size: 13,
                                      color: AppColors.or,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'GALERIE  ·  ${i + 1} / ${photos.length}',
                                      style: const TextStyle(
                                        color: AppColors.orPastel,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ],
                                ),
                                if (photo.titre.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Text(
                                    photo.titre,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                                if (photo.legende.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    photo.legende,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Fond décoratif d'une photo de galerie indisponible (hors-ligne).
class _FondGalerieVide extends StatelessWidget {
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
          size: 40,
          color: Color(0x85FFFFFF),
        ),
      ),
    );
  }
}

/// ⭐ V2.19.0 — CARROUSEL « COMMUNAUTÉ » de l'accueil (web V4.55) : les
/// photos de la communauté défilent et BASCULENT automatiquement (une
/// photo toutes les 6 secondes) avec leur LIBELLÉ — paramétrées au
/// back-office /admin/communaute, même source que le site (bundle
/// /api/app/sync → miroir SQLite).
class _CarrouselCommunaute extends ConsumerStatefulWidget {
  const _CarrouselCommunaute();

  @override
  ConsumerState<_CarrouselCommunaute> createState() =>
      _CarrouselCommunauteState();
}

class _CarrouselCommunauteState extends ConsumerState<_CarrouselCommunaute> {
  final PageController _controleur = PageController();
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    // Défilement automatique : UNE PHOTO toutes les 6 SECONDES — les
    // photos basculent, avec leur libellé (directive du pasteur).
    _minuteur = Timer.periodic(const Duration(seconds: 6), (_) {
      final photos = ref.read(contenuProvider).communaute;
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
    final photos = ref.watch(contenuProvider).communaute;
    if (photos.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // En-tête « Communauté » (même style que la galerie).
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 2),
          child: Row(
            children: [
              const Icon(Icons.diversity_3_outlined,
                  size: 18, color: AppColors.or),
              const SizedBox(width: 8),
              const Text(
                'Communauté',
                style: TextStyle(
                  color: AppColors.encre,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                '${photos.length} photo${photos.length > 1 ? 's' : ''}',
                style: const TextStyle(
                  color: AppColors.encreEteinte,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 252,
          child: PageView.builder(
            controller: _controleur,
            itemCount: photos.length,
            itemBuilder: (context, i) {
              final photo = photos[i];
              return GestureDetector(
                // ⭐ V2.20.0 — appui sur la photo → VISIONNEUSE plein écran
                // (image entière, orientation d'origine, zoom pincement).
                onTap: () => ouvrirVisionneusePhoto(
                  context,
                  url: resoudreUrl(photo.imageUrl),
                  titre: photo.libelle,
                ),
                child: Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.or.withValues(alpha: 0.45),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.or.withValues(alpha: 0.14),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // ── ⭐ V2.20.0 — La photo ENTIÈRE dans SON orientation
                      //    d'origine (BoxFit.contain) + zoomable par
                      //    pincement directement dans la slide. ──
                      Container(
                        color: AppColors.nuit,
                        alignment: Alignment.center,
                        child: photo.imageUrl.isNotEmpty
                            ? InteractiveViewer(
                                panEnabled: true,
                                scaleEnabled: true,
                                minScale: 1.0,
                                maxScale: 5.0,
                                boundaryMargin: const EdgeInsets.all(24),
                                child: Image.network(
                                  resoudreUrl(photo.imageUrl),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) =>
                                      _FondGalerieVide(),
                                ),
                              )
                            : _FondGalerieVide(),
                      ),

                      // ── Dégradé + LIBELLÉ (titre de la photo) ──
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(14, 34, 14, 12),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Color(0xB31E0F2B),
                                Color(0xE61E0F2B),
                              ],
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.diversity_3_outlined,
                                    size: 13,
                                    color: AppColors.or,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'COMMUNAUTÉ  ·  ${i + 1} / ${photos.length}',
                                    style: const TextStyle(
                                      color: AppColors.orPastel,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                              if (photo.libelle.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  photo.libelle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontStyle: FontStyle.italic,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
