/// ⭐ V2.29.4 — MODULES ENTITÉS DU BACK-OFFICE (natif, parité web).
///
/// La quasi-totalité des modules du back-office web sont des tables CRUD
/// sur les ENTITÉS du système, servies par la route générique
/// `/admin/api/[entity]` + `/admin/api/[entity]/[id]`
/// (ENTITY_MAP : servants, biographies, testimonies, teachings, videos,
/// lives, channels, users, intercessionrequests, donations, communities,
/// calendar, heroes). CE FICHIER reproduit la même liste par module :
/// mêmes colonnes principales (titre, sous-titre, état), même pagination,
/// même tri (createdAt desc). Création/édition complètes dans la vague
/// suivante (modals) — la consultation est déjà la parité de la table.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/whatsapp_redirection.dart';
import '../../../data/api/api_client.dart';
import '../../../ui/widgets/icone_whatsapp.dart';
import '../../core/formulaires_entites.dart';
import '../../widgets/kit_backoffice.dart';
import '../../widgets/modal_edition_entite.dart';

/// Configuration d'un module entité (mêmes colonnes que la table web).
class ConfigEntite {
  final String titre;
  final String sousTitre;
  final String entite;
  final String champTitre;
  final String champSousTitre;
  final String? champBadge;
  /// true = création par la route dédiée create-admin (Utilisateurs).
  final bool creationAdmin;

  const ConfigEntite({
    required this.titre,
    required this.sousTitre,
    required this.entite,
    required this.champTitre,
    this.champSousTitre = '',
    this.champBadge,
    this.creationAdmin = false,
  });

  /// ⭐ V2.29.7 — formulaire fidèle au modèle Prisma (création + édition
  /// + suppression via les modals, comme le back-office web).
  ConfigFormulaire get formulaire =>
      entite == 'users' ? kFormulaireUtilisateur : (kFormulairesEntites[entite] ?? const ConfigFormulaire([]));
}

/// Écran générique de liste d'entité (la table du module web).
class ModuleEntiteAdmin extends StatefulWidget {
  final ConfigEntite config;
  /// ⭐ V2.29.9 — actions d'en-tête propres à un module (Vidéos :
  /// synchros YouTube/TikTok, upload fichier, suppression en masse).
  /// [rafraichir] recharge la liste (renvoyer le widget avec un
  /// ScaffoldMessenger pour les retours utilisateur).
  final List<Widget> Function(BuildContext context, VoidCallback rafraichir)?
      construireActions;

  const ModuleEntiteAdmin(
      {super.key, required this.config, this.construireActions});

  @override
  State<ModuleEntiteAdmin> createState() => _ModuleEntiteAdminState();
}

class _ModuleEntiteAdminState extends State<ModuleEntiteAdmin> {
  List<dynamic> _items = [];
  bool _charge = true;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() {
      _charge = true;
      _erreur = null;
    });
    try {
      final data = await ApiClient.instance
          .getJson('/admin/api/${widget.config.entite}');
      if (!mounted) return;
      setState(() {
        // La route générique renvoie la LISTE directement (GET [entity]).
        _items = (data is List) ? data : ((data?['items'] as List?) ?? const []);
        _charge = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = e.message;
        _charge = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger ${widget.config.titre.toLowerCase()}.';
        _charge = false;
      });
    }
  }

  Future<void> _ouvrirEdition(Map<String, dynamic>? item) async {
    final modifie = await ouvrirModalEntite(
      context,
      entite: widget.config.entite,
      titreModule: widget.config.titre,
      formulaire: widget.config.formulaire,
      item: item,
      creationAdmin: widget.config.creationAdmin && item == null,
    );
    if (modifie) _charger();
  }

  // ═══════════════════════════════════════════════════════════════
  //  ⭐ V2.29.21 — REDIRECTION WHATSAPP (parité web V4.70, demande du
  //  pasteur) : sur les cartes « Intercession » avec un numéro de
  //  téléphone exploitable (≥ 6 chiffres), bouton vert qui ouvre
  //  WhatsApp AVEC LE DEMANDEUR et un message PRÉ-REMPLI (① sa demande
  //  de prière + son nom, ② invitation à écrire directement à la
  //  Servante Afrika / Pamela avec son lien wa.me). L'équipe redirige
  //  ainsi un grand nombre de personnes sans rien retaper. Vérification
  //  du numéro : côté app on contrôle qu'il est exploitable ; la
  //  vérification WhatsApp réelle se fait dans l'application à
  //  l'ouverture du lien. 100 % local : launchUrl au clic, AUCUN appel
  //  réseau supplémentaire (sommeil Neon/Railway préservé).
  // ═══════════════════════════════════════════════════════════════

  /// Lien wa.me pré-rempli envoyé AU DEMANDEUR — null si le module n'est
  /// pas intercessionrequests ou si le numéro est inexploitable.
  Uri? _lienRedirectionWhatsApp(Map<String, dynamic> e) {
    if (widget.config.entite != 'intercessionrequests') return null;
    final telephone = (e['telephone'] as String?) ?? '';
    if (telephone.trim().isEmpty) return null;
    return lienWaMessage(
      telephone,
      messageRedirectionIntercession(
        auteur: (e['auteur'] as String?) ?? '',
        sujet: (e['sujet'] as String?) ?? '',
        description: (e['description'] as String?) ?? '',
      ),
    );
  }

  Future<void> _redirigerWhatsApp(Uri lien) async {
    final ok = await ouvrirWhatsApp(lien);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('WhatsApp est introuvable sur cet appareil.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final porteurCreation = widget.config.creationAdmin ||
        (kFormulairesEntites[widget.config.entite]?.creation ?? false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule(widget.config.titre, sousTitre: widget.config.sousTitre),
        if (porteurCreation)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BOBouton(
              'Nouveau',
              onPresser: () => _ouvrirEdition(null),
              icone: Icons.add,
            ),
          ),
        if (widget.construireActions != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.construireActions!(context, _charger),
            ),
          ),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucun élément pour le moment.')
        else
          for (final e in _items) _ligne(e),
      ],
    );
  }

  Widget _ligne(dynamic e) {
    final badge = widget.config.champBadge == null
        ? null
        : e[widget.config.champBadge!];
    // ⭐ V2.29.21 — bouton « Redirection WhatsApp » sur les demandes avec
    // un numéro WhatsApp exploitable (voir les helpers ci-dessus).
    final lienRedirection = e is Map<String, dynamic>
        ? _lienRedirectionWhatsApp(e)
        : null;
    return BOCarteListe(
      onTap: () => _ouvrirEdition(e),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${e[widget.config.champTitre] ?? e['name'] ?? e['title'] ?? '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
                if (widget.config.champSousTitre.isNotEmpty &&
                    e[widget.config.champSousTitre] != null)
                  Text('${e[widget.config.champSousTitre]}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.encreMoyen)),
              ],
            ),
          ),
          if (lienRedirection != null)
            IconButton(
              tooltip: 'Redirection WhatsApp — message pré-rempli envoyé au '
                  'demandeur (sa prière + lien Servante Afrika)',
              visualDensity: VisualDensity.compact,
              onPressed: () => _redirigerWhatsApp(lienRedirection),
              icon: const IconeWhatsApp(taille: 30),
            ),
          if (badge != null)
            BOBadge('$badge',
                fond: AppColors.pourpre.withValues(alpha: 0.10)),
        ],
      ),
    );
  }
}

