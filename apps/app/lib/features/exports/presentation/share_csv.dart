import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Sort un CSV de l'application (ADR-051).
///
/// SUR LE WEB, IL SE TÉLÉCHARGE. `share_plus` y ouvrirait d'abord la feuille
/// de partage du navigateur, et celle de Windows ne propose pas
/// d'enregistrer : le comptable sur PC n'aurait pas son fichier.
/// `Printing.sharePdf` ne fait sur le Web qu'un lien de téléchargement ; le
/// nom de fichier en `.csv` décide de ce que le poste enregistre.
///
/// Sur téléphone, la feuille de partage du système : enregistrer, WhatsApp,
/// courriel.
Future<void> shareCsv(Uint8List bytes, String fileName) async {
  if (kIsWeb) {
    await Printing.sharePdf(bytes: bytes, filename: fileName);
    return;
  }
  await SharePlus.instance.share(
    ShareParams(
      files: <XFile>[
        XFile.fromData(bytes, mimeType: 'text/csv', name: fileName),
      ],
      fileNameOverrides: <String>[fileName],
    ),
  );
}
