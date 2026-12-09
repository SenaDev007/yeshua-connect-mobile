/// ⭐ V2.29.4 — TABLEAU DE BORD DU BACK-OFFICE (natif, parité web).
///
/// Le dashboard web (/admin/dashboard) est rendu SERVEUR : compteurs
/// Prisma directs. En natif, les mêmes compteurs sont dérivés des routes
/// CRUD génériques du back-office (GET /admin/api/<entité> — le pool les
/// route vers le serveur qui les sert), puis les dernières entrées sont
/// affichées comme sur le web (témoignages récents, demandes récentes,
/// prochains lives).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class TableauBordAdmin extends StatefulWidget {
  const TableauBordAdmin({super.key});

  @override
  State<TableauBordAdmin> createState() => _TableauBordAdminState();
}

class _TableauBordAdminState extends State<TableauBordAdmin> {
  final Map<String, List<dynamic>> _listes = {};
  bool _charge = true;
  String? _erreur;

  /// Les entités du dashboard web (même ensemble que getStats() serveur).
  static const _entites = [
    'servants',
    'biographies',
    'testimonies',
    'teachings',
    'videos',
    'channels',
    'donations',
    'lives',
    'users',
    'intercessionrequests',
    'heroes',
  ];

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
      for (final entite in _entites) {
        final data = await ApiClient.instance.getJson('/admin/api/$entite');
        if (!mounted) return;
        _listes[entite] = (data is List) ? data : const [];
      }
      if (!mounted) return;
      setState(() => _charge = false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _erreur = e.message;
        _charge = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _erreur = 'Impossible de charger les statistiques.';
        _charge = false;
      });
    }
  }

  int _n(String entite) => _listes[entite]?.length ?? 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Dashboard',
            sousTitre:
                'Vue d\'ensemble du ministère — contenu, médias, communauté.'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else ...[
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width > 700 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              BOStat(
                  icone: Icons.groups_2_outlined,
                  valeur: '${_n('servants')}',
                  libelle: 'Serviteurs',
                  couleur: AppColors.pourpre),
              BOStat(
                  icone: Icons.menu_book_outlined,
                  valeur: '${_n('biographies')}',
                  libelle: 'Biographies',
                  couleur: AppColors.violetRoyal),
              BOStat(
                  icone: Icons.format_quote_outlined,
                  valeur: '${_n('testimonies')}',
                  libelle: 'Témoignages',
                  couleur: AppColors.orFonce),
              BOStat(
                  icone: Icons.local_library_outlined,
                  valeur: '${_n('teachings')}',
                  libelle: 'Enseignements',
                  couleur: AppColors.violetHalo),
              BOStat(
                  icone: Icons.videocam_outlined,
                  valeur: '${_n('videos')}',
                  libelle: 'Vidéos',
                  couleur: AppColors.flamme),
              BOStat(
                  icone: Icons.radio_outlined,
                  valeur: '${_n('lives')}',
                  libelle: 'Lives',
                  couleur: const Color(0xFFB91C1C)),
              BOStat(
                  icone: Icons.volunteer_activism_outlined,
                  valeur: '${_n('donations')}',
                  libelle: 'Dons',
                  couleur: const Color(0xFF15803D)),
              BOStat(
                  icone: Icons.forum_outlined,
                  valeur: '${_n('channels')}',
                  libelle: 'Canaux',
                  couleur: AppColors.pourpreClair),
              BOStat(
                  icone: Icons.manage_accounts_outlined,
                  valeur: '${_n('users')}',
                  libelle: 'Utilisateurs',
                  couleur: AppColors.violetRoyal),
              BOStat(
                  icone: Icons.self_improvement,
                  valeur: '${_n('intercessionrequests')}',
                  libelle: 'Intercession',
                  couleur: AppColors.orFonce),
              BOStat(
                  icone: Icons.image_outlined,
                  valeur: '${_n('heroes')}',
                  libelle: 'Sections Hero',
                  couleur: AppColors.pourpre),
            ],
          ),
          const SizedBox(height: 16),
          _Recents('Derniers témoignages', _listes['testimonies'] ?? const []),
          const SizedBox(height: 12),
          _Recents('Prochains lives', _listes['lives'] ?? const []),
        ],
      ],
    );
  }
}

/// Liste « derniers éléments » (même section que le dashboard web).
class _Recents extends StatelessWidget {
  final String titre;
  final List<dynamic> liste;

  const _Recents(this.titre, this.liste);

  @override
  Widget build(BuildContext context) {
    return BOCarte(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titre,
              style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          const SizedBox(height: 10),
          if (liste.isEmpty)
            const BOVide('Aucun élément pour le moment.')
          else
            for (final e in liste.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  children: [
                    const Icon(Icons.chevron_right,
                        size: 15, color: AppColors.orFonce),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                          '${e['title'] ?? e['titre'] ?? e['name'] ?? '—'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13.5, color: AppColors.encre)),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
