/// ⭐ V2.0 — WIDGETS COMMUNS DES PAGES DE CONTENU DU MINISTÈRE.
///
/// Toutes les pages publiques (Serviteurs, Témoignages, Enseignements,
/// Vidéos, Adoration, Intercession, Dispersés, Contribuer, Annonces,
/// Rendez-vous) partagent la même charte : fond nuit, AppBar dorée,
/// hero paramétrable depuis le back-office, et l'EXIGENCE hors-ligne —
/// le contenu vient de la base SQLite locale (aucun réseau requis), le
/// premier lancement invite simplement à se connecter une fois.
library;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/contenu_models.dart';
import '../../state/contenu_controller.dart';
import 'avatar_widget.dart';
import 'ornements.dart';

/// Résout une URL du backend : relative (`/rendered-videos/x.mp4`,
/// `/uploads/y.jpg`) → absolue sur l'API ; data-URL → inchangée.
String resoudreUrl(String? url) {
  final u = url?.trim() ?? '';
  if (u.isEmpty) return '';
  if (u.startsWith('http://') ||
      u.startsWith('https://') ||
      u.startsWith('data:')) {
    return u;
  }
  if (u.startsWith('/')) return '${AppConfig.apiBaseUrl}$u';
  return u;
}

/// État « premier lancement sans réseau » : le contenu public n'a jamais
/// pu être téléchargé.
/// ⭐ V2.4 — PENDANT le téléchargement (contenu.enCours) : indicateur de
/// chargement animé (logo pulsant + barre dorée) — plus JAMAIS d'écran
/// statique sans explication ; bouton Réessayer uniquement hors sync.
class EtatPremiereSync extends ConsumerWidget {
  final String message;

