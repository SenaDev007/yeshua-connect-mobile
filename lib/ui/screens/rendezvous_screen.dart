/// ⭐ V2.0 — DEMANDER UN RENDEZ-VOUS (miroir de la page /rendez-vous, V3.66+ web).
///
/// Entrée publique du secrétariat : « quand quelqu'un veut rencontrer le
/// pasteur Kongo ou la sœur Afrika, c'est par le secrétaire ». La demande
/// atterrit directement dans le registre du secrétariat au statut RECUE
/// (source « SITE » — pré-remplie, sans ré-éditer).
///
/// Un CODE DE SUIVI est renvoyé : la demanderesse ou le demandeur peut
/// consulter l'avancement sur le site /rendez-vous/suivi.
///
/// L'ENVOI exige la connexion ; le formulaire reste remplissable hors
/// ligne avec un message explicite.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/offline/connectivite.dart';
import '../../core/theme/app_colors.dart';
import '../../core/whatsapp_redirection.dart';
import '../../data/api/api_client.dart';
import '../../state/contenu_controller.dart';
import '../widgets/contenu_widgets.dart';
import '../widgets/icone_whatsapp.dart';

class RendezVousScreen extends ConsumerStatefulWidget {
  const RendezVousScreen({super.key});

  @override
  ConsumerState<RendezVousScreen> createState() => _RendezVousScreenState();
}

class _RendezVousScreenState extends ConsumerState<RendezVousScreen> {
  final _formulaire = GlobalKey<FormState>();

  final _nom = TextEditingController();
  final _contact = TextEditingController();
  final _objet = TextEditingController();
  final _message = TextEditingController();
  final _pays = TextEditingController();
  final _ville = TextEditingController();

  String _serviteur = 'afrika';
  String _urgence = 'normale';
  bool _envoi = false;
  String? _codeSuivi;
  // ⭐ V2.29.21 — envoi WhatsApp capturé à la transmission (écran de
  // confirmation : « envoyer aussi sur WhatsApp au serviteur choisi »).
  ({Uri lien, String nom})? _waEnvoi;

  static const _urgences = {
    'normale': 'Normale',
    'elevee': 'Élevée',
    'urgente': 'Urgente',
  };

  /// ⭐ V2.29.21 — cible WhatsApp par serviteur (parité web V4.70) :
  /// Sœur Afrika par défaut, Pasteur Kongo s'il est choisi. Numéros
  /// figés du ministère (constantes — aucun appel réseau au rendu).
  static const _waServiteur = {
    'afrika': (chiffres: kWaAfrika, nom: 'Sœur Afrika'),
    'kongo': (chiffres: kWaKongo, nom: 'Pasteur Kongo'),
  };

  String get _waServiteurNom => _waServiteur[_serviteur]?.nom ?? 'Sœur Afrika';

