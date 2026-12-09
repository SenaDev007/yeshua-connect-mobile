/// ⭐ V2.29.10 — IMPORT D'IMAGES DANS LES FORMULAIRES ADMIN (parité web).
///
/// Le web permet d'UPLOADER les images du back-office (galerie,
/// communauté, couvertures d'annonces, paramètres) via des routes
/// FormData dédiées (≤ 15 Mo) qui poussent le fichier vers le stockage
/// GitHub du ministère et renvoient { url } :
///   · POST /admin/api/galerie/upload     (photos galerie)
///   · POST /admin/api/communaute/upload  (photos communauté)
///   · POST /admin/api/annonces/upload    (couverture / média annonce)
///   · POST /admin/api/parametres/upload  (images génériques d'admin)
/// Le back-office natif n'exposait qu'une saisie d'URL : ce widget ajoute
/// le bouton « Importer une image » sous le champ (la saisie manuelle
/// reste possible), avec aperçu de l'image importée.
library;

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/api/api_client.dart';

/// Le nom du champ est-il une image (photo/photoUrl, imageUrl, coverUrl,
/// avatarUrl, logo, affiche, miniature, couverture…) ?
bool estChampImage(String cle) {
  final bas = cle.toLowerCase();
  return bas.contains('photo') ||
      bas.contains('image') ||
      bas.contains('cover') ||
      bas.contains('avatar') ||
      bas.contains('logo') ||
      bas.contains('affiche') ||
      bas.contains('couverture') ||
      bas.contains('miniature') ||
      bas == 'thumbnailurl' ||
      bas.contains('thumbnail');
}

/// Route d'upload d'image à utiliser pour cette entité (les modules
/// galerie / communauté / annonces ont leur route dédiée côté web ; tous
/// les autres champs image passent par l'upload générique des paramètres).
String cheminUploadImage(String entite) {
  switch (entite) {
    case 'galerie':
      return '/admin/api/galerie/upload';
    case 'communaute':
      return '/admin/api/communaute/upload';
    case 'annonces':
      return '/admin/api/annonces/upload';
    default:
      return '/admin/api/parametres/upload';
  }
}

/// Bouton « Importer une image » branché sur les routes FormData du web.
/// [cheminUpload] : route POST multipart ; [valeur] : URL courante ;
/// [surChoisie] : notifiée avec l'URL publique retournée par le serveur.
class BOImporterImage extends StatefulWidget {
  final String cheminUpload;
  final String valeur;
  final ValueChanged<String> surChoisie;

  const BOImporterImage({
    super.key,
    required this.cheminUpload,
    required this.valeur,
    required this.surChoisie,
  });

  @override
  State<BOImporterImage> createState() => _BOImporterImageState();
}

class _BOImporterImageState extends State<BOImporterImage> {
  bool _enCours = false;
  String? _erreur;

  Future<void> _importer() async {
    setState(() => _erreur = null);
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: false,
    );
    final fichier = result?.files.single;
    if (fichier == null || fichier.path == null) return;
    if ((fichier.size) > 15 * 1024 * 1024) {
      setState(() =>
          _erreur = 'Image trop volumineuse — 15 Mo maximum (comme le web).');
      return;
    }
    setState(() => _enCours = true);
    try {
      final data = Map<String, dynamic>.from(
          await ApiClient.instance.postFormJson(
              widget.cheminUpload,
              FormData.fromMap(<String, dynamic>{
                'file': await MultipartFile.fromFile(fichier.path!,
                    filename: fichier.name),
              })));
      final url = '${data['url'] ?? ''}';
      if (url.isEmpty) {
        throw Exception(data['error']?.toString() ?? 'URL absente de la réponse');
      }
      widget.surChoisie(url);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: const Text('Image importée et publiée sur le stockage.'),
            backgroundColor: const Color(0xFF166534)));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } catch (e) {
      if (mounted) setState(() => _erreur = 'Import impossible : $e');
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            OutlinedButton.icon(
              icon: _enCours
                  ? const SizedBox(
                      height: 15,
                      width: 15,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.orFonce))
                  : const Icon(Icons.upload_file_outlined, size: 17),
              label: Text(_enCours ? 'Import en cours…' : 'Importer une image',
                  style: const TextStyle(fontSize: 12.5)),
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.orFonce,
                  side: BorderSide(
                      color: AppColors.or.withValues(alpha: 0.5))),
              onPressed: _enCours ? null : _importer,
            ),
            if (widget.valeur.isNotEmpty) ...[
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  widget.valeur,
                  width: 58,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 58,
                    height: 44,
                    color: AppColors.or.withValues(alpha: 0.12),
                    child: const Icon(Icons.image_outlined,
                        size: 18, color: AppColors.orFonce),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (_erreur != null) ...[
          const SizedBox(height: 5),
          Text(_erreur!,
              style: TextStyle(fontSize: 11.5, color: AppColors.flamme)),
        ],
      ],
    );
  }
}
