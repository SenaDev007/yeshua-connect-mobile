/// ⭐ V2.29.9 — MODULES SPÉCIALISÉS COMPLÉMENTAIRES (parité web totale).
///
/// Port natif des derniers modules restés côté web :
///  · **Vies transformées** — modération des témoignages de croyants :
///    valider & publier, rejeter avec note interne, remettre en attente
///    (retrait du site public), supprimer — mêmes PATCH/DELETE que
///    vie-transformee-actions.tsx sur /admin/api/croyantstemoignages ;
///  · **Membres Live** — table des participants du direct (page serveur
///    du web) : lecture via /admin/api/livemembers, mêmes statistiques ;
///  · **YouTube Setup** — OAuth navigateur : POST /api/youtube/oauth/start
///    { clientId, clientSecret } → { authUrl } ouverte dans le navigateur
///    système (consentement Google → callback serveur), URI de redirection
///    à déclarer dans Google Cloud Console ;
///  · **Vidéos — convenances lourdes** : upload de FICHIER VIDÉO par
///    tranches (~8 Mo, URL pré-signée fraîche à chaque morceau, réessais
///    individuels, assemblage R2 — port de src/lib/upload-sequentiel.ts),
///    boutons de SYNCHRONISATION YouTube/TikTok et SUPPRESSION EN MASSE
///    (POST /admin/api/videos/bulk-delete par lots de 50).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../core/formulaires_entites.dart';
import '../../widgets/kit_backoffice.dart';
import 'modules_entites.dart';

// ═══════════════════════════════════════════════════════════════════
//  UPLOAD SÉQUENTIEL PAR MORCEAUX (port de upload-sequentiel.ts V3.51+)
// ═══════════════════════════════════════════════════════════════════

/// Protocole multipart R2 (route /api/videos/[id]/multipart — actions
/// create | part | complete | abort) :
///   ① create → { uploadId, key, partSize, partCount, publicUrl } ;
///   ② part × N → URL pré-signée FRAÎCHE demandée à la volée, PUT du
///      morceau (~8 Mo) avec réessai INDIVIDUEL (3 tentatives — un échec
///      ne redémarre jamais tout) ;
///   ③ complete → R2 assemble les morceaux en l'objet final ;
///   ④ abort → nettoyage best-effort (annulation/échec définitif).
Future<String> uploaderFichierParMorceaux({
  required String endpoint,
  required File fichier,
  required String contentType,
  void Function(int pourcent, int partie, int total)? onProgression,
}) async {
  final taille = fichier.lengthSync();
  if (taille == 0) throw Exception('Fichier vide (0 octet) — rien à envoyer.');

  Future<Map<String, dynamic>> appel(Map<String, dynamic> corps) async =>
      Map<String, dynamic>.from(
          await ApiClient.instance.postJson(endpoint, body: corps));

  Future<void> abandonner(String uploadId, String cle) async {
    try {
      await appel({'action': 'abort', 'uploadId': uploadId, 'key': cle});
    } catch (_) {
      // Nettoyage best-effort — comme le web (abort ignoré).
    }
  }

  // ─── ① Session multipart ───
  final session = await appel({
    'action': 'create',
    'contentType': contentType,
    'filename': fichier.path.split('/').last,
    'fileSize': taille,
  });
  final uploadId = '${session['uploadId']}';
  final cle = '${session['key']}';
  final partSize = (session['partSize'] as num?)?.toInt() ?? (8 * 1024 * 1024);
  final partCount = (session['partCount'] as num?)?.toInt() ?? 1;

  // ─── ② Envoi SÉQUENTIEL des morceaux ───
  final morceaux = <Map<String, dynamic>>[];
  var octetsTermines = 0;
  final acces = fichier.openSync();
  try {
    for (var partie = 1; partie <= partCount; partie++) {
      final debut = (partie - 1) * partSize;
      final fin = (debut + partSize > taille) ? taille : debut + partSize;
      acces.setPositionSync(debut);
      final Uint8List morceau = acces.readSync(fin - debut);

      String? etag;
      String derniereErreur = '';
      for (var tentative = 1; tentative <= 3; tentative++) {
        try {
          // URL pré-signée FRAÎCHE à chaque tentative (jamais expirée).
          final reponsePart = await appel({
            'action': 'part',
            'uploadId': uploadId,
            'key': cle,
            'partNumber': partie,
          });
          etag = await ApiClient.instance.putMorceauEtEtag(
            '${reponsePart['url']}',
            morceau,
            progression: (envoyes, total) {
              final cumul = octetsTermines +
                  (envoyes < morceau.length ? envoyes : morceau.length);
              onProgression?.call(
                  (cumul * 100 ~/ taille), partie, partCount);
            },
          );
          break; // morceau envoyé ✔
        } catch (e) {
          derniereErreur = '$e';
          if (tentative < 3) {
            // Attente entre tentatives (1200 ms puis 3000 ms — web).
            await Future<void>.delayed(Duration(
                milliseconds: tentative == 1 ? 1200 : 3000));
          }
        }
      }

      if (etag == null) {
        // Échec définitif du morceau → abort (nettoie les morceaux envoyés).
        await abandonner(uploadId, cle);
        throw Exception(
            'Le morceau $partie/$partCount n\'a pas pu être envoyé après '
            '3 tentatives ($derniereErreur). Réessayez : l\'envoi reprend '
            'depuis le début du fichier, morceau par morceau.');
      }

      morceaux.add({'partNumber': partie, 'etag': etag});
      octetsTermines = fin;
      onProgression?.call(octetsTermines * 100 ~/ taille, partie, partCount);
    }
  } finally {
    await acces.close();
  }

  // ─── ③ Assemblage final ───
  await appel({
    'action': 'complete',
    'uploadId': uploadId,
    'key': cle,
    'parts': morceaux,
  });

  return '${session['publicUrl']}';
}

