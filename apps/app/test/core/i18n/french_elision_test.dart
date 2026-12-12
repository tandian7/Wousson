import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/i18n/french_elision.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

void main() {
  test('voyelle initiale, accents compris : élision', () {
    expect(elisionBefore('Aliment ponte'), 'vowel');
    expect(elisionBefore('œufs'), 'vowel');
    expect(elisionBefore('Éleveur'), 'vowel');
    expect(elisionBefore('Maïs'), 'other');
    expect(elisionBefore(''), 'other');
  });

  test('le message de sortie s’élide en français', () async {
    final fr = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(
      fr.feedExitSaved('100', 'kg', 'Aliment ponte', 'vowel'),
      'Sortie de 100 kg d’Aliment ponte enregistrée.',
    );
    expect(
      fr.feedExitSaved('100', 'kg', 'Maïs', 'other'),
      'Sortie de 100 kg de Maïs enregistrée.',
    );
  });
}
