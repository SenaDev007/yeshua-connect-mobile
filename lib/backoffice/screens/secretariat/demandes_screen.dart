/// ⭐ V2.29.4 — MODULE « DEMANDES DE RENCONTRE » (natif, parité web).
///
/// Même source que /secretariat/demandes : GET
/// /secretariat/api/demandes?statut=&servant=&urgence=&q=&limit=&offset=
/// → { items, total }. Filtres par statut (RECUE/TRANSMISE/VALIDEE/
/// TRAITEE/ARCHIVEE — mêmes libellés/couleurs que constants.ts),
/// urgence (normale/urgente) et recherche. Le détail s'ouvre en modal
/// (comme la page web).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

/// Mêmes libellés et couleurs que DEMANDE_STATUTS (constants.ts).
const Map<String, (String, Color)> _statuts = {
  'RECUE': ('Reçue', AppColors.orFonce),
  'TRANSMISE': ('Transmise', Color(0xFF3F5039)),
  'VALIDEE': ('Validée', Color(0xFF166534)),
  'TRAITEE': ('Traitée', AppColors.pourpre),
  'ARCHIVEE': ('Archivée', AppColors.encreMoyen),
};

class DemandesSecretariatScreen extends StatefulWidget {
  const DemandesSecretariatScreen({super.key});

  @override
  State<DemandesSecretariatScreen> createState() =>
      _DemandesSecretariatScreenState();
}

