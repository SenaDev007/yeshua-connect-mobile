/// ⭐ V2.29.4 — MODULES ADMIN SPÉCIALISÉS (natif, parité web — vague 5).
///
/// Modules qui ne sont PAS des tables génériques :
///  · Bibliothèque — GET /admin/api/books (livres gratuits du ministère) ;
///  · Adoration & Louanges — les vidéos des catégories ADORATION
///    ("Adoration", "Louanges" — video-rubrics.ts), module d'Afrika ;
///  · Comptes YouTube / TikTok — GET /admin/api/{youtube,tiktok}/accounts
///    (comptes OAuth liés par serviteur, V4.26) ;
///  · Passerelles de paiement — GET /admin/api/paiements (états FedaPay /
///    Paystack, V3.83) ;
///  · Dead Man's Switch — GET /api/dead-mans-switch ({switches[]}) ;
///  · Secrétariat & Trésorerie — GET /admin/api/staff ({items}) ;
///  · Stockage R2 — GET /admin/api/r2-usage (objets du stockage).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/api/api_client.dart';
import '../../core/formulaires_entites.dart';
import '../../widgets/kit_backoffice.dart';
import '../../widgets/modal_edition_entite.dart';

// ═══════════════════════════════════════════════════════════════════
//  BIBLIOTHÈQUE (admin)
// ═══════════════════════════════════════════════════════════════════

class BibliothequeAdminScreen extends StatefulWidget {
  const BibliothequeAdminScreen({super.key});

  @override
  State<BibliothequeAdminScreen> createState() =>
      _BibliothequeAdminScreenState();
}

class _BibliothequeAdminScreenState extends State<BibliothequeAdminScreen> {
  List<dynamic> _items = [];
  bool _charge = true;
  String? _erreur;

  /// ⭐ V2.29.8 — CRUD complet du web (bibliotheque-admin-client) :
  /// POST/PATCH /admin/api/books, DELETE /admin/api/books/[id], via le
  /// même modal d'entité que les autres modules (formulaire FORM_VIDE).
  Future<void> _editer([Map<String, dynamic>? item]) async {
    final modifie = await ouvrirModalEntite(
      context,
      entite: 'books',
      titreModule: 'Bibliothèque',
      formulaire: kFormulairesEntites['books']!,
      item: item,
    );
    if (modifie) _charger();
  }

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
            : ((data?['books'] as List?) ?? (data?['items'] as List?) ?? const []);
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Bibliothèque',
            sousTitre:
                'Livres gratuits du ministère (V4.38) — '
                '${_items.length} élément(s).'),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: BOBouton('Nouveau livre',
              onPresser: () => _editer(), icone: Icons.add),
        ),
        _listeChargee(),
      ],
    );
  }

  Widget _listeChargee() {
    if (_charge) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(36),
              child: CircularProgressIndicator(color: AppColors.or)));
    }
    if (_erreur != null) return BOErreur(_erreur!, surReessayer: _charger);
    if (_items.isEmpty) return const BOVide('Aucun livre enregistré.');
    return Column(
      children: [
        for (final b in _items)
          BOCarteListe(
            onTap: () => _editer(Map<String, dynamic>.from(b)),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.or.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.menu_book_outlined,
                      size: 17, color: AppColors.orFonce),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${b['title'] ?? '—'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.encre)),
                      Text(
                          '${b['author'] ?? b['servantName'] ?? '—'}'
                          '${b['downloads'] != null ? ' · ${b['downloads']} téléchargements' : ''}',
                          style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.encreMoyen)),
                    ],
                  ),
                ),
                if (b['fileUrl'] != null || b['url'] != null)
                  BOBadge('PDF',
                      fond: AppColors.or.withValues(alpha: 0.14),
                      texteCouleur: AppColors.orFonce),
              ],
            ),
          ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  ADORATION & LOUANGES
// ═══════════════════════════════════════════════════════════════════

class AdorationAdminScreen extends StatefulWidget {
  const AdorationAdminScreen({super.key});

  @override
  State<AdorationAdminScreen> createState() => _AdorationAdminScreenState();
}

class _AdorationAdminScreenState extends State<AdorationAdminScreen> {
  List<dynamic> _items = [];
  bool _charge = true;
  String? _erreur;

