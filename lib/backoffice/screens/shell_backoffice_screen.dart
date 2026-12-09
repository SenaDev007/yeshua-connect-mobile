/// ⭐ V2.29.4 — SHELL D'UN ESPACE BACK-OFFICE (natif).
///
/// Reproduit la sidebar des panels web : sections et modules EXACTS
/// (cf. espaces.dart — source de vérité), titre d'espace, déconnexion.
///
/// Responsive : sur téléphone, la navigation s'ouvre en tiroir ; sur
/// tablette / desktop (≥ 900 px), la sidebar est permanente — comme la
/// sidebar web.
///
/// ⭐ V2.29.11 — L'ENCAPSULATION WEB EST RETIRÉE : TOUS les modules des
/// trois espaces sont PORTÉS en natif (vagues 1 → 6 + modules à fichiers)
/// et ouvrent leur écran Flutter. Le registre ci-dessous est complet —
/// tout module de la nav qui n'y figurerait pas (cas hypothétique : nav
/// élargie sans portage) affiche un carton natif « module en préparation »,
/// JAMAIS un WebView.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../core/espaces.dart';
import '../core/session_backoffice.dart';
import 'admin/tableau_bord_admin.dart';
import 'admin/demandes_admin.dart';
import 'admin/modules_entites.dart';
import 'admin/modules_specialises.dart';
import 'admin/stockage_github_screen.dart';
import 'partages/journal_audit_screen.dart';
import 'partages/rapports_screen.dart';
import 'partages/studio_screen.dart';
import 'secretariat/tableau_bord_secretariat.dart';
import 'secretariat/demandes_screen.dart';
import 'secretariat/courrier_screen.dart';
import 'secretariat/annonces_screen.dart';
import 'secretariat/retraites_screen.dart';
import 'tresorerie/tableau_bord_tresorerie.dart';
import 'tresorerie/comptabilite_screens.dart';
import 'admin/modules_specialises_extra.dart';
import 'admin/modules_fichiers.dart';

class ShellBackofficeScreen extends StatefulWidget {
  final Espace espace;
  final SessionStaff session;

  const ShellBackofficeScreen({
    super.key,
    required this.espace,
    required this.session,
  });

  @override
  State<ShellBackofficeScreen> createState() => _ShellBackofficeScreenState();
}

class _ShellBackofficeScreenState extends State<ShellBackofficeScreen> {
  ModuleNav? _moduleActif;

