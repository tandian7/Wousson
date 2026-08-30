import 'package:flutter/foundation.dart';

/// Une ferme, telle que l'interface a besoin de la nommer.
///
/// Volontairement pauvre : seuls l'identifiant et le nom servent
/// aujourd'hui, pour designer la ferme sur laquelle on travaille. La
/// configuration d'une ferme -- fuseau, ratio d'aliment, seuils -- viendra
/// avec l'ecran qui la gere.
@immutable
class Farm {
  const Farm({
    required this.id,
    required this.name,
    this.location,
    this.isActive = true,
  });

  factory Farm.fromRow(Map<String, dynamic> row) => Farm(
    id: row['id'] as String,
    name: row['name'] as String,
    location: row['location'] as String?,
    isActive: row['is_active'] as bool? ?? true,
  );

  final String id;
  final String name;
  final String? location;
  final bool isActive;
}