  @override
  void dispose() {
    _nom.dispose();
    _contact.dispose();
    _objet.dispose();
    _message.dispose();
    _pays.dispose();
    _ville.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    if (!_formulaire.currentState!.validate()) return;

    if (!Connectivite.instance.enLigne) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'L\'envoi d\'une demande nécessite Internet — votre formulaire '
            'reste rempli, reconnectez-vous puis envoyez.',
          ),
          duration: Duration(seconds: 4),
        ),
      );
      return;
    }

    setState(() => _envoi = true);
    try {
      final reponse = await ApiClient.instance.postJson(
        '/api/rendez-vous',
        body: {
          'requesterName': _nom.text.trim(),
          'contact': _contact.text.trim(),
          'servantCode': _serviteur,
          'subject': _objet.text.trim(),
          'message': _message.text.trim(),
          'urgency': _urgence,
          'country': _pays.text.trim(),
          'city': _ville.text.trim(),
          'site': '', // honeypot vide (humain)
        },
      );
      if (!mounted) return;
      if (reponse is Map && reponse['success'] == true) {
        setState(() {
          _codeSuivi = reponse['codeSuivi'] as String? ?? '';
          // ⭐ V2.29.21 — capture du lien WhatsApp AVANT réinitialisation
          // (l'écran de confirmation propose le faire-suivre au serviteur
          // choisi — Sœur Afrika ou Pasteur Kongo, demande du pasteur).
          final cible = _waServiteur[_serviteur] ?? _waServiteur['afrika']!;
          _waEnvoi = _construireLienWa(cible.chiffres, cible.nom);
        });
      } else {
        _erreur('La demande n\'a pas pu être enregistrée — réessayez.');
      }
    } on ApiException catch (e) {
      _erreur(e.message);
    } catch (_) {
      _erreur('Envoi impossible — réessayez.');
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  void _erreur(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.danger),
    );
  }

  /// ⭐ V2.29.21 — construit le lien wa.me pré-rempli vers le serviteur
  /// choisi (message structuré : nom, contact, objet, urgence, message).
  ({Uri lien, String nom})? _construireLienWa(String chiffres, String nom) {
    final lien = lienWaMessage(
      chiffres,
      messageDemandeRendezVous(
        nom: _nom.text.trim(),
        contact: _contact.text.trim(),
        serviteurNom: nom,
        objet: _objet.text.trim(),
        message: _message.text.trim(),
        urgenceLibelle: _urgences[_urgence] ?? 'Normale',
        pays: _pays.text.trim(),
        ville: _ville.text.trim(),
      ),
    );
    if (lien == null) return null;
    return (lien: lien, nom: nom);
  }

  /// ⭐ V2.29.21 — ouvre WhatsApp avec le message pré-rempli vers le
  /// serviteur CHOISI (indépendant de la transmission au secrétariat).
  Future<void> _ouvrirWhatsApp() async {
    final cible = _waServiteur[_serviteur] ?? _waServiteur['afrika']!;
    final envoi = _construireLienWa(cible.chiffres, cible.nom);
    if (envoi == null) return;
    final ok = await ouvrirWhatsApp(envoi.lien);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp est introuvable sur cet appareil.')),
      );
    }
  }

  // ═════════════════════════════════════════════════════════════════
  //  UI
  // ═════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final contenu = ref.watch(contenuProvider);
    final serviteurs = contenu.serviteurs;

    return Scaffold(
      backgroundColor: AppColors.fond,
      appBar: AppBar(
        backgroundColor: AppColors.fond,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.or),
        title: const Text(
          'Demander un rendez-vous',
          style: TextStyle(color: AppColors.encre, fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          HeroEnTete(hero: contenu.hero('rendez-vous'), hauteur: 140),
          Expanded(
            child: _codeSuivi != null
                ? _Confirmation(
                    codeSuivi: _codeSuivi!,
                    waEnvoi: _waEnvoi, // ⭐ V2.29.21 — faire-suivre WhatsApp
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                    child: Form(
                      key: _formulaire,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Souhaitez-vous rencontrer Afrika ou le Pasteur '
                            'Kongo ? Votre demande passe par le secrétariat du '
                            'Mouvement : la secrétaire l\'examine, la transmet '
                            'au serviteur de Dieu concerné, puis vous répond.',
                            style: TextStyle(
                              color: AppColors.encreSecondaire,
                              fontSize: 13.5,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 18),
                          // ── Serviteur ──
                          if (serviteurs.isNotEmpty)
                            Row(
                              children: serviteurs
                                  .map((s) => Expanded(
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                            right: s == serviteurs.last ? 0 : 10,
                                          ),
                                          child: GestureDetector(
                                            onTap: () =>
                                                setState(() => _serviteur = s.code),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 12,
                                              ),
                                              decoration: BoxDecoration(
                                                // ⭐ V4.50 — puce claire
                                                // (avant : fond pourpre sous
                                                // texte encre sombre = nom
                                                // du serviteur invisible).
                                                color: _serviteur == s.code
                                                    ? AppColors.or.withValues(alpha: 0.14)
                                                    : AppColors.carte,
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: _serviteur == s.code
                                                      ? AppColors.or
                                                      : AppColors.bordure,
                                                ),
                                              ),
                                              child: Column(
                                                children: [
                                                  Text(
                                                    s.nomCourt,
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      color: _serviteur == s.code
                                                          ? AppColors.orFonce
                                                          : AppColors.encre,
                                                      fontSize: 13.5,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          const SizedBox(height: 14),
                          _champ(_nom, 'Votre nom *', Icons.person_outline, 'Nom complet'),
                          const SizedBox(height: 12),
                          _champ(
                            _contact,
                            'Contact *',
                            Icons.contact_page_outlined,
                            'Téléphone (WhatsApp) ou email',
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _champ(_pays, 'Pays', Icons.public_outlined, 'Votre pays'),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _champ(
                                  _ville,
                                  'Ville',
                                  Icons.location_city_outlined,
                                  'Votre ville',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _champ(_objet, 'Objet *', Icons.topic_outlined,
                              'Motif de la rencontre', maxLongueur: 200),
                          const SizedBox(height: 12),
                          _champ(
                            _message,
                            'Message *',
                            Icons.notes_outlined,
                            'Précisez votre demande…',
                            multiLignes: true,
                          ),
                          const SizedBox(height: 14),
                          // ── Urgence ──
                          Wrap(
                            spacing: 8,
                            children: _urgences.entries
                                .map((e) => PuceFiltre(
                                      libelle: e.value,
                                      actif: _urgence == e.key,
                                      onTap: () => setState(() => _urgence = e.key),
                                    ))
                                .toList(),
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.or,
                              foregroundColor: AppColors.nuit,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: _envoi ? null : _envoyer,
                            child: _envoi
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: AppColors.nuit,
                                    ),
                                  )
                                : const Text(
                                    'Envoyer ma demande',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                  ),
                          ),
                          // ⭐ V2.29.21 — ENVOI DIRECT WHATSAPP au serviteur
                          // CHOISI (parité web V4.70, demande du pasteur) :
                          // la demande part au secrétariat ET sur le WhatsApp
                          // de Sœur Afrika / Pasteur Kongo selon le choix.
                          // 100 % local : wa.me s'ouvre au clic, aucun appel
                          // serveur (sommeil Neon/Railway préservé).
                          // AnimatedBuilder + Listenable.merge : le bouton
                          // réagit à la saisie (les champs ne passent pas
                          // par setState).
                          const SizedBox(height: 12),
                          AnimatedBuilder(
                            animation: Listenable.merge([_nom, _objet, _message]),
                            builder: (context, _) {
                              final complet = _nom.text.trim().isNotEmpty &&
                                  _objet.text.trim().isNotEmpty &&
                                  _message.text.trim().isNotEmpty;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.encre,
                                      side: const BorderSide(color: kWhatsAppVert, width: 1.6),
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                    ),
                                    onPressed: complet ? _ouvrirWhatsApp : null,
                                    icon: const IconeWhatsApp(taille: 26),
                                    label: Text(
                                      'Envoyer aussi sur WhatsApp à $_waServiteurNom',
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                    ),
                                  ),
                                  if (complet)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        'Votre message pré-rempli s\'ouvre dans WhatsApp — '
                                        '$_waServiteurNom vous répondra personnellement.',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                            color: AppColors.encreEteinte,
                                            fontSize: 11.5,
                                            height: 1.4),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String libelle) => InputDecoration(
        labelText: libelle,
        // ⭐ V4.50 — libellé or foncé lisible sur champ blanc.
        labelStyle: const TextStyle(color: AppColors.orFonce, fontSize: 12.5),
        filled: true,
        fillColor: AppColors.carte,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.pourpreClair),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.pourpreClair),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.or),
        ),
      );

  Widget _champ(
    TextEditingController controleur,
    String libelle,
    IconData icone,
    String indice, {
    bool multiLignes = false,
    int? maxLongueur,
  }) =>
      TextFormField(
        controller: controleur,
        maxLines: multiLignes ? 5 : 1,
        minLines: multiLignes ? 3 : 1,
        maxLength: maxLongueur,
        style: const TextStyle(color: AppColors.encre, fontSize: 14),
        decoration: _decoration(libelle).copyWith(
          prefixIcon: icone == Icons.notes_outlined && multiLignes
              ? null
              : Icon(icone, color: AppColors.or, size: 19),
          hintText: indice,
          hintStyle: const TextStyle(color: AppColors.encreEteinte, fontSize: 12.5),
        ),
        validator: (v) =>
            (libelle.endsWith('*') && (v == null || v.trim().isEmpty))
                ? 'Ce champ est requis'
                : null,
      );
}

// ═══════════════════════════════════════════════════════════════════
//  ÉCRAN DE CONFIRMATION (code de suivi)
// ═══════════════════════════════════════════════════════════════════

class _Confirmation extends StatelessWidget {
  final String codeSuivi;

  /// ⭐ V2.29.21 — faire-suivre WhatsApp capturé à la transmission
  /// (serviteur choisi : Sœur Afrika ou Pasteur Kongo). null → pas de
  /// bloc WhatsApp (numéro inexploitable / rien capturé).
  final ({Uri lien, String nom})? waEnvoi;

  const _Confirmation({required this.codeSuivi, this.waEnvoi});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.succes.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_outline,
                  color: AppColors.succes, size: 46),
            ),
            const SizedBox(height: 18),
            const Text(
              'Demande reçue',
              style: TextStyle(
                color: AppColors.encre,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Votre demande a bien été transmise au secrétariat du Mouvement '
              'Christ Libère. La secrétaire l\'examinera et la transmettra au '
              'serviteur de Dieu concerné.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.encreSecondaire,
                fontSize: 13.5,
                height: 1.55,
              ),
            ),
            if (codeSuivi.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text(
                'CODE DE SUIVI — conservez-le',
                style: TextStyle(
                  color: AppColors.orFonce,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.pourpre,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.or.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      codeSuivi,
                      style: const TextStyle(
                        color: AppColors.or,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.5,
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      tooltip: 'Copier',
                      icon: const Icon(Icons.copy, size: 16, color: AppColors.orPastel),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: codeSuivi));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Code copié.')),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Il permet de suivre l\'avancement de votre demande sur le site :\n'
                'www.mouvementchristlibere.com/rendez-vous/suivi',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.encreEteinte, fontSize: 12),
              ),
            ],
            // ⭐ V2.29.21 — Faire suivre au serviteur choisi sur WhatsApp :
            // message PRÉ-REMPLI capturé à la transmission (wa.me s'ouvre au
            // clic — 100 % local, aucun appel serveur).
            if (waEnvoi != null) ...[
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: kWhatsAppVert.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: kWhatsAppVert.withValues(alpha: 0.6), width: 1.6),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const IconeWhatsApp(taille: 26),
                        const SizedBox(width: 8),
                        Text(
                          'Accélérer le traitement',
                          style: const TextStyle(
                            color: AppColors.encre,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Envoyez aussi votre demande directement sur le '
                      'WhatsApp de ${waEnvoi!.nom} — le message est déjà '
                      'pré-rempli, il ne reste qu\'à l\'envoyer.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.encreSecondaire,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kWhatsAppVert,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () async {
                        final ok = await ouvrirWhatsApp(waEnvoi!.lien);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'WhatsApp est introuvable sur cet appareil.')),
                          );
                        }
                      },
                      icon: const IconeWhatsApp(taille: 20, pastille: false),
                      label: Text(
                        'Envoyer sur WhatsApp à ${waEnvoi!.nom}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
