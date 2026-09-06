/// Journal de developpement des parcours d'authentification par courriel.
///
/// POURQUOI UN JOURNAL PLUTOT QU'UN DEBOGUEUR. Ces parcours traversent
/// quatre endroits -- un ecran, une Edge Function, GoTrue, une boite aux
/// lettres -- et l'etape qui manque n'est jamais celle qu'on regarde. La
/// moitie serveur ecrit deja au journal de la fonction ; ceci en est le
/// pendant client, pour que les deux moities se lisent dans l'ordre.
///
/// RIEN EN PRODUCTION. `kDebugMode` est une constante de compilation : en
/// release, l'appel et son argument disparaissent du binaire.
library;

import 'package:flutter/foundation.dart';

/// Ecrit une etape de parcours, en developpement seulement.
void traceAuth(String parcours, String etape, {String? detail}) {
  if (!kDebugMode) return;
  debugPrint('$parcours: $etape${detail == null ? '' : ' -- $detail'}');
}

/// Adresse reduite a ce qui permet de la reconnaitre.
///
/// Un journal se copie dans un ticket. `la***@gmail.com` suffit a suivre un
/// parcours ; l'adresse entiere n'y ajoute rien.
String maskEmail(String? email) {
  if (email == null || email.isEmpty) return '(aucune)';
  final coupure = email.indexOf('@');
  if (coupure <= 0) return '***';
  return '${email.substring(0, coupure.clamp(0, 2))}***'
      '${email.substring(coupure)}';
}
