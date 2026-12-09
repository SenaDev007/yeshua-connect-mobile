/// ⭐ V2.29.4 — TABLEAU DE BORD DE LA TRÉSORERIE (natif, parité web).
///
/// Même source que `/tresorerie/dashboard` : GET
/// /tresorerie/api/stats?devise=EUR|XOF|USD → totaux recettes/dépenses/
/// solde, détail natif par devise, situation multicaisse, mois courant,
/// série 6 mois et derniers mouvements.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class TableauBordTresorerie extends StatefulWidget {
  const TableauBordTresorerie({super.key});

  @override
  State<TableauBordTresorerie> createState() => _TableauBordTresorerieState();
}

class _TableauBordTresorerieState extends State<TableauBordTresorerie> {
  static const _devises = ['EUR', 'XOF', 'USD'];

  String _devise = 'EUR';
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
      final data = await ApiClient.instance
          .getJson('/tresorerie/api/stats', queryParameters: {'devise': _devise});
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
        _erreur = 'Impossible de charger les statistiques financières.';
        _charge = false;
      });
    }
  }

  num _num(Map? parent, String chemin) {
    dynamic v = parent;
    for (final c in chemin.split('.')) {
      if (v is! Map) return 0;
      v = v[c];
    }
    return (v is num) ? v : 0;
  }

  String _fmt(num v) {
    final negatif = v < 0;
    final abs = v.abs();
    final decimales = _devise == 'XOF' ? 0 : 2;
    final s = abs.toStringAsFixed(decimales);
    return '${negatif ? '-' : ''}${_devise == 'XOF' ? '' : ''}${s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ' ')} $_devise';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Tableau de bord',
            sousTitre:
                'Situation financière consolidée — hautement confidentielle.',
            actions: [
              SegmentedButton<String>(
                segments: [
                  for (final d in _devises)
                    ButtonSegment(value: d, label: Text(d)),
                ],
                selected: {_devise},
                onSelectionChanged: (s) {
                  setState(() => _devise = s.first);
                  _charger();
                },
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.pourpre,
                  selectedForegroundColor: Colors.white,
                  backgroundColor: AppColors.carte,
                  foregroundColor: AppColors.encreMoyen,
                ),
              ),
            ]),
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
                  icone: Icons.south_west,
                  valeur: _fmt(_num(_stats, 'total.recettes')),
                  libelle: 'Recettes (total)',
                  couleur: const Color(0xFF15803D)),
              BOStat(
                  icone: Icons.north_east,
                  valeur: _fmt(_num(_stats, 'total.depenses')),
                  libelle: 'Dépenses (total)',
                  couleur: AppColors.flamme),
              BOStat(
                  icone: Icons.account_balance_wallet_outlined,
                  valeur: _fmt(_num(_stats, 'total.solde')),
                  libelle: 'Solde consolidé',
                  detail:
                      '${_num(_stats, 'total.nbMouvements').toInt()} mouvements',
                  couleur: AppColors.pourpre),
            ],
          ),
          const SizedBox(height: 14),
          BOCarte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Situation multicaisse',
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.encre)),
                    ),
                    BOBadge(
                        _num(_stats, 'multicaisse.coherent') >= 1
                            ? 'Coherent'
                            : 'Écart détecté',
                        fond: _num(_stats, 'multicaisse.coherent') >= 1
                            ? const Color(0xFF15803D).withValues(alpha: 0.12)
                            : AppColors.flamme.withValues(alpha: 0.14),
                        texteCouleur: _num(_stats, 'multicaisse.coherent') >= 1
                            ? const Color(0xFF166534)
                            : AppColors.flammeFonce),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                    'Solde réel toutes devises : '
                    '${_fmt(_num(_stats, 'multicaisse.soldeReel'))} — '
                    'non affecté : ${_fmt(_num(_stats, 'multicaisse.soldeNonAffecte'))}',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.encreMoyen)),
                const SizedBox(height: 10),
                ..._caisses(),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _DerniersMouvements(liste: _stats!['dernieres']),
        ],
      ],
    );
  }

  Iterable<Widget> _caisses() sync* {
    final caisses = _stats?['multicaisse']?['caisses'];
    if (caisses is! List || caisses.isEmpty) {
      yield const BOVide('Aucune caisse enregistrée.');
      return;
    }
    for (final c in caisses) {
      final actif = c['isActive'] == true;
      yield Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Icon(
                actif
                    ? Icons.savings_outlined
                    : Icons.savings_outlined,
                size: 17,
                color: actif ? AppColors.orFonce : AppColors.encreEteinte),
            const SizedBox(width: 9),
            Expanded(
              child: Text('${c['name'] ?? '—'} (${c['devise'] ?? '?'})',
                  style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.encre)),
            ),
            Text(_fmt((c['soldeConverti'] as num?) ?? 0),
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.pourpre)),
            if (!actif) ...[
              const SizedBox(width: 7),
              const BOBadge('inactive',
                  fond: Color(0x268A8378),
                  texteCouleur: AppColors.encreMoyen),
            ],
          ],
        ),
      );
    }
  }
}

/// Derniers mouvements (même liste que le dashboard web).
class _DerniersMouvements extends StatelessWidget {
  final dynamic liste;
  const _DerniersMouvements({this.liste});

  @override
  Widget build(BuildContext context) {
    final items = (liste is List) ? liste as List : const [];
    return BOCarte(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Derniers mouvements',
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          const SizedBox(height: 10),
          if (items.isEmpty)
            const BOVide('Aucun mouvement enregistré.')
          else
            for (final m in items.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  children: [
                    Icon(
                        '${m['type'] ?? m['sens'] ?? ''}'.toLowerCase() ==
                                'recette'
                            ? Icons.arrow_downward
                            : Icons.arrow_upward,
                        size: 15,
                        color:
                            '${m['type'] ?? m['sens'] ?? ''}'.toLowerCase() ==
                                    'recette'
                                ? const Color(0xFF15803D)
                                : AppColors.flamme),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text('${m['libelle'] ?? m['description'] ?? '—'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13.5, color: AppColors.encre)),
                    ),
                    Text('${m['montant'] ?? ''} ${m['devise'] ?? ''}',
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.pourpre)),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
