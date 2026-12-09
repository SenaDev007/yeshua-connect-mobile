/// ⭐ V2.29.4 — JOURNAL D'AUDIT (natif, parité web).
///
/// Vue PARTAGÉE par le secrétariat et la trésorerie — exactement comme
/// le web (staff-space/journal-audit-view.tsx) : mêmes préfixes d'action
/// filtrés côté serveur (PREFIXES_AUDIT_SECRETARIAT /
/// PREFIXES_AUDIT_TRESORERIE), même pagination, mêmes champs
/// (action, userName, targetId, metadata, createdAt).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class JournalAuditScreen extends StatefulWidget {
  /// Préfixe API de l'espace (`/secretariat` ou `/tresorerie`).
  final String prefixeApi;
  final String titreModule;

  const JournalAuditScreen(
      {super.key, required this.prefixeApi, required this.titreModule});

  @override
  State<JournalAuditScreen> createState() => _JournalAuditScreenState();
}

class _JournalAuditScreenState extends State<JournalAuditScreen> {
  List<dynamic> _items = [];
  int _total = 0;
  bool _charge = true;
  String? _erreur;
  bool _peutPlus = false;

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
          .getJson('${widget.prefixeApi}/api/audit', queryParameters: {
        'limit': '50',
      });
      if (!mounted) return;
      setState(() {
        _items = (data?['items'] as List?) ?? const [];
        _total = (data?['total'] as num?)?.toInt() ?? 0;
        _peutPlus = _items.length < _total;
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
        _erreur = 'Impossible de charger le journal d\'audit.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule(widget.titreModule,
            sousTitre:
                'Traçabilité des actions de l\'espace ($_total entrées) — '
                'qui a fait quoi, quand.'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucune action enregistrée pour le moment.')
        else ...[
          for (final e in _items) _entree(e),
          if (_peutPlus)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: BOBouton('Charger plus', onPresser: _charger,
                    icone: Icons.unfold_more, secondaire: true),
              ),
            ),
        ],
      ],
    );
  }

  Widget _entree(dynamic e) {
    final action = '${e['action'] ?? '—'}';
    final meta = e['metadata'];
    return BOCarteListe(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.pourpre.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.history, size: 17, color: AppColors.pourpre),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(action,
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
                const SizedBox(height: 3),
                Text(
                    '${e['userName'] ?? 'Système'}'
                    '${e['targetId'] != null ? ' · cible ${e['targetId']}' : ''}'
                    ' · ${e['createdAt'] ?? '—'}',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.encreMoyen)),
                if (meta != null && meta.toString() != 'null') ...[
                  const SizedBox(height: 5),
                  Text(meta.toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.encreEteinte,
                          fontFamily: 'monospace')),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
