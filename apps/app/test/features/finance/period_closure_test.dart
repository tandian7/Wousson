import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';

/// Le calendrier des mois clos (ADR-016).
///
/// CE QU'IL DECIDE : si l'ecran propose une correction, et s'il propose le
/// bouton de cloture. Il n'APPLIQUE rien -- le verrou est serveur -- mais
/// une erreur ici donne soit un bouton qui mene a un refus, soit une ligne
/// qu'on croit figee alors qu'elle ne l'est pas.
void main() {
  PeriodClosure closureOf(int year, int month) => PeriodClosure(
    farmId: 'farm-1',
    month: DateTime(year, month),
    closedAt: DateTime(year, month + 1, 3),
  );

  group('Un mois clos ferme toutes ses journees', () {
    final calendar = ClosureCalendar.of(<PeriodClosure>[closureOf(2026, 7)]);

    test('le premier jour du mois est clos', () {
      expect(calendar.isClosed(DateTime(2026, 7)), isTrue);
    });

    test('le dernier jour du mois l’est aussi', () {
      expect(calendar.isClosed(DateTime(2026, 7, 31)), isTrue);
    });

    // LE VOISINAGE COMPTE AUTANT QUE LE MOIS LUI-MEME : une borne fausse
    // d'un jour fermerait une journee ouverte, ou en laisserait passer une.
    test('la veille du mois reste ouverte', () {
      expect(calendar.isClosed(DateTime(2026, 6, 30)), isFalse);
    });

    test('le lendemain du mois reste ouvert', () {
      expect(calendar.isClosed(DateTime(2026, 8)), isFalse);
    });

    test('le même mois d’une autre année reste ouvert', () {
      expect(calendar.isClosed(DateTime(2025, 7, 15)), isFalse);
    });

    test('la clôture se retrouve depuis n’importe quel jour du mois', () {
      expect(calendar.closureFor(DateTime(2026, 7, 18))?.closedAt.day, 3);
      expect(calendar.closureFor(DateTime(2026, 8, 18)), isNull);
    });
  });

  test('un calendrier vide ne ferme rien', () {
    expect(ClosureCalendar.open.isClosed(DateTime(2019, 3, 4)), isFalse);
    expect(ClosureCalendar.open.all, isEmpty);
  });

  test('les mois clos se lisent du plus recent au plus ancien', () {
    final calendar = ClosureCalendar.of(<PeriodClosure>[
      closureOf(2026, 5),
      closureOf(2026, 7),
      closureOf(2026, 6),
    ]);

    expect(calendar.all.map((c) => c.month.month).toList(), <int>[7, 6, 5]);
  });

  group('Un mois ne se clôture qu’une fois révolu', () {
    // Le 3 octobre : septembre est termine, octobre ne l'est pas.
    final now = DateTime(2026, 10, 3);

    test('le mois écoulé est révolu', () {
      expect(ClosureCalendar.isElapsed(DateTime(2026, 9), now: now), isTrue);
    });

    // SANS CETTE BORNE, un responsable qui cloture le 3 tue son mois en
    // cours -- et il n'y a pas de reouverture.
    test('le mois en cours ne l’est pas', () {
      expect(ClosureCalendar.isElapsed(DateTime(2026, 10), now: now), isFalse);
    });

    test('un mois à venir ne l’est pas davantage', () {
      expect(ClosureCalendar.isElapsed(DateTime(2026, 11), now: now), isFalse);
    });

    test('le dernier jour du mois en cours ne suffit pas', () {
      expect(
        ClosureCalendar.isElapsed(
          DateTime(2026, 10),
          now: DateTime(2026, 10, 31, 23, 59),
        ),
        isFalse,
      );
    });

    test('un mois déjà clos ne se propose plus', () {
      final calendar = ClosureCalendar.of(<PeriodClosure>[closureOf(2026, 9)]);
      expect(calendar.canClose(DateTime(2026, 9), now: now), isFalse);
      expect(calendar.canClose(DateTime(2026, 8), now: now), isTrue);
    });
  });

  group('Le statut ne fige plus qu’un seul cas', () {
    // C'EST LE COEUR DE L'ADR-016. `isEditable` valait auparavant
    // `status == draft` : une ecriture confirmee etait morte des sa
    // confirmation, et le gestionnaire ne pouvait plus se corriger.
    test('un brouillon et une confirmée se corrigent', () {
      expect(FinancialStatus.draft.isEditable, isTrue);
      expect(FinancialStatus.confirmed.isEditable, isTrue);
    });

    test('une annulée se rétablit, donc se modifie', () {
      expect(FinancialStatus.cancelled.isEditable, isTrue);
    });

    // Sa contrepartie la designe par `reverses_expense_id` : en changer le
    // montant laisserait les deux moities d'une correction se contredire.
    test('une contre-passée reste immuable', () {
      expect(FinancialStatus.reversed.isEditable, isFalse);
    });

    test('seule une confirmée compte dans les totaux', () {
      expect(
        FinancialStatus.values.where((s) => s.countsInTotals).toList(),
        <FinancialStatus>[FinancialStatus.confirmed],
      );
    });
  });

  group('Les libellés de date', () {
    test('un mois se nomme en toutes lettres', () {
      expect(formatMonth(DateTime(2026, 9, 30)), 'septembre 2026');
    });

    test('une date de clôture se lit sans zéro de tête', () {
      expect(formatLongDate(DateTime(2026, 10, 3)), '3 octobre 2026');
    });
  });
}
