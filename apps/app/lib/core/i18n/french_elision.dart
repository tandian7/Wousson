/// Le choix que les messages du catalogue passent à « de » devant un nom
/// saisi : `vowel` s'élide en « d’ », `other` garde « de ».
///
/// Le catalogue français fait l'élision (`{elision, select, ...}`) ; les
/// autres langues ignorent ce paramètre. Le h reste hors de la règle :
/// muet ou aspiré, seul un dictionnaire le dirait.
String elisionBefore(String word) {
  final trimmed = word.trimLeft();
  if (trimmed.isEmpty) return 'other';
  return _vowels.contains(trimmed[0].toLowerCase()) ? 'vowel' : 'other';
}

const String _vowels = 'aàâäeéèêëiîïoôöuùûüyÿæœ';