  /// ⭐ V2.29.8 — même action que adoration-tabs-client.tsx : PATCH
  /// /admin/api/videos/[id] { category } (basculer Adoration ⇄ Louanges).
  Future<void> _changerRubrique(Map<String, dynamic> media) async {
    final choix = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppColors.carte,
        title: const Text('Rubrique du média',
            style: TextStyle(
                fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.encre)),
        children: [
          for (final c in const ['Adoration', 'Louanges'])
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(c),
              child: Text(c,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: '${media['category'] ?? ''}' == c
                          ? AppColors.orFonce
                          : AppColors.encre)),
            ),
        ],
      ),
    );
    if (choix == null || choix == '${media['category'] ?? ''}') return;
    try {
      await ApiClient.instance
          .patchJson('/admin/api/videos/${media['id']}', body: {'category': choix});
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Changement impossible — vérifiez votre connexion.');
    }
  }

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
      final data = await ApiClient.instance.getJson('/admin/api/videos');
      if (!mounted) return;
      final tous = (data is List) ? data : ((data?['items'] as List?) ?? const []);
      // Même filtre que la page web : CATEGORIES_ADORATION = ["Adoration",
      // "Louanges"] (video-rubrics.ts) — module d'Afrika.
      setState(() {
        _items = tous
            .where((v) => ['adoration', 'louanges']
                .contains('${v['category'] ?? ''}'.toLowerCase()))
            .toList();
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
        _erreur = 'Impossible de charger les chants.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule('Adoration & Louanges',
            sousTitre:
                'Chants d\'Afrika, chantre de l\'Éternel (V3.79) — '
                '${_items.length} média(s) dans les catégories '
                'Adoration / Louanges.'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucun chant dans les catégories Adoration / Louanges.')
        else
          for (final v in _items)
            BOCarteListe(
              child: Row(
                children: [
                  const Icon(Icons.music_note_outlined,
                      size: 18, color: AppColors.violetHalo),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${v['title'] ?? '—'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.encre)),
                        Text('${v['servant']?['shortName'] ?? v['servantCode'] ?? 'Afrika'}'
                            ' · ${v['category'] ?? '—'}',
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.encreMoyen)),
                      ],
                    ),
                  ),
                  if (v['youtubeUrl'] != null || v['youtubeId'] != null)
                    BOBadge('YouTube',
                        fond: AppColors.flamme.withValues(alpha: 0.12),
                        texteCouleur: AppColors.flammeFonce),
                ],
              ),
              actions: [
                BOAction('Rubrique',
                    icone: Icons.style_outlined,
                    couleur: AppColors.violetHalo,
                    onPresser: () =>
                        _changerRubrique(Map<String, dynamic>.from(v))),
              ],
            ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  COMPTES YOUTUBE / TIKTOK
// ═══════════════════════════════════════════════════════════════════

/// Liste des comptes OAuth liés (une classe pour les deux réseaux —
/// mêmes routes jumelles du web V4.26).
class ComptesReseauxAdminScreen extends StatefulWidget {
  final bool youtube;

  const ComptesReseauxAdminScreen({super.key, required this.youtube});

  @override
  State<ComptesReseauxAdminScreen> createState() =>
      _ComptesReseauxAdminScreenState();
}

class _ComptesReseauxAdminScreenState extends State<ComptesReseauxAdminScreen> {
  List<dynamic> _items = [];
  bool _charge = true;
  String? _erreur;

  String get _base => widget.youtube
      ? '/admin/api/youtube/accounts'
      : '/admin/api/tiktok/accounts';

