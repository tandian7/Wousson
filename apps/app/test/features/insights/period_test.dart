import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/insights/domain/period.dart';

/// Le selecteur de maille propose trois options, pas quatre.
///
/// LA SEMAINE A ETE RETIREE. Elle produisait des libelles de barres
/// illisibles, douze « 14/03 » a la suite, indistinguables d'une maille
/// jour, et personne ne pilote une ferme a la semaine : on compte la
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

  group('Navigation par période', () {
    final now = DateTime(2026, 9, 24);

    test('le mois précédent de janvier est décembre de l’année d’avant', () {
      final focus = PeriodFocus(PeriodGrain.month, DateTime(2026, 1, 15));
      expect(focus.previous.start, DateTime(2025, 12));
    });

    test('février bissextile finit le 29', () {
      expect(PeriodGrain.month.endOf(DateTime(2028, 2)), DateTime(2028, 2, 29));
      expect(PeriodGrain.month.endOf(DateTime(2026, 2)), DateTime(2026, 2, 28));
    });

    test('la période en cours se reconnaît, pas la précédente', () {
      final current = PeriodFocus.current(PeriodGrain.month, now: now);
      expect(current.isCurrent(now: now), isTrue);
      expect(current.previous.isCurrent(now: now), isFalse);
    });

    test('la fenêtre d’une seule période s’arrête aujourd’hui', () {
      final current = PeriodFocus.current(PeriodGrain.month, now: now);
      final window = PeriodWindow.single(current, now: now);
      expect(window.from, DateTime(2026, 9));
      expect(window.to, now);

      final july = PeriodWindow.single(
        PeriodFocus(PeriodGrain.month, DateTime(2026, 7, 10)),
        now: now,
      );
      expect(july.from, DateTime(2026, 7));
      expect(july.to, DateTime(2026, 7, 31));
    });

    test('la fenêtre des graphiques finit sur la période choisie', () {
      final july = PeriodFocus(PeriodGrain.month, DateTime(2026, 7));
      final window = PeriodWindow.endingAt(july, now: now);
      expect(window.from, DateTime(2025, 8));
      expect(window.to, DateTime(2026, 7, 31));
    });

    test('le graphique montre l’intérieur de la période choisie', () {
      final august = PeriodWindow.inside(
        PeriodFocus(PeriodGrain.month, DateTime(2026, 8)),
        now: now,
      );
      expect(august.grain, PeriodGrain.day);
      expect(august.from, DateTime(2026, 8));
      expect(august.to, DateTime(2026, 8, 31));

      final thisYear = PeriodWindow.inside(
        PeriodFocus(PeriodGrain.year, now),
        now: now,
      );
      expect(thisYear.grain, PeriodGrain.month);
      expect(thisYear.from, DateTime(2026));
      expect(thisYear.to, now, reason: 'pas de mois a venir');

      final day = PeriodWindow.inside(
        PeriodFocus(PeriodGrain.day, DateTime(2026, 9, 10)),
        now: now,
      );
      expect(day.grain, PeriodGrain.day);
      expect(day.from, DateTime(2026, 8, 12));
      expect(day.to, DateTime(2026, 9, 10));
    });
  });
}
