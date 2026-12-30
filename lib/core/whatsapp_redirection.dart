/// ⭐ V2.29.21 — REDIRECTION WHATSAPP INTERCESSION (parité web V4.70).
///
/// Demandes explicites du pasteur :
///  1. Back-office mobile → sur les cartes « Intercession », bouton
///     « Redirection WhatsApp » qui ouvre WhatsApp AVEC LE DEMANDEUR et
///     un message PRÉ-REMPLI (① sa demande de prière + son nom,
///     ② invitation à écrire directement à la Servante Afrika / Pamela
///     avec son lien wa.me) — l'équipe redirige un grand nombre de
///     personnes sans rien retaper ;
///  2. Écran public Intercession → la personne peut EN PLUS de
///     l'envoi au back-office transmettre son message pré-rempli au
///     WhatsApp de la Servante Afrika ;
///  3. Écran public Rendez-vous → la demande part aussi sur le
///     WhatsApp du serviteur CHOISI (Sœur Afrika ou Pasteur Kongo).
///
/// Ce module est 100 % OFFLINE-SAFE : constantes + fonctions pures, AUCUN
/// appel réseau. WhatsApp ne se déclenche qu'au CLIC de l'utilisateur
/// (launchUrl wa.me — politique de sommeil V2.29.19 : Neon/Railway
/// dorment sans utilisateurs).
///
/// Sur la « vérification » qu'un numéro est WhatsApp : sans API Business
/// (qui imposerait un backend réveillé), la pratique standard est le lien
/// wa.me lui-même — WhatsApp vérifie à l'ouverture du lien et signale
/// l'absence du numéro dans l'application. Côté app, on valide au moins
/// que le numéro est exploitable ([chiffresWa], ≥ 6 chiffres).
library;

import 'package:url_launcher/url_launcher.dart';

/// Numéros WhatsApp du ministère en CHIFFRES SEULS (format wa.me),
/// communiqués expressément par le pasteur pour la redirection :
///   · Servante Afrika (Pamela) : https://wa.me/2250142762017
///   · Pasteur Kongo            : https://wa.me/2250712333350
/// Constantes figées (jamais de requête au rendu → sommeil Neon préservé).
const String kWaAfrika = '2250142762017';
const String kWaKongo = '2250712333350';

/// Chiffres seuls d'un numéro affiché (ex. « +225 01 42 76 20 17 » →
/// « 2250142762017 »). Retourne null si le numéro est vide ou trop court
/// (< 6 chiffres) — vérification minimale exploitable côté app ; la
/// vérification WhatsApp réelle se fait dans l'application à l'ouverture
/// du lien wa.me.
String? chiffresWa(String telephone) {
  final chiffres = telephone.replaceAll(RegExp(r'\D'), '');
  if (chiffres.length < 6) return null;
  return chiffres;
}

/// Lien wa.me avec message PRÉ-REMPLI (?text= encodé) — ouvre la
/// conversation avec [telephone] et place [message] dans le champ de
/// saisie. Retourne null si le numéro n'est pas exploitable.
Uri? lienWaMessage(String telephone, String message) {
  final chiffres = chiffresWa(telephone);
  if (chiffres == null) return null;
  return Uri.parse(
    'https://wa.me/$chiffres?text=${Uri.encodeComponent(message)}',
  );
}