  /// ⭐ V2.29.8 — mêmes actions que les clients web : PATCH { actif } pour
  /// activer/désactiver la synchro d'un compte, DELETE pour délier.
  Future<void> _action(String action, Map<String, dynamic> c) async {
    try {
      if (action == 'toggle') {
        await ApiClient.instance
            .patchJson('$_base/${c['id']}', body: {'actif': !(c['actif'] == true)});
      } else {
        await ApiClient.instance.deleteJson('$_base/${c['id']}');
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

  String get _titre =>
      widget.youtube ? 'Comptes YouTube' : 'Comptes TikTok';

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
      final data = await ApiClient.instance.getJson(widget.youtube
          ? '/admin/api/youtube/accounts'
          : '/admin/api/tiktok/accounts');
      if (!mounted) return;
      setState(() {
        _items = (data is List)
            ? data
            : ((data?['comptes'] as List?) ??
                (data?['accounts'] as List?) ??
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
        _erreur = 'Impossible de charger les comptes.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BOTitreModule(_titre,
            sousTitre:
                'Comptes OAuth liés par serviteur (V4.26) — synchro '
                'automatique des publications 2×/jour (${_items.length}).'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          BOVide('Aucun compte ${widget.youtube ? 'YouTube' : 'TikTok'} lié.')
        else
          for (final c in _items)
            BOCarteListe(
              child: Row(
                children: [
                  Icon(
                      widget.youtube
                          ? Icons.smart_display_outlined
                          : Icons.music_video_outlined,
                      size: 18,
                      color: AppColors.flamme),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            '${c['shortName'] ?? c['fullName'] ?? c['name'] ?? '—'}',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.encre)),
                        if (c['fullName'] != null &&
                            c['shortName'] != null)
                          Text('${c['fullName']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.encreMoyen)),
                      ],
                    ),
                  ),
                  if (c['code'] != null)
                    BOBadge('${c['code']}',
                        fond: AppColors.pourpre.withValues(alpha: 0.10)),
                  BOBadge(c['actif'] == true ? 'Synchro ON' : 'Synchro OFF',
                      fond: (c['actif'] == true
                              ? const Color(0xFF15803D)
                              : AppColors.encreEteinte)
                          .withValues(alpha: 0.12),
                      texteCouleur: c['actif'] == true
                          ? const Color(0xFF166534)
                          : AppColors.encreMoyen),
                ],
              ),
              actions: [
                BOAction(c['actif'] == true ? 'Désactiver' : 'Activer',
                    icone: Icons.sync_outlined,
                    couleur: AppColors.pourpre,
                    onPresser: () => _action('toggle', Map<String, dynamic>.from(c))),
                BOAction('Délier',
                    icone: Icons.link_off,
                    couleur: AppColors.flammeFonce,
                    onPresser: () => _action('delete', Map<String, dynamic>.from(c))),
              ],
            ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  PASSERELLES DE PAIEMENT
// ═══════════════════════════════════════════════════════════════════

class PaiementsAdminScreen extends StatefulWidget {
  const PaiementsAdminScreen({super.key});

  @override
  State<PaiementsAdminScreen> createState() => _PaiementsAdminScreenState();
}

class _PaiementsAdminScreenState extends State<PaiementsAdminScreen> {
  Map<String, dynamic>? _data;
  bool _charge = true;
  String? _erreur;

  /// ⭐ V2.29.8 — même flux que paiements-client.tsx : PUT
  /// /admin/api/paiements { provider, activee, environment, secretKey,
  /// publicKey } (clés touchées seulement ; secret vidé = suppression).
  Future<void> _configurer(Map<String, dynamic> p) async {
    final provider = '${p['nom'] ?? p['passerelle'] ?? p['key'] ?? ''}'.trim();
    final ctrlCle = TextEditingController();
    final ctrlPublique = TextEditingController();
    String environnement = p['environment'] ?? 'sandbox';
    bool activee = p['active'] == true || p['actif'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: Text('Configurer $provider',
              style: const TextStyle(
                  fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.encre)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  value: activee,
                  onChanged: (v) => setLocal(() => activee = v),
                  title: const Text('Passerelle activée',
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.encre)),
                  activeColor: AppColors.or,
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'sandbox', label: Text('Sandbox')),
                    ButtonSegment(value: 'live', label: Text('Live')),
                  ],
                  selected: {environnement},
                  onSelectionChanged: (s) => setLocal(() => environnement = s.first),
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: AppColors.pourpre,
                    selectedForegroundColor: Colors.white,
                    backgroundColor: AppColors.carte,
                    foregroundColor: AppColors.encreMoyen,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrlCle,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Clé secrète (vidée = conservation)',
                      hintStyle: TextStyle(fontSize: 12)),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrlPublique,
                  decoration: const InputDecoration(
                      labelText: 'Clé publique (facultative)',
                      hintStyle: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Annuler',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final corps = <String, dynamic>{
      'provider': provider,
      'activee': activee,
      'environment': environnement,
      if (ctrlCle.text.trim().isNotEmpty) 'secretKey': ctrlCle.text.trim(),
      if (ctrlPublique.text.trim().isNotEmpty)
        'publicKey': ctrlPublique.text.trim(),
    };
    try {
      await ApiClient.instance.putJson('/admin/api/paiements', body: corps);
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Enregistrement impossible — vérifiez votre connexion.');
    }
  }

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
      final data = await ApiClient.instance.getJson('/admin/api/paiements');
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
        _erreur = 'Impossible de charger les passerelles.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final etats = _data?['etats'];
    final passerelles = (etats is List)
        ? etats
        : (etats is Map ? etats.entries.toList() : const []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Passerelles de paiement',
            sousTitre:
                'FedaPay / Paystack — clés chiffrées, webhooks, activation '
                '(V3.83, super admins).'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (passerelles.isEmpty)
          const BOVide('Aucune passerelle configurée.')
        else
          for (final p in passerelles) _passerelle(p),
      ],
    );
  }

