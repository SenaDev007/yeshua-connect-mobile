/// ⭐ V2.29.7 — RAPPORTS PDF DES ESPACES STAFF (natif, parité web).
///
/// Mêmes routes que le web (génération serveur, PDF binaire) :
///  · Secrétariat — POST /secretariat/api/rapports
///    { type: 'demandes'|'annonces', du, au, statut } → registre PDF ;
///  · Trésorerie — POST /tresorerie/api/rapports
///    { du, au, devise } → rapport financier (XOF par défaut, V3.88).
/// Le document est enregistré sur l'appareil puis ouvert dans le panneau
/// de partage natif (même flux que les livres de la bibliothèque).
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../widgets/kit_backoffice.dart';

class RapportsScreen extends StatefulWidget {
  final String prefixeApi;
  final String titreModule;
  final String sousTitre;
  /// Types de rapport (secrétariat : demandes / annonces).
  final Map<String, String> types;
  /// Devises (trésorerie : EUR / XOF / USD — XOF par défaut côté serveur).
  final List<String> devises;
  /// Filtres de statut (secrétariat : registre des demandes).
  final Map<String, String> statuts;

  const RapportsScreen({
    super.key,
    required this.prefixeApi,
    required this.titreModule,
    required this.sousTitre,
    this.types = const {},
    this.devises = const [],
    this.statuts = const {},
  });

  @override
  State<RapportsScreen> createState() => _RapportsScreenState();
}

class _RapportsScreenState extends State<RapportsScreen> {
  String _type = '';
  String _statut = '';
  String _devise = 'XOF';
  final _duCtrl = TextEditingController();
  final _auCtrl = TextEditingController();
  String? _cheminLocal;
  bool _charge = false;
  String? _erreur;

  @override
  void dispose() {
    _duCtrl.dispose();
    _auCtrl.dispose();
    super.dispose();
  }

  Future<void> _generer() async {
    setState(() {
      _charge = true;
      _erreur = null;
      _cheminLocal = null;
    });
    try {
      final corps = <String, dynamic>{
        if (_duCtrl.text.trim().isNotEmpty) 'du': _duCtrl.text.trim(),
        if (_auCtrl.text.trim().isNotEmpty) 'au': _auCtrl.text.trim(),
        if (widget.types.isNotEmpty && _type.isNotEmpty) 'type': _type,
        if (widget.statuts.isNotEmpty && _statut.isNotEmpty) 'statut': _statut,
        if (widget.devises.isNotEmpty) 'devise': _devise,
      };
      final octets = await ApiClient.instance
          .postOctetsAvecSecours('${widget.prefixeApi}/api/rapports', corps);
      final dir = await getApplicationDocumentsDirectory();
      final periode = _duCtrl.text.trim().isEmpty
          ? 'periode'
          : _duCtrl.text.trim().replaceAll(RegExp(r'[^0-9A-Za-z-]'), '-');
      final nom = widget.types.isNotEmpty
          ? 'registre-${_type.isEmpty ? 'demandes' : _type}-$periode.pdf'
          : 'rapport-financier-$periode-$_devise.pdf';
      final fichier = File('${dir.path}/$nom');
      await fichier.writeAsBytes(octets, flush: true);
      if (!mounted) return;
      setState(() {
        _cheminLocal = fichier.path;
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

  Future<void> _partager() async {
    if (_cheminLocal == null) return;
    await Share.shareXFiles([XFile(_cheminLocal!, mimeType: 'application/pdf')],
        text: '${widget.titreModule} — Mouvement Christ Libère');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule(widget.titreModule, sousTitre: widget.sousTitre),
        BOCarte(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.types.isNotEmpty) ...[
                const Text('Type de registre',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.encre)),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: [
                    for (final e in widget.types.entries)
                      ButtonSegment(value: e.key, label: Text(e.value)),
                  ],
                  selected: {_type.isEmpty ? widget.types.keys.first : _type},
                  onSelectionChanged: (s) =>
                      setState(() => _type = s.first),
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: AppColors.pourpre,
                    selectedForegroundColor: Colors.white,
                    backgroundColor: AppColors.carte,
                    foregroundColor: AppColors.encreMoyen,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (widget.statuts.isNotEmpty) ...[
                const Text('Statut (facultatif)',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.encre)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _statut,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Tous')),
                    for (final e in widget.statuts.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => setState(() => _statut = v ?? ''),
                  decoration: _dec(),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: BOChamp('Du (facultatif)', _duCtrl,
                        indice: '2026-01-01'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BOChamp('Au (facultatif)', _auCtrl,
                        indice: '2026-12-31'),
                  ),
                ],
              ),
              if (widget.devises.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text('Devise du document',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.encre)),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: [
                    for (final d in widget.devises)
                      ButtonSegment(value: d, label: Text(d)),
                  ],
                  selected: {_devise},
                  onSelectionChanged: (s) =>
                      setState(() => _devise = s.first),
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: AppColors.pourpre,
                    selectedForegroundColor: Colors.white,
                    backgroundColor: AppColors.carte,
                    foregroundColor: AppColors.encreMoyen,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              BOBouton('Générer le PDF',
                  onPresser: _charge ? null : _generer,
                  charge: _charge,
                  icone: Icons.picture_as_pdf_outlined),
              if (_erreur != null) ...[
                const SizedBox(height: 12),
                Text(_erreur!,
                    style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.flammeFonce,
                        height: 1.45)),
              ],
              if (_cheminLocal != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF15803D).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                        color: const Color(0xFF15803D)
                            .withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline,
                          size: 17, color: Color(0xFF166534)),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                            'Document généré et enregistré sur l\'appareil.',
                            style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF166534),
                                fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      BOAction('Ouvrir / Partager',
                          icone: Icons.share_outlined,
                          couleur: const Color(0xFF166534),
                          onPresser: _partager),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  InputDecoration _dec() {
    return InputDecoration(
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
