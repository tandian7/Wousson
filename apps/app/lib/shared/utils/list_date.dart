/// La date d'une ligne de liste : « 12/12 » cette annee, « 12/12/2025 »
/// sinon. Sans l'annee, une saisie ancienne se lit comme d'aujourd'hui.
///
/// [now] ne sert qu'aux tests.
String formatListDate(DateTime date, {DateTime? now}) {
  final dayMonth = '${_pad(date.day)}/${_pad(date.month)}';
  return date.year == (now ?? DateTime.now()).year
      ? dayMonth
      : '$dayMonth/${date.year}';
}

String _pad(int value) => value.toString().padLeft(2, '0');
