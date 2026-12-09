/// ⭐ V2.29.7 — STOCKAGE GITHUB (inventaire, lecture seule).
///
/// GET /admin/api/storage/migrate-r2 → l'inventaire complet des médias
/// encore hébergés hors R2. La MIGRATION elle-même reste volontairement
/// dans la version web (outil lourd avec confirmation et progression —
/// le bouton « Ouvrir la version web » de la sidebar donne accès au flux
/// complet).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class StockageGithubScreen extends StatefulWidget {
  const StockageGithubScreen({super.key});

  @override
  State<StockageGithubScreen> createState() => _StockageGithubScreenState();
}

class _StockageGithubScreenState extends State<StockageGithubScreen> {
  dynamic _inventaire;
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
          await ApiClient.instance.getJson('/admin/api/storage/migrate-r2');
      if (!mounted) return;
      setState(() {
        _inventaire =
            data is Map ? data['inventaire'] ?? data : null;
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
        _erreur = 'Impossible de charger l\'inventaire du stockage.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Stockage GitHub',
            sousTitre:
                'Inventaire des médias encore hébergés hors Cloudflare R2 '
                '(lecture seule — la migration s\'exécute depuis le web).'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_inventaire == null)
          const BOVide('Inventaire indisponible.')
        else
          BOCarte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ..._entreesNumeriques(_inventaire, ''),
                ..._listes(_inventaire),
              ],
            ),
          ),
      ],
    );
  }

  /// Aplatit les compteurs numériques de l'inventaire (JSON quelconque).
  Iterable<Widget> _entreesNumeriques(dynamic noeud, String chemin) sync* {
    if (noeud is Map) {
      for (final e in noeud.entries) {
        final cle =
            chemin.isEmpty ? '${e.key}' : '$chemin.${e.key}';
        if (e.value is num || e.value is String) {
          yield Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              children: [
                SizedBox(
                  width: 200,
                  child: Text(cle,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.encreSecondaire)),
                ),
                Expanded(
                  child: Text('${e.value}',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.encre)),
                ),
              ],
            ),
          );
        } else if (e.value is Map) {
          yield* _entreesNumeriques(e.value, cle);
        }
      }
    }
  }

  /// Affiche les listes de l'inventaire (ex. fichiers restants).
  Iterable<Widget> _listes(dynamic noeud) sync* {
    if (noeud is! Map) return;
    final listes = noeud.entries.where((e) => e.value is List);
    for (final e in listes) {
      final l = e.value as List;
      if (l.isEmpty) continue;
      yield Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Text('${e.key} (${l.length})',
            style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.encre)),
      );
      for (final item in l.take(20)) {
        yield Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Text('$item',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.encreMoyen,
                  fontFamily: 'monospace')),
        );
      }
    }
  }
}