  Widget _passerelle(dynamic p) {
    final estMap = p is Map;
    final nom = estMap
        ? '${p['nom'] ?? p['passerelle'] ?? p['key'] ?? 'Passerelle'}'
        : p.toString();
    final actif = estMap &&
        ((p['active'] == true) ||
            (p['actif'] == true) ||
            (p['configuree'] == true) ||
            (p['configured'] == true));
    final detail = estMap
        ? '${p['webhook'] ?? p['webhookUrl'] ?? p['statut'] ?? p['status'] ?? ''}'
        : '';
    return BOCarteListe(
      actions: [
        BOAction('Configurer / Activer',
            icone: Icons.settings_outlined,
            couleur: AppColors.pourpre,
            onPresser: () => _configurer(Map<String, dynamic>.from(p))),
      ],
      child: Row(
        children: [
          Icon(Icons.credit_card_outlined,
              size: 18,
              color: actif ? const Color(0xFF15803D) : AppColors.encreEteinte),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
                if (detail.isNotEmpty)
                  Text(detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.encreMoyen)),
              ],
            ),
          ),
          BOBadge(actif ? 'Active' : 'Inactive',
              fond: actif
                  ? const Color(0xFF15803D).withValues(alpha: 0.12)
                  : AppColors.bordure,
              texteCouleur: actif
                  ? const Color(0xFF166534)
                  : AppColors.encreMoyen),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  DEAD MAN'S SWITCH
// ═══════════════════════════════════════════════════════════════════

class DeadMansSwitchAdminScreen extends StatefulWidget {
  const DeadMansSwitchAdminScreen({super.key});

  @override
  State<DeadMansSwitchAdminScreen> createState() =>
      _DeadMansSwitchAdminScreenState();
}

class _DeadMansSwitchAdminScreenState extends State<DeadMansSwitchAdminScreen> {
  List<dynamic> _items = [];
  bool _charge = true;
  String? _erreur;

