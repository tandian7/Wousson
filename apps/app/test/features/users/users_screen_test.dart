import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/users/data/users_repository.dart';
import 'package:wousson/features/users/domain/invitation.dart';
import 'package:wousson/features/users/domain/organization_member.dart';
import 'package:wousson/features/users/presentation/users_providers.dart';
import 'package:wousson/features/users/presentation/users_screen.dart';

/// Depot sans reseau.
class FakeUsersRepository implements UsersRepository {
  FakeUsersRepository({
    this.membersList = const <OrganizationMember>[],
    this.invitationsList = const <Invitation>[],
  });

  final List<OrganizationMember> membersList;
  final List<Invitation> invitationsList;
  final List<String> revoked = <String>[];

  @override
  Future<List<OrganizationMember>> members() async => membersList;

  @override
  Future<List<Invitation>> invitations() async => invitationsList;

  @override
  Future<IssuedInvitation> invite({
    required String email,
    required OrgRole role,
    String? farmId,
  }) async {
    return IssuedInvitation(
      invitationId: 'inv-1',
      email: email,
      token: 'a' * 64,
      expiresAt: DateTime.utc(2026, 12),
    );
  }

  @override
  Future<void> revokeInvitation(String invitationId) async {
    revoked.add(invitationId);
  }

  @override
  Future<void> changeRole({
    required String userId,
    required OrgRole role,
  }) async {}

  @override
  Future<void> changeStatus({
    required String userId,
    required MemberStatus status,
  }) async {}

  @override
  Future<Map<String, Set<String>>> farmAssignments() async =>
      const <String, Set<String>>{};

  @override
  Future<void> attachToFarm({
    required String organizationId,
    required String farmId,
    required String userId,
  }) async {}

  @override
  Future<void> detachFromFarm({
    required String farmId,
    required String userId,
  }) async {}
}

OrganizationMember member({
  String userId = 'u1',
  String name = 'Mariama Diallo',
  String email = 'mariama@demo.invalid',
  OrgRole role = OrgRole.farmManager,
  MemberStatus status = MemberStatus.active,
}) {
  return OrganizationMember(
    userId: userId,
    role: role,
    status: status,
    joinedAt: DateTime.utc(2026, 1, 15),
    fullName: name,
    email: email,
  );
}