  const EtatPremiereSync(
      {super.key, this.message = 'Contenu pas encore téléchargé'});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enCours = ref.watch(contenuProvider).enCours;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Logo pulsant pendant le téléchargement ──
            if (enCours) ...[
              const _LogoPulsant(),
              const SizedBox(height: 18),
              const Text(
                'Téléchargement du contenu…',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.encre,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Témoignages, enseignements, vidéos et annonces du ministère '
                'arrivent — restez sur cet écran un instant.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.encreSecondaire,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 210,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: const LinearProgressIndicator(
                    minHeight: 4,
                    backgroundColor: AppColors.pourpreClair,
                    color: AppColors.or,
                  ),
                ),
              ),
            ] else ...[
              const Icon(Icons.cloud_off, size: 54, color: AppColors.orPastel),
              const SizedBox(height: 16),
              const Text(
                'Premier lancement',
                style: TextStyle(
                  color: AppColors.encre,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$message. Connectez-vous à Internet une première fois : '
                'tout le ministère (témoignages, enseignements, vidéos, '
                'annonces…) sera ensuite disponible hors ligne.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.encreSecondaire,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.or,
                  foregroundColor: AppColors.nuit,
                ),
                onPressed: () =>
                    ref.read(contenuProvider.notifier).synchroniser(),
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Logo officiel pulsant (même respiration que le splash).
class _LogoPulsant extends StatefulWidget {
  const _LogoPulsant();

  @override
  State<_LogoPulsant> createState() => _LogoPulsantState();
}

class _LogoPulsantState extends State<_LogoPulsant>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween<double>(begin: 0.96, end: 1.05)
          .animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
      child: Image.asset(
        'assets/images/logo-christ-libere.png',
        width: 84,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// État « section vide » (contenu synchronisé mais rien dans la section).
class EtatSectionVide extends StatelessWidget {
  final String message;

  const EtatSectionVide({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined,
                size: 44, color: AppColors.encreEteinte),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.encreSecondaire, fontSize: 13.5),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  ISOLÉLÉ (ISRAËL) — directive pastorale V3.45
// ═══════════════════════════════════════════════════════════

/// Le mot isolé « Israël » (et « Israel » sans diacritiques) — PAS les
/// mots dérivés (« Israélite », « Israélien »…), exactement comme le
/// composant web <IsololeText>.
final RegExp _motIsrael = RegExp(r'\bIsra[ëe]l\b');

/// Découpe un texte : « Israël » s'affiche « Isolélé (Israël) » avec
/// « Isolélé » en gras — directive du pasteur, identique au site web.
List<InlineSpan> spansIsolole(
  String texte, {
  TextStyle? style,
  TextStyle? styleGras,
}) {
  final correspondances = _motIsrael.allMatches(texte).toList();
  if (correspondances.isEmpty) {
    return [TextSpan(text: texte, style: style)];
  }
  final gras = (styleGras ?? style)?.copyWith(fontWeight: FontWeight.w800);
  final note = style; // « (Israël) » garde le style courant
  final spans = <InlineSpan>[];
  var curseur = 0;
  for (final m in correspondances) {
    if (m.start > curseur) {
      spans
          .add(TextSpan(text: texte.substring(curseur, m.start), style: style));
    }
    spans.add(TextSpan(text: 'Isolélé', style: gras));
    spans.add(TextSpan(text: ' (${m.group(0)})', style: note));
    curseur = m.end;
  }
  if (curseur < texte.length) {
    spans.add(TextSpan(text: texte.substring(curseur), style: style));
  }
  return spans;
}

/// Hero de page : bannière paramétrée depuis le back-office (/admin/heroes)
/// — kicker doré, titre (accent en or), sous-titre, image de fond voilée.
///
/// [margeBas] ajoute de l'espace SOUS le texte (utile quand des boutons
/// sont superposés en bas de la bannière — cf. accueil V2.2 : plus aucun
/// chevauchement texte/boutons).
///
/// ⭐ V2.4 — ANTI-DÉBORDEMENT (« bottom overflowed by N pixels »).
/// ⭐ V2.5 — PLUS JAMAIS DE TEXTE COUPÉ EN HAUT (retour pasteur : « Un
/// même appel, deux serviteurs » invisible). La hauteur [hauteur] devient
/// un MINIMUM : le bloc texte est ancré en BAS de la bannière (juste
/// au-dessus de la marge réservée aux boutons) et la bannière GRANDIT si
/// le texte est plus haut que l'espace disponible (grandes polices
/// système, accents d'accessibilité, écrans courts). L'ancienne version
/// (vue défilante inversée) masquait le HAUT du texte sans aucune
/// possibilité de le faire défiler — le kicker « UN MÊME APPEL, DEUX
/// SERVITEURS » disparaissait entièrement.
class HeroEnTete extends StatelessWidget {
  final HeroConfigModele hero;
  final double hauteur;
  final double margeBas;

  const HeroEnTete(
      {super.key, required this.hero, this.hauteur = 190, this.margeBas = 0});

  @override
  Widget build(BuildContext context) {
    final fond = resoudreUrl(hero.imageDeFond);
    return Container(
      // ⭐ V2.5 — hauteur MINIMALE : la bannière s'agrandit pour TOUJOURS
      // contenir son texte (plus de coupure haute), les boutons superposés
      // de l'accueil restent collés en bas du Stack.
      constraints: BoxConstraints(minHeight: hauteur),
      width: double.infinity,
      decoration: const BoxDecoration(color: AppColors.pourpre),
      child: Stack(
        // ⭐ FIX V2.26.1 — fit PAR DÉFAUT (loose) : le Stack se dimensionne
        // sur son contenu (SafeArea/texte, ≥ minHeight) comme l'ancien
        // Container→SafeArea. `StackFit.expand` FORÇAIT des contraintes
        // TIGHTES sur les enfants ; dans un ListView/ScrollView (hauteur non
        // bornée) ça produisait « BoxConstraints forces an infinite height »
        // → crash de layout → TOUTES les pages de contenu grises/blanches
        // (accueil, Afrika, Kongo, enseignements, témoignages, vidéos,
        // louange, intercession, dispersés, annonces, rendez-vous…).
        // Positioned.fill couvre la taille FINALE du Stack — l'image de fond
        // remplit la bannière identiquement, data-URL incluse.
        children: [
          // ⭐ V2.26 — l'image de fond est TOUJOURS rendue, DATA-URL INCLUSE
          // (avant : `fond.startsWith('data:')` excluait explicitement les
          // avatars/héros en base64 → l'image du héros ne s'affichait JAMAIS,
          // seul le dégradé violet restait à l'écran).
          if (fond.isNotEmpty)
            Positioned.fill(child: _ImageFondHero(url: fond)),
          SafeArea(
            bottom: false,
            child: Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + margeBas),
          // ⭐ V2.5 — ancrage BAS : quand la bannière est plus haute que le
          // texte (cas courant), le texte reste au-dessus des boutons ;
          // Align grandit avec l'enfant quand le texte déborde (le
          // conteneur suit, la bannière s'agrandit).
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hero.kicker.isNotEmpty) ...[
                  Text.rich(
                    TextSpan(
                      children: spansIsolole(
                        hero.kicker.toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.or,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2.2,
                        ),
                        styleGras: const TextStyle(
                          color: AppColors.or,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                // Titre : accent doré + reste blanc (même construction web).
                Text.rich(
                  TextSpan(
                    children: [
                      ...spansIsolole(
                        '${hero.titre} ',
                        style: const TextStyle(
                          color: AppColors.carte,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      ...spansIsolole(
                        hero.accentTitre,
                        style: const TextStyle(
                          color: AppColors.or,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      ...spansIsolole(
                        ' ${hero.suffixeTitre}',
                        style: const TextStyle(
                          color: AppColors.carte,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hero.sousTitre.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      children: spansIsolole(
                        hero.sousTitre,
                        style: TextStyle(
                          color: AppColors.carte.withValues(alpha: 0.85),
                          fontSize: 13,
                          height: 1.45,
                        ),
                        styleGras: const TextStyle(
                          color: AppColors.orPastel,
                          fontSize: 13,
                          height: 1.45,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
        ],
      ),
    );
  }
}

/// ⭐ V2.26 — fond du héros : data-URL OU réseau, TOUJOURS rendue (voilée
/// nuit 72 %, identique à l'ancienne DecorationImage). Placeholder =
/// pourpre uni (aucun flash « dégradé violet puis image »), erreur
/// silencieuse (le pourpre reste, jamais d'icône cassée sur un héros).
class _ImageFondHero extends StatelessWidget {
  final String url;

  const _ImageFondHero({required this.url});

  @override
  Widget build(BuildContext context) {
    final u = url.trim();
    Widget? image;
    if (u.startsWith('data:')) {
      final octets = octetsDataUrl(u);
      if (octets != null) {
        image = Image.memory(
          octets,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        );
      }
    } else if (u.startsWith('http')) {
      image = CachedNetworkImage(
        imageUrl: u,
        fit: BoxFit.cover,
        fadeInDuration: const Duration(milliseconds: 250),
        placeholder: (_, __) => const SizedBox.shrink(),
        errorWidget: (_, __, ___) => const SizedBox.shrink(),
      );
    }
    if (image == null) return const SizedBox.shrink();
    // ⭐ FIX V2.27 — voilé IDENTIQUE AU WEB : dégradé diagonal pourpre
    // impérial #2A0E3D/90 → /80 → violet nuit #1A0826/90 (globals.css du
    // web : `bg-gradient-to-br from-primary-deep/90 via-primary-deep/80
    // to-noir-vert/90 mix-blend-multiply` sur le héros landing).
    // L'ancien ColorFilter(nuit 0.72, darken) ÉCRASAIT l'image sous un
    // voile noir uniforme : effet « flou/sombre » du haut de la page
    // d'accueil (visible seulement depuis V2.26, les data-URLs du héros
    // étant désormais rendues), qui s'effaçait au scroll avec la bannière.
    return Stack(
      fit: StackFit.expand,
      children: [
        image,
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xE62A0E3D), // #2A0E3D @ 90 %
                Color(0xCC2A0E3D), // #2A0E3D @ 80 %
                Color(0xE61A0826), // #1A0826 @ 90 %
              ],
              stops: [0.0, 0.5, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

/// Puce de filtre (catégories vidéos, thèmes témoignages…) — dorée quand
/// active, outline pourpre sinon.
class PuceFiltre extends StatelessWidget {
  final String libelle;
  final bool actif;
  final VoidCallback onTap;

  const PuceFiltre({
    super.key,
    required this.libelle,
    required this.actif,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: actif ? AppColors.or : AppColors.carte,
          borderRadius: BorderRadius.circular(20),
          border:
              Border.all(color: actif ? AppColors.or : AppColors.bordure),
        ),
        child: Text(
          libelle,
          style: TextStyle(
            color: actif ? AppColors.nuit : AppColors.encreSecondaire,
            fontSize: 12.5,
            fontWeight: actif ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Carte standard d'une page de contenu — ⭐ V2.17 : la carte blanche
/// (parité web V4.47) est désormais CERCLÉE d'un liseré lumineux or →
/// flamme → violet et posée sur une ombre dorée douce (CarteLumineuse).
/// Le violet reste réservé aux touches ; la lumière vient du filet.
/// ⭐ V2.29.13 — `liseres` + `epaisseurLiseret` exposés : une urgence porte
/// un liseré ROUGE, une mise en avant un liseré OR (page Annonces,
/// parité web V4.58) — sans toucher aux autres cartes.
class CarteContenu extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Liseré personnalisé (par défaut : la signature or → flamme → violet).
  final List<Color>? liseres;

  /// Épaisseur du liseré (par défaut : 1.2 — la valeur de CarteLumineuse).
  final double? epaisseurLiseret;

  const CarteContenu(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(14),
      this.onTap,
      this.liseres,
      this.epaisseurLiseret});

  @override
  Widget build(BuildContext context) {
    return CarteLumineuse(
      onTap: onTap,
      padding: padding,
      liseres: liseres ??
          const [
            Color(0x8CC9A227), // or 55 %
            Color(0x73C2410C), // flamme 45 %
            Color(0x804C1D95), // violet 50 %
          ],
      epaisseurLiseret: epaisseurLiseret ?? 1.2,
      child: child,
    );
  }
}
