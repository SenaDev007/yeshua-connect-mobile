/// ⭐ V2.29.20 — WIDGET WHATSAPP PUBLIC (bouton flottant coin droit +
/// panneau de choix du correspondant) — MÊME IMPLÉMENTATION que le site
/// web (web V4.69 : src/components/site/widget-whatsapp.tsx).
///
/// Demande du pasteur : comme sur le site public, un widget WhatsApp avec
/// le logo officiel, ancré dans le coin droit de l'écran d'accueil du
/// ministère ; au clic, un panneau affiche les deux correspondants —
/// Sœur Afrika et Pasteur KONGO — la personne choisit puis est redirigée
/// DIRECTEMENT dans son WhatsApp via le lien officiel wa.me.
///
/// Contraintes respectées (parité web) :
///  · ZÉRO requête réseau au rendu : contacts 100 % statiques, rien ne
///    s'ouvre avant le choix explicite de l'utilisateur (wa.me ne reçoit
///    le contact QUE lorsque la personne tape son correspondant) ;
///  · Icône = glyphe vectoriel officiel (IconeWhatsApp, V2.19.0) ;
///  · Fermeture : croix, tap hors du panneau (voile plein écran) ;
///  · Anneau pulsé désactivé si l'utilisateur refuse les animations
///    (accessibilité — parité prefers-reduced-motion du web) ;
///  · Repli propre si WhatsApp est absent de l'appareil (SnackBar).
library;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import 'icone_whatsapp.dart';

/// Un correspondant WhatsApp public (nom, rôle, numéro affiché, lien wa.me).
class ContactWhatsAppPublic {
  final String nom;
  final String role;
  final String telephone;
  final String lienWa;

  const ContactWhatsAppPublic({
    required this.nom,
    required this.role,
    required this.telephone,
    required this.lienWa,
  });
}

/// Contacts publics — MÊMES numéros que le web (contacts-whatsapp-site.ts,
/// V4.69) : Sœur Afrika d'abord, Pasteur KONGO ensuite (ordre du pasteur).
const List<ContactWhatsAppPublic> kContactsWhatsAppPublic = [
  ContactWhatsAppPublic(
    nom: 'Sœur Afrika',
    role: 'Servante',
    telephone: '+225 01 42 76 20 17',
    lienWa: 'https://wa.me/2250142762017',
  ),
  ContactWhatsAppPublic(
    nom: 'Pasteur KONGO',
    role: 'Pasteur',
    telephone: '+225 07 12 33 33 50',
    lienWa: 'https://wa.me/2250712333350',
  ),
];

/// Widget complet : bouton flottant + panneau de choix. À placer DIRECTEMENT
/// dans un [Stack] (il s'y positionne lui-même en bas à droite).
class WidgetWhatsApp extends StatefulWidget {
  const WidgetWhatsApp({super.key});

  @override
  State<WidgetWhatsApp> createState() => _WidgetWhatsAppState();
}

class _WidgetWhatsAppState extends State<WidgetWhatsApp> {
  bool _ouvert = false;

  void _basculer() => setState(() => _ouvert = !_ouvert);
  void _fermer() {
    if (_ouvert) setState(() => _ouvert = false);
  }

  /// Ouvre wa.me dans WhatsApp (application externe) ; repli propre si
  /// WhatsApp est absent / l'ouverture échoue.
  Future<void> _ouvrirWhatsApp(String lien) async {
    _fermer();
    final uri = Uri.tryParse(lien);
    if (uri == null) return;
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("WhatsApp est introuvable sur cet appareil."),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final basSur = MediaQuery.of(context).padding.bottom;
    return Positioned.fill(
      child: Stack(
        children: [
          // ── Voile plein écran : tap hors panneau = fermeture ──────────
          if (_ouvert)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _fermer,
                child: const SizedBox.expand(),
              ),
            ),

          // ── Colonne coin droit : panneau au-dessus du bouton ──────────
          Positioned(
            right: 16,
            bottom: 16 + basSur,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (_ouvert)
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    builder: (context, t, enfant) => Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, 8 * (1 - t)),
                        child: enfant,
                      ),
                    ),
                    child: _PanneauChoix(
                      onChoisir: _ouvrirWhatsApp,
                      onFermer: _fermer,
                    ),
                  ),
                const SizedBox(height: 12),
                _BoutonFlottant(ouvert: _ouvert, onBasculer: _basculer),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bouton flottant 56 px : pastille officielle verte (IconeWhatsApp) +
/// anneau pulsé (désactivé si animations refusées sur l'appareil).
class _BoutonFlottant extends StatelessWidget {
  final bool ouvert;
  final VoidCallback onBasculer;

  const _BoutonFlottant({required this.ouvert, required this.onBasculer});

  @override
  Widget build(BuildContext context) {
    final animationsRefusees = MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      label: "Nous écrire sur WhatsApp",
      child: GestureDetector(
        onTap: onBasculer,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (!ouvert && !animationsRefusees)
              const Positioned.fill(child: _AnneauPulse()),
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.30),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const IconeWhatsApp(taille: 56),
            ),
          ],
        ),
      ),
    );
  }
}

/// Anneau pulsé : disque vert qui grandit et s'estompe en boucle (parité
/// animate-ping du web) — 2 s, courbe easeOut.
class _AnneauPulse extends StatefulWidget {
  const _AnneauPulse();

  @override
  State<_AnneauPulse> createState() => _AnneauPulseState();
}

class _AnneauPulseState extends State<_AnneauPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controleur = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  @override
  void dispose() {
    _controleur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controleur,
      builder: (context, _) {
        final t = Curves.easeOut.transform(_controleur.value);
        return Opacity(
          opacity: 0.30 * (1 - t),
          child: Transform.scale(
            scale: 1.0 + 0.45 * t,
            child: Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: kWhatsAppVert,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Panneau blanc (thème clair des écrans publics de l'app) : en-tête,
/// deux correspondants, note de redirection.
class _PanneauChoix extends StatelessWidget {
  final void Function(String lien) onChoisir;
  final VoidCallback onFermer;

  const _PanneauChoix({required this.onChoisir, required this.onFermer});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 288,
        decoration: BoxDecoration(
          color: AppColors.carte,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.bordure),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── En-tête ────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          "Écrivez-nous sur WhatsApp",
                          style: TextStyle(
                            color: AppColors.encre,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "Choisissez votre correspondant",
                          style: TextStyle(
                            color: AppColors.encreMoyen,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    color: AppColors.encreSecondaire,
                    tooltip: "Fermer le panneau WhatsApp",
                    onPressed: onFermer,
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: AppColors.bordure),

            // ── Correspondants (Sœur Afrika d'abord — ordre du pasteur) ─
            for (final contact in kContactsWhatsAppPublic) ...[
              InkWell(
                onTap: () => onChoisir(contact.lienWa),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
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
                              contact.nom,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.encre,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "${contact.role} · ${contact.telephone}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.encreMoyen,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: kWhatsAppVert,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            Divider(height: 1, thickness: 1, color: AppColors.bordure),

            // ── Note bas de panneau ────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Text(
                "Vous serez redirigé directement dans votre WhatsApp.",
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.encreMoyen,
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
