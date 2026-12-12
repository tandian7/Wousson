import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/farms/domain/farm.dart';

/// Le même compte ouvre la même ferme à chaque chargement : la plus
/// ancienne, quel que soit l'ordre dans lequel le serveur les rend.
void main() {
  final ferme1 = Farm(
    id: 'f-b',
    name: 'Ferme 1',
    createdAt: DateTime.utc(2026, 9, 1),
  );
  final sud = Farm(id: 'f-a', name: 'Sud', createdAt: DateTime.utc(2026, 11));

  test('la plus ancienne ferme active du périmètre', () {
    expect(defaultFarmId(<Farm>[sud, ferme1], {'f-a', 'f-b'}), 'f-b');
    expect(defaultFarmId(<Farm>[ferme1, sud], {'f-a', 'f-b'}), 'f-b');
  });

  test('une ferme hors périmètre ou désactivée n’est jamais choisie', () {
    final ancienneInactive = Farm(
      id: 'f-0',
      name: 'Ancienne',
      isActive: false,
      createdAt: DateTime.utc(2025),
    );
    expect(defaultFarmId(<Farm>[ancienneInactive, sud], {'f-0', 'f-a'}), 'f-a');
    expect(defaultFarmId(<Farm>[ferme1, sud], {'f-a'}), 'f-a');
    expect(defaultFarmId(<Farm>[ferme1], {'f-a'}), isNull);
  });

  test('sans date, l’identifiant départage', () {
    const x = Farm(id: 'f-x', name: 'X');
    const y = Farm(id: 'f-y', name: 'Y');
    expect(defaultFarmId(const <Farm>[y, x], {'f-x', 'f-y'}), 'f-x');
  });

  for (final order in <List<String>>[
    <String>['f-a', 'f-b'],
    <String>['f-b', 'f-a'],
  ]) {
    test(
      'la ferme courante ne dépend pas de l’ordre du périmètre $order',
      () async {
        final container = ProviderContainer(
          overrides: [
            userContextProvider.overrideWith(
              (ref) async => UserContext(
                userId: 'u',
                isPlatformAdmin: false,
                organizationId: 'org',
                role: OrgRole.farmManager,
                status: MemberStatus.active,
                farmIds: order.toSet(),
              ),
            ),
            accessibleFarmsProvider.overrideWith(
              (ref) async => <Farm>[sud, ferme1],
            ),
          ],
        );
        addTearDown(container.dispose);
        final sub = container.listen(currentFarmIdProvider, (_, _) {});
        addTearDown(sub.close);

        await container.read(accessScopeProvider.future);
        await container.read(accessibleFarmsProvider.future);

        expect(container.read(currentFarmIdProvider), 'f-b');
      },
    );
  }
}
