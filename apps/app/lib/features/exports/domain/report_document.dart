import 'package:flutter/foundation.dart';

import '../../documents/domain/legal_identity.dart';

/// Un rapport imprimable : bilan mensuel ou relevé client (ADR-051).
///
/// Ni numéro, ni contrepartie, ni signatures : ce n'est pas une pièce. Les
/// valeurs arrivent déjà mises en forme.
@immutable
class ReportDocument {
  const ReportDocument({
    required this.issuer,
    required this.heading,
    required this.dateLine,
    required this.title,
    required this.fileName,
    this.notice,
    this.sections = const <ReportSection>[],
  });

  final LegalIdentity issuer;

  /// En-tête de droite : « BILAN MENSUEL », « RELEVÉ DE COMPTE ».
  final String heading;
  final String dateLine;

  /// « Ferme A, novembre 2026 », « Boutique Kaba ».
  final String title;

  /// Avertissement en tête : « Mois non clôturé, chiffres provisoires ».
  final String? notice;

  final List<ReportSection> sections;
  final String fileName;
}

/// Une section : des lignes libellé / valeur, ou un tableau.
@immutable
sealed class ReportSection {
  const ReportSection(this.title);

  final String title;
}

final class ReportFacts extends ReportSection {
  const ReportFacts(super.title, this.facts);

  final List<(String label, String value)> facts;
}

final class ReportTable extends ReportSection {
  const ReportTable(
    super.title, {
    required this.headers,
    required this.rows,
    this.total,
  });

  /// La première colonne s'aligne à gauche, les autres à droite.
  final List<String> headers;
  final List<List<String>> rows;

  /// Dernière ligne, en gras.
  final List<String>? total;
}