  /// ⭐ V2.29.8 — mêmes POST que la page web : POST /api/dead-mans-switch
  /// { contenuType, contenuTitre, contenuData, delaiJours } pour enregistrer
  /// un interrupteur, POST /api/dead-mans-switch/signal { id } pour
  /// manifester sa présence.
  Future<void> _enregistrer() async {
    String contenuType = 'temoignage';
    final ctrlTitre = TextEditingController();
    final ctrlData = TextEditingController();
    final ctrlDelai = TextEditingController(text: '30');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text("Nouvel interrupteur d'urgence",
              style: TextStyle(
                  fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.encre)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  value: contenuType,
                  items: const [
                    DropdownMenuItem(value: 'temoignage', child: Text('Témoignage')),
                    DropdownMenuItem(value: 'enseignement', child: Text('Enseignement')),
                    DropdownMenuItem(value: 'video', child: Text('Vidéo')),
                    DropdownMenuItem(value: 'biographie', child: Text('Biographie')),
                  ],
                  onChanged: (v) => setLocal(() => contenuType = v ?? 'temoignage'),
                  decoration: const InputDecoration(labelText: 'Contenu d\'urgence'),
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlTitre,
                    decoration:
                        const InputDecoration(labelText: 'Titre du contenu')),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlData,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'Contenu (texte ou référence)')),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlDelai,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Délai en jours (1 à 365)')),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Annuler',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final delai = int.tryParse(ctrlDelai.text.trim()) ?? 30;
    try {
      await ApiClient.instance.postJson('/api/dead-mans-switch', body: {
        'contenuType': contenuType,
        'contenuTitre': ctrlTitre.text.trim(),
        'contenuData': ctrlData.text.trim(),
        'delaiJours': delai < 1 ? 30 : (delai > 365 ? 365 : delai),
      });
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Enregistrement impossible — vérifiez votre connexion.');
    }
  }

  Future<void> _signal(Map<String, dynamic> s) async {
    try {
      await ApiClient.instance
          .postJson('/api/dead-mans-switch/signal', body: {'id': s['id']});
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Signal impossible — vérifiez votre connexion.');
    }
  }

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
          await ApiClient.instance.getJson('/api/dead-mans-switch');
      if (!mounted) return;
      setState(() {
        _items = (data?['switches'] as List?) ?? const [];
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
        _erreur = 'Impossible de charger le dispositif.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule("Dead Man's Switch",
            sousTitre:
                'Dispositif de sécurité : signaux de vie des responsables — '
                'sans signal, les actions d\'urgence se déclenchent.'),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: BOBouton("Nouvel interrupteur d'urgence",
              onPresser: _enregistrer, icone: Icons.add_moderator_outlined),
        ),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucun interrupteur enregistré.')
        else
          for (final s in _items)
            BOCarteListe(
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined,
                      size: 18, color: AppColors.pourpre),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${s['name'] ?? s['ownerName'] ?? '—'}',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.encre)),
                        Text('${s['lastSignalAt'] ?? s['lastSignal'] ?? '—'}',
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.encreMoyen)),
                      ],
                    ),
                  ),
                  BOBadge('${s['status'] ?? 'actif'}',
                      fond: AppColors.or.withValues(alpha: 0.14),
                      texteCouleur: AppColors.orFonce),
                ],
              ),
              actions: [
                BOAction('Envoyer un signal de vie',
                    icone: Icons.waving_hand_outlined,
                    couleur: const Color(0xFF166534),
                    onPresser: () => _signal(Map<String, dynamic>.from(s))),
              ],
            ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  STAFF (accréditations des espaces)
// ═══════════════════════════════════════════════════════════════════

class StaffAdminScreen extends StatefulWidget {
  const StaffAdminScreen({super.key});

  @override
  State<StaffAdminScreen> createState() => _StaffAdminScreenState();
}

class _StaffAdminScreenState extends State<StaffAdminScreen> {
  List<dynamic> _items = [];
  bool _charge = true;
  String? _erreur;

