import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../insights/domain/period.dart';

/// La maille de l'accueil : jour, mois ou annee (ADR-010).
///
/// Propre a l'accueil. Le filtre des ecrans Ponte et Argent peut regarder
/// un mois passe ; l'accueil, lui, lit toujours la periode en cours.
/// En memoire (ADR-008) : chaque lancement repart du jour.
class HomeGrain extends Notifier<PeriodGrain> {
  @override
  PeriodGrain build() => PeriodGrain.day;

  void select(PeriodGrain grain) => state = grain;
}

final homeGrainProvider = NotifierProvider<HomeGrain, PeriodGrain>(
  HomeGrain.new,
);

/// La periode en cours, arretee a aujourd'hui, et la meme duree prise au
/// debut de la periode precedente.
///
/// A DUREE EGALE. Le 27 septembre, le mois en cours compte vingt-sept
/// jours : le comparer a tout aout ferait lire une baisse qui n'existe
/// pas. On le compare donc au 1er-27 aout. Un 31 mars se compare a tout
/// fevrier, qui n'a pas de 31.
({PeriodWindow current, PeriodWindow previous}) comparisonWindows(
  PeriodGrain grain, {
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final start = grain.startOf(today);
  final previousStart = grain.shift(start, -1);
  // La meme date du calendrier, pas le meme nombre de jours : une duree
  // traverse les changements d'heure et perd un jour au passage.
  final sameDay = switch (grain) {
    PeriodGrain.day => previousStart,
    PeriodGrain.month => _dayIn(
      previousStart.year,
      previousStart.month,
      today.day,
    ),
    PeriodGrain.year => _dayIn(previousStart.year, today.month, today.day),
  };

  return (
    current: PeriodWindow(grain: grain, from: start, to: today),
    previous: PeriodWindow(grain: grain, from: previousStart, to: sameDay),
  );
}

/// Le jour [day] du mois, ramene au dernier jour s'il n'existe pas : un
/// 31 mars devient le 28 fevrier, un 29 fevrier le 28 l'annee suivante.
DateTime _dayIn(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > last ? last : day);
}

/// La periode precedente entiere : sa fin donne l'effectif de reference.
PeriodWindow previousWhole(PeriodGrain grain, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final start = grain.shift(grain.startOf(reference), -1);
  return PeriodWindow(grain: grain, from: start, to: grain.endOf(start));
}
