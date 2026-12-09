/// ⭐ V2.29.7 — MODAL DE CRÉATION / ÉDITION / SUPPRESSION D'UNE ENTITÉ.
///
/// Reproduit les modals du back-office web : formulaire fidèle au modèle
/// Prisma (cf. formulaires_entites.dart), enregistrement via
///   POST   /admin/api/<entité>          (création)
///   PATCH  /admin/api/<entité>/<id>     (édition)
///   DELETE /admin/api/<entité>/<id>     (suppression, confirmation)
/// avec les messages d'erreur FR du serveur affichés dans le modal
/// (ex. 409 VIDEO_SUPPRIMEE → confirmation de réintégration V3.86).
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/api/api_client.dart';
import '../core/formulaires_entites.dart';
import '../core/choisir_image.dart';
import '../widgets/kit_backoffice.dart';

/// Ouvre le modal d'édition/création. Retourne true si une mutation a
/// réussi (le module recharge sa liste).
Future<bool> ouvrirModalEntite(
  BuildContext context, {
  required String entite,
  required String titreModule,
  required ConfigFormulaire formulaire,
  Map<String, dynamic>? item,
  bool creationAdmin = false,
}) async {
  final resultat = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.carte,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _ModalEditionEntite(
      entite: entite,
      titreModule: titreModule,
      formulaire: formulaire,
      item: item,
      creationAdmin: creationAdmin,
    ),
  );
  return resultat == true;
}

class _ModalEditionEntite extends StatefulWidget {
  final String entite;
  final String titreModule;
  final ConfigFormulaire formulaire;
  final Map<String, dynamic>? item;
  final bool creationAdmin;

  const _ModalEditionEntite({
    required this.entite,
    required this.titreModule,
    required this.formulaire,
    this.item,
    this.creationAdmin = false,
  });

  @override
  State<_ModalEditionEntite> createState() => _ModalEditionEntiteState();
}

class _ModalEditionEntiteState extends State<_ModalEditionEntite> {
  final _controleurs = <String, TextEditingController>{};
  final _formKey = GlobalKey<FormState>();
  bool _charge = false;
  String? _erreur;
  bool _reintegration = false; // garde V3.86 (vidéos supprimées)
  // ⭐ V2.29.8 — options des champs 'ref' (ex. servantId → servants).
  final _refs = <String, List<dynamic>>{};

  bool get _edition => widget.item != null;

  /// Formulaire sans champ (ex. Dons : suppression seule, comme le web
  /// qui n'a qu'un DeleteButton sur ces tables).
  bool get _suppressionSeule =>
      widget.formulaire.champs.isEmpty && _edition;

  @override
  void initState() {
    super.initState();
    for (final c in widget.formulaire.champs) {
      final v = widget.item?[c.cle];
      String initial = '';
      if (v != null) {
        if (v is List) {
          initial = v.join(', ');
        } else if (v is bool) {
          initial = v ? 'true' : 'false';
        } else {
          initial = '$v';
          // Date ISO → format lisible du champ datetime-local.
          if (c.type == 'date') {
            final d = DateTime.tryParse('$v');
            if (d != null) initial = _isoLocal(d);
          }
          if (c.type == 'bool') initial = '$v';
        }
      }
      _controleurs[c.cle] = TextEditingController(text: initial);
    }
    _chargerRefs();
  }