/// Ouvre WhatsApp (application externe). Retourne false si WhatsApp (ou
/// un navigateur capable d'ouvrir wa.me) est introuvable sur l'appareil —
/// l'appelant affiche alors un SnackBar explicite.
Future<bool> ouvrirWhatsApp(Uri lien) async {
  try {
    return await launchUrl(lien, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

// ══════════════════════════════════════════════════════════════════
//  CONSTRUCTEURS DE MESSAGES PRÉ-REMPLIS
//  (texte WhatsApp : *gras* rendu nativement par l'application)
// ══════════════════════════════════════════════════════════════════

const String _kSeparateur = '———————';

/// Libellés des catégories de demande de prière (mêmes valeurs que le
/// formulaire et le back-office web).
const Map<String, String> kLabelsCategoriePriere = {
  'general': 'Général',
  'sante': 'Santé',
  'famille': 'Famille',
  'spiritual': 'Spirituel',
  'action_graces': 'Action de grâces',
};

/// ⭐ V2.29.21 — Back-office intercession : message envoyé AU DEMANDEUR
/// quand l'équipe touche « Redirection WhatsApp ». Structure demandée par
/// le pasteur : ① sa demande de prière (sujet + message + nom),
/// ② invitation à écrire directement à la Servante Afrika (Pamela) avec
/// son lien wa.me.
String messageRedirectionIntercession({
  required String auteur,
  required String sujet,
  String? description,
}) {
  final texteDemande = (description ?? '').trim().isNotEmpty
      ? '« ${description!.trim()} »'
      : 'voir votre note vocale transmise sur le site';
  return [
    'Bonjour $auteur,',
    '',
    "Votre demande de prière déposée sur le site du Mouvement Christ Libère a bien été reçue par l'équipe d'intercession.",
    '',
    _kSeparateur,
    '*Sujet :* ${sujet.isEmpty ? '—' : sujet}',
    '*Votre demande :* $texteDemande',
    _kSeparateur,
    '',
    "Pour être accompagné(e) plus rapidement, écrivez directement à la *Servante Afrika (Pamela)* sur WhatsApp :",
    'https://wa.me/$kWaAfrika',
    '',
    'Elle vous répondra personnellement et prendra le temps de prier avec vous.',
    '',
    'Que le Seigneur vous bénisse.',
    "L'équipe d'intercession — Mouvement Christ Libère",
  ].join('\n');
}

/// ⭐ V2.29.21 — Écran public Intercession : message structuré envoyé à LA
/// SERVANTE AFRIKA (wa.me) avec le contenu du formulaire pré-rempli — le
/// formulaire continue parallèlement d'arriver au back-office.
String messageDemandePriere({
  required String auteur,
  required String pays,
  required String ville,
  required String telephone,
  required String email,
  required String sujet,
  required String description,
  required String categorie,
  required bool urgente,
  required bool avecAudio,
}) {
  final lignes = <String>[
    '*NOUVELLE DEMANDE DE PRIÈRE — application mobile*',
    '',
    '*Nom :* ${auteur.isEmpty ? '—' : auteur}',
  ];
  final lieu = [ville.trim(), pays.trim()].where((s) => s.isNotEmpty).join(', ');
  if (lieu.isNotEmpty) lignes.add('*Lieu :* $lieu');
  if (telephone.trim().isNotEmpty) lignes.add('*Téléphone :* ${telephone.trim()}');
  if (email.trim().isNotEmpty) lignes.add('*Email :* ${email.trim()}');
  lignes.add(
      '*Catégorie :* ${kLabelsCategoriePriere[categorie] ?? categorie}');
  if (urgente) lignes.add('*URGENT*');
  final texte = description.trim().isNotEmpty
      ? description.trim()
      : (avecAudio ? 'voir ma note vocale transmise sur l\'application' : '—');
  lignes.addAll([
    '',
    '*Sujet :* ${sujet.isEmpty ? '—' : sujet}',
    '*Message :* $texte',
    '',
    '(Envoyé depuis l\'application mobile du Mouvement Christ Libère)',
  ]);
  return lignes.join('\n');
}

/// ⭐ V2.29.21 — Écran public Rendez-vous : message structuré envoyé au
/// serviteur CHOISI par la personne — Sœur Afrika ([kWaAfrika]) ou Pasteur
/// Kongo ([kWaKongo]), demande du pasteur.
String messageDemandeRendezVous({
  required String nom,
  required String contact,
  required String serviteurNom,
  required String objet,
  required String message,
  required String urgenceLibelle,
  required String pays,
  required String ville,
}) {
  final lignes = <String>[
    '*NOUVELLE DEMANDE DE RENDEZ-VOUS — application mobile*',
    '',
    '*Pour :* $serviteurNom',
    '*Nom :* ${nom.isEmpty ? '—' : nom}',
    '*Contact :* ${contact.isEmpty ? '—' : contact}',
  ];
  final lieu = [ville.trim(), pays.trim()].where((s) => s.isNotEmpty).join(', ');
  if (lieu.isNotEmpty) lignes.add('*Lieu :* $lieu');
  lignes.addAll([
    '*Objet :* ${objet.isEmpty ? '—' : objet}',
    '*Urgence :* ${urgenceLibelle.isEmpty ? 'Normale' : urgenceLibelle}',
    '',
    '*Message :* ${message.trim().isEmpty ? '—' : message.trim()}',
    '',
    '(Envoyé depuis l\'application mobile du Mouvement Christ Libère)',
  ]);
  return lignes.join('\n');
}
