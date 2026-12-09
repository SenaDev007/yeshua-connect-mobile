/// ⭐ V2.29.4 — MODULE OUVERT DANS SA PAGE WEB EXACTE (repli WebView).
///
/// Tant que le portage natif d'un module n'est pas validé, la navigation
/// native l'ouvre dans SA page du sous-domaine officiel — la même page
/// que la sidebar web ouvrirait, avec la session web déjà enregistrée
/// (cookies persistants du WebView). Aucun module n'est inaccessible.
library;

import 'package:flutter/material.dart';

import '../../ui/screens/espace_web_screen.dart';
import '../core/espaces.dart';

class ModuleWebScreen extends StatelessWidget {
  final Espace espace;
  final ModuleNav module;

  const ModuleWebScreen({super.key, required this.espace, required this.module});

  @override
  Widget build(BuildContext context) {
    return EspaceWebScreen(
      params: EspaceWebParams(
        titre: '${espace.titre} — ${module.label}',
        url: urlWebModule(espace, module),
        hote: espace.sousDomaine,
      ),
    );
  }
}
