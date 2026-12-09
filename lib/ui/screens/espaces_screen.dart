/// ⭐ V2.16 — ÉCRAN « ESPACE » — portes d'entrée des ESPACES PRIVÉS du
/// ministère dans l'application mobile.
///
/// Demande du pasteur : le back-office, le secrétariat et la trésorerie
/// possèdent chacun LEUR sous-domaine sur la plateforme web :
///   · admin.mouvementchristlibere.com       → back-office (super admins)
///   · secretariat.mouvementchristlibere.com → secrétariat (demandes,
///     rendez-vous, retraite spirituelle, annonces)
///   · tresorerie.mouvementchristlibere.com  → trésorerie (journal
///     financier — hautement confidentiel)
///
/// ⭐ V2.29.11 — LES VERSIONS NATIVES FLUTTER SONT VALIDÉES : l'ancienne
/// encapsulation web (WebView plein écran — EspaceWebScreen) est RETIRÉE.
/// Chaque carte ouvre directement le panel natif de son espace : le shell
/// back-office reproduit module par module la sidebar web (tous les
/// modules portés, y compris les uploads de fichiers), la connexion staff
/// est l'écran officiel natif (même API, même cookie `admin_session` par
/// hôte, mêmes rôles) et la session reste ouverte 8 h, comme côté web.
library;

import 'package:flutter/material.dart';

import '../../backoffice/core/espaces.dart' as bo;
import '../../backoffice/core/session_backoffice.dart';
import '../../backoffice/screens/connexion_backoffice_screen.dart';
import '../../backoffice/screens/shell_backoffice_screen.dart';
import '../../core/theme/app_colors.dart';
import '../widgets/ornements.dart';

/// Une porte d'entrée d'espace privé (nom, sous-domaine, icône, rôle).
class _Espace {
  final String titre;
  final String sousDomaine;
  final String description;
  final IconData icone;

  /// L'espace back-office NATIF correspondant (version Flutter complète).
  final bo.Espace natif;

  const _Espace({
    required this.titre,
    required this.sousDomaine,
    required this.description,
    required this.icone,
    required this.natif,
  });
}

const List<_Espace> _espaces = [
  _Espace(
    titre: 'Back-office',
    sousDomaine: 'admin.mouvementchristlibere.com',
    description: 'Administration du ministère — contenu, médias, membres.',
    icone: Icons.admin_panel_settings_outlined,
    natif: bo.Espace.admin,
  ),
  _Espace(
    titre: 'Secrétariat',
    sousDomaine: 'secretariat.mouvementchristlibere.com',
    description: 'Demandes de rencontre, rendez-vous, retraite spirituelle, annonces',
    icone: Icons.support_agent_outlined,
    natif: bo.Espace.secretariat,
  ),
  _Espace(
    titre: 'Trésorerie',
    sousDomaine: 'tresorerie.mouvementchristlibere.com',
    description: 'Journal financier — hautement confidentiel.',
    icone: Icons.account_balance_wallet_outlined,
    natif: bo.Espace.tresorerie,
  ),
];

class EspacesScreen extends StatelessWidget {
  const EspacesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fond,
      appBar: AppBar(
        backgroundColor: AppColors.fond,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.encre),
        title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                  text: 'Espace ',
                  style: TextStyle(color: AppColors.or)),
              TextSpan(
                  text: 'privé',
                  style: TextStyle(color: AppColors.encre)),
            ],
          ),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Text(
            'Les espaces internes du ministère, directement dans '
            'l\'application — panels natifs complets, module par module, '
            'avec la connexion officielle de chaque espace.',
            style: TextStyle(
              color: AppColors.encreSecondaire,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          // ⭐ V2.17 — trait lumineux : la signature du sceau avant les
          //    trois portes.
          const TraitLumineux(largeur: 150, epaisseur: 2),
          const SizedBox(height: 14),
          // ── Les trois portes d'entrée ──
          for (final espace in _espaces) ...[
            // ⭐ V2.29.11 — la carte ouvre DIRECTEMENT le panel natif
            // Flutter (l'encapsulation web est retirée) ; la session
            // reste ouverte d'un lancement à l'autre.
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _CarteEspace(
                espace: espace,
                onTap: () => _ouvrirNatif(context, espace),
              ),
            ),
          ],
          const SizedBox(height: 20),
          // ── Note de sécurité ──
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.pourpre.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.or.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 18,
                  color: AppColors.or.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Accès réservé aux responsables autorisés. La connexion '
                    'passe par l\'API officielle de chaque espace ; vos '
                    'identifiants ne transitent jamais par autre chose que '
                    'le site sécurisé du ministère, et la session reste '
                    'ouverte jusqu\'à votre déconnexion.',
                    style: TextStyle(
                      color: AppColors.encreSecondaire,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Ouvre l'espace NATIF : session déjà ouverte → directement le shell ;
  /// sinon l'écran de connexion staff (écran officiel natif du ministère).
  Future<void> _ouvrirNatif(BuildContext context, _Espace espace) async {
    await AuthBackoffice.instance.restaurer();
    if (!context.mounted) return;
    final session = AuthBackoffice.instance.sessionDe(espace.natif);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => (session != null)
          ? ShellBackofficeScreen(espace: espace.natif, session: session)
          : ConnexionBackofficeScreen(espace: espace.natif),
    ));
  }
}

/// Carte d'un espace — ⭐ V2.17 : PORTE ROYALE. Carte blanche cerclée
/// d'un liseré lumineux or → flamme → violet, médaillon violet royal +
/// halo, pastille de sous-domaine pourpre — le coffret des clés du
/// ministère, pas une simple ligne de liste.
class _CarteEspace extends StatelessWidget {
  final _Espace espace;
  final VoidCallback onTap;

  const _CarteEspace({required this.espace, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CarteLumineuse(
        onTap: onTap,
        rayon: 16,
        epaisseurLiseret: 1.3,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            // Médaillon violet royal de l'espace (halo violet dessous).
            MedaillonLumineux(
              icone: espace.icone,
              taille: 46,
              gradient: const [
                AppColors.violetHalo,
                AppColors.violetRoyal,
                AppColors.pourpre,
              ],
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    espace.titre,
                    style: const TextStyle(
                      color: AppColors.encre,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    espace.description,
                    style: const TextStyle(
                      color: AppColors.encreSecondaire,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // ⭐ V2.17 — pastille du sous-domaine : pourpre posé,
                  //    texte doré, globe minuscule.
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 9, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: AppColors.pourpre.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: AppColors.or.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.language,
                          size: 11,
                          color: AppColors.orFonce.withValues(alpha: 0.9),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            espace.sousDomaine,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color:
                                  AppColors.orFonce.withValues(alpha: 0.95),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Chevron doré dans son médaillon posé.
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.or.withValues(alpha: 0.12),
              ),
              child: const Icon(
                Icons.chevron_right,
                color: AppColors.orFonce,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
