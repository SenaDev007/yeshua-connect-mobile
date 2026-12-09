/// ⭐ V2.29.10 — Contrats des uploads de fichiers (parité web) :
/// détection des champs image (injection du bouton « Importer » dans les
/// formulaires admin), routes FormData par module (galerie / communauté /
/// annonces / générique parametres) et types MIME vidéo (multipart R2).
import 'package:flutter_test/flutter_test.dart';

import 'package:yeshua_connect/backoffice/core/choisir_image.dart';

void main() {
  group('estChampImage — détection des champs image des formulaires', () {
    test('détecte toutes les familles de champs image du web', () {
      expect(estChampImage('photoUrl'), isTrue);
      expect(estChampImage('photo'), isTrue);
      expect(estChampImage('imageUrl'), isTrue);
      expect(estChampImage('coverUrl'), isTrue);
      expect(estChampImage('avatarUrl'), isTrue);
      expect(estChampImage('logo'), isTrue);
      expect(estChampImage('affiche'), isTrue);
      expect(estChampImage('thumbnailUrl'), isTrue);
      expect(estChampImage('couverture'), isTrue);
    });

    test('ne détecte PAS les champs non-image', () {
      expect(estChampImage('title'), isFalse);
      expect(estChampImage('description'), isFalse);
      expect(estChampImage('videoUrl'), isFalse);
      expect(estChampImage('audioUrl'), isFalse);
      expect(estChampImage('ordre'), isFalse);
    });
  });

  group('cheminUploadImage — routes FormData du web (V4.53/V4.55)', () {
    test('galerie / communauté / annonces ont leur route dédiée', () {
      expect(cheminUploadImage('galerie'), '/admin/api/galerie/upload');
      expect(cheminUploadImage('communaute'), '/admin/api/communaute/upload');
      expect(cheminUploadImage('annonces'), '/admin/api/annonces/upload');
    });

    test('les autres entités passent par l\'upload générique', () {
      expect(cheminUploadImage('servants'), '/admin/api/parametres/upload');
      expect(cheminUploadImage('biographies'), '/admin/api/parametres/upload');
      expect(cheminUploadImage('users'), '/admin/api/parametres/upload');
    });
  });
}