class _DemandesSecretariatScreenState extends State<DemandesSecretariatScreen> {
  String _statut = '';
  String _urgence = '';
  final _rechercheCtrl = TextEditingController();
  List<dynamic> _items = [];
  int _total = 0;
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
          .getJson('/secretariat/api/demandes', queryParameters: {
        if (_statut.isNotEmpty) 'statut': _statut,
        if (_urgence.isNotEmpty) 'urgence': _urgence,
        if (_rechercheCtrl.text.trim().isNotEmpty) 'q': _rechercheCtrl.text.trim(),
        'limit': '100',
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
        _erreur = 'Impossible de charger les demandes.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Demandes de rencontre',
            sousTitre:
                'Déposées depuis le site public — examen, transmission aux '
                'serviteurs et suivi ($_total au total).'),
        // ── Recherche (même filtre que le web : nom, objet, contact) ──
        TextField(
          controller: _rechercheCtrl,
          onSubmitted: (_) => _charger(),
          style: const TextStyle(fontSize: 13.5, color: AppColors.encre),
          decoration: InputDecoration(
            hintText: 'Rechercher (nom, objet, contact)…',
            prefixIcon: const Icon(Icons.search, size: 19),
            isDense: true,
            filled: true,
            fillColor: AppColors.carte,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: const BorderSide(color: AppColors.bordure)),
          ),
        ),
        const SizedBox(height: 10),
        // ── Filtres statut (chips — mêmes couleurs que les badges web) ──
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            _puce('', 'Toutes'),
            for (final e in _statuts.entries)
              _puce(e.key, e.value.$1, couleur: e.value.$2),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          children: [
            _puceUrgence('', 'Urgence : toutes'),
            _puceUrgence('normale', 'Normale'),
            _puceUrgence('urgente', 'Urgente'),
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
          const BOVide('Aucune demande ne correspond à ces filtres.')
        else
          for (final d in _items) _carteDemande(d),
      ],
    );
  }

  Widget _puce(String valeur, String label, {Color? couleur}) {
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
          color: actif
              ? Colors.white
              : (couleur ?? AppColors.encreSecondaire)),
      selectedColor: couleur ?? AppColors.pourpre,
      backgroundColor: AppColors.carte,
      side: BorderSide(
          color: actif
              ? (couleur ?? AppColors.pourpre)
              : AppColors.bordure),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _puceUrgence(String valeur, String label) {
    final actif = _urgence == valeur;
    final couleur =
        valeur == 'urgente' ? AppColors.flammeFonce : AppColors.encreMoyen;
    return ChoiceChip(
      label: Text(label),
      selected: actif,
      onSelected: (_) {
        setState(() => _urgence = valeur);
        _charger();
      },
      labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: actif ? Colors.white : couleur),
      selectedColor: couleur,
      backgroundColor: AppColors.carte,
      side: BorderSide(color: actif ? couleur : AppColors.bordure),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _carteDemande(dynamic d) {
    final statut = '${d['status'] ?? ''}';
    final (libelle, couleur) =
        _statuts[statut] ?? (statut.isEmpty ? '—' : statut, AppColors.encreMoyen);
    final urgente = '${d['urgency'] ?? ''}' == 'urgente';
    return BOCarteListe(
      onTap: () => _ouvrirDetail(d),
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
              if (urgente) ...[
                BOBadge('URGENTE',
                    fond: AppColors.flamme.withValues(alpha: 0.15),
                    texteCouleur: AppColors.flammeFonce),
                const SizedBox(width: 6),
              ],
              BOBadge(libelle,
                  fond: couleur.withValues(alpha: 0.12),
                  texteCouleur: couleur),
            ],
          ),
          if ((d['subject'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 5),
            Text('${d['subject']}',
                style: const TextStyle(
                    fontSize: 13, color: AppColors.encre, height: 1.4)),
          ],
          const SizedBox(height: 6),
          Text(
              '${d['servantCode'] == 'kongo' ? 'Pasteur Kongo' : d['servantCode'] == 'afrika' ? 'Sœur Afrika' : 'Serviteur à désigner'}'
              ' · ${d['country'] ?? d['pays'] ?? '—'}'
              '${d['trackingCode'] != null ? ' · ${d['trackingCode']}' : ''}',
              style: const TextStyle(
                  fontSize: 11.5, color: AppColors.encreMoyen)),
        ],
      ),
    );
  }

  void _ouvrirDetail(dynamic d) {
    afficherModalBO(
      context,
      Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${d['requesterName'] ?? '—'}',
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.encre)),
            const SizedBox(height: 4),
            Text('${d['subject'] ?? '—'}',
                style: const TextStyle(
                    fontSize: 13.5, color: AppColors.encreMoyen)),
            const SizedBox(height: 14),
            for (final e in <(String, String)>[
              ('Statut', '${_statuts[d['status']]?.$1 ?? d['status'] ?? '—'}'),
              ('Urgence', '${d['urgency'] == 'urgente' ? 'Urgente' : 'Normale'}'),
              ('Contact', '${d['contact'] ?? '—'}'),
              ('Serviteur',
                  d['servantCode'] == 'kongo'
                      ? 'Pasteur Kongo'
                      : d['servantCode'] == 'afrika'
                          ? 'Sœur Afrika'
                          : 'À désigner'),
              ('Pays / ville',
                  '${d['country'] ?? d['pays'] ?? '—'}'
                  '${(d['city'] ?? d['ville']) != null ? ' · ${d['city'] ?? d['ville']}' : ''}'),
              ('Code de suivi', '${d['trackingCode'] ?? '—'}'),
              ('Déposée le', '${d['createdAt'] ?? '—'}'),
            ]) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 118,
                    child: Text(e.$1,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.encreSecondaire)),
                  ),
                  Expanded(
                    child: Text(e.$2,
                        style: const TextStyle(
                            fontSize: 13, color: AppColors.encre)),
                  ),
                ],
              ),
              const SizedBox(height: 7),
            ],
            if ((d['message'] as String?)?.isNotEmpty == true) ...[
              const SizedBox(height: 10),
              const Text('Message',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.encreSecondaire)),
              const SizedBox(height: 4),
              Text('${d['message']}',
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.encre, height: 1.5)),
            ],
          ],
        ),
      ),
      titre: 'Demande de rencontre',
    );
  }
}
