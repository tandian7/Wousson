import 'package:flutter/foundation.dart';

/// Règles des justificatifs de dépense (ADR-048).

/// Même limite que le bucket : l'écran prévient, le serveur décide.
const int maxJustificatifBytes = 3 * 1024 * 1024;

/// Tenue aussi par un déclencheur : l'écran n'offre pas un geste refusé.
const int maxJustificatifsPerExpense = 5;

const double justificatifMaxWidth = 1600;
const int justificatifQuality = 70;

/// Sur le Web, la réduction dépend du navigateur : le poids se mesure après.
bool isJustificatifTooLarge(int bytes) => bytes > maxJustificatifBytes;

/// Un autre appareil peut être entre le dépôt du fichier et l'insertion
/// de sa ligne : un fichier plus jeune n'est pas un orphelin.
const Duration orphanGrace = Duration(minutes: 10);

const String _folderPlaceholder = '.emptyFolderPlaceholder';

@immutable
class StoredFile {
  const StoredFile({required this.name, required this.createdAt});

  final String name;
  final DateTime? createdAt;
}

/// Fichiers du dossier d'une dépense qu'aucune ligne ne désigne plus.
List<String> orphanFileNames({
  required List<StoredFile> files,
  required Set<String> attachedNames,
  required DateTime now,
}) => [
  for (final f in files)
    if (f.name != _folderPlaceholder &&
        !attachedNames.contains(f.name) &&
        f.createdAt != null &&
        now.difference(f.createdAt!) > orphanGrace)
      f.name,
];

/// Refusé avant l'envoi. Le message vient de l'écran, traduit.
class JustificatifTooLarge implements Exception {
  const JustificatifTooLarge(this.bytes);

  final int bytes;
}

/// Le serveur a refusé le retrait sans erreur : RLS l'a filtré.
class JustificatifNotRemovable implements Exception {
  const JustificatifNotRemovable();
}
