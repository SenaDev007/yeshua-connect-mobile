/// ⭐ V2.29.10 — MODULES À FICHIERS (parité web totale des uploads) :
///
///  · **Galerie** — photos de la galerie publique : import MULTI d'images
///    (POST /admin/api/galerie/upload → stockage GitHub, ≤ 15 Mo) puis N
///    entrées créées en série (titre suffixé n/N, ordre décalé — V4.72 du
///    web), légende, publication, suppression unitaire et en masse ;
///  · **Communauté** — mêmes convenances sur /admin/api/communaute
///    (libellé au lieu du titre) ;
///  · **Bibliothèque (livres)** — création/édition complète d'un livre :
///    PDF ≤ 100 Mo via /admin/api/books/presign {type:"pdf"} → PUT direct
///    R2 → /admin/api/books/scan-pdf pré-remplit titre/auteur/pages ;
///    couverture via presign {type:"couverture"} ; POST/PATCH
///    /admin/api/books ; suppression ;
///  · **Lives** — le module générique + « Uploader un replay » :
///    /api/live/[id]/multipart (create/part/complete, URL pré-signée
///    fraîche par morceau — même uploader que les vidéos) puis
///    POST /api/live/[id]/recording {recordingUrl} qui archive le replay
///    et crée la vidéo associée (comme le studio web).
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../core/choisir_image.dart';
import '../../widgets/kit_backoffice.dart';
import 'modules_entites.dart';
import 'modules_specialises_extra.dart' show uploaderFichierParMorceaux, mimeVideo;

// ─────────────────────────────────────────────────────────────────────
//  GALERIE
// ─────────────────────────────────────────────────────────────────────

/// Liste + création multi-photos + édition + suppressions — contrat du
/// web galerie-view.tsx : FORM_VIDE { imageUrl, titre, legende, ordre,
/// isPublished } ; GET/POST /admin/api/galerie, DELETE [id],
/// POST bulk-delete { ids }.
class GalerieAdminScreen extends StatefulWidget {
  const GalerieAdminScreen({super.key});

  @override
  State<GalerieAdminScreen> createState() => _GalerieAdminScreenState();
}

