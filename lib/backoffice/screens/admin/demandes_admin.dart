/// ⭐ V2.29.4 — MODULE « DEMANDES REÇUES » DU BACK-OFFICE (natif, web).
///
/// Même source que /admin/demandes : GET /admin/api/demandes
/// (?servant=kongo|afrika) → { items, enAttente, validees } — les
/// demandes TRANSMISES par la secrétaire, que chaque serviteur valide
/// (V3.74 : validation → notification, code serviteur par nom).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class DemandesAdminScreen extends StatefulWidget {
  const DemandesAdminScreen({super.key});

  @override
  State<DemandesAdminScreen> createState() => _DemandesAdminScreenState();
}

class _DemandesAdminScreenState extends State<DemandesAdminScreen> {
  String _servant = '';
  Map<String, dynamic>? _data;
  bool _charge = true;
  String? _erreur;
  String? _actionEnCours;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  /// ⭐ V2.29.8 — actions du web (page /admin/demandes) :
  /// PATCH /admin/api/demandes/[id] { action: 'valider' | 'traiter' } —
  /// valider notifie le fidèle (courriel V3.74), traiter clôt la demande.
  Future<void> _action(Map<String, dynamic> demande, String action) async {
    setState(() => _actionEnCours = '$action:${demande['id']}');
    try {
      await ApiClient.instance
          .patchJson('/admin/api/demandes/${demande['id']}', body: {
        'action': action,
      });
      if (!mounted) return;
      setState(() => _actionEnCours = null);
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _actionEnCours = null;
        _erreur = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _actionEnCours = null;
        _erreur = 'Action impossible — vérifiez votre connexion.';
      });
    }
  }

  Future<void> _charger() async {
    setState(() {
      _charge = true;
      _erreur = null;
    });
    try {
      final data = await ApiClient.instance
          .getJson('/admin/api/demandes', queryParameters: {
        if (_servant.isNotEmpty) 'servant': _servant,
      });
      if (!mounted) return;
      setState(() {
        _data = data is Map ? Map<String, dynamic>.from(data) : null;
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
        _erreur = 'Impossible de charger les demandes reçues.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = (_data?['items'] as List?) ?? const [];
    final enAttente = (_data?['enAttente'] as num?)?.toInt() ?? 0;
    final validees = (_data?['validees'] as num?)?.toInt() ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Demandes reçues',
            sousTitre:
                'Demandes transmises par la secrétaire — validation et '
                'notification au fidèle (V3.74).'),
        Row(
          children: [
            Expanded(
                child: BOStat(
                    icone: Icons.hourglass_top,
                    valeur: '$enAttente',
                    libelle: 'En attente de validation',
                    couleur: AppColors.orFonce)),
            const SizedBox(width: 10),
            Expanded(
                child: BOStat(
                    icone: Icons.verified_outlined,
                    valeur: '$validees',
                    libelle: 'Validées',
                    couleur: const Color(0xFF15803D))),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          children: [
            _puce('', 'Tous les serviteurs'),
            _puce('kongo', 'Pasteur Kongo'),
            _puce('afrika', 'Sœur Afrika'),
          ],
        ),
        const SizedBox(height: 14),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (items.isEmpty)
          const BOVide('Aucune demande transmise pour ce filtre.')
        else
          for (final d in items)
            BOCarteListe(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('${d['requesterName'] ?? '—'}',
                            style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.encre)),
                      ),
                      BOBadge(
                          '${d['status'] ?? '—'}',
                          fond: '${d['status'] ?? ''}' == 'VALIDEE'
                              ? const Color(0xFF15803D).withValues(alpha: 0.12)
                              : AppColors.or.withValues(alpha: 0.14),
                          texteCouleur: '${d['status'] ?? ''}' == 'VALIDEE'
                              ? const Color(0xFF166534)
                              : AppColors.orFonce),
                    ],
                  ),
                  if ((d['subject'] as String?)?.isNotEmpty == true) ...[
                    const SizedBox(height: 5),
                    Text('${d['subject']}',
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.encre)),
                  ],
                  const SizedBox(height: 6),
                  Text(
                      '${d['servantCode'] == 'kongo' ? 'Pasteur Kongo' : d['servantCode'] == 'afrika' ? 'Sœur Afrika' : '—'}'
                      ' · ${d['createdAt'] ?? '—'}',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.encreMoyen)),
                  // ⭐ V2.29.8 — mêmes actions que le web : Valider une
                  // demande TRANSMISE, Traiter une demande VALIDÉE.
                  '${d['status'] ?? ''}' == 'TRANSMISE' ||
                          '${d['status'] ?? ''}' == 'VALIDEE'
                      ? Padding(
                          padding: const EdgeInsets.only(top: 9),
                          child: Row(
                            children: [
                              if ('${d['status'] ?? ''}' == 'TRANSMISE')
                                Expanded(
                                  child: BOBouton('Valider',
                                      onPresser: _actionEnCours == null
                                          ? () => _action(d, 'valider')
                                          : null,
                                      icone: Icons.verified_outlined),
                                ),
                              if ('${d['status'] ?? ''}' == 'VALIDEE') ...[
                                Expanded(
                                  child: BOBouton('Marquer traitée',
                                      onPresser: _actionEnCours == null
                                          ? () => _action(d, 'traiter')
                                          : null,
                                      icone: Icons.task_alt,
                                      secondaire: true),
                                ),
                              ],
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ],
              ),
            ),
      ],
    );
  }

  Widget _puce(String valeur, String label) {
    final actif = _servant == valeur;
    return ChoiceChip(
      label: Text(label),
      selected: actif,
      onSelected: (_) {
        setState(() => _servant = valeur);
        _charger();
      },
      labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: actif ? Colors.white : AppColors.encreSecondaire),
      selectedColor: AppColors.pourpre,
      backgroundColor: AppColors.carte,
      side: BorderSide(color: actif ? AppColors.pourpre : AppColors.bordure),
      visualDensity: VisualDensity.compact,
    );
  }
}
