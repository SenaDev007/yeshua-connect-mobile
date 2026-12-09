/// ⭐ V2.29.4 — MODULES COMPTABLES DE LA TRÉSORERIE (natif, parité web).
///
/// Trois écrans du panel trésorerie, mêmes routes que le web :
///  · Journal des mouvements — GET /tresorerie/api/transactions
///    (filtres type/catégorie/devise/caisse/recherche → {items, total,
///    deviseAffichage, totaux{recettes, dépenses, parDevise}}) ;
///  · Donateurs — GET /tresorerie/api/donateurs
///    ({periode, totaux{nbDonateurs, nbDons, totalXof}, anonymes,
///    donateurs[]}) ;
///  · Situation de caisse — GET /tresorerie/api/caisses
///    (calculerSituationMulticaisse → {caisses[], coherent, soldes}).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

// ═══════════════════════════════════════════════════════════════════
//  JOURNAL DES MOUVEMENTS
// ═══════════════════════════════════════════════════════════════════

class TransactionsTresorerieScreen extends StatefulWidget {
  const TransactionsTresorerieScreen({super.key});

  @override
  State<TransactionsTresorerieScreen> createState() =>
      _TransactionsTresorerieScreenState();
}

class _TransactionsTresorerieScreenState
    extends State<TransactionsTresorerieScreen> {
  String _type = '';
  final _rechercheCtrl = TextEditingController();
  List<dynamic> _items = [];
  int _total = 0;
  String _deviseAffichage = '';
  num _recettes = 0;
  num _depenses = 0;
  bool _charge = true;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _rechercheCtrl.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    setState(() {
      _charge = true;
      _erreur = null;
    });
    try {
      final data = await ApiClient.instance
          .getJson('/tresorerie/api/transactions', queryParameters: {
        if (_type.isNotEmpty) 'type': _type,
        if (_rechercheCtrl.text.trim().isNotEmpty)
          'q': _rechercheCtrl.text.trim(),
        'limit': '100',
      });
      if (!mounted) return;
      setState(() {
        _items = (data?['items'] as List?) ?? const [];
        _total = (data?['total'] as num?)?.toInt() ?? 0;
        _deviseAffichage = '${data?['deviseAffichage'] ?? ''}';
        _recettes = (data?['totaux']?['recettes'] as num?) ?? 0;
        _depenses = (data?['totaux']?['depenses'] as num?) ?? 0;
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
        _erreur = 'Impossible de charger le journal des mouvements.';
        _charge = false;
      });
    }
  }

  String _fmt(num v) =>
      '${v.toStringAsFixed(_deviseAffichage == 'XOF' ? 0 : 2)}'
          .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ' ') +
      (_deviseAffichage.isEmpty ? '' : ' $_deviseAffichage');

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Journal des mouvements',
            sousTitre:
                'Toutes les recettes et dépenses ($_total) — filtres et '
                'totaux identiques à la page web.'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _rechercheCtrl,
                onSubmitted: (_) => _charger(),
                style:
                    const TextStyle(fontSize: 13.5, color: AppColors.encre),
                decoration: InputDecoration(
                  hintText: 'Rechercher…',
                  prefixIcon: const Icon(Icons.search, size: 19),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.carte,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide:
                          const BorderSide(color: AppColors.bordure)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: '', label: Text('Tous')),
                ButtonSegment(value: 'RECETTE', label: Text('Recettes')),
                ButtonSegment(value: 'DEPENSE', label: Text('Dépenses')),
              ],
              selected: {_type},
              onSelectionChanged: (s) {
                setState(() => _type = s.first);
                _charger();
              },
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.pourpre,
                selectedForegroundColor: Colors.white,
                backgroundColor: AppColors.carte,
                foregroundColor: AppColors.encreMoyen,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
                child: BOStat(
                    icone: Icons.south_west,
                    valeur: _fmt(_recettes),
                    libelle: 'Recettes (filtrées)',
                    couleur: const Color(0xFF15803D))),
            const SizedBox(width: 10),
            Expanded(
                child: BOStat(
                    icone: Icons.north_east,
                    valeur: _fmt(_depenses),
                    libelle: 'Dépenses (filtrées)',
                    couleur: AppColors.flamme)),
          ],
        ),
        const SizedBox(height: 12),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucun mouvement ne correspond à ces filtres.')
        else
          for (final t in _items) _mouvement(t),
      ],
    );
  }

  Widget _mouvement(dynamic t) {
    final recette = '${t['type'] ?? ''}'.toUpperCase() == 'RECETTE';
    final couleur = recette ? const Color(0xFF15803D) : AppColors.flamme;
    final montant = (t['amount'] as num?) ?? (t['montant'] as num?) ?? 0;
    return BOCarteListe(
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: couleur.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
                recette ? Icons.arrow_downward : Icons.arrow_upward,
                size: 17,
                color: couleur),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${t['description'] ?? t['libelle'] ?? '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.encre)),
                Text(
                    '${t['category'] ?? '—'}'
                    '${t['caisseNom'] != null ? ' · ${t['caisseNom']}' : ''}'
                    ' · ${t['date'] ?? t['createdAt'] ?? '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.encreMoyen)),
              ],
            ),
          ),
          Text('${recette ? '+' : '-'} ${(t['currency'] ?? '') == _deviseAffichage ? _fmt(montant) : '$montant ${t['currency'] ?? ''}'}',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: couleur)),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  DONATEURS