  /// Charge les options des champs 'ref' (une requête par entité référencée
  /// — mêmes listes que les selects du web, servies par ENTITY_MAP).
  Future<void> _chargerRefs() async {
    final entites = widget.formulaire.champs
        .where((c) => c.type == 'ref' && c.refEntity.isNotEmpty)
        .map((c) => c.refEntity)
        .toSet();
    for (final e in entites) {
      try {
        final data = await ApiClient.instance.getJson('/admin/api/$e');
        if (!mounted) return;
        setState(() {
          _refs[e] = (data is List)
              ? data
              : ((data?['items'] as List?) ?? const []);
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _refs[e] = const []);
      }
    }
  }

  String _isoLocal(DateTime d) {
    final deux = (int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${deux(d.month)}-${deux(d.day)}'
        'T${deux(d.hour)}:${deux(d.minute)}';
  }

  @override
  void dispose() {
    for (final c in _controleurs.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _charge = true;
      _erreur = null;
    });
    try {
      final corps = normaliserCorps(
          widget.formulaire.champs,
          _controleurs.map((k, v) => MapEntry(k, v.text)));
      if (_reintegration) corps['reintegration'] = true;
      if (widget.creationAdmin) {
        // Route dédiée des comptes staff (web : /admin/users/new).
        await ApiClient.instance.postJson('/admin/api/users/create-admin',
            body: corps);
      } else if (_edition) {
        await ApiClient.instance
            .patchJson('/admin/api/${widget.entite}/${widget.item!['id']}',
                body: corps);
      } else {
        await ApiClient.instance
            .postJson('/admin/api/${widget.entite}', body: corps);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() {
        _erreur = e.message;
        _charge = false;
      });
    } catch (_) {
      setState(() {
        _erreur = 'Enregistrement impossible — vérifiez votre connexion.';
        _charge = false;
      });
    }
  }

  Future<void> _supprimer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.carte,
        title: Text('Supprimer ?',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.encre)),
        content: Text(
            'Cette action retire définitivement l\'élément du ${widget.titreModule}.',
            style: TextStyle(fontSize: 13.5, color: AppColors.encreMoyen)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Annuler',
                  style: TextStyle(color: AppColors.encreMoyen))),
          FilledButton(
              style:
                  FilledButton.styleFrom(backgroundColor: AppColors.flamme),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _charge = true);
    try {
      await ApiClient.instance
          .deleteJson('/admin/api/${widget.entite}/${widget.item!['id']}');
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() {
        _erreur = e.message;
        _charge = false;
      });
    } catch (_) {
      setState(() {
        _erreur = 'Suppression impossible — vérifiez votre connexion.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
              decoration: const BoxDecoration(
                  border:
                      Border(bottom: BorderSide(color: AppColors.bordure))),
              child: Text(
                  _edition
                      ? 'Modifier — ${widget.titreModule}'
                      : 'Nouveau — ${widget.titreModule}',
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.encre)),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_suppressionSeule)
                        Text(
                            'Ce module n\'a pas de formulaire d\'édition sur '
                            'le web — la suppression reste disponible.',
                            style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.encreMoyen,
                                height: 1.5))
                      else
                        for (final c in widget.formulaire.champs) ...[
                          _champ(c),
                          const SizedBox(height: 12),
                        ],
                      if (_erreur != null) ...[
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color:
                                AppColors.flamme.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                                color: AppColors.flamme
                                    .withValues(alpha: 0.45)),
                          ),
                          child: Text(_erreur!,
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.flammeFonce,
                                  height: 1.45)),
                        ),
                        // ⭐ V3.86 — une vidéo supprimée ne peut être
                        // réintégrée qu'avec confirmation explicite.
                        if (_erreur!.contains('réintégrer') ||
                            _erreur!.contains('réintégration')) ...[
                          const SizedBox(height: 8),
                          CheckboxListTile(
                            value: _reintegration,
                            onChanged: (v) =>
                                setState(() => _reintegration = v == true),
                            title: const Text(
                                'Confirmer la réintégration de ce média',
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.encre)),
                            controlAffinity:
                                ListTileControlAffinity.leading,
                            activeColor: AppColors.or,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ],
                        const SizedBox(height: 4),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.bordure))),
              child: Row(
                children: [
                  if (_edition) ...[
                    BOBouton('Supprimer',
                        onPresser: _supprimer,
                        icone: Icons.delete_outline,
                        secondaire: true),
                    const SizedBox(width: 10),
                  ],
                  if (!_suppressionSeule)
                    Expanded(
                      child: BOBouton(
                          _edition ? 'Enregistrer' : 'Créer',
                          onPresser: _enregistrer,
                          charge: _charge,
                          icone: Icons.check),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _champ(ConfigChamp c) {
    final ctrl = _controleurs[c.cle]!;
    switch (c.type) {
      case 'ref':
        final items = _refs[c.refEntity];
        final existe = (items ?? const [])
            .any((o) => '${o['id']}' == ctrl.text);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.encre)),
            const SizedBox(height: 6),
            items == null
                ? const Padding(
                    padding: EdgeInsets.all(6),
                    child: SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.or)),
                  )
                : DropdownButtonFormField<String>(
                    value: ctrl.text.isEmpty || !existe ? null : ctrl.text,
                    items: [
                      for (final o in items)
                        DropdownMenuItem(
                            value: '${o['id']}',
                            child: Text('${o[c.refLabel] ?? o['id']}')),
                    ],
                    onChanged: (v) => setState(() => ctrl.text = v ?? ''),
                    validator: (v) =>
                        c.requis && (v == null || v.isEmpty) ? 'Requis' : null,
                    decoration: _decoration(c),
                  ),
          ],
        );
      case 'bool':
        return SwitchListTile(
          value: ctrl.text == 'true',
          onChanged: (v) => setState(() => ctrl.text = v ? 'true' : 'false'),
          title: Text(c.label,
              style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.encre)),
          activeColor: AppColors.or,
          contentPadding: EdgeInsets.zero,
        );
      case 'select':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.encre)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: c.options.contains(ctrl.text) || ctrl.text.isNotEmpty
                  ? ctrl.text
                  : null,
              items: [
                for (final o in c.options)
                  DropdownMenuItem(value: o, child: Text(o)),
              ],
              onChanged: (v) => setState(() => ctrl.text = v ?? ''),
              validator: (v) =>
                  c.requis && (v == null || v.isEmpty) ? 'Requis' : null,
              decoration: _decoration(c),
            ),
          ],
        );
      case 'date':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.encre)),
            const SizedBox(height: 6),
            TextFormField(
              controller: ctrl,
              keyboardType: TextInputType.datetime,
              validator: (v) =>
                  c.requis && (v == null || v.trim().isEmpty)
                      ? 'Requis'
                      : (DateTime.tryParse(v ?? '') == null
                          ? 'Format attendu : 2026-12-25T18:30'
                          : null),
              decoration: _decoration(c)
                  .copyWith(hintText: '2026-12-25T18:30 (heure locale)'),
            ),
          ],
        );
      case 'zone':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.encre)),
            const SizedBox(height: 6),
            TextFormField(
              controller: ctrl,
              maxLines: 4,
              validator: (v) =>
                  c.requis && (v == null || v.trim().isEmpty) ? 'Requis' : null,
              decoration: _decoration(c),
            ),
          ],
        );
      default:
        // ⭐ V2.29.10 — champs IMAGE (photoUrl, imageUrl, coverUrl,
        // avatarUrl…) : le bouton « Importer une image » pousse le fichier
        // vers les routes FormData du web (stockage GitHub, ≤ 15 Mo) et
        // remplit le champ avec l'URL publique. La saisie manuelle d'URL
        // reste possible (même comportement que le web).
        if (estChampImage(c.cle))
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.label,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.encre)),
              const SizedBox(height: 6),
              TextField(
                controller: ctrl,
                decoration: _decoration(c),
              ),
              BOImporterImage(
                cheminUpload: cheminUploadImage(widget.entite),
                valeur: ctrl.text,
                surChoisie: (url) => setState(() => ctrl.text = url),
              ),
            ],
          );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.encre)),
            const SizedBox(height: 6),
            TextFormField(
              controller: ctrl,
              keyboardType:
                  c.type == 'nombre' ? TextInputType.number : null,
              validator: (v) =>
                  c.requis && (v == null || v.trim().isEmpty) ? 'Requis' : null,
              decoration: _decoration(c),
            ),
          ],
        );
    }
  }

  InputDecoration _decoration(ConfigChamp c) {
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
