/// ⭐ V2.29.4 — MODULE « ANNONCES » DU SECRÉTARIAT (natif, parité web).
///
/// Même source que /secretariat/annonces : GET /secretariat/api/annonces
/// (handler partagé staff-space/annonces-api.ts) — annonces du ministère
/// avec titre, contenu, catégorie, état publié/planifié. La vue est la
/// MÊME que le module Annonces du back-office (composant partagé du web).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class AnnoncesSecretariatScreen extends StatefulWidget {
  /// Préfixe API de l'espace : /secretariat (module Annonces du
  /// secrétariat) ou /admin (module Annonces du back-office) — la vue est
  /// PARTAGÉE côté web (annonces-view.tsx), les deux espaces gèrent les
  /// MÊMES annonces du ministère.
  final String prefixeApi;

  const AnnoncesSecretariatScreen({super.key, this.prefixeApi = '/secretariat'});

  @override
  State<AnnoncesSecretariatScreen> createState() =>
      _AnnoncesSecretariatScreenState();
}

class _AnnoncesSecretariatScreenState extends State<AnnoncesSecretariatScreen> {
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
      final data =
          await ApiClient.instance.getJson('${widget.prefixeApi}/api/annonces');
      if (!mounted) return;
      // Le handler partagé renvoie soit une liste, soit {items, total}.
      if (data is List) {
        _items = data;
        _total = data.length;
      } else if (data is Map) {
        _items = (data['items'] as List?) ?? const [];
        _total = (data['total'] as num?)?.toInt() ?? _items.length;
      }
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
        _erreur = 'Impossible de charger les annonces.';
        _charge = false;
      });
    }
  }

  /// ⭐ V2.29.8 — MÊMES ACTIONS que annonces-view.tsx (vue partagée du
  /// web) : PATCH { isPublished } pour publier/dépublier, PATCH
  /// { relayYeshua: true } pour relayer dans Yeshua Connect (V3.36),
  /// DELETE pour retirer l'annonce.
  Future<void> _action(Map<String, dynamic> a, String action) async {
    final base = '${widget.prefixeApi}/api/annonces/${a['id']}';
    try {
      if (action == 'publier') {
        await ApiClient.instance
            .patchJson(base, body: {'isPublished': !(a['isPublished'] == true)});
      } else if (action == 'relayer') {
        await ApiClient.instance
            .patchJson(base, body: {'relayYeshua': true});
      } else {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.carte,
            title: const Text('Supprimer cette annonce ?',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.encre)),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child:
                      Text('Annuler', style: TextStyle(color: AppColors.encreMoyen))),
              FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.flamme),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Supprimer')),
            ],
          ),
        );
        if (ok != true) return;
        await ApiClient.instance.deleteJson(base);
      }
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Action impossible — vérifiez votre connexion.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Annonces',
            sousTitre:
                'Annonces du ministère ($_total) — publiées et planifiées, '
                'les mêmes que le back-office (vue partagée).'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucune annonce pour le moment.')
        else
          for (final a in _items) _carteAnnonce(a),
      ],
    );
  }

  Widget _carteAnnonce(dynamic a) {
    final publiee = a['isPublished'] == true || a['published'] == true;
    final item = Map<String, dynamic>.from(a);
    return BOCarteListe(
      onTap: () => _ouvrirDetail(a),
      actions: [
        BOAction(publiee ? 'Dépublier' : 'Publier',
            icone: Icons.publish_outlined,
            couleur: const Color(0xFF166534),
            onPresser: () => _action(item, 'publier')),
        BOAction('Relayer (Yeshua Connect)',
            icone: Icons.campaign_outlined,
            couleur: AppColors.pourpre,
            onPresser: () => _action(item, 'relayer')),
        BOAction('Supprimer',
            icone: Icons.delete_outline,
            couleur: AppColors.flammeFonce,
            onPresser: () => _action(item, 'supprimer')),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${a['title'] ?? a['titre'] ?? '—'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
              ),
              BOBadge(publiee ? 'Publiée' : 'Planifiée',
                  fond: publiee
                      ? const Color(0xFF15803D).withValues(alpha: 0.12)
                      : AppColors.or.withValues(alpha: 0.14),
                  texteCouleur: publiee
                      ? const Color(0xFF166534)
                      : AppColors.orFonce),
            ],
          ),
          if ((a['content'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 5),
            Text('${a['content']}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.encreMoyen, height: 1.45)),
          ],
          const SizedBox(height: 6),
          Text('${a['category'] ?? '—'}',
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.encreMoyen)),
        ],
      ),
    );
  }

  void _ouvrirDetail(dynamic a) {
    final publiee = a['isPublished'] == true || a['published'] == true;
    afficherModalBO(
      context,
      Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${a['title'] ?? a['titre'] ?? '—'}',
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.encre)),
            const SizedBox(height: 6),
            BOBadge(publiee ? 'Publiée' : 'Planifiée'),
            const SizedBox(height: 14),
            if ((a['content'] as String?)?.isNotEmpty == true)
              Text('${a['content']}',
                  style: const TextStyle(
                      fontSize: 13.5, color: AppColors.encre, height: 1.55)),
            const SizedBox(height: 12),
            Text('Catégorie : ${a['category'] ?? '—'}',
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.encreMoyen)),
            if (a['publishedAt'] != null)
              Text('Publié le : ${a['publishedAt']}',
                  style: const TextStyle(
                      fontSize: 12.5, color: AppColors.encreMoyen)),
            if (a['publishAt'] != null)
              Text('Planifiée pour : ${a['publishAt']}',
                  style: const TextStyle(
                      fontSize: 12.5, color: AppColors.encreMoyen)),
          ],
        ),
      ),
      titre: 'Annonce du ministère',
    );
  }
}