UserContext memberContext({OrgRole role = OrgRole.farmManager}) {
  return UserContext(
    userId: 'u1',
    isPlatformAdmin: false,
    organizationId: 'org-a',
    organizationName: 'Ferme Demo Wousson',
    role: role,
    status: MemberStatus.active,
    farmIds: const <String>{'farm-1'},
  );
}

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required UserContext context,
    FakeUsersRepository? repository,
  }) async {
    tester.view
      ..physicalSize = const Size(500, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userContextProvider.overrideWith((ref) async => context),
          usersRepositoryProvider.overrideWithValue(
            repository ?? FakeUsersRepository(),
          ),
        ],
        child: MaterialApp(
          theme: WoussonTheme.light,
          home: const Scaffold(body: UsersScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Les trois etats ne se confondent pas', () {
    testWidgets(
      "l'administrateur plateforme lit « aucune organisation », pas « aucun "
      'utilisateur »',
      (tester) async {
        await pump(
          tester,
          context: const UserContext(userId: 'staff', isPlatformAdmin: true),
        );

        expect(find.text('Aucune organisation'), findsOneWidget);
        expect(find.textContaining('administre la plateforme'), findsOneWidget);
        expect(
          find.textContaining('Aucun membre'),
          findsNothing,
          reason:
              'lui dire que son organisation est vide serait un mensonge : '
              'il n en a pas',
        );
      },
    );

    testWidgets(
      'un compte sans rattachement est oriente vers son responsable',
      (tester) async {
        await pump(
          tester,
          context: const UserContext(userId: 'u9', isPlatformAdmin: false),
        );

        expect(find.text('Aucune organisation'), findsOneWidget);
        expect(find.textContaining('Contactez le responsable'), findsOneWidget);
      },
    );

    testWidgets('une organisation reelle mais vide propose d inviter', (
      tester,
    ) async {
      await pump(tester, context: memberContext());

      expect(find.text('Aucun membre'), findsOneWidget);
      expect(find.textContaining('Ferme Demo Wousson'), findsOneWidget);
      expect(find.text('Inviter un membre'), findsOneWidget);
    });

    testWidgets('une organisation peuplee affiche ses membres', (tester) async {
      await pump(
        tester,
        context: memberContext(),
        repository: FakeUsersRepository(
          membersList: <OrganizationMember>[
            member(),
            member(
              userId: 'u2',
              name: 'Ibrahima Bah',
              email: 'ibrahima@demo.invalid',
              role: OrgRole.farmOperator,
            ),
          ],
        ),
      );

      expect(find.text('Mariama Diallo'), findsOneWidget);
      expect(find.text('ibrahima@demo.invalid'), findsOneWidget);
      expect(find.text('2 membres'), findsOneWidget);
      expect(find.text('Responsable'), findsOneWidget);
      expect(find.text('Gestionnaire'), findsOneWidget);
    });
  });

  group('Actions conditionnees par les permissions', () {
    testWidgets('un responsable peut inviter', (tester) async {
      await pump(
        tester,
        context: memberContext(),
        repository: FakeUsersRepository(
          membersList: <OrganizationMember>[member()],
        ),
      );

      expect(find.text('Inviter'), findsOneWidget);
    });

    testWidgets('un gestionnaire ne peut pas inviter', (tester) async {
      await pump(
        tester,
        context: memberContext(role: OrgRole.farmOperator),
        repository: FakeUsersRepository(
          membersList: <OrganizationMember>[member()],
        ),
      );

      expect(
        find.text('Inviter'),
        findsNothing,
        reason: 'users.manage est reserve au responsable',
      );
    });

    testWidgets('un gestionnaire ne voit pas la section Invitations', (
      tester,
    ) async {
      await pump(
        tester,
        context: memberContext(role: OrgRole.farmOperator),
        repository: FakeUsersRepository(
          membersList: <OrganizationMember>[member()],
          invitationsList: <Invitation>[
            Invitation(
              id: 'inv-1',
              email: 'nouveau@demo.invalid',
              role: OrgRole.fieldAgent,
              status: InvitationStatus.pending,
              createdAt: DateTime.utc(2026, 2),
              expiresAt: DateTime.utc(2026, 12),
            ),
          ],
        ),
      );

      expect(find.text('Invitations'), findsNothing);
    });
  });

  group('Statut des membres', () {
    testWidgets('un membre desactive reste visible, marque comme tel', (
      tester,
    ) async {
      await pump(
        tester,
        context: memberContext(),
        repository: FakeUsersRepository(
          membersList: <OrganizationMember>[
            member(status: MemberStatus.disabled),
          ],
        ),
      );

      // `docs/roles-access.md` : l'historique doit rester attribuable.
      expect(find.text('Mariama Diallo'), findsOneWidget);
      expect(find.text('Desactive'), findsOneWidget);
    });
  });

  group('Expiration des invitations', () {
    test(
      'une invitation depassee est dite expiree, sans attendre le serveur',
      () {
        final invitation = Invitation(
          id: 'inv-1',
          email: 'x@demo.invalid',
          role: OrgRole.fieldAgent,
          status: InvitationStatus.pending,
          createdAt: DateTime.utc(2026),
          expiresAt: DateTime.utc(2026, 2),
        );

        final after = DateTime.utc(2026, 3);
        expect(invitation.isExpiredAt(after), isTrue);
        expect(invitation.labelAt(after), 'Expiree');
        expect(invitation.canBeRevokedAt(after), isFalse);

        final before = DateTime.utc(2026, 1, 15);
        expect(invitation.labelAt(before), 'En attente');
        expect(invitation.canBeRevokedAt(before), isTrue);
      },
    );
  });
}
