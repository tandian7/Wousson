import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/users/data/users_repository.dart';
import 'package:wousson/features/users/domain/invitation.dart';
import 'package:wousson/features/users/domain/organization_member.dart';
import 'package:wousson/features/users/presentation/users_providers.dart';
import 'package:wousson/features/users/presentation/users_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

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
    String? organizationId,
    Set<MemberDuty>? duties,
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
  Future<AcceptedInvitation> acceptInvitation(String token) async =>
      throw UnimplementedError();

  @override
  Future<InvitationPreview> previewInvitation(String token) async =>
      throw UnimplementedError();

  /// Membres retires, dans l ordre.
  final List<String> removed = <String>[];

  @override
  Future<void> removeMember(String userId) async {
    removed.add(userId);
  }

  /// Nombre d invitations closes que la purge pretend avoir effacees.
  int purged = 0;

  @override
  Future<int> purgeClosedInvitations() async {
    purged += 1;
    return purged;
  }

  @override
  Future<void> setDuties({
    required String userId,
    required Set<MemberDuty> duties,
  }) async {}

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
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(body: UsersScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Les trois états ne se confondent pas', () {
    testWidgets(
      'l’administrateur plateforme lit « aucune organisation », pas « aucun '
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
              'il n’en a pas',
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

    testWidgets('une organisation réelle mais vide propose d’inviter', (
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
        reason: 'users.manage est réserve au responsable',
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
              role: OrgRole.farmOperator,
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

  group('Purger les invitations closes', () {
    Invitation invitation(String id, InvitationStatus status) => Invitation(
      id: id,
      email: '$id@demo.invalid',
      role: OrgRole.farmOperator,
      status: status,
      createdAt: DateTime.utc(2026, 2),
      expiresAt: DateTime.utc(2026, 12),
    );

    testWidgets('aucun bouton quand tout est en attente', (tester) async {
      // UN BOUTON QUI NE FAIT RIEN VAUT MOINS QUE SON ABSENCE.
      await pump(
        tester,
        context: memberContext(role: OrgRole.farmManager),
        repository: FakeUsersRepository(
          membersList: <OrganizationMember>[member()],
          invitationsList: <Invitation>[
            invitation('inv-1', InvitationStatus.pending),
          ],
        ),
      );

      expect(find.textContaining('closes'), findsNothing);
    });

    testWidgets('le bouton compte les invitations closes', (tester) async {
      await pump(
        tester,
        context: memberContext(role: OrgRole.farmManager),
        repository: FakeUsersRepository(
          membersList: <OrganizationMember>[member()],
          invitationsList: <Invitation>[
            invitation('inv-1', InvitationStatus.pending),
            invitation('inv-2', InvitationStatus.revoked),
            invitation('inv-3', InvitationStatus.expired),
            // ACCEPTEE : elle dit comment un membre est entre, et ne se
            // purge pas. Elle ne doit donc pas etre comptee.
            invitation('inv-4', InvitationStatus.accepted),
          ],
        ),
      );

      expect(find.text('Effacer les 2 closes'), findsOneWidget);
    });

    testWidgets('un gestionnaire ne voit pas la purge', (tester) async {
      // Le serveur la refuserait ; proposer le bouton menerait a une
      // erreur, ce qui est pire qu'un bouton absent.
      await pump(
        tester,
        context: memberContext(role: OrgRole.farmOperator),
        repository: FakeUsersRepository(
          membersList: <OrganizationMember>[member()],
          invitationsList: <Invitation>[
            invitation('inv-1', InvitationStatus.revoked),
          ],
        ),
      );

      expect(find.textContaining('closes'), findsNothing);
    });

    testWidgets('la purge appelle le serveur', (tester) async {
      final repository = FakeUsersRepository(
        membersList: <OrganizationMember>[member()],
        invitationsList: <Invitation>[
          invitation('inv-1', InvitationStatus.revoked),
        ],
      );

      await pump(
        tester,
        context: memberContext(role: OrgRole.farmManager),
        repository: repository,
      );

      await tester.tap(find.text('Effacer les 1 closes'));
      await tester.pumpAndSettle();

      expect(repository.purged, 1);
    });
  });

  group('Statut des membres', () {
    testWidgets('un membre désactivé reste visible, marque comme tel', (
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
      expect(find.text('Désactivé'), findsOneWidget);
    });
  });

  group('Expiration des invitations', () {
    test(
      'une invitation dépassée est dite expirée, sans attendre le serveur',
      () {
        final invitation = Invitation(
          id: 'inv-1',
          email: 'x@demo.invalid',
          role: OrgRole.farmOperator,
          status: InvitationStatus.pending,
          createdAt: DateTime.utc(2026),
          expiresAt: DateTime.utc(2026, 2),
        );

        final after = DateTime.utc(2026, 3);
        expect(invitation.isExpiredAt(after), isTrue);
        expect(
          invitation.labelAt(after, lookupAppLocalizations(const Locale('fr'))),
          'Expirée',
        );
        expect(invitation.canBeRevokedAt(after), isFalse);

        final before = DateTime.utc(2026, 1, 15);
        expect(
          invitation.labelAt(
            before,
            lookupAppLocalizations(const Locale('fr')),
          ),
          'En attente',
        );
        expect(invitation.canBeRevokedAt(before), isTrue);
      },
    );
  });
}