  /// ⭐ V2.29.8 — mêmes POST/PATCH que staff-client.tsx :
  /// POST /admin/api/staff { name, email, password, role, bio } (accrédite
  /// un membre existant au besoin) et PATCH /admin/api/staff
  /// { userId, action: 'reset-password' | 'revoke' | 'reactivate', ... }.
  Future<void> _accrediter() async {
    final ctrlNom = TextEditingController();
    final ctrlEmail = TextEditingController();
    final ctrlMdp = TextEditingController();
    String role = 'SECRETARY';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text('Accréditer un compte staff',
              style: TextStyle(
                  fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.encre)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: ctrlNom,
                    decoration: const InputDecoration(labelText: 'Nom')),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlEmail,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 10),
                TextField(
                    controller: ctrlMdp,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Mot de passe (communiqué de façon sécurisée)')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: role,
                  items: const [
                    DropdownMenuItem(value: 'SECRETARY', child: Text('Secrétaire')),
                    DropdownMenuItem(value: 'TREASURER', child: Text('Trésorier')),
                  ],
                  onChanged: (v) => setLocal(() => role = v ?? 'SECRETARY'),
                  decoration: const InputDecoration(labelText: 'Rôle'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Annuler',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Accréditer')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (ctrlNom.text.trim().isEmpty ||
        ctrlEmail.text.trim().isEmpty ||
        ctrlMdp.text.isEmpty) {
      setState(() => _erreur = 'Nom, email et mot de passe sont requis.');
      return;
    }
    try {
      await ApiClient.instance.postJson('/admin/api/staff', body: {
        'name': ctrlNom.text.trim(),
        'email': ctrlEmail.text.trim(),
        'password': ctrlMdp.text,
        'role': role,
        'bio': '',
      });
      _charger();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _erreur = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _erreur = 'Accréditation impossible — vérifiez votre connexion.');
    }
  }

  Future<void> _actionCompte(Map<String, dynamic> c, String action) async {
    String? motDePasse;
    if (action == 'reset-password') {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.carte,
          title: const Text('Nouveau mot de passe',
              style: TextStyle(
                  fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.encre)),
          content: TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Mot de passe (communiqué de façon sécurisée)')),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Annuler',
                    style: TextStyle(color: AppColors.encreMoyen))),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.or),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Définir')),
          ],
        ),
      );
      if (ok != true) return;
      motDePasse = ctrl.text;
      if (motDePasse.isEmpty) return;
    }
    try {
      await ApiClient.instance.patchJson('/admin/api/staff', body: {
        'userId': c['userId'] ?? c['id'],
        'action': action,
        if (motDePasse != null) 'password': motDePasse,
      });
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
      final data = await ApiClient.instance.getJson('/admin/api/staff');
      if (!mounted) return;
      setState(() {
        _items = (data?['items'] as List?) ?? const [];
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
        _erreur = 'Impossible de charger les comptes staff.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Secrétariat & Trésorerie',
            sousTitre:
                'Accréditation des espaces (V3.66) — la secrétaire n\'accède '
                'qu\'au secrétariat, le trésorier qu\'à la trésorerie, les '
                'deux super admins à tout.'),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: BOBouton('Accréditer un compte',
              onPresser: _accrediter, icone: Icons.badge_outlined),
        ),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_items.isEmpty)
          const BOVide('Aucun compte staff.')
        else
          for (final c in _items)
            BOCarteListe(
              child: Row(
                children: [
                  const Icon(Icons.badge_outlined,
                      size: 18, color: AppColors.pourpre),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${c['name'] ?? '—'}',
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.encre)),
                        Text('${c['email'] ?? '—'}',
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.encreMoyen)),
                      ],
                    ),
                  ),
                  BOBadge('${c['role'] ?? '—'}',
                      fond: AppColors.or.withValues(alpha: 0.14),
                      texteCouleur: AppColors.orFonce),
                ],
              ),
              actions: [
                BOAction('Réinitialiser le mot de passe',
                    icone: Icons.password_outlined,
                    couleur: AppColors.pourpre,
                    onPresser: () =>
                        _actionCompte(Map<String, dynamic>.from(c), 'reset-password')),
                BOAction('Révoquer',
                    icone: Icons.block_outlined,
                    couleur: AppColors.flammeFonce,
                    onPresser: () =>
                        _actionCompte(Map<String, dynamic>.from(c), 'revoke')),
                BOAction('Réactiver',
                    icone: Icons.check_circle_outline,
                    couleur: const Color(0xFF166534),
                    onPresser: () =>
                        _actionCompte(Map<String, dynamic>.from(c), 'reactivate')),
              ],
            ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
//  STOCKAGE R2
// ═══════════════════════════════════════════════════════════════════

class StockageR2AdminScreen extends StatefulWidget {
  const StockageR2AdminScreen({super.key});

  @override
  State<StockageR2AdminScreen> createState() => _StockageR2AdminScreenState();
}

class _StockageR2AdminScreenState extends State<StockageR2AdminScreen> {
  Map<String, dynamic>? _data;
  List<dynamic> _objets = [];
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
      final data = await ApiClient.instance.getJson('/admin/api/r2-usage');
      if (!mounted) return;
      setState(() {
        if (data is Map) {
          _data = Map<String, dynamic>.from(data);
          final o = data['objets'] ?? data['objects'];
          _objets = (o is List) ? o : const [];
        }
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
        _erreur = 'Impossible de charger l\'usage R2.';
        _charge = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BOTitreModule('Stockage R2',
            sousTitre:
                'Cloudflare R2 — objets stockés et usage (migrations '
                'GitHub → R2 V3.46).'),
        if (_charge)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(color: AppColors.or)))
        else if (_erreur != null)
          BOErreur(_erreur!, surReessayer: _charger)
        else if (_data == null)
          const BOVide('Usage indisponible.')
        else ...[
          BOCarte(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final e in _data!.entries)
                  if (e.value is num || e.value is String)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 170,
                            child: Text(e.key,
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
                    ),
              ],
            ),
          ),
          if (_objets.isNotEmpty) ...[
            const SizedBox(height: 14),
            BOCarte(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Objets',
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.encre)),
                  const SizedBox(height: 10),
                  for (final o in _objets.take(30))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Text('$o',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.encreMoyen,
                              fontFamily: 'monospace')),
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}