// ═══════════════════════════════════════════════════════════════════

class DonateursTresorerieScreen extends StatefulWidget {
  const DonateursTresorerieScreen({super.key});

  @override
  State<DonateursTresorerieScreen> createState() =>
      _DonateursTresorerieScreenState();
}

class _DonateursTresorerieScreenState extends State<DonateursTresorerieScreen> {
  Map<String, dynamic>? _data;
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
      final data =
          await ApiClient.instance.getJson('/tresorerie/api/donateurs');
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
        _erreur = 'Impossible de charger les donateurs.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final totaux = _data?['totaux'] as Map?;
    final donateurs = (_data?['donateurs'] as List?) ?? const [];
    final anonymes = _data?['anonymes'] as Map?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Donateurs',
            sousTitre:
                'Dons approuvés agrégés par donateur — période et totaux '
                'identiques à la page web.'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else ...[
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width > 700 ? 3 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              BOStat(
                  icone: Icons.people_outline,
                  valeur: '${totaux?['nbDonateurs'] ?? 0}',
                  libelle: 'Donateurs identifiables',
                  couleur: AppColors.pourpre),
              BOStat(
                  icone: Icons.favorite_outline,
                  valeur: '${totaux?['nbDons'] ?? 0}',
                  libelle: 'Dons approuvés',
                  couleur: AppColors.orFonce),
              BOStat(
                  icone: Icons.savings_outlined,
                  valeur: '${totaux?['totalXof'] ?? 0} XOF',
                  libelle: 'Total consolidé',
                  couleur: const Color(0xFF15803D)),
            ],
          ),
          const SizedBox(height: 14),
          BOCarte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Donateurs identifiables',
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
                const SizedBox(height: 10),
                if (donateurs.isEmpty)
                  const BOVide('Aucun donateur sur la période.')
                else
                  for (final d in donateurs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.person_outline,
                              size: 16, color: AppColors.pourpre),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                                '${d['name'] ?? d['donateur'] ?? '—'}'
                                ' (${d['nbDons'] ?? d['nb'] ?? 0} dons)',
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.encre)),
                          ),
                          Text('${d['totalXof'] ?? d['total'] ?? 0} XOF',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.pourpre)),
                        ],
                      ),
                    ),
                if (anonymes != null &&
                    ((anonymes['totalXof'] as num?) ?? 0) > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.visibility_off_outlined,
                            size: 15, color: AppColors.encreMoyen),
                        const SizedBox(width: 9),
                        const Expanded(
                          child: Text('Dons anonymes',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.encreMoyen)),
                        ),
                        Text('${anonymes['totalXof']} XOF',
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.encreMoyen)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  SITUATION DE CAISSE
// ═══════════════════════════════════════════════════════════════════

class CaisseTresorerieScreen extends StatefulWidget {
  const CaisseTresorerieScreen({super.key});

  @override
  State<CaisseTresorerieScreen> createState() => _CaisseTresorerieScreenState();
}

class _CaisseTresorerieScreenState extends State<CaisseTresorerieScreen> {
  Map<String, dynamic>? _data;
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
      final data = await ApiClient.instance.getJson('/tresorerie/api/caisses');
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
        _erreur = 'Impossible de charger la situation de caisse.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final caisses = (_data?['caisses'] as List?) ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Situation de caisse',
            sousTitre:
                'Solde de chaque caisse (multicaisse) — cohérence vérifiée '
                'contre le journal des mouvements.'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else ...[
          Row(
            children: [
              Expanded(
                  child: BOStat(
                      icone: Icons.account_balance_wallet_outlined,
                      valeur: '${_data?['soldeReel'] ?? 0}',
                      libelle: 'Solde réel toutes devises',
                      couleur: AppColors.pourpre)),
              const SizedBox(width: 10),
              Expanded(
                  child: BOStat(
                      icone: Icons.rule_outlined,
                      valeur:
                          _data?['coherent'] == true ? 'OK' : 'Écart',
                      libelle: 'Cohérence multicaisse',
                      detail:
                          'non affecté ${_data?['soldeNonAffecte'] ?? 0}',
                      couleur: _data?['coherent'] == true
                          ? const Color(0xFF15803D)
                          : AppColors.flamme)),
            ],
          ),
          const SizedBox(height: 14),
          BOCarte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Caisses',
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
                const SizedBox(height: 10),
                if (caisses.isEmpty)
                  const BOVide('Aucune caisse enregistrée.')
                else
                  for (final c in caisses)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(
                              c['isActive'] == true
                                  ? Icons.savings_outlined
                                  : Icons.savings_outlined,
                              size: 17,
                              color: c['isActive'] == true
                                  ? AppColors.orFonce
                                  : AppColors.encreEteinte),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                                '${c['name'] ?? '—'} '
                                '(${c['currency'] ?? c['devise'] ?? '?'})',
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.encre)),
                          ),
                          Text('${c['solde'] ?? 0}',
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.pourpre)),
                          const SizedBox(width: 7),
                          if (c['isActive'] != true)
                            const BOBadge('inactive',
                                fond: Color(0x268A8378),
                                texteCouleur: AppColors.encreMoyen),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
