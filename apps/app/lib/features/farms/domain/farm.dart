import 'package:flutter/foundation.dart';

/// Une ferme, telle que l'interface a besoin de la nommer.
///
/// Volontairement pauvre : seuls l'identifiant et le nom servent
/// aujourd'hui, pour designer la ferme sur laquelle on travaille. La
/// configuration d'une ferme, fuseau, ratio d'aliment, seuils, viendra
/// avec l'ecran qui la gere.
@immutable
class Farm {
  const Farm({
    required this.id,
    required this.name,
    this.location,
    this.isActive = true,
    this.createdAt,
  });

  factory Farm.fromRow(Map<String, dynamic> row) => Farm(
    id: row['id'] as String,
    name: row['name'] as String,
    location: row['location'] as String?,
    isActive: row['is_active'] as bool? ?? true,
    createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
  );

  final String id;
  final String name;
  final String? location;
  final bool isActive;

  /// Sert a choisir la ferme ouverte par defaut : la plus ancienne.
  final DateTime? createdAt;
}

/// La ferme ouverte quand rien n'a ete choisi : la plus ancienne des fermes
/// actives du perimetre, puis l'identifiant. Le meme compte ouvre donc la
/// meme ferme a chaque chargement.
///
/// `null` si aucune ferme du perimetre ne figure dans [farms].
String? defaultFarmId(List<Farm> farms, Set<String> scope) {
  final candidates =
      farms.where((f) => f.isActive && scope.contains(f.id)).toList()
        ..sort((a, b) {
          final at = a.createdAt;
          final bt = b.createdAt;
          if (at != null && bt != null && at != bt) return at.compareTo(bt);
          if (at != null && bt == null) return -1;
          if (at == null && bt != null) return 1;
          return a.id.compareTo(b.id);
        });
  return candidates.firstOrNull?.id;
}
