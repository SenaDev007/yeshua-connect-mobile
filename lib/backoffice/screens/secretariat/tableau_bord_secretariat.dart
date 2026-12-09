/// ⭐ V2.29.4 — TABLEAU DE BORD DU SECRÉTARIAT (natif, parité web).
///
/// Même source de données que la page web `/secretariat/dashboard` :
/// GET /secretariat/api/stats → compteurs des demandes par statut,
/// annonces publiées/brouillons, retraites soumises/en examen, et les
/// dernières demandes / annonces.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class TableauBordSecretariat extends StatefulWidget {
  const TableauBordSecretariat({super.key});

  @override
  State<TableauBordSecretariat> createState() => _TableauBordSecretariatState();
}

class _TableauBordSecretariatState extends State<TableauBordSecretariat> {
  Map<String, dynamic>? _stats;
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
      final data = await ApiClient.instance.getJson('/secretariat/api/stats');
      if (!mounted) return;
      setState(() {
        _stats = data is Map ? Map<String, dynamic>.from(data) : null;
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
        _erreur = 'Impossible de charger les statistiques.';
        _charge = false;
      });
    }
  }

  int _n(Map? parent, String cle, [String? sousCle]) {
    if (parent == null) return 0;
    final v = sousCle == null ? parent[cle] : (parent[cle] as Map?)?[sousCle];
    return (v is num) ? v.toInt() : 0;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Tableau de bord',
            sousTitre:
                'Vue d\'ensemble du secrétariat — demandes de rencontre, '
                'annonces et retraites spirituelles.'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_stats != null) ...[
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width > 700 ? 3 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              BOStat(
                  icone: Icons.inbox_outlined,
                  valeur: '${_n(_stats, 'demandes', 'recues')}',
                  libelle: 'Demandes reçues',
                  detail: '${_n(_stats, 'demandes', 'urgentesAttente')} urgentes',
                  couleur: AppColors.flamme),
              BOStat(
                  icone: Icons.outgoing_mail,
                  valeur: '${_n(_stats, 'demandes', 'transmises')}',
                  libelle: 'Transmises aux serviteurs',
                  couleur: AppColors.violetRoyal),
              BOStat(
                  icone: Icons.verified_outlined,
                  valeur: '${_n(_stats, 'demandes', 'validees')}',
                  libelle: 'Validées',
                  couleur: const Color(0xFF15803D)),
              BOStat(
                  icone: Icons.task_alt_outlined,
                  valeur: '${_n(_stats, 'demandes', 'traitees')}',
                  libelle: 'Traitées',
                  couleur: AppColors.pourpre),
              BOStat(
                  icone: Icons.campaign_outlined,
                  valeur: '${_n(_stats, 'annonces', 'publiees')}',
                  libelle: 'Annonces publiées',
                  detail: '${_n(_stats, 'annonces', 'brouillons')} brouillons',
                  couleur: AppColors.orFonce),
              BOStat(
                  icone: Icons.self_improvement,
                  valeur: '${_n(_stats, 'retraites', 'soumises')}',
                  libelle: 'Retraites soumises',
                  detail: '${_n(_stats, 'retraites', 'enExamen')} en examen',
                  couleur: AppColors.violetHalo),
            ],
          ),
          const SizedBox(height: 18),
          _DernieresDemandes(liste: _stats!['dernieresDemandes']),
          const SizedBox(height: 14),
          _DernieresAnnonces(liste: _stats!['dernieresAnnonces']),
        ],
      ],
    );
  }
}

/// Les dernières demandes reçues (même liste que le dashboard web).
class _DernieresDemandes extends StatelessWidget {
  final dynamic liste;
  const _DernieresDemandes({this.liste});

  @override
  Widget build(BuildContext context) {
    final items = (liste is List) ? liste as List : const [];
    return BOCarte(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Dernières demandes de rencontre',
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          const SizedBox(height: 10),
          if (items.isEmpty)
            const BOVide('Aucune demande pour le moment.')
          else
            for (final d in items.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${d['requesterName'] ?? '—'}',
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.encre)),
                          if ((d['subject'] as String?)?.isNotEmpty == true)
                            Text('${d['subject']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.encreMoyen)),
                        ],
                      ),
                    ),
                    BOBadge(
                        '${d['status'] ?? '—'}',
                        fond: (d['status'] == 'RECUE')
                            ? AppColors.flamme.withValues(alpha: 0.12)
                            : AppColors.pourpre.withValues(alpha: 0.10),
                        texteCouleur: (d['status'] == 'RECUE')
                            ? AppColors.flammeFonce
                            : AppColors.pourpre),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Les dernières annonces (même liste que le dashboard web).
class _DernieresAnnonces extends StatelessWidget {
  final dynamic liste;
  const _DernieresAnnonces({this.liste});

  @override
  Widget build(BuildContext context) {
    final items = (liste is List) ? liste as List : const [];
    return BOCarte(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Dernières annonces',
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          const SizedBox(height: 10),
          if (items.isEmpty)
            const BOVide('Aucune annonce pour le moment.')
          else
            for (final a in items.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('${a['titre'] ?? a['title'] ?? '—'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.encre)),
                    ),
                    BOBadge('${a['status'] ?? a['statut'] ?? '—'}'),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
