/// ⭐ V2.29.11 — Contrat de la navigation back-office (source de vérité
/// espaces.dart) : chaque espace a des libellés UNIQUES (le doublon
/// « Bibliothèque » de la V2.29.10 est interdit) et chaque module porte
/// son chemin web exact. Le shell câble chaque libellé vers son écran
/// natif — plus aucun repli WebView dans les espaces privés.
import 'package:flutter_test/flutter_test.dart';

import 'package:yeshua_connect/backoffice/core/espaces.dart';

void main() {
  group('kNavigations — nav exacte du web, sans doublon', () {
    for (final espace in Espace.values) {
      test('${espace.titre} : libellés uniques, chemins renseignés', () {
        final modules = kNavigations[espace]!.expand((s) => s.modules);
        final labels = modules.map((m) => m.label).toList();
        expect(labels.toSet().length, labels.length,
            reason: 'doublon de libellé dans la nav ${espace.titre}');
        for (final m in modules) {
          expect(m.chemin, startsWith('/'),
              reason: '${m.label} doit porter son chemin web exact');
        }
      });
    }

    test('la Bibliothèque figure une seule fois dans la nav admin', () {
      final labels = kNavigations[Espace.admin]!
          .expand((s) => s.modules)
          .map((m) => m.label)
          .where((l) => l == 'Bibliothèque');
      expect(labels.length, 1);
    });
  });
}
