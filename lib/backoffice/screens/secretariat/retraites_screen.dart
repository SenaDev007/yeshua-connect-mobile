/// ⭐ V2.29.4 — MODULE « RETRAITES SPIRITUELLES » (natif, parité web).
///
/// Même source que /secretariat/retraites : GET
/// /secretariat/api/retraites?statut= → { items, total } — demandes de
/// retraite spirituelle soumises par les fidèles, à examiner
/// (V4.43 : les compteurs alimentent le badge de navigation).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class RetraitesSecretariatScreen extends StatefulWidget {
  const RetraitesSecretariatScreen({super.key});

  @override
  State<RetraitesSecretariatScreen> createState() =>
      _RetraitesSecretariatScreenState();
}

class _RetraitesSecretariatScreenState extends State<RetraitesSecretariatScreen> {
  String _statut = '';
  List<dynamic> _items = [];
  int _total = 0;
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
          .getJson('/secretariat/api/retraites', queryParameters: {
        if (_statut.isNotEmpty) 'statut': _statut,
      });
      if (!mounted) return;
      setState(() {
        _items = (data?['items'] as List?) ?? const [];
        _total = (data?['total'] as num?)?.toInt() ?? 0;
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
        _erreur = 'Impossible de charger les retraites.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Retraites spirituelles',
            sousTitre:
                'Demandes de retraite soumises par les fidèles ($_total) — '
                'examen et suivi.'),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            _puce('', 'Toutes'),
            _puce('SOUOMISE', 'Soumises'),
            _puce('EN_EXAMEN', 'En examen'),
            _puce('VALIDEE', 'Validées'),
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
        else if (_items.isEmpty)
          const BOVide('Aucune demande de retraite pour ce filtre.')
        else
          for (final r in _items)
            BOCarteListe(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                            '${r['name'] ?? r['requesterName'] ?? r['fidele'] ?? 'Fidèle'}',
                            style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.encre)),
                      ),
                      BOBadge('${r['status'] ?? r['statut'] ?? '—'}',
                          fond: AppColors.violetHalo.withValues(alpha: 0.12),
                          texteCouleur: AppColors.violetHalo),
                    ],
                  ),
                  if ((r['message'] as String?)?.isNotEmpty == true) ...[
                    const SizedBox(height: 5),
                    Text('${r['message']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.encreMoyen,
                            height: 1.45)),
                  ],
                  const SizedBox(height: 6),
                  Text('${r['createdAt'] ?? r['submittedAt'] ?? '—'}',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.encreMoyen)),
                ],
              ),
            ),
      ],
    );
  }

  Widget _puce(String valeur, String label) {
    final actif = _statut == valeur;
    return ChoiceChip(
      label: Text(label),
      selected: actif,
      onSelected: (_) {
        setState(() => _statut = valeur);
        _charger();
      },
      labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: actif ? Colors.white : AppColors.encreSecondaire),
      selectedColor: AppColors.violetHalo,
      backgroundColor: AppColors.carte,
      side: BorderSide(color: actif ? AppColors.violetHalo : AppColors.bordure),
      visualDensity: VisualDensity.compact,
    );
  }
}
