/// ⭐ V2.29.4 — KIT DE WIDGETS DU BACK-OFFICE NATIF.
///
/// Le design reprend EXACTEMENT la charte de l'application (AppColors) :
/// fond crème du site public, cartes blanches, accents pourpre et or —
/// les mêmes surfaces que les panels web (thème clair du site) et les
/// mêmes sensations que l'app de gestion.
library;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Titre de module (barre supérieure du contenu, comme les pages web :
/// titre + sous-titre d'explication).
class BOTitreModule extends StatelessWidget {
  final String titre;
  final String sousTitre;
  final List<Widget>? actions;

  const BOTitreModule(this.titre, {super.key, this.sousTitre = '', this.actions});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre,
                    style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
                if (sousTitre.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(sousTitre,
                      style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.encreMoyen,
                          height: 1.4)),
                ],
              ],
            ),
          ),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}

/// Carte de statistique (les compteurs des dashboards web : icône +
/// valeur + libellé + éventuel sous-détail).
class BOStat extends StatelessWidget {
  final IconData icone;
  final String valeur;
  final String libelle;
  final String? detail;
  final Color couleur;

  const BOStat(
      {super.key,
      required this.icone,
      required this.valeur,
      required this.libelle,
      this.detail,
      this.couleur = AppColors.pourpre});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.carte,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bordure),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: couleur.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icone, size: 18, color: couleur),
              ),
              const Spacer(),
              if (detail != null)
                Text(detail!,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.encreMoyen)),
            ],
          ),
          const SizedBox(height: 10),
          Text(valeur,
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.encre)),
          const SizedBox(height: 2),
          Text(libelle,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.encreMoyen)),
        ],
      ),
    );
  }
}

/// Carte de contenu générique (sections des pages web).
class BOCarte extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const BOCarte({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.carte,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.bordure),
      ),
      child: child,
    );
  }
}

/// Badge d'état coloré (statuts des demandes, rôles, devises…).
class BOBadge extends StatelessWidget {
  final String texte;
  final Color fond;
  final Color texteCouleur;

  // Pourpre à 10 % précalculé (const) : les initialiseurs de constructeur
  // const n'acceptent pas d'appel de méthode (withValues).
  static const Color _fondDefaut = Color(0x1A2A0E3D);

  const BOBadge(this.texte,
      {super.key, Color? fond, Color? texteCouleur})
      : fond = fond ?? _fondDefaut,
        texteCouleur = texteCouleur ?? AppColors.pourpre;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: fond,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(texte,
          style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: texteCouleur)),
    );
  }
}

/// Bouton primaire (or du ministère, dégradé feu-or comme l'app).
class BOBouton extends StatelessWidget {
  final String texte;
  final VoidCallback? onPresser;
  final bool charge;
  final IconData? icone;
  final bool secondaire;

  const BOBouton(this.texte,
      {super.key, this.onPresser, this.charge = false, this.icone, this.secondaire = false});

  @override
  Widget build(BuildContext context) {
    if (secondaire) {
      return OutlinedButton.icon(
        onPressed: charge ? null : onPresser,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.pourpre,
          side: const BorderSide(color: AppColors.or),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: charge
            ? const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(icone ?? Icons.chevron_right, size: 17),
        label: Text(texte,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      );
    }
    return FilledButton.icon(
      onPressed: charge ? null : onPresser,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.or,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: charge
          ? const SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Icon(icone ?? Icons.chevron_right, size: 17),
      label: Text(texte,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
    );
  }
}

/// Champ de formulaire du back-office (même style que les formulaires web :
/// libellé au-dessus, bordure douce, focus or).
class BOChamp extends StatelessWidget {
  final String libelle;
  final TextEditingController controleur;
  final String? indice;
  final TextInputType? clavier;
  final int lignes;
  final bool motDePasse;
  final String? Function(String?)? valider;
  final bool actif;

  const BOChamp(this.libelle, this.controleur,
      {super.key,
      this.indice,
      this.clavier,
      this.lignes = 1,
      this.motDePasse = false,
      this.valider,
      this.actif = true});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(libelle,
            style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.encre)),
        const SizedBox(height: 6),
        TextFormField(
          controller: controleur,
          obscureText: motDePasse,
          keyboardType: clavier,
          maxLines: lignes,
          enabled: actif,
          validator: valider,
          style: const TextStyle(fontSize: 14, color: AppColors.encre),
          decoration: InputDecoration(
            hintText: indice,
            hintStyle: const TextStyle(color: AppColors.encreEteinte),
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
          ),
        ),
      ],
    );
  }
}

/// État vide (comme les « Aucune demande » des panels web).
class BOVide extends StatelessWidget {
  final IconData icone;
  final String message;
  const BOVide(this.message, {super.key, this.icone = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 42, color: AppColors.encreEteinte),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13.5, color: AppColors.encreMoyen, height: 1.5)),
          ],
        ),
      ),
    );
  }
}

/// État d'erreur avec réessai (échec réseau/serveur → repli clair).
class BOErreur extends StatelessWidget {
  final String message;
  final VoidCallback? surReessayer;

  const BOErreur(this.message, {super.key, this.surReessayer});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined,
                size: 42, color: AppColors.flamme),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13.5, color: AppColors.encreMoyen, height: 1.5)),
            if (surReessayer != null) ...[
              const SizedBox(height: 14),
              BOBouton('Réessayer',
                  onPresser: surReessayer, icone: Icons.refresh),
            ],
          ],
        ),
      ),
    );
  }
}

/// Feuille modale du back-office (les modals web — création, édition,
/// actions — rendus en bottom sheet plein largeur, arrondi haut).
Future<void> afficherModalBO(BuildContext context, Widget contenu,
    {String? titre, bool plein = false}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.carte,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * (plein ? 0.94 : 0.86),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (titre != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.bordure)),
                ),
                child: Text(titre,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.encre)),
              ),
            Flexible(child: SingleChildScrollView(child: contenu)),
          ],
        ),
      ),
    ),
  );
}

/// Rangée d'action de liste (actions web « Valider / Transmettre / … »).
class BOAction extends StatelessWidget {
  final String label;
  final IconData icone;
  final Color couleur;
  final VoidCallback onPresser;

  const BOAction(this.label,
      {super.key,
      required this.icone,
      this.couleur = AppColors.pourpre,
      required this.onPresser});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPresser,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: couleur.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 14.5, color: couleur),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: couleur)),
          ],
        ),
      ),
    );
  }
}

/// Carte d'élément de liste (une « ligne » des tables web, adaptée mobile).
class BOCarteListe extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  /// ⭐ V2.29.8 — actions de ligne (Rubrique, Activer/Désactiver, Signal…)
  /// rendues en colonne compacte sous le contenu, comme les boutons des
  /// tables web.
  final List<Widget> actions;
  const BOCarteListe(
      {super.key, required this.child, this.onTap, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.carte,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.bordure),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: actions.isEmpty
                ? child
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      child,
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: actions,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
