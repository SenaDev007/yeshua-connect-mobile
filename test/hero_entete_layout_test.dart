// Reproduction du crash de layout V2.26 : HeroEnTete (StackFit.expand)
// dans un conteneur à hauteur NON BORNÉE (ListView des pages de contenu)
// → contraintes tight infinies → écran gris/blanc en release.
//
// Ces tests doivent passer APRÈS le fix (Stack à fit loose par défaut).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yeshua_connect/data/models/contenu_models.dart';
import 'package:yeshua_connect/ui/widgets/contenu_widgets.dart';

HeroConfigModele hero({String fond = ''}) => HeroConfigModele(
      page: 'test',
      kicker: 'Un même appel',
      titre: 'Titre du ministère',
      sousTitre: 'Sous-titre de la page de contenu',
      imageDeFond: fond,
    );

void main() {
  // Le scénario EXACT des pages blanches : ListView (hauteur ∞).
  testWidgets('HeroEnTete dans ListView sans image — aucun crash de layout',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          children: [HeroEnTete(hero: hero())],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  // Avec image de fond réseau — le Positioned.fill doit se limiter à la
  // taille du héros (taille du texte), jamais essayer de remplir ∞.
  testWidgets('HeroEnTete dans ListView avec image réseau — aucun crash',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          children: [
            HeroEnTete(
                hero: hero(
                    fond: 'https://exemple.com/fond.jpg')),
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  // Avec data-URL (le cas ajouté en V2.26 : héros en base64).
  testWidgets('HeroEnTete dans ListView avec data-URL — aucun crash',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          children: [
            HeroEnTete(
                hero: hero(
                    fond:
                        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==')),
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  // Contraintes bornées (bannière dans une colonne à taille fixe) : le
  // comportement attendu reste correct.
  testWidgets('HeroEnTete dans Column bornée — aucun crash',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(
          children: [HeroEnTete(hero: hero(), hauteur: 150)],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}
