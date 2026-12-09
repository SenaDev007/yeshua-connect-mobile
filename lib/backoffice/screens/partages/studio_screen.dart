/// ⭐ V2.29.7 — STUDIO CRÉATIF NATIF (admin + secrétariat, parité web).
///
/// MCL Creative Studio (V3.89) : génération de MINIATURES et d'AFFICHES
/// professionnelles par les routes partagées du web
///   GET  /<espace>/api/studio/meta        → styles, formats, variantes
///   GET  /<espace>/api/studio/templates   → templates actifs (par type)
///   POST /<espace>/api/studio/generate    → visuels PNG (stockage R2)
/// Corps de génération fidèle à construireDonneesVisuel : visual_type,
/// template_id, titre, accroche, sous_titre, intervenant
/// (kongo | pam | kongo-pam | aucun), date_evenement, lieu_evenement.
/// Les images produites (outputUrls par format) s'affichent avec aperçu
/// et lien copiable.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class StudioScreen extends StatefulWidget {
  /// Préfixe de l'espace (/admin ou /secretariat) — mêmes routes que le web.
  final String prefixeApi;

  const StudioScreen({super.key, required this.prefixeApi});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  static const _intervenants = {
    'aucun': 'Aucun',
    'kongo': 'Pasteur Kongo',
    'pam': 'Sœur Afrika',
    'kongo-pam': 'Kongo & Afrika',
  };

  List<dynamic> _templates = [];
  bool _charge = true;
  String? _erreur;

  String _type = 'miniature';
  String _templateId = '';
  final _titreCtrl = TextEditingController();
  final _accrocheCtrl = TextEditingController();
  final _sousTitreCtrl = TextEditingController();
  final _dateCtrl = TextEditingController();
  final _lieuCtrl = TextEditingController();
  String _intervenant = 'aucun';

  Map<String, dynamic>? _resultat;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _titreCtrl.dispose();
    _accrocheCtrl.dispose();
    _sousTitreCtrl.dispose();
    _dateCtrl.dispose();
    _lieuCtrl.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    setState(() {
      _charge = true;
      _erreur = null;
    });
    try {
      final data =
          await ApiClient.instance.getJson('${widget.prefixeApi}/api/studio/templates');
      if (!mounted) return;
      setState(() {
        _templates = (data is List)
            ? data
            : ((data?['items'] as List?) ??
                (data?['templates'] as List?) ??
                const []);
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
        _erreur = 'Impossible de charger les templates du studio.';
        _charge = false;
      });
    }
  }

  List<dynamic> get _templatesDuType => _templates
      .where((t) =>
          '${t['templateType'] ?? t['type'] ?? 'miniature'}' == _type &&
          t['isActive'] != false)
      .toList();

  Future<void> _generer() async {
    final titre = _titreCtrl.text.trim();
    if (titre.isEmpty) {
      setState(() => _erreur = 'Le titre est requis.');
      return;
    }
    setState(() {
      _charge = true;
      _erreur = null;
      _resultat = null;
    });
    try {
      final data = await ApiClient.instance.postJson(
          '${widget.prefixeApi}/api/studio/generate',
          body: {
            'visual_type': _type,
            'template_id': _templateId,
            'titre': titre,
            if (_accrocheCtrl.text.trim().isNotEmpty)
              'accroche': _accrocheCtrl.text.trim(),
            if (_sousTitreCtrl.text.trim().isNotEmpty)
              'sous_titre': _sousTitreCtrl.text.trim(),
            'intervenant': _intervenant,
            if (_type == 'affiche' && _dateCtrl.text.trim().isNotEmpty)
              'date_evenement': _dateCtrl.text.trim(),
            if (_type == 'affiche' && _lieuCtrl.text.trim().isNotEmpty)
              'lieu_evenement': _lieuCtrl.text.trim(),
          });
      if (!mounted) return;
      setState(() {
        _resultat = data is Map ? Map<String, dynamic>.from(data) : null;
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
        _erreur = 'Génération impossible — vérifiez votre connexion.';
        _charge = false;
      });
    }
  }

  /// Extrait les URL des visuels produits (outputUrls par format).
  Map<String, String> _urlsDuResultat() {
    final source = <String, dynamic>{};
    final visuels =
        _resultat?['visuels'] ?? _resultat?['creations'] ?? _resultat?['item'];
    if (visuels is List && visuels.isNotEmpty && visuels.first is Map) {
      final premier = visuels.first as Map;
      if (premier['outputUrls'] is Map) {
        source.addAll(Map<String, dynamic>.from(premier['outputUrls'] as Map));
      }
    } else if (visuels is Map && visuels['outputUrls'] is Map) {
      source.addAll(Map<String, dynamic>.from(visuels['outputUrls'] as Map));
    } else if (_resultat?['outputUrls'] is Map) {
      source.addAll(
          Map<String, dynamic>.from(_resultat!['outputUrls'] as Map));
    }
    return source.map((k, v) => MapEntry(k, '$v'));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Studio Créatif',
            sousTitre:
                'Miniatures vidéo & affiches professionnelles (V3.89) — '
                'mêmes templates et mêmes routes que le web.'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null && _templates.isEmpty)
          BOErreur(_erreur!, surReessayer: _charger)
        else ...[
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'miniature', label: Text('Miniature')),
              ButtonSegment(value: 'affiche', label: Text('Affiche')),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() {
              _type = s.first;
              _templateId = '';
            }),
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: AppColors.pourpre,
              selectedForegroundColor: Colors.white,
              backgroundColor: AppColors.carte,
              foregroundColor: AppColors.encreMoyen,
            ),
          ),
          const SizedBox(height: 12),
          BOCarte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Template',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.encre)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _templateId.isEmpty ||
                          !_templatesDuType
                              .any((t) => t['id'] == _templateId)
                      ? (_templatesDuType.isNotEmpty
                          ? '${_templatesDuType.first['id']}'
                          : null)
                      : _templateId,
                  items: [
                    for (final t in _templatesDuType)
                      DropdownMenuItem(
                          value: '${t['id']}',
                          child: Text('${t['name'] ?? t['styleKey'] ?? '—'}')),
                  ],
                  onChanged: (v) => setState(() => _templateId = v ?? ''),
                  decoration: _dec(
                      hint: _templatesDuType.isEmpty
                          ? 'Aucun template pour ce type'
                          : null),
                ),
                const SizedBox(height: 12),
                BOChamp('Titre', _titreCtrl, indice: 'Titre du visuel'),
                const SizedBox(height: 12),
                BOChamp('Accroche (facultatif)', _accrocheCtrl),
                const SizedBox(height: 12),
                BOChamp('Sous-titre (facultatif)', _sousTitreCtrl),
                const SizedBox(height: 12),
                const Text('Intervenant',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.encre)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _intervenant,
                  items: [
                    for (final e in _intervenants.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _intervenant = v ?? 'aucun'),
                  decoration: _dec(),
                ),
                if (_type == 'affiche') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: BOChamp('Date (facultatif)', _dateCtrl,
                              indice: 'Dimanche 14 décembre')),
                      const SizedBox(width: 10),
                      Expanded(
                          child: BOChamp('Lieu (facultatif)', _lieuCtrl,
                              indice: 'Grand-Ottawa, ON')),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                BOBouton('Générer les visuels',
                    onPresser: _charge ? null : _generer,
                    charge: _charge,
                    icone: Icons.auto_awesome),
                if (_erreur != null) ...[
                  const SizedBox(height: 12),
                  Text(_erreur!,
                      style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.flammeFonce,
                          height: 1.45)),
                ],
              ],
            ),
          ),
          if (_urlsDuResultat().isNotEmpty) ...[
            const SizedBox(height: 14),
            BOCarte(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Visuels générés',
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.encre)),
                  const SizedBox(height: 10),
                  for (final e in _urlsDuResultat().entries) ...[
                    Text(e.key,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.orFonce)),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(e.value,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                                padding: const EdgeInsets.all(12),
                                color: AppColors.fond,
                                child: Text(e.value,
                                    style: const TextStyle(
                                        fontSize: 10.5,
                                        fontFamily: 'monospace')),
                              )),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  InputDecoration _dec({String? hint}) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: AppColors.fond,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: AppColors.bordure)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: AppColors.bordure)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: AppColors.or, width: 1.6)),
    );
  }
}
