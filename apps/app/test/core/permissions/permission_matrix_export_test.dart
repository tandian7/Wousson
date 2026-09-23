import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/permissions/permissions.dart';

/// Exporte la matrice des permissions vers le harnais de tests SQL.
///
/// C'est le contrat entre les deux couches : Dart decide ce que
/// l'interface affiche, PostgreSQL decide ce qui est reellement permis.
/// Le fichier produit ici est lu par
/// `supabase/tests/permission-parity.mjs`, qui interroge la base role par
/// role et echoue si les deux ne disent pas la meme chose.
///
/// Le fichier est genere, jamais versionne. La CI lance `flutter test`
/// avant la parite, ce qui garantit qu'il est a jour.
void main() {
  test('la matrice est exportée pour le contrôle de parité avec PostgreSQL', () {
    final matrix = PermissionMatrix.asMap;

    final payload = <String, Object?>{
      'generatedBy':
          'apps/app/test/core/permissions/permission_matrix_export_test.dart',
      'permissions': (Permissions.all.toList()..sort()),
      'roles': <String, Object?>{
        for (final entry in matrix.entries)
          entry.key: (entry.value.toList()..sort()),
      },
    };

    final target = File(
      '${Directory.current.path}/../../supabase/tests/generated/permission_matrix.json',
    );
    target.parent.createSync(recursive: true);
    target.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(payload)}\n',
    );

    expect(target.existsSync(), isTrue);
    // Un profil par role, un par bloc chez le gestionnaire, les quatre
    // chez le responsable (ADR-027).
    expect(matrix.keys, hasLength(9));
    expect(
      matrix.keys,
      containsAll(<String>[
        'farm_manager',
        'farm_manager_all_duties',
        'farm_operator',
        'farm_operator_no_duty',
        'platform_admin',
      ]),
    );
  });
}