class _GalerieAdminScreenState extends State<GalerieAdminScreen> {
  List<dynamic> _items = [];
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
          .getJson('/admin/api/galerie', queryParameters: {'limit': '500'});
      if (!mounted) return;
      setState(() {
        _items = (data is List) ? data : ((data?['items'] as List?) ?? const []);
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
        _erreur = 'Impossible de charger la galerie.';
        _charge = false;
      });
    }
  }

  Future<void> _ajouter() async {
    final ctrlTitre = TextEditingController();
    final ctrlLegende = TextEditingController();
    final ctrlOrdre = TextEditingController(
        text: '${(_items.length)}');
    bool publie = true;
    List<PlatformFile>? fichiers;
    bool enCours = false;
    String progression = '';

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text('Ajouter des photos',
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(fichiers == null
                      ? 'Choisir des images…'
                      : '${fichiers!.length} image(s) choisie(s)'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.orFonce,
                      side: BorderSide(
                          color: AppColors.or.withValues(alpha: 0.5))),
                  onPressed: enCours
                      ? null
                      : () async {
                          final r = await FilePicker.platform.pickFiles(
                              type: FileType.image,
                              allowMultiple: true,
                              withData: false);
                          if (r != null && r.files.isNotEmpty) {
                            setLocal(() => fichiers = r.files);
                          }
                        },
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlTitre,
                    enabled: !enCours,
                    decoration: const InputDecoration(
                        labelText:
                            'Titre (suffixé 1/N… en sélection multiple)')),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlLegende,
                    enabled: !enCours,
                    decoration: const InputDecoration(
                        labelText: 'Légende')),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlOrdre,
                    enabled: !enCours,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Ordre')),
                SwitchListTile(
                    value: publie,
                    onChanged: enCours
                        ? null
                        : (v) => setLocal(() => publie = v),
                    title: const Text('Publiée',
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.encre)),
                    activeColor: AppColors.or,
                    contentPadding: EdgeInsets.zero),
                if (enCours) ...[
                  const SizedBox(height: 8),
                  Text(progression,
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColors.encreMoyen)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: enCours ? null : () => Navigator.of(ctx).pop(false),
                child: Text('Fermer',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: (enCours ||
                        fichiers == null ||
                        fichiers!.isEmpty ||
                        fichiers!.any((f) => f.path == null))
                    ? null
                    : () async {
                        setLocal(() => enCours = true);
                        final messager = ScaffoldMessenger.of(ctx);
                        final ordreBase = int.tryParse(ctrlOrdre.text.trim()) ?? 0;
                        final total = fichiers!.length;
                        try {
                          for (var i = 0; i < total; i++) {
                            setLocal(() => progression =
                                'Envoi ${i + 1}/$total — import de l\'image…');
                            // ① Import GitHub (comme le web) : { url }.
                            final up = Map<String, dynamic>.from(await ApiClient
                                .instance
                                .postFormJson('/admin/api/galerie/upload',
                                    FormData.fromMap(<String, dynamic>{
                                      'file': await MultipartFile.fromFile(
                                          fichiers![i].path!,
                                          filename: fichiers![i].name),
                                    })));
                            final url = '${up['url'] ?? ''}';
                            if (url.isEmpty) {
                              throw Exception(
                                  up['error']?.toString() ?? 'URL absente');
                            }
                            // ② Création de l'entrée (titre suffixé, ordre+i).
                            setLocal(() => progression =
                                'Envoi ${i + 1}/$total — enregistrement…');
                            final titre = ctrlTitre.text.trim();
                            await ApiClient.instance.postJson('/admin/api/galerie',
                                body: {
                                  'imageUrl': url,
                                  'titre': total > 1 && titre.isNotEmpty
                                      ? '$titre (${i + 1}/$total)'
                                      : titre,
                                  'legende': ctrlLegende.text.trim(),
                                  'ordre': ordreBase + i,
                                  'isPublished': publie,
                                });
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        } on ApiException catch (e) {
                          setLocal(() {
                            enCours = false;
                            progression = '';
                          });
                          messager.showSnackBar(SnackBar(
                              content: Text('Ajout impossible : ${e.message}'),
                              backgroundColor: AppColors.flamme));
                        } catch (e) {
                          setLocal(() {
                            enCours = false;
                            progression = '';
                          });
                          messager.showSnackBar(SnackBar(
                              content: Text('Ajout impossible : $e'),
                              backgroundColor: AppColors.flamme));
                        }
                      },
                child: const Text('Ajouter')),
          ],
        ),
      ),
    );
    if (ok == true) _charger();
  }

  Future<void> _editer(Map<String, dynamic> p) async {
    final ctrlTitre = TextEditingController(text: '${p['titre'] ?? ''}');
    final ctrlLegende = TextEditingController(text: '${p['legende'] ?? ''}');
    final ctrlOrdre = TextEditingController(text: '${p['ordre'] ?? 0}');
    bool publie = p['isPublished'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text('Modifier la photo',
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                  controller: ctrlTitre,
                  decoration: const InputDecoration(labelText: 'Titre')),
              const SizedBox(height: 10),
              TextField(
                  controller: ctrlLegende,
                  decoration: const InputDecoration(labelText: 'Légende')),
              const SizedBox(height: 10),
              TextField(
                  controller: ctrlOrdre,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Ordre')),
              SwitchListTile(
                  value: publie,
                  onChanged: (v) => setLocal(() => publie = v),
                  title: const Text('Publiée',
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.encre)),
                  activeColor: AppColors.or,
                  contentPadding: EdgeInsets.zero),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Annuler',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: () async {
                  await ApiClient.instance.patchJson('/admin/api/galerie/${p['id']}',
                      body: {
                        'titre': ctrlTitre.text.trim(),
                        'legende': ctrlLegende.text.trim(),
                        'ordre':
                            int.tryParse(ctrlOrdre.text.trim()) ?? 0,
                        'isPublished': publie,
                      });
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                },
                child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    if (ok == true) _charger();
  }

  Future<void> _supprimer(Map<String, dynamic> p, {bool masse = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.carte,
        title: Text(
            masse
                ? 'Supprimer les ${_selection.length} photo(s) sélectionnée(s) ?'
                : 'Supprimer cette photo ?',
            style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.encre)),
        content: const Text(
            'La photo est retirée de la galerie (les suppressions sont '
            'définitives).',
            style: TextStyle(color: AppColors.encreMoyen, fontSize: 13)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child:
                  Text('Annuler', style: TextStyle(color: AppColors.encreMoyen))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.flamme),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (masse) {
        await ApiClient.instance.postJson('/admin/api/galerie/bulk-delete',
            body: {'ids': _selection.toList()});
        _selection.clear();
      } else {
        await ApiClient.instance.deleteJson('/admin/api/galerie/${p['id']}');
      }
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Suppression impossible — vérifiez votre connexion.');
    }
  }

  final Set<String> _selection = {};

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Galerie',
            sousTitre:
                'Photos de la galerie publique — import GitHub direct '
                '(≤ 15 Mo), création multi-photos suffixées 1/N (V4.72).'),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              BOBouton('Ajouter des photos',
                  onPresser: _ajouter, icone: Icons.add_photo_alternate_outlined),
              BOBouton('Suppression en masse',
                  onPresser: () => _supprimer(const {}, masse: true),
                  icone: Icons.cleaning_services_outlined,
                  secondaire: true),
            ],
          ),
        ),
        if (_selection.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text('${_selection.length} photo(s) sélectionnée(s)',
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.encreMoyen)),
          ),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucune photo pour le moment.')
        else
          for (final p in _items)
            _carte(Map<String, dynamic>.from(p)),
      ],
    );
  }

  Widget _carte(Map<String, dynamic> p) {
    final id = '${p['id']}';
    final url = '${p['imageUrl'] ?? ''}';
    return BOCarteListe(
      onTap: () => _editer(p),
      actions: [
        Checkbox(
            value: _selection.contains(id),
            onChanged: (c) =>
                setState(() => c == true ? _selection.add(id) : _selection.remove(id))),
        BOAction('Supprimer',
            icone: Icons.delete_outline,
            couleur: AppColors.flammeFonce,
            onPresser: () => _supprimer(p)),
      ],
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: url.isEmpty
                ? Container(
                    width: 62,
                    height: 46,
                    color: AppColors.or.withValues(alpha: 0.12),
                    child: const Icon(Icons.image_outlined,
                        size: 19, color: AppColors.orFonce))
                : Image.network(url,
                    width: 62,
                    height: 46,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                        width: 62,
                        height: 46,
                        color: AppColors.or.withValues(alpha: 0.12),
                        child: const Icon(Icons.broken_image_outlined,
                            size: 19, color: AppColors.orFonce))),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('${p['titre'] ?? 'Sans titre'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.encre)),
                    ),
                    BOBadge(p['isPublished'] == true ? 'Publiée' : 'Masquée',
                        fond: (p['isPublished'] == true
                                ? const Color(0xFF15803D)
                                : AppColors.encreEteinte)
                            .withValues(alpha: 0.14),
                        texteCouleur: p['isPublished'] == true
                            ? const Color(0xFF166534)
                            : AppColors.encreMoyen),
                  ],
                ),
                if ('${p['legende'] ?? ''}'.isNotEmpty)
                  Text('${p['legende']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.encreMoyen)),
                Text('Ordre ${p['ordre'] ?? 0}',
                    style: TextStyle(
                        fontSize: 10.5, color: AppColors.encreEteinte)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
//  COMMUNAUTÉ
// ─────────────────────────────────────────────────────────────────────

/// Même convenance que la galerie, sur /admin/api/communaute — le champ
/// texte s'appelle « libelle » (FORM_VIDE web : { imageUrl, libelle,
/// ordre, isPublished }).
class CommunauteAdminScreen extends StatefulWidget {
  const CommunauteAdminScreen({super.key});

  @override
  State<CommunauteAdminScreen> createState() => _CommunauteAdminScreenState();
}

class _CommunauteAdminScreenState extends State<CommunauteAdminScreen> {
  List<dynamic> _items = [];
  bool _charge = true;
  String? _erreur;
  final Set<String> _selection = {};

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
          .getJson('/admin/api/communaute', queryParameters: {'limit': '500'});
      if (!mounted) return;
      setState(() {
        _items = (data is List) ? data : ((data?['items'] as List?) ?? const []);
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
        _erreur = 'Impossible de charger la communauté.';
        _charge = false;
      });
    }
  }

  Future<void> _ajouter() async {
    final ctrlLibelle = TextEditingController();
    final ctrlOrdre = TextEditingController(text: '${_items.length}');
    bool publie = true;
    List<PlatformFile>? fichiers;
    bool enCours = false;
    String progression = '';

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text('Ajouter des photos',
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(fichiers == null
                      ? 'Choisir des images…'
                      : '${fichiers!.length} image(s) choisie(s)'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.orFonce,
                      side: BorderSide(
                          color: AppColors.or.withValues(alpha: 0.5))),
                  onPressed: enCours
                      ? null
                      : () async {
                          final r = await FilePicker.platform.pickFiles(
                              type: FileType.image,
                              allowMultiple: true,
                              withData: false);
                          if (r != null && r.files.isNotEmpty) {
                            setLocal(() => fichiers = r.files);
                          }
                        },
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlLibelle,
                    enabled: !enCours,
                    decoration: const InputDecoration(
                        labelText: 'Libellé (suffixé 1/N… en multiple)')),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlOrdre,
                    enabled: !enCours,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Ordre')),
                SwitchListTile(
                    value: publie,
                    onChanged: enCours
                        ? null
                        : (v) => setLocal(() => publie = v),
                    title: const Text('Publiée',
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.encre)),
                    activeColor: AppColors.or,
                    contentPadding: EdgeInsets.zero),
                if (enCours)
                  Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(progression,
                          style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.encreMoyen))),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: enCours ? null : () => Navigator.of(ctx).pop(false),
                child: Text('Fermer',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: (enCours ||
                        fichiers == null ||
                        fichiers!.isEmpty ||
                        fichiers!.any((f) => f.path == null))
                    ? null
                    : () async {
                        setLocal(() => enCours = true);
                        final messager = ScaffoldMessenger.of(ctx);
                        final ordreBase =
                            int.tryParse(ctrlOrdre.text.trim()) ?? 0;
                        final total = fichiers!.length;
                        try {
                          for (var i = 0; i < total; i++) {
                            setLocal(() => progression =
                                'Envoi ${i + 1}/$total — import de l\'image…');
                            final up = Map<String, dynamic>.from(await ApiClient
                                .instance
                                .postFormJson('/admin/api/communaute/upload',
                                    FormData.fromMap(<String, dynamic>{
                                      'file': await MultipartFile.fromFile(
                                          fichiers![i].path!,
                                          filename: fichiers![i].name),
                                    })));
                            final url = '${up['url'] ?? ''}';
                            if (url.isEmpty) {
                              throw Exception(
                                  up['error']?.toString() ?? 'URL absente');
                            }
                            setLocal(() => progression =
                                'Envoi ${i + 1}/$total — enregistrement…');
                            final libelle = ctrlLibelle.text.trim();
                            await ApiClient.instance
                                .postJson('/admin/api/communaute', body: {
                              'imageUrl': url,
                              'libelle': total > 1 && libelle.isNotEmpty
                                  ? '$libelle (${i + 1}/$total)'
                                  : libelle,
                              'ordre': ordreBase + i,
                              'isPublished': publie,
                            });
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        } catch (e) {
                          setLocal(() {
                            enCours = false;
                            progression = '';
                          });
                          messager.showSnackBar(SnackBar(
                              content: Text('Ajout impossible : $e'),
                              backgroundColor: AppColors.flamme));
                        }
                      },
                child: const Text('Ajouter')),
          ],
        ),
      ),
    );
    if (ok == true) _charger();
  }

  Future<void> _supprimer(Map<String, dynamic> p, {bool masse = false}) async {
    try {
      if (masse) {
        await ApiClient.instance.postJson('/admin/api/communaute/bulk-delete',
            body: {'ids': _selection.toList()});
        _selection.clear();
      } else {
        await ApiClient.instance.deleteJson('/admin/api/communaute/${p['id']}');
      }
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Suppression impossible — vérifiez votre connexion.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Communauté',
            sousTitre: 'Photos de la vie communautaire — import GitHub '
                'direct, création multi-photos (V4.72).'),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              BOBouton('Ajouter des photos',
                  onPresser: _ajouter,
                  icone: Icons.add_photo_alternate_outlined),
              if (_selection.isNotEmpty)
                BOBouton('Supprimer la sélection (${_selection.length})',
                    onPresser: () => _supprimer(const {}, masse: true),
                    icone: Icons.delete_sweep_outlined,
                    secondaire: true),
            ],
          ),
        ),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucune photo pour le moment.')
        else
          for (final p in _items)
            BOCarteListe(
              actions: [
                Checkbox(
                    value: _selection.contains('${p['id']}'),
                    onChanged: (c) => setState(() => c == true
                        ? _selection.add('${p['id']}')
                        : _selection.remove('${p['id']}'))),
                BOAction('Supprimer',
                    icone: Icons.delete_outline,
                    couleur: AppColors.flammeFonce,
                    onPresser: () => _supprimer(p)),
              ],
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: '${p['imageUrl'] ?? ''}'.isEmpty
                        ? Container(
                            width: 62,
                            height: 46,
                            color: AppColors.or.withValues(alpha: 0.12),
                            child: const Icon(Icons.image_outlined,
                                size: 19, color: AppColors.orFonce))
                        : Image.network('${p['imageUrl']}',
                            width: 62,
                            height: 46,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                                width: 62,
                                height: 46,
                                color:
                                    AppColors.or.withValues(alpha: 0.12),
                                child: const Icon(Icons.broken_image_outlined,
                                    size: 19, color: AppColors.orFonce))),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text('${p['libelle'] ?? 'Sans libellé'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.encre)),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
//  BIBLIOTHÈQUE (livres PDF)
// ─────────────────────────────────────────────────────────────────────

/// Création/édition d'un livre — contrat du web bibliotheque-admin-client :
///   ① POST /admin/api/books/presign { type: "pdf"|"couverture",
///      filename, contentType } → { uploadUrl, publicUrl } ;
///   ② PUT binaire direct R2 (PDF ≤ 100 Mo) ;
///   ③ POST /admin/api/books/scan-pdf { fileUrl } → pré-remplit
///      titre/auteur/pages/taille (les champs déjà saisis gagnent) ;
///   ④ POST /admin/api/books (création) ou PATCH [id] (édition) ;
///   ⑤ DELETE [id]. Liste : GET /admin/api/books → { books }.
class LivresAdminScreen extends StatefulWidget {
  const LivresAdminScreen({super.key});

  @override
  State<LivresAdminScreen> createState() => _LivresAdminScreenState();
}

class _LivresAdminScreenState extends State<LivresAdminScreen> {
  List<dynamic> _items = [];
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
      final data = await ApiClient.instance.getJson('/admin/api/books');
      if (!mounted) return;
      setState(() {
        _items = (data is List)
            ? data
            : ((data?['books'] as List?) ??
                (data?['items'] as List?) ??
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
        _erreur = 'Impossible de charger la bibliothèque.';
        _charge = false;
      });
    }
  }

  /// presign + PUT direct R2 — retourne l'URL publique.
  Future<String> _envoyerVersR2(
      File fichier, String type, void Function(int) progression) async {
    final contentType = type == 'pdf' ? 'application/pdf' : 'image/jpeg';
    final pres = Map<String, dynamic>.from(await ApiClient.instance.postJson(
        '/admin/api/books/presign',
        body: {'type': type, 'filename': fichier.path.split('/').last, 'contentType': contentType}));
    final uploadUrl = '${pres['uploadUrl'] ?? ''}';
    final publicUrl = '${pres['publicUrl'] ?? ''}';
    if (uploadUrl.isEmpty || publicUrl.isEmpty) {
      throw Exception(pres['error']?.toString() ?? 'Réponse d\'upload incomplète');
    }
    final Uint8List octets = fichier.readAsBytesSync();
    await ApiClient.instance.putOctetsVersUrl(uploadUrl, octets, contentType);
    progression(100);
    return publicUrl;
  }

  Future<void> _editer([Map<String, dynamic>? livre]) async {
    final ctrl = <String, TextEditingController>{
      'title': TextEditingController(text: '${livre?['title'] ?? ''}'),
      'author': TextEditingController(text: '${livre?['author'] ?? ''}'),
      'description': TextEditingController(text: '${livre?['description'] ?? ''}'),
      'category': TextEditingController(text: '${livre?['category'] ?? 'Enseignements'}'),
      'coverUrl': TextEditingController(text: '${livre?['coverUrl'] ?? ''}'),
      'fileUrl': TextEditingController(text: '${livre?['fileUrl'] ?? ''}'),
      'pageCount': TextEditingController(
          text: livre?['pageCount'] != null ? '${livre!['pageCount']}' : ''),
      'language': TextEditingController(text: '${livre?['language'] ?? 'Français'}'),
      'publishedYear': TextEditingController(
          text: livre?['publishedYear'] != null ? '${livre!['publishedYear']}' : ''),
      'isbn': TextEditingController(text: '${livre?['isbn'] ?? ''}'),
      'editeur': TextEditingController(text: '${livre?['editeur'] ?? ''}'),
      'tags': TextEditingController(text: '${livre?['tags'] ?? ''}'),
    };
    bool telechargeable = livre?['isDownloadable'] != false;
    bool publie = livre?['isPublished'] != false;
    int? tailleMo = (livre?['fileSize'] as num?)?.toInt();
    String progressionPdf = '';
    bool enCours = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: Text(livre == null ? 'Ajouter un livre' : 'Modifier le livre',
              style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ① PDF : presign → PUT → scan-pdf (pré-remplit).
                  OutlinedButton.icon(
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: Text(ctrl['fileUrl']!.text.isEmpty
                        ? 'Choisir le fichier PDF (≤ 100 Mo)'
                        : 'PDF déjà importé${tailleMo != null ? ' (${(tailleMo! / 1024 / 1024).toStringAsFixed(1)} Mo)' : ''}'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.orFonce,
                        side: BorderSide(
                            color: AppColors.or.withValues(alpha: 0.5))),
                    onPressed: enCours
                        ? null
                        : () async {
                            final r = await FilePicker.platform.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: ['pdf'],
                                withData: false);
                            final f = r?.files.single;
                            if (f == null || f.path == null) return;
                            if (f.size > 100 * 1024 * 1024) {
                              setLocal(() => progressionPdf =
                                  'PDF trop volumineux (${(f.size / 1024 / 1024).toStringAsFixed(1)} Mo) — plafond : 100 Mo.');
                              return;
                            }
                            setLocal(() {
                              enCours = true;
                              progressionPdf = 'Préparation de l\'envoi…';
                            });
                            try {
                              final publicUrl = await _envoyerVersR2(
                                  File(f.path!), 'pdf',
                                  (p) => setLocal(
                                      () => progressionPdf = 'Envoi… $p%'));
                              setLocal(() {
                                ctrl['fileUrl']!.text = publicUrl;
                                tailleMo = f.size;
                                progressionPdf =
                                    'PDF importé — analyse intelligente…';
                              });
                              // scan-pdf : pré-remplit UNIQUEMENT les
                              // champs laissés vides (l'humain garde le
                              // dernier mot — comportement web V4.42).
                              try {
                                final a = Map<String, dynamic>.from(await ApiClient
                                    .instance.postJson(
                                        '/admin/api/books/scan-pdf',
                                        body: {'fileUrl': publicUrl}));
                                if (a['analysed'] == true) {
                                  setLocal(() {
                                    if (ctrl['title']!.text
                                        .trim()
                                        .isEmpty &&
                                        a['pdfTitle'] != null) {
                                      ctrl['title']!.text =
                                          '${a['pdfTitle']}';
                                    }
                                    if (ctrl['author']!.text
                                        .trim()
                                        .isEmpty &&
                                        a['pdfAuthor'] != null) {
                                      ctrl['author']!.text =
                                          '${a['pdfAuthor']}';
                                    }
                                    if (ctrl['pageCount']!.text
                                        .trim()
                                        .isEmpty &&
                                        a['pageCount'] != null) {
                                      ctrl['pageCount']!.text =
                                          '${a['pageCount']}';
                                    }
                                    progressionPdf = 'PDF importé et analysé ✔';
                                  });
                                } else {
                                  setLocal(() =>
                                      progressionPdf = 'PDF importé ✔');
                                }
                              } catch (_) {
                                setLocal(() =>
                                    progressionPdf = 'PDF importé ✔');
                              }
                              enCours = false;
                            } catch (e) {
                              setLocal(() {
                                enCours = false;
                                progressionPdf = 'Échec de l\'envoi : $e';
                              });
                            }
                          },
                  ),
                  if (progressionPdf.isNotEmpty)
                    Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(progressionPdf,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.encreMoyen))),
                  const SizedBox(height: 12),
                  // ② Couverture : presign « couverture » → PUT.
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                            controller: ctrl['coverUrl'],
                            enabled: !enCours,
                            decoration: const InputDecoration(
                                labelText: 'Couverture (URL)')),
                      ),
                      IconButton(
                          tooltip: 'Importer la couverture',
                          onPressed: enCours
                              ? null
                              : () async {
                                  final r = await FilePicker.platform.pickFiles(
                                      type: FileType.image, withData: false);
                                  final f = r?.files.single;
                                  if (f == null || f.path == null) return;
                                  setLocal(() => enCours = true);
                                  try {
                                    final url = await _envoyerVersR2(
                                        File(f.path!), 'couverture',
                                        (p) {});
                                    setLocal(() {
                                      ctrl['coverUrl']!.text = url;
                                      enCours = false;
                                    });
                                  } catch (e) {
                                    setLocal(() => enCours = false);
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                          SnackBar(
                                              content: Text(
                                                  'Couverture impossible : $e'),
                                              backgroundColor:
                                                  AppColors.flamme));
                                    }
                                  }
                                },
                          icon: const Icon(Icons.upload_file_outlined,
                              size: 19, color: AppColors.orFonce)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final (cle, label) in const [
                    ('title', 'Titre *'),
                    ('author', 'Auteur'),
                    ('category', 'Catégorie'),
                    ('language', 'Langue'),
                    ('publishedYear', 'Année de publication'),
                    ('isbn', 'ISBN'),
                    ('editeur', 'Éditeur'),
                    ('tags', 'Tags (séparés par des virgules)'),
                    ('pageCount', 'Nombre de pages'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                          controller: ctrl[cle],
                          enabled: !enCours,
                          keyboardType: (cle == 'publishedYear' ||
                                  cle == 'pageCount')
                              ? TextInputType.number
                              : TextInputType.text,
                          decoration:
                              InputDecoration(labelText: label)),
                    ),
                  TextField(
                      controller: ctrl['description'],
                      enabled: !enCours,
                      maxLines: 2,
                      decoration:
                          const InputDecoration(labelText: 'Description')),
                  SwitchListTile(
                      value: telechargeable,
                      onChanged: (v) =>
                          setLocal(() => telechargeable = v),
                      title: const Text('Téléchargeable',
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.encre)),
                      activeColor: AppColors.or,
                      contentPadding: EdgeInsets.zero),
                  SwitchListTile(
                      value: publie,
                      onChanged: (v) => setLocal(() => publie = v),
                      title: const Text('Publié',
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.encre)),
                      activeColor: AppColors.or,
                      contentPadding: EdgeInsets.zero),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: enCours ? null : () => Navigator.of(ctx).pop(),
                child: Text('Fermer',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.or),
                onPressed: enCours ||
                        ctrl['title']!.text.trim().isEmpty ||
                        ctrl['fileUrl']!.text.trim().isEmpty
                    ? null
                    : () async {
                        final messager = ScaffoldMessenger.of(ctx);
                        String? tags = ctrl['tags']!.text.trim();
                        final corps = <String, dynamic>{
                          'title': ctrl['title']!.text.trim(),
                          'author': ctrl['author']!.text.trim(),
                          'description': ctrl['description']!.text.trim(),
                          'category': ctrl['category']!.text.trim(),
                          'coverUrl': ctrl['coverUrl']!.text.trim(),
                          'fileUrl': ctrl['fileUrl']!.text.trim(),
                          'fileSize': tailleMo,
                          'language': ctrl['language']!.text.trim(),
                          'publishedYear': int.tryParse(
                              ctrl['publishedYear']!.text.trim()),
                          'isbn': ctrl['isbn']!.text.trim(),
                          'editeur': ctrl['editeur']!.text.trim(),
                          'tags': tags,
                          'isDownloadable': telechargeable,
                          'isPublished': publie,
                        }..removeWhere((_, v) =>
                            v == null || (v is String && v.isEmpty));
                        try {
                          if (livre == null) {
                            await ApiClient.instance
                                .postJson('/admin/api/books', body: corps);
                          } else {
                            await ApiClient.instance.patchJson(
                                '/admin/api/books/${livre['id']}',
                                body: corps);
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          _charger();
                        } catch (e) {
                          messager.showSnackBar(SnackBar(
                              content: Text('Enregistrement impossible : $e'),
                              backgroundColor: AppColors.flamme));
                        }
                      },
                child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
  }

  Future<void> _supprimer(Map<String, dynamic> livre) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.carte,
        title: const Text('Supprimer ce livre ?',
            style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.encre)),
        content: Text('${livre['title'] ?? ''}',
            style:
                const TextStyle(color: AppColors.encreMoyen, fontSize: 13)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Annuler', style: TextStyle(color: AppColors.encreMoyen))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.flamme),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiClient.instance.deleteJson('/admin/api/books/${livre['id']}');
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Suppression impossible — vérifiez votre connexion.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Bibliothèque',
            sousTitre:
                'Livres PDF du ministère — upload presign R2 (≤ 100 Mo), '
                'analyse intelligente du PDF (titre, auteur, pages), '
                'couverture importée.'),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: BOBouton('Ajouter un livre',
              onPresser: () => _editer(), icone: Icons.menu_book_outlined),
        ),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucun livre pour le moment.')
        else
          for (final b in _items)
            _carte(Map<String, dynamic>.from(b)),
      ],
    );
  }

  Widget _carte(Map<String, dynamic> b) {
    final couv = '${b['coverUrl'] ?? ''}';
    final taille = (b['fileSize'] as num?)?.toInt();
    return BOCarteListe(
      onTap: () => _editer(b),
      actions: [
        BOAction('Supprimer',
            icone: Icons.delete_outline,
            couleur: AppColors.flammeFonce,
            onPresser: () => _supprimer(b)),
      ],
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: couv.isEmpty
                ? Container(
                    width: 40,
                    height: 54,
                    color: AppColors.or.withValues(alpha: 0.12),
                    child: const Icon(Icons.menu_book_outlined,
                        size: 19, color: AppColors.orFonce))
                : Image.network(couv,
                    width: 40,
                    height: 54,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                        width: 40,
                        height: 54,
                        color: AppColors.or.withValues(alpha: 0.12),
                        child: const Icon(Icons.broken_image_outlined,
                            size: 18, color: AppColors.orFonce))),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('${b['title'] ?? '—'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.encre)),
                    ),
                    BOBadge(b['isPublished'] == false ? 'Masqué' : 'Publié',
                        fond: (b['isPublished'] == false
                                ? AppColors.encreEteinte
                                : const Color(0xFF15803D))
                            .withValues(alpha: 0.14),
                        texteCouleur: b['isPublished'] == false
                            ? AppColors.encreMoyen
                            : const Color(0xFF166534)),
                  ],
                ),
                Text(
                    '${b['author'] != null && '${b['author']}'.isNotEmpty ? '${b['author']} · ' : ''}'
                    '${b['category'] ?? '—'}'
                    '${b['pageCount'] != null ? ' · ${b['pageCount']} p.' : ''}'
                    '${taille != null && taille > 0 ? ' · ${(taille / 1024 / 1024).toStringAsFixed(1)} Mo' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.encreMoyen)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
//  LIVES — replay par tranches
// ─────────────────────────────────────────────────────────────────────

/// Le module Lives générique + « Uploader un replay » : fichier vidéo →
/// /api/live/[id]/multipart (morceaux ~8 Mo, URL pré-signée fraîche) →
/// POST /api/live/[id]/recording { recordingUrl } (archive le replay et
/// crée la vidéo associée — même mécanique que le studio web).
class LivesAdminScreen extends StatelessWidget {
  const LivesAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ModuleEntiteAdmin(
      config: kModulesEntitesAdmin[5],
      construireActions: (context, rafraichir) => [
        BOBouton('Uploader un replay',
            onPresser: () => _uploaderReplay(context, rafraichir),
            icone: Icons.video_library_outlined),
      ],
    );
  }

  Future<void> _uploaderReplay(
      BuildContext context, VoidCallback rafraichir) async {
    // Lives disponibles (choix du direct à archiver).
    List<dynamic> lives = [];
    try {
      final data = await ApiClient.instance
          .getJson('/admin/api/lives', queryParameters: {'limit': '200'});
      lives = (data is List) ? data : ((data?['items'] as List?) ?? const []);
    } catch (_) {
      lives = const [];
    }
    if (lives.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Aucun live enregistré — créez d\'abord un direct.'),
          backgroundColor: AppColors.flamme));
      return;
    }
    String liveId = '';
    PlatformFile? fichier;
    bool enCours = false;
    int pourcent = 0;
    String phase = '';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text('Uploader un replay',
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: liveId,
                items: [
                  for (final l in lives)
                    DropdownMenuItem(
                        value: '${l['id']}',
                        child: Text('${l['title'] ?? l['id']}')),
                ],
                onChanged: enCours
                    ? null
                    : (v) => setLocal(() => liveId = v ?? ''),
                decoration: const InputDecoration(labelText: 'Direct *'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.video_file_outlined, size: 18),
                label: Text(fichier == null
                    ? 'Choisir le fichier vidéo…'
                    : '${fichier!.name} (${fichier!.size ~/ 1024} Ko)'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.orFonce,
                    side:
                        BorderSide(color: AppColors.or.withValues(alpha: 0.5))),
                onPressed: enCours
                    ? null
                    : () async {
                        final r = await FilePicker.platform
                            .pickFiles(type: FileType.video, withData: false);
                        if (r != null && r.files.single.path != null) {
                          setLocal(() => fichier = r.files.single);
                        }
                      },
              ),
              if (enCours) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                    value: pourcent / 100,
                    color: AppColors.or,
                    backgroundColor: AppColors.bordure),
                const SizedBox(height: 6),
                Text('$phase $pourcent%',
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.encreMoyen)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: enCours ? null : () => Navigator.of(ctx).pop(),
                child: Text('Fermer',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: (enCours ||
                        liveId.isEmpty ||
                        fichier == null ||
                        fichier!.path == null)
                    ? null
                    : () async {
                        setLocal(() {
                          enCours = true;
                          phase = 'Envoi du replay…';
                        });
                        final messager = ScaffoldMessenger.of(ctx);
                        try {
                          final publicUrl = await uploaderFichierParMorceaux(
                            endpoint: '/api/live/$liveId/multipart',
                            fichier: File(fichier!.path!),
                            contentType: mimeVideo(fichier!.path!),
                            onProgression: (p, partie, total) {
                              setLocal(() {
                                pourcent = p;
                                phase = 'Morceau $partie/$total — ';
                              });
                            },
                          );
                          setLocal(() {
                            phase = 'Archivage…';
                            pourcent = 100;
                          });
                          // Commit : POST /api/live/[id]/recording —
                          // persiste recordingUrl + crée la vidéo.
                          await ApiClient.instance.postJson(
                              '/api/live/$liveId/recording',
                              body: {'recordingUrl': publicUrl});
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          rafraichir();
                        } catch (e) {
                          setLocal(() {
                            enCours = false;
                            phase = '';
                          });
                          messager.showSnackBar(SnackBar(
                              content: Text('Envoi impossible : $e'),
                              backgroundColor: AppColors.flamme));
                        }
                      },
                child: const Text('Envoyer')),
          ],
        ),
      ),
    );
  }
}
