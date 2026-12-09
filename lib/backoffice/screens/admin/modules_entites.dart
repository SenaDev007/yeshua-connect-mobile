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
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

/// Configuration d'un module entité (mêmes colonnes que la table web).
class ConfigEntite {
  final String titre;
  final String sousTitre;
  final String entite;
  final String champTitre;
  final String champSousTitre;
  final String? champBadge;

  const ConfigEntite({
    required this.titre,
    required this.sousTitre,
    required this.entite,
    required this.champTitre,
    this.champSousTitre = '',
    this.champBadge,
  });
}

/// Écran générique de liste d'entité (la table du module web).
class ModuleEntiteAdmin extends StatefulWidget {
  final ConfigEntite config;

  const ModuleEntiteAdmin({super.key, required this.config});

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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule(widget.config.titre, sousTitre: widget.config.sousTitre),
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
    return BOCarteListe(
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
      champTitre: 'name',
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
      champTitre: 'name',
      champSousTitre: 'request'),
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
          champBadge: 'role'),
    );
  }
}
