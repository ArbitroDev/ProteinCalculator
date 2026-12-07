import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_l10n/shared_l10n.dart';

Set<String> _keys(String file) =>
    (jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>).keys
        .where((k) => !k.startsWith('@'))
        .toSet();

void main() {
  test('French and English have the same keys', () {
    expect(_keys('lib/l10n/shared_fr.arb'), _keys('lib/l10n/shared_en.arb'));
  });

  test('French texts', () {
    final fr = lookupSharedLocalizations(const Locale('fr'));
    expect(fr.undo, 'Annuler');
    expect(fr.actionFailed, 'Une erreur est survenue, réessaie.');
    expect(fr.cancel, 'Annuler');
    expect(fr.close, 'Fermer');
    expect(fr.delete, 'Supprimer');
    expect(fr.openSettings, 'Réglages');
    expect(
      fr.scanCameraDenied,
      "L'app n'a pas accès à la caméra. Autorise-la dans les réglages "
      "d'Android, ou saisis le code à la main.",
    );
    expect(
      fr.scanCameraUnavailable,
      "La caméra n'est pas disponible. Tu peux saisir le code à la main.",
    );
    expect(fr.scanHint, 'Place le code-barres dans le cadre');
    expect(fr.scanTorchOff, 'Éteindre la lampe');
    expect(fr.scanTorchOn, 'Allumer la lampe');
    expect(fr.scanTypeCode, 'Saisir le code');
    expect(fr.scanTypeConfirm, 'Valider');
    expect(fr.scanTypeHint, 'Les chiffres sous le code-barres');
    expect(
      fr.scanTypeInvalid,
      "Ce code n'est pas valide : vérifie les chiffres.",
    );
    expect(fr.scanTypeTitle, 'Code-barres');
  });

  test('English texts', () {
    final en = lookupSharedLocalizations(const Locale('en'));
    expect(en.undo, 'Undo');
    expect(en.actionFailed, 'Something went wrong, please try again.');
    expect(en.cancel, 'Cancel');
    expect(en.close, 'Close');
    expect(en.delete, 'Delete');
    expect(en.openSettings, 'Settings');
    expect(
      en.scanCameraDenied,
      "The app can't use the camera. Allow it in the Android settings, or "
      'type the code.',
    );
    expect(
      en.scanCameraUnavailable,
      "The camera isn't available. You can type the code instead.",
    );
    expect(en.scanHint, 'Place the barcode in the frame');
    expect(en.scanTorchOff, 'Turn off the flashlight');
    expect(en.scanTorchOn, 'Turn on the flashlight');
    expect(en.scanTypeCode, 'Type the code');
    expect(en.scanTypeConfirm, 'OK');
    expect(en.scanTypeHint, 'The digits under the barcode');
    expect(en.scanTypeInvalid, "This code isn't valid: check the digits.");
    expect(en.scanTypeTitle, 'Barcode');
  });
}
