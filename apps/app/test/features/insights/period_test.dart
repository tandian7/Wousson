import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/insights/domain/period.dart';

/// Le selecteur de maille propose trois options, pas quatre.
///
/// LA SEMAINE A ETE RETIREE. Elle produisait des libelles de barres
/// illisibles -- douze « 14/03 » a la suite, indistinguables d'une maille
/// jour -- et personne ne pilote une ferme a la semaine : on compte la
/// journee, on arbitre au mois, on compare a l'annee.
///
/// `period_grain` garde `'week'` cote PostgreSQL, et c'est voulu : retirer
/// une valeur d'un enum PostgreSQL est lourd, et l'application se contente
/// de ne plus l'envoyer.
void main() {
  test('trois mailles, dans l’ordre de lecture', () {
    expect(PeriodGrain.values.map((g) => g.wireName), <String>[
      'day',
      'month',
      'year',
    ]);
  });

  test('la semaine n’est plus proposée', () {
    expect(
      PeriodGrain.values.map((g) => g.wireName),
      isNot(contains('week')),
      reason:
          'la maille semaine a été retirée du sélecteur ; la remettre '
          'demande de reprendre aussi le libellé des barres',
    );
  });

  test('chaque maille ouvre une fenêtre qui raconte quelque chose', () {
    // Trente jours montrent la regularite d'une ponte, douze mois montrent
    // une saison. Une fenetre unique donnerait soit un graphique illisible
    // en maille jour, soit une seule barre en maille annee.
    expect(PeriodGrain.day.defaultSpan, 30);
    expect(PeriodGrain.month.defaultSpan, 12);
    expect(PeriodGrain.year.defaultSpan, 5);
  });

  test('la fenêtre par défaut se termine aujourd’hui', () {
    final today = DateTime(2026, 8, 30);

    for (final grain in PeriodGrain.values) {
      final window = PeriodWindow.recent(grain, now: today);

      expect(window.to, today, reason: '${grain.wireName} : borne haute');
      expect(
        window.from.isBefore(today),
        isTrue,
        reason: '${grain.wireName} : la fenêtre remonte dans le passe',
      );
    }
  });
}