  /// Registre des modules PORTÉS en natif : libellé → écran Flutter.
  /// La nav complète (tous les modules du web) reste affichée — un module
  /// non porté s'ouvre dans sa page web exacte (cf. _ouvrirModule).
  Map<String, WidgetBuilder> get _portes => switch (widget.espace) {
        Espace.admin => {
            'Dashboard': (_) => const TableauBordAdmin(),
            'Serviteurs': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[0]),
            'Biographies': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[1]),
            'Témoignages': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[2]),
            'Enseignements': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[3]),
            // ⭐ V2.29.9 — module Vidéos enrichi (synchros YouTube/TikTok,
            // upload fichier par tranches, suppression en masse).
            'Vidéos': (_) => const VideosAdminScreen(),
            // Lives → LivesAdminScreen (replay par tranches) plus bas.
            'Canaux': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[6]),
            // ⭐ V2.29.9 — derniers modules web portés en natif.
            'Vies transformées': (_) => const ViesTransformeeAdminScreen(),
            'Membres Live': (_) => const MembresLiveAdminScreen(),
            'YouTube Setup': (_) => const YouTubeSetupAdminScreen(),
            // ⭐ V2.29.10 — modules à fichiers (uploads natifs).
            'Galerie': (_) => const GalerieAdminScreen(),
            'Communauté': (_) => const CommunauteAdminScreen(),
            'Bibliothèque': (_) => const LivresAdminScreen(),
            'Lives': (_) => const LivesAdminScreen(),
            'Dons': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[7]),
            'Sections Hero': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[8]),
            'Intercession': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[9]),
            'Calendrier liturgique': (_) => ModuleEntiteAdmin(
                config: kModulesEntitesAdmin[10]),
            'Utilisateurs': (_) => const UtilisateursAdminScreen(),
            'Demandes reçues': (_) => const DemandesAdminScreen(),
            'Annonces': (_) => const AnnoncesSecretariatScreen(prefixeApi: '/admin'),
            'Adoration & Louanges': (_) => const AdorationAdminScreen(),
            'Comptes YouTube': (_) => const ComptesReseauxAdminScreen(youtube: true),
            'Comptes TikTok': (_) => const ComptesReseauxAdminScreen(youtube: false),
            // Bibliothèque → LivresAdminScreen (upload PDF presign) plus
            // haut — l'ancien écran sans upload est retiré.
            'Passerelles de paiement': (_) => const PaiementsAdminScreen(),
            "Dead Man's Switch": (_) => const DeadMansSwitchAdminScreen(),
            'Secrétariat & Trésorerie': (_) => const StaffAdminScreen(),
            'Trésorerie (consultation)': (_) => const TableauBordTresorerie(),
            'Stockage R2': (_) => const StockageR2AdminScreen(),
            'Studio Créatif': (_) => const StudioScreen(prefixeApi: '/admin'),
            'Stockage GitHub': (_) => const StockageGithubScreen(),
          },
        Espace.secretariat => {
            'Tableau de bord': (_) => const TableauBordSecretariat(),
            'Demandes de rencontre': (_) => const DemandesSecretariatScreen(),
            'Retraites spirituelles': (_) => const RetraitesSecretariatScreen(),
            'Annonces': (_) => const AnnoncesSecretariatScreen(),
            'Courrier au serviteur': (_) => const CourrierSecretariatScreen(),
            'Studio Créatif': (_) => const StudioScreen(prefixeApi: '/secretariat'),
            'Rapports PDF': (_) => const RapportsScreen(
                prefixeApi: '/secretariat',
                titreModule: 'Rapports PDF',
                sousTitre: 'Registres PDF générés par le serveur — '
                    'demandes de rencontre et annonces du ministère.',
                types: {'demandes': 'Demandes', 'annonces': 'Annonces'},
                statuts: {
                  'RECUE': 'Reçue',
                  'TRANSMISE': 'Transmise',
                  'VALIDEE': 'Validée',
                  'TRAITEE': 'Traitée',
                  'ARCHIVEE': 'Archivée',
                },
              ),
            "Journal d'audit": (_) => const JournalAuditScreen(
                prefixeApi: '/secretariat', titreModule: "Journal d'audit"),
          },
        Espace.tresorerie => {
            'Tableau de bord': (_) => const TableauBordTresorerie(),
            'Journal des mouvements': (_) => const TransactionsTresorerieScreen(),
            'Donateurs': (_) => const DonateursTresorerieScreen(),
            'Situation de caisse': (_) => const CaisseTresorerieScreen(),
            'Rapports financiers': (_) => const RapportsScreen(
                prefixeApi: '/tresorerie',
                titreModule: 'Rapports financiers',
                sousTitre: 'Rapport financier PDF par période et devise '
                    '(une devise par document — XOF par défaut, V3.88).',
                devises: ['EUR', 'XOF', 'USD'],
              ),
            "Journal d'audit": (_) => const JournalAuditScreen(
                prefixeApi: '/tresorerie', titreModule: "Journal d'audit"),
          },
      };

  void _ouvrirModule(ModuleNav module) {
    final porte = _portes[module.label];
    if (porte != null) {
      setState(() => _moduleActif = module);
      return;
    }
    // ⭐ V2.29.11 — sécurité native (jamais un WebView) : si un module de
    // la nav n'a pas encore d'écran natif (nav élargie sans portage), un
    // carton l'annonce au lieu d'ouvrir la page web.
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _ModuleEnPreparation(espace: widget.espace, module: module),
    ));
  }

  Future<void> _deconnexion() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.carte,
        title: const Text('Se déconnecter ?',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.encre)),
        content: Text(
            'Fermer votre session ${widget.espace.titre} '
            '(${widget.session.nom}) ?',
            style: const TextStyle(
                fontSize: 13.5, color: AppColors.encreMoyen)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler',
                  style: TextStyle(color: AppColors.encreMoyen))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.flamme),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Déconnexion')),
        ],
      ),
    );
    if (ok != true) return;
    await AuthBackoffice.instance.deconnexion(widget.espace);
    if (!mounted) return;
    Navigator.of(context)
        .popUntil((r) => r.settings.name == '/app/espaces' || r.isFirst);
  }

  Widget _contenu() {
    final actif = _moduleActif;
    if (actif == null) {
      // Par défaut : le tableau de bord de l'espace (comme le start_url
      // des PWA staff du web).
      final premier = kNavigations[widget.espace]!.first.modules.first;
      final porte = _portes[premier.label];
      if (porte != null) return porte(context);
      return const SizedBox.shrink();
    }
    return _portes[actif.label]!(context);
  }

  Widget _entreeNav(ModuleNav module, {required bool dansTiroir}) {
    final actif = _moduleActif?.label == module.label ||
        (_moduleActif == null &&
            module ==
                kNavigations[widget.espace]!.first.modules.first);
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      selected: actif,
      selectedColor: AppColors.orFonce,
      title: Text(module.label,
          style: TextStyle(
              fontSize: 13.5,
              fontWeight: actif ? FontWeight.w800 : FontWeight.w600,
              color: actif ? AppColors.pourpre : AppColors.encreSecondaire)),
      onTap: () {
        if (dansTiroir) Navigator.of(context).pop();
        _ouvrirModule(module);
      },
    );
  }

  Widget _nav({required bool dansTiroir}) {
    final sections = kNavigations[widget.espace]!;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        if (dansTiroir) ...[
          DrawerHeader(
            decoration:
                const BoxDecoration(color: AppColors.pourpre),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(widget.espace.icone, color: AppColors.orPastel, size: 30),
                const SizedBox(height: 8),
                Text(widget.espace.titre,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800)),
                Text(widget.session.nom,
                    style: const TextStyle(
                        color: AppColors.orPastel, fontSize: 12)),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(widget.espace.titre.toUpperCase(),
                style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                    color: AppColors.encreEteinte)),
          ),
        ],
        for (final section in sections) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(16, dansTiroir ? 10 : 14, 16, 4),
            child: Text(section.titre,
                style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800,
                    color: AppColors.orFonce)),
          ),
          for (final module in section.modules)
            _entreeNav(module, dansTiroir: dansTiroir),
        ],
        const Divider(height: 24),
        ListTile(
          dense: true,
          leading: const Icon(Icons.logout, size: 18, color: AppColors.flamme),
          title: const Text('Déconnexion',
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.flamme)),
          onTap: _deconnexion,
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, contraintes) {
      final large = contraintes.maxWidth >= 900;
      final moduleActifLabel = _moduleActif?.label ?? 'Tableau de bord';
      return Scaffold(
        backgroundColor: AppColors.fond,
        appBar: AppBar(
          backgroundColor: AppColors.pourpre,
          foregroundColor: Colors.white,
          titleSpacing: 12,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(moduleActifLabel,
                  style: const TextStyle(
                      fontSize: 16.5, fontWeight: FontWeight.w800)),
              Text(widget.espace.sousDomaine,
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColors.orPastel)),
            ],
          ),
          actions: [
            // Rôle ouvert, comme dans la sidebar web (pastille de session).
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.or.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(widget.session.role,
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.orPastel)),
                ),
              ),
            ),
          ],
        ),
        drawer: large ? null : Drawer(backgroundColor: AppColors.carte, child: _nav(dansTiroir: true)),
        body: large
            ? Row(
                children: [
                  SizedBox(
                    width: 268,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: AppColors.carte,
                        border: Border(
                            right: BorderSide(color: AppColors.bordure)),
                      ),
                      child: _nav(dansTiroir: false),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: _contenu(),
                    ),
                  ),
                ],
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: _contenu(),
              ),
      );
    });
  }
}

/// ⭐ V2.29.11 — carton de secours NATIF pour un module de la nav sans
/// écran Flutter (situation hypothétique : tous les modules actuels sont
/// portés). Remplace définitivement le repli WebView de la V2.16.
class _ModuleEnPreparation extends StatelessWidget {
  final Espace espace;
  final ModuleNav module;
  const _ModuleEnPreparation({required this.espace, required this.module});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.fond,
      appBar: AppBar(
        backgroundColor: AppColors.pourpre,
        foregroundColor: Colors.white,
        title: Text(module.label,
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(module.label.contains('R2')
                  ? Icons.storage_outlined
                  : Icons.widgets_outlined,
                  size: 46, color: AppColors.orFonce),
              const SizedBox(height: 14),
              Text('« ${module.label} » arrive bientôt en natif',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.encre)),
              const SizedBox(height: 8),
              Text(
                  'Ce module de ${espace.titre} n\'a pas encore son écran '
                  'Flutter — il est en cours de portage, comme tous les '
                  'autres modules du back-office.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.encreMoyen, height: 1.5)),
            ],
          ),
        ),
      ),
    );
  }
}