/// Configurations des modules admin (une par module de la sidebar, dans
/// l'ordre du web).
const List<ConfigEntite> kModulesEntitesAdmin = [
  ConfigEntite(
      titre: 'Serviteurs',
      sousTitre: 'Les serviteurs de Dieu de la plateforme.',
      entite: 'servants',
      champTitre: 'fullName',
      champSousTitre: 'role'),
  ConfigEntite(
      titre: 'Biographies',
      sousTitre: 'Biographies publiées sur le site public.',
      entite: 'biographies',
      champTitre: 'title'),
  ConfigEntite(
      titre: 'Témoignages',
      sousTitre: 'Témoignages des serviteurs (site public).',
      entite: 'testimonies',
      champTitre: 'title'),
  ConfigEntite(
      titre: 'Enseignements',
      sousTitre: 'Enseignements publiés sur le site public.',
      entite: 'teachings',
      champTitre: 'title'),
  ConfigEntite(
      titre: 'Vidéos',
      sousTitre: 'Vidéos YouTube / TikTok du ministère.',
      entite: 'videos',
      champTitre: 'title'),
  ConfigEntite(
      titre: 'Lives',
      sousTitre: 'Directs programmés et passés.',
      entite: 'lives',
      champTitre: 'title',
      champBadge: 'status'),
  ConfigEntite(
      titre: 'Canaux',
      sousTitre: 'Canaux de la communauté Yeshua Connect.',
      entite: 'channels',
      champTitre: 'name'),
  ConfigEntite(
      titre: 'Dons',
      sousTitre: 'Contributions enregistrées sur la plateforme.',
      entite: 'donations',
      champTitre: 'donorName'),
  ConfigEntite(
      titre: 'Sections Hero',
      sousTitre: 'Bannières paramétrables du site public (V3.45).',
      entite: 'heroes',
      champTitre: 'title'),
  ConfigEntite(
      titre: 'Intercession',
      sousTitre: 'Demandes d\'intercession reçues directement ici (V3.2).',
      entite: 'intercessionrequests',
      champTitre: 'auteur',
      champSousTitre: 'sujet'),
  // /admin/calendar (AdminForm, pages new/[id]) — calendrier liturgique
  // hébraïque du site public.
  ConfigEntite(
      titre: 'Calendrier liturgique',
      sousTitre: 'Fêtes hébraïques, shabbatot et nouvelles lunes (site public).',
      entite: 'calendar',
      champTitre: 'name',
      champSousTitre: 'nameFr',
      champBadge: 'type'),
];

/// Utilisateurs — sous-module dédié (chips de rôle comme la table web).
class UtilisateursAdminScreen extends StatelessWidget {
  const UtilisateursAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModuleEntiteAdmin(
      config: ConfigEntite(
          titre: 'Utilisateurs',
          sousTitre:
              'Comptes de la plateforme — membres, staff, rôles et vérification.',
          entite: 'users',
          champTitre: 'name',
          champSousTitre: 'email',
          champBadge: 'role',
          // ⭐ V2.29.8 — création par /admin/api/users/create-admin, comme
          // la page /admin/users/new du web.
          creationAdmin: true),
    );
  }
}