/// Type MIME du fichier vidéo d'après l'extension (posé sur l'objet R2).
String mimeVideo(String chemin) {
  final bas = chemin.toLowerCase();
  if (bas.endsWith('.webm')) return 'video/webm';
  if (bas.endsWith('.mov')) return 'video/quicktime';
  if (bas.endsWith('.mkv')) return 'video/x-matroska';
  if (bas.endsWith('.m4v')) return 'video/x-m4v';
  return 'video/mp4';
}

// ═══════════════════════════════════════════════════════════════════
//  MODULE VIDÉOS (table générique + convenances lourdes du web)
// ═══════════════════════════════════════════════════════════════════

/// Le module Vidéos = table générique + les 4 convenances du web :
/// synchronisation YouTube / TikTok, upload de fichier par tranches,
/// suppression en masse.
class VideosAdminScreen extends StatelessWidget {
  const VideosAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ModuleEntiteAdmin(
      config: kModulesEntitesAdmin[4],
      construireActions: (context, rafraichir) => [
        BOBouton('Synchroniser YouTube',
            onPresser: () => _synchro(context, true, rafraichir),
            icone: Icons.smart_display_outlined,
            secondaire: true),
        BOBouton('Synchroniser TikTok',
            onPresser: () => _synchro(context, false, rafraichir),
            icone: Icons.music_note_outlined,
            secondaire: true),
        BOBouton('Uploader un fichier vidéo',
            onPresser: () => _uploaderFichier(context, rafraichir),
            icone: Icons.upload_file_outlined),
        BOBouton('Suppression en masse',
            onPresser: () => _suppressionMasse(context, rafraichir),
            icone: Icons.cleaning_services_outlined,
            secondaire: true),
      ],
    );
  }

  /// POST /admin/api/videos/sync-youtube | sync-tiktok
  /// { servantCode: null | 'afrika' | 'kongo' } — comme les onglets du
  /// web. YouTube → { ajoutees, ignorees, sautees, filtrees } ;
  /// TikTok → réponse multi-comptes quand servantCode est null.
  Future<void> _synchro(
      BuildContext context, bool youtube, VoidCallback rafraichir) async {
    final choix = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppColors.carte,
        title: Text(
            youtube ? 'Synchroniser YouTube' : 'Synchroniser TikTok',
            style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.encre)),
        children: [
          for (final c in const [
            ('', 'Tous les serviteurs'),
            ('afrika', 'Sœur Afrika'),
            ('kongo', 'Pasteur Kongo'),
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(c.$1),
              child: Text(c.$2,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.encre)),
            ),
        ],
      ),
    );
    if (choix == null) return;
    if (!context.mounted) return;
    final messager = ScaffoldMessenger.of(context);
    messager.showSnackBar(SnackBar(
        content: Text(youtube
            ? 'Synchronisation YouTube en cours…'
            : 'Synchronisation TikTok en cours…'),
        backgroundColor: AppColors.pourpre));
    try {
      final data = Map<String, dynamic>.from(await ApiClient.instance.postJson(
          '/admin/api/videos/${youtube ? 'sync-youtube' : 'sync-tiktok'}',
          body: {'servantCode': choix.isEmpty ? null : choix}));
      messager.clearSnackBars();
      final detail = youtube
          ? '${data['ajoutees'] ?? 0} ajoutée(s), '
              '${data['ignorees'] ?? 0} ignorée(s), '
              '${data['sautees'] ?? 0} sautée(s), '
              '${data['filtrees'] ?? 0} filtrée(s)'
          : (data['resultats'] is List
              ? (data['resultats'] as List)
                  .map((r) => '${r['servantCode']}: +${r['ajoutees'] ?? 0}')
                  .join(' · ')
              : '${data['ajoutees'] ?? 0} ajoutée(s)');
      messager.showSnackBar(SnackBar(
          content: Text('Synchronisation terminée — $detail'),
          backgroundColor: const Color(0xFF166534)));
      rafraichir();
    } catch (e) {
      messager.clearSnackBars();
      messager.showSnackBar(SnackBar(
          content: Text('Synchronisation impossible : $e'),
          backgroundColor: AppColors.flamme));
    }
  }

  /// Upload d'un FICHIER vidéo local par tranches : création de la fiche
  /// (POST /admin/api/videos, comme le modal web), envoi multipart R2,
  /// commit de l'URL publique (PATCH videoUrl — l'API générique, au lieu
  /// de la route /upload du web qui n'existe plus côté serveur).
  Future<void> _uploaderFichier(
      BuildContext context, VoidCallback rafraichir) async {
    // Serviteurs chargés AVANT l'ouverture du dialog (sélecteur du modal
    // web : db.servant.findMany → select servantId).
    List<dynamic> servants = [];
    try {
      final data = await ApiClient.instance.getJson('/admin/api/servants');
      servants = (data is List) ? data : ((data?['items'] as List?) ?? const []);
    } catch (_) {
      servants = const [];
    }
    PlatformFile? choisi;
    final ctrlTitre = TextEditingController();
    final ctrlDescription = TextEditingController();
    String servantId = '';
    String rubrique = '';
    bool enCours = false;
    int pourcent = 0;
    String phase = '';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text('Uploader un fichier vidéo',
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
                  icon: const Icon(Icons.video_file_outlined, size: 18),
                  label: Text(choisi == null
                      ? 'Choisir un fichier…'
                      : '${choisi!.name} (${choisi!.size ~/ 1024} Ko)'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.orFonce,
                      side: BorderSide(color: AppColors.or.withValues(alpha: .5))),
                  onPressed: enCours
                      ? null
                      : () async {
                          final r = await FilePicker.platform.pickFiles(
                              type: FileType.video);
                          if (r != null && r.files.single.path != null) {
                            setLocal(() => choisi = r.files.single);
                          }
                        },
                ),
                const SizedBox(height: 12),
                TextField(
                    controller: ctrlTitre,
                    enabled: !enCours,
                    decoration: const InputDecoration(
                        labelText: 'Titre de la vidéo *')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: servantId,
                  items: [
                    for (final s in servants)
                      DropdownMenuItem(
                          value: '${s['id']}',
                          child: Text('${s['shortName'] ?? s['id']}')),
                  ],
                  onChanged: enCours
                      ? null
                      : (v) => setLocal(() => servantId = v ?? ''),
                  decoration: const InputDecoration(labelText: 'Serviteur *'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: rubrique,
                  items: [
                    for (final r in kRubriquesVideo)
                      DropdownMenuItem(
                          value: r,
                          child: Text(r.isEmpty
                              ? 'Rubrique automatique'
                              : r)),
                  ],
                  onChanged: enCours
                      ? null
                      : (v) => setLocal(() => rubrique = v ?? ''),
                  decoration:
                      const InputDecoration(labelText: 'Rubrique'),
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlDescription,
                    enabled: !enCours,
                    maxLines: 2,
                    decoration: const InputDecoration(
                        labelText: 'Description')),
                if (enCours) ...[
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                      value: pourcent / 100, color: AppColors.or, backgroundColor: AppColors.bordure),
                  const SizedBox(height: 6),
                  Text('$phase $pourcent%',
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColors.encreMoyen)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: enCours ? null : () => Navigator.of(ctx).pop(),
                child:
                    Text('Fermer', style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: (enCours ||
                        choisi == null ||
                        ctrlTitre.text.trim().isEmpty ||
                        servantId.isEmpty)
                    ? null
                    : () async {
                        setLocal(() {
                          enCours = true;
                          phase = 'Création de la fiche…';
                          pourcent = 0;
                        });
                        final messager = ScaffoldMessenger.of(ctx);
                        try {
                          // ① Création de la fiche (comme le modal web :
                          //    isLive false, vues 0, catégorie).
                          final fiche = Map<String, dynamic>.from(
                              await ApiClient.instance.postJson(
                                  '/admin/api/videos',
                                  body: {
                                    'servantId': servantId,
                                    'title': ctrlTitre.text.trim(),
                                    if (ctrlDescription.text.trim().isNotEmpty)
                                      'description':
                                          ctrlDescription.text.trim(),
                                    if (rubrique.isNotEmpty)
                                      'category': rubrique,
                                    'isLive': false,
                                    'views': 0,
                                    'duration': '',
                                  }));
                          final id = '${fiche['id']}';
                          // ② Envoi du fichier par tranches vers R2.
                          setLocal(() => phase = 'Envoi du fichier…');
                          final chemin = choisi!.path!;
                          final urlPublique =
                              await uploaderFichierParMorceaux(
                            endpoint: '/api/videos/$id/multipart',
                            fichier: File(chemin),
                            contentType: mimeVideo(chemin),
                            onProgression: (p, partie, total) {
                              setLocal(() {
                                pourcent = p;
                                phase =
                                    'Morceau $partie/$total — ';
                              });
                            },
                          );
                          // ③ Commit : persister l'URL R2 en base.
                          setLocal(() {
                            phase = 'Finalisation…';
                            pourcent = 100;
                          });
                          await ApiClient.instance.patchJson(
                              '/admin/api/videos/$id',
                              body: {'videoUrl': urlPublique});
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

  /// Suppression en masse : sélection multiple des vidéos puis POST
  /// /admin/api/videos/bulk-delete { ids } — par lots de 50 (comme le
  /// web, TAILLE_LOT = 50 ; suppression PHYSIQUE + purge R2).
  Future<void> _suppressionMasse(
      BuildContext context, VoidCallback rafraichir) async {
    final selection = <String>{};
    // Liste chargée AVANT le dialog (GET ?limit=1000 — toutes les vidéos).
    List<dynamic> videos = [];
    try {
      final data = await ApiClient.instance
          .getJson('/admin/api/videos', queryParameters: {'limit': '1000'});
      videos = (data is List) ? data : ((data?['items'] as List?) ?? const []);
    } catch (_) {
      videos = const [];
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text('Suppression en masse',
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          content: SizedBox(
            width: 380,
            child: videos.isEmpty
                ? const Text('Aucune vidéo.',
                    style: TextStyle(color: AppColors.encreMoyen, fontSize: 13))
                : SizedBox(
                    height: 300,
                    child: ListView(
                      children: [
                        for (final v in videos)
                          CheckboxListTile(
                            dense: true,
                            value: selection.contains('${v['id']}'),
                            onChanged: (c) => setLocal(() => c == true
                                ? selection.add('${v['id']}')
                                : selection.remove('${v['id']}')),
                            title: Text('${v['title'] ?? '—'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13, color: AppColors.encre)),
                            subtitle: Text(
                                '${v['servant']?['shortName'] ?? '—'}'
                                ' · ${v['category'] ?? '—'}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.encreMoyen)),
                          ),
                      ],
                    ),
                  ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child:
                    Text('Fermer', style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor:
                        selection.isEmpty ? AppColors.encreEteinte : AppColors.flamme),
                onPressed: selection.isEmpty
                    ? null
                    : () async {
                        final messager = ScaffoldMessenger.of(ctx);
                        var supprimees = 0;
                        var introuvables = 0;
                        const tailleLot = 50;
                        final ids = selection.toList();
                        try {
                          for (var depart = 0;
                              depart < ids.length;
                              depart += tailleLot) {
                            final lot = ids.sublist(
                                depart,
                                (depart + tailleLot > ids.length)
                                    ? ids.length
                                    : depart + tailleLot);
                            final r = Map<String, dynamic>.from(
                                await ApiClient.instance.postJson(
                                    '/admin/api/videos/bulk-delete',
                                    body: {'ids': lot}));
                            supprimees +=
                                (r['supprimees'] as num?)?.toInt() ?? lot.length;
                            introuvables +=
                                (r['introuvables'] as num?)?.toInt() ?? 0;
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          rafraichir();
                          messager.showSnackBar(SnackBar(
                              content: Text(
                                  '$supprimees vidéo(s) supprimée(s) définitivement'
                                  '${introuvables > 0 ? ', $introuvables introuvable(s)' : ''}'),
                              backgroundColor: const Color(0xFF166534)));
                        } catch (e) {
                          messager.showSnackBar(SnackBar(
                              content: Text('Suppression impossible : $e'),
                              backgroundColor: AppColors.flamme));
                        }
                      },
                child: Text('Supprimer (${selection.length})')),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  (fin du module Vidéos enrichi)
// ═══════════════════════════════════════════════════════════════════

// ═══════════════════════════════════════════════════════════════════
//  VIES TRANSFORMÉES (modération des témoignages de croyants)
// ═══════════════════════════════════════════════════════════════════

/// Même contrat que vie-transformee-actions.tsx : PATCH
/// /admin/api/croyantstemoignages/[id] avec { statut, publishedAt,
/// noteAdmin } et DELETE.
class ViesTransformeeAdminScreen extends StatefulWidget {
  const ViesTransformeeAdminScreen({super.key});

  @override
  State<ViesTransformeeAdminScreen> createState() =>
      _ViesTransformeeAdminScreenState();
}

class _ViesTransformeeAdminScreenState
    extends State<ViesTransformeeAdminScreen> {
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
          .getJson('/admin/api/croyantstemoignages', queryParameters: {
        'limit': '200',
      });
      if (!mounted) return;
      setState(() {
        _items = (data is List)
            ? data
            : ((data?['items'] as List?) ?? const []);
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
        _erreur = 'Impossible de charger les témoignages.';
        _charge = false;
      });
    }
  }

  Future<void> _patch(Map<String, dynamic> t, Map<String, dynamic> corps) async {
    try {
      await ApiClient.instance
          .patchJson('/admin/api/croyantstemoignages/${t['id']}', body: corps);
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Action impossible — vérifiez votre connexion.');
    }
  }

  Future<void> _supprimer(Map<String, dynamic> t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.carte,
        title: const Text('Supprimer définitivement ce témoignage ?',
            style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.encre)),
        content: const Text(
            'Les données du témoin seront effacées.',
            style: TextStyle(color: AppColors.encreMoyen, fontSize: 13)),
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
      await ApiClient.instance
          .deleteJson('/admin/api/croyantstemoignages/${t['id']}');
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Suppression impossible — vérifiez votre connexion.');
    }
  }

  Future<void> _rejeter(Map<String, dynamic> t) async {
    final ctrl = TextEditingController(text: '${t['noteAdmin'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.carte,
        title: const Text('Rejeter le témoignage',
            style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.encre)),
        content: TextField(
            controller: ctrl,
            maxLines: 3,
            decoration: const InputDecoration(
                labelText:
                    'Note interne (motif du rejet, remarque de relecture…)')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Annuler', style: TextStyle(color: AppColors.encreMoyen))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.flamme),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Confirmer le rejet')),
        ],
      ),
    );
    if (ok != true) return;
    final note = ctrl.text.trim();
    await _patch(t, {'statut': 'rejete', 'noteAdmin': note.isEmpty ? null : note});
  }

  @override
  Widget build(BuildContext context) {
    final attente =
        _items.where((t) => '${t['statut'] ?? ''}' == 'en_attente').length;
    final publies =
        _items.where((t) => '${t['statut'] ?? ''}' == 'publie').length;
    final rejetes =
        _items.where((t) => '${t['statut'] ?? ''}' == 'rejete').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Vies transformées',
            sousTitre:
                'Modération des témoignages de croyants — valider, rejeter '
                'avec note, retirer du site public (V4.48).'),
        Row(
          children: [
            Expanded(
                child: BOStat(
                    icone: Icons.hourglass_top,
                    valeur: '$attente',
                    libelle: 'En attente',
                    couleur: AppColors.orFonce)),
            const SizedBox(width: 10),
            Expanded(
                child: BOStat(
                    icone: Icons.verified_outlined,
                    valeur: '$publies',
                    libelle: 'Publiés',
                    couleur: const Color(0xFF15803D))),
            const SizedBox(width: 10),
            Expanded(
                child: BOStat(
                    icone: Icons.cancel_outlined,
                    valeur: '$rejetes',
                    libelle: 'Rejetés',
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
          const BOVide('Aucun témoignage de croyant.')
        else
          for (final t in _items) _carte(Map<String, dynamic>.from(t)),
      ],
    );
  }

  Widget _carte(Map<String, dynamic> t) {
    final statut = '${t['statut'] ?? 'en_attente'}';
    final (badgeCouleur, badgeTexte) = switch (statut) {
      'publie' => (const Color(0xFF15803D), 'Publié'),
      'rejete' => (AppColors.flamme, 'Rejeté'),
      _ => (AppColors.orFonce, 'En attente'),
    };
    return BOCarteListe(
      actions: [
        if (statut != 'publie')
          BOAction(statut == 'rejete' ? 'Republier' : 'Valider & publier',
              icone: Icons.verified_outlined,
              couleur: const Color(0xFF166534),
              onPresser: () => _patch(t, {
                    'statut': 'publie',
                    'publishedAt': DateTime.now()
                        .toUtc()
                        .toIso8601String(),
                  })),
        if (statut == 'en_attente')
          BOAction('Rejeter',
              icone: Icons.cancel_outlined,
              couleur: AppColors.flamme,
              onPresser: () => _rejeter(t)),
        if (statut == 'publie')
          BOAction('Retirer du site',
              icone: Icons.visibility_off_outlined,
              couleur: AppColors.flammeFonce,
              onPresser: () => _patch(
                  t, {'statut': 'en_attente', 'publishedAt': null})),
        BOAction('Supprimer',
            icone: Icons.delete_outline,
            couleur: AppColors.flammeFonce,
            onPresser: () => _supprimer(t)),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${t['titre'] ?? '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
              ),
              BOBadge(badgeTexte,
                  fond: badgeCouleur.withValues(alpha: 0.14),
                  texteCouleur: badgeCouleur),
            ],
          ),
          const SizedBox(height: 4),
          Text('${t['nom'] ?? '—'}'
              '${t['pays'] != null ? ' · ${t['pays']}' : ''}'
              '${t['ville'] != null ? ' (${t['ville']})' : ''}',
              style: const TextStyle(
                  fontSize: 11.5, color: AppColors.encreMoyen)),
          const SizedBox(height: 5),
          Text('${t['contenu'] ?? ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12, height: 1.4, color: AppColors.encre)),
          if (statut == 'rejete' && t['noteAdmin'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text('Note : ${t['noteAdmin']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11, fontStyle: FontStyle.italic,
                      color: AppColors.encreMoyen)),
            ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  MEMBRES LIVE (participants du direct — page serveur du web)
// ═══════════════════════════════════════════════════════════════════

/// Lecture seule : /admin/api/livemembers (même table que
/// /admin/live-members — db.liveMember.findMany orderBy createdAt desc).
class MembresLiveAdminScreen extends StatefulWidget {
  const MembresLiveAdminScreen({super.key});

  @override
  State<MembresLiveAdminScreen> createState() => _MembresLiveAdminScreenState();
}

class _MembresLiveAdminScreenState extends State<MembresLiveAdminScreen> {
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
          .getJson('/admin/api/livemembers', queryParameters: {'limit': '200'});
      if (!mounted) return;
      setState(() {
        _items = (data is List)
            ? data
            : ((data?['items'] as List?) ?? const []);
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
        _erreur = 'Impossible de charger les membres.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Mêmes statistiques que la page serveur du web.
    final semaine = DateTime.now().subtract(const Duration(days: 7));
    var actifsSemaine = 0;
    var xpTotal = 0;
    for (final m in _items) {
      final maj = DateTime.tryParse('${m['updatedAt'] ?? ''}');
      if (maj != null && maj.isAfter(semaine)) actifsSemaine++;
      xpTotal += (m['totalXp'] as num?)?.toInt() ?? 0;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Membres Live',
            sousTitre:
                'Participants des directs (identifiés par sessionId) — '
                'XP, vies regardées, activité des 7 derniers jours.'),
        Row(
          children: [
            Expanded(
                child: BOStat(
                    icone: Icons.people_outline,
                    valeur: '${_items.length}',
                    libelle: 'Membres',
                    couleur: AppColors.orFonce)),
            const SizedBox(width: 10),
            Expanded(
                child: BOStat(
                    icone: Icons.bolt_outlined,
                    valeur: '$actifsSemaine',
                    libelle: 'Actifs 7 jours',
                    couleur: const Color(0xFF15803D))),
            const SizedBox(width: 10),
            Expanded(
                child: BOStat(
                    icone: Icons.stars_outlined,
                    valeur: '$xpTotal',
                    libelle: 'XP cumulés',
                    couleur: AppColors.pourpre)),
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
          const BOVide('Aucun membre enregistré.')
        else
          for (final m in _items)
            BOCarteListe(
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.or.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(Icons.person_outline,
                        size: 17, color: AppColors.orFonce),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${m['firstName'] ?? '—'}'
                            '${m['lastName'] != null ? ' ${m['lastName']}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.encre)),
                        Text(
                            '${m['pays'] ?? m['country'] ?? '—'}'
                            '${m['city'] != null ? ' · ${m['city']}' : ''}'
                            ' · ${m['totalXp'] ?? 0} XP'
                            ' · ${m['livesWatched'] ?? 0} direct(s)'
                            '${m['_count']?['liveViewers'] != null ? ' · ${m['_count']['liveViewers']} connexion(s)' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.encreMoyen)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  YOUTUBE SETUP (OAuth navigateur)
// ═══════════════════════════════════════════════════════════════════

/// Même flux que youtube-setup-client.tsx :
///   ① l'URI de redirection est à déclarer dans Google Cloud Console ;
///   ② POST /api/youtube/oauth/start { clientId, clientSecret } →
///      { authUrl } — le consentement Google s'ouvre dans le NAVIGATEUR
///      système (le callback serveur lie le compte, comme le web) ;
///   ③ les comptes liés apparaissent dans Comptes YouTube.
class YouTubeSetupAdminScreen extends StatefulWidget {
  const YouTubeSetupAdminScreen({super.key});

  @override
  State<YouTubeSetupAdminScreen> createState() =>
      _YouTubeSetupAdminScreenState();
}

class _YouTubeSetupAdminScreenState extends State<YouTubeSetupAdminScreen> {
  final _ctrlClientId = TextEditingController();
  final _ctrlClientSecret = TextEditingController();
  List<dynamic> _comptes = [];
  bool _charge = true;
  String? _erreur;
  String? _message;
  bool _demarrage = false;

  @override
  void initState() {
    super.initState();
    _chargerComptes();
  }

  @override
  void dispose() {
    _ctrlClientId.dispose();
    _ctrlClientSecret.dispose();
    super.dispose();
  }

  Future<void> _chargerComptes() async {
    setState(() {
      _charge = true;
      _erreur = null;
    });
    try {
      final data = await ApiClient.instance.getJson('/admin/api/youtube/accounts');
      if (!mounted) return;
      setState(() {
        _comptes = (data is List)
            ? data
            : ((data?['accounts'] as List?) ??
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
        _erreur = 'Impossible de charger les comptes liés.';
        _charge = false;
      });
    }
  }

  Future<void> _demarrerOAuth() async {
    final clientId = _ctrlClientId.text.trim();
    final clientSecret = _ctrlClientSecret.text.trim();
    setState(() => _message = null);
    if (clientId.isNotEmpty && !clientId.contains('apps.googleusercontent.com')) {
      setState(() => _message =
          'Client ID invalide — il doit se terminer par .apps.googleusercontent.com.');
      return;
    }
    if (clientSecret.isNotEmpty && clientSecret.length < 20) {
      setState(() => _message =
          'Client Secret invalide (trop court) — vérifiez le copier-coller.');
      return;
    }
    setState(() => _demarrage = true);
    try {
      final data = Map<String, dynamic>.from(
          await ApiClient.instance.postJson('/api/youtube/oauth/start',
              body: {'clientId': clientId, 'clientSecret': clientSecret}));
      final authUrl = '${data['authUrl'] ?? ''}';
      if (authUrl.isEmpty) {
        setState(() {
          _message = data['error']?.toString() ??
              'Impossible de démarrer le flux OAuth.';
          _demarrage = false;
        });
        return;
      }
      // Consentement Google dans le navigateur Système (le callback
      // serveur lie ensuite le compte — même mécanique que le web).
      await launchUrl(Uri.parse(authUrl), mode: LaunchMode.externalApplication);
      if (!mounted) return;
      setState(() {
        _message =
            'Consentement Google ouvert dans votre navigateur — terminez-le '
            'puis revenez ici : le compte apparaîtra dans « Comptes YouTube ».';
        _demarrage = false;
      });
      _chargerComptes();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _message = e.message;
        _demarrage = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Erreur réseau — impossible de démarrer le flux OAuth.';
        _demarrage = false;
      });
    }
  }

  Future<void> _copierUri() async {
    final uri = '${ApiClient.instance.hoteAuthent}/api/youtube/oauth/callback';
    await Clipboard.setData(ClipboardData(text: uri));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('URI copiée : $uri'),
        backgroundColor: AppColors.pourpre));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('YouTube Setup',
            sousTitre:
                'Liaison des comptes YouTube du ministère (OAuth Google) — '
                'le consentement s\'effectue dans votre navigateur.'),
        // Étape 1 — URI de redirection
        BOCarte(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('① Google Cloud Console — URI de redirection autorisée',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.encre)),
              const SizedBox(height: 6),
              Text('${ApiClient.instance.hoteAuthent}/api/youtube/oauth/callback',
                  style: TextStyle(
                      fontSize: 12,
                      fontFamily: 'monospace',
                      color: AppColors.orFonce)),
              const SizedBox(height: 8),
              BOBouton('Copier l\'URI de redirection',
                  onPresser: _copierUri,
                  icone: Icons.copy_outlined,
                  secondaire: true),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Étape 2 — identifiants + démarrage OAuth
        BOCarte(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('② Identifiants OAuth (déjà enregistrés côté serveur)',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.encre)),
              const SizedBox(height: 10),
              TextField(
                  controller: _ctrlClientId,
                  decoration: const InputDecoration(
                      labelText: 'Client ID (…apps.googleusercontent.com)'),
                  style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              TextField(
                  controller: _ctrlClientSecret,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Client Secret'),
                  style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              _demarrage
                  ? const Center(
                      child: Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(color: AppColors.or)))
                  : BOBouton('Démarrer le lien Google (navigateur)',
                      onPresser: _demarrerOAuth,
                      icone: Icons.open_in_new),
              if (_message != null) ...[
                const SizedBox(height: 10),
                Text(_message!,
                    style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: AppColors.encreMoyen)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Étape 3 — comptes liés
        BOCarte(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('③ Comptes liés (${_comptes.length})',
                  style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.encre)),
              const SizedBox(height: 6),
              if (_charge)
                const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.or)))
              else if (_erreur != null)
                Text(_erreur!,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.flamme))
              else if (_comptes.isEmpty)
                const Text('Aucun compte YouTube lié pour l\'instant.',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.encreMoyen))
              else
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final c in _comptes)
                      BOBadge('${c['nom'] ?? c['title'] ?? c['id'] ?? '—'}',
                          fond: (c['actif'] == true
                                  ? const Color(0xFF15803D)
                                  : AppColors.encreEteinte)
                              .withValues(alpha: 0.14),
                          texteCouleur: c['actif'] == true
                              ? const Color(0xFF166534)
                              : AppColors.encreMoyen),
                  ],
                ),
              const SizedBox(height: 8),
              const Text(
                  'Gestion fine (activation de la synchro, déliaison) dans le '
                  'module « Comptes YouTube ».',
                  style: TextStyle(
                      fontSize: 11.5, color: AppColors.encreMoyen)),
            ],
          ),
        ),
      ],
    );
  }
}
