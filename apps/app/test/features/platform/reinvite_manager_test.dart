import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/platform/domain/platform_organization.dart';
import 'package:wousson/features/platform/presentation/organization_detail_screen.dart';
import 'package:wousson/features/platform/presentation/organizations_screen.dart';
import 'package:wousson/features/platform/presentation/reinvite_manager_sheet.dart';
import 'package:wousson/features/users/data/users_repository.dart';
import 'package:wousson/features/users/domain/invitation.dart';
import 'package:wousson/features/users/domain/organization_member.dart';
import 'package:wousson/features/users/presentation/users_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Reinviter le responsable d'un client.
///
/// UNE ORGANISATION SANS RESPONSABLE ACTIF NE SE REPARAIT PAS TOUTE SEULE :
/// seul un responsable invite, donc plus personne ne peut rien. La console
/// affichait le constat en rouge sans proposer de geste, et le seul recours
/// etait d'ouvrir un second client, doublon compris.
///
/// CE QUI SE VERIFIE ICI : que l'ecran demande au serveur ce qu'il faut,
/// qu'il n'annonce jamais un envoi qui n'a pas eu lieu, et que le lien de
/// secours qu'il propose mene bien a l'application.
class _DepotDInvitation implements UsersRepository {
  _DepotDInvitation({this.reponse, this.panne});

  /// Ce que le serveur repond, quand il repond.
  final IssuedInvitation Function(String email)? reponse;

  /// Ce qu'il refuse, le cas echeant.
  final Exception? panne;

  String? emailDemande;
  String? organisationDemandee;
  OrgRole? roleDemande;

  @override
  Future<IssuedInvitation> invite({
    required String email,
    required OrgRole role,
    String? farmId,
    String? organizationId,
    Set<MemberDuty>? duties,
  }) async {
    emailDemande = email;
    organisationDemandee = organizationId;
    roleDemande = role;
    if (panne != null) throw panne!;
    return reponse!(email);
  }

  @override
  Future<List<OrganizationMember>> members() async =>
      const <OrganizationMember>[];

  @override
  Future<List<Invitation>> invitations() async => const <Invitation>[];

  @override
  Future<void> revokeInvitation(String invitationId) async {}

  @override
  Future<InvitationPreview> previewInvitation(String token) async =>
      throw UnimplementedError();

  @override
  Future<AcceptedInvitation> acceptInvitation(String token) async =>
      throw UnimplementedError();

  @override
  Future<void> removeMember(String userId) async {}

  @override
  Future<int> purgeClosedInvitations() async => 0;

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

void main() {
  Future<void> pump(WidgetTester tester, _DepotDInvitation depot) async {
    tester.view
      ..physicalSize = const Size(600, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersRepositoryProvider.overrideWithValue(depot),
          platformOrganizationsProvider.overrideWith(
            (ref) async => const <PlatformOrganization>[],
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(
            body: ReinviteManagerSheet(
              organizationId: 'org-a',
              organizationName: 'Ferme Demo',
              initialEmail: 'responsable@demo.invalid',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  IssuedInvitation partie(String email) => IssuedInvitation(
    invitationId: 'inv-1',
    email: email,
    expiresAt: DateTime.utc(2026, 12),
    deliveredByEmail: true,
  );

  IssuedInvitation nonPartie(String email, InvitationError cause) =>
      IssuedInvitation(
        invitationId: 'inv-1',
        email: email,
        token: 'a' * 64,
        expiresAt: DateTime.utc(2026, 12),
        acceptUrl:
            'https://app.wousson.com/accept-invitation?token=${'a' * 64}',
        deliveryProblem: cause,
      );

  testWidgets('l’organisation visée part avec la demande', (tester) async {
    final depot = _DepotDInvitation(reponse: partie);
    await pump(tester, depot);

    await tester.tap(find.text('Envoyer l’invitation'));
    await tester.pumpAndSettle();

    // L'ECRAN NE S'ATTRIBUE AUCUN DROIT : il nomme l'organisation, et
    // c'est `create_invitation` qui juge si l'appelant peut la designer.
    expect(depot.organisationDemandee, 'org-a');
    expect(depot.roleDemande, OrgRole.farmManager);
    expect(depot.emailDemande, 'responsable@demo.invalid');
  });

  testWidgets('un envoi réussi ne montre aucun lien à recopier', (
    tester,
  ) async {
    await pump(tester, _DepotDInvitation(reponse: partie));

    await tester.tap(find.text('Envoyer l’invitation'));
    await tester.pumpAndSettle();

    expect(find.text('Invitation envoyée'), findsOneWidget);
    expect(find.text('Copier le lien'), findsNothing);
    expect(find.textContaining('accept-invitation'), findsNothing);
  });

  testWidgets('un envoi manque ne s’annonce jamais comme envoyé', (
    tester,
  ) async {
    await pump(
      tester,
      _DepotDInvitation(
        reponse: (email) =>
            nonPartie(email, InvitationError.emailProviderRefused),
      ),
    );

    await tester.tap(find.text('Envoyer l’invitation'));
    await tester.pumpAndSettle();

    expect(find.text('Invitation envoyée'), findsNothing);
    expect(find.textContaining('courriel non parti'), findsOneWidget);
    // La cause dit ou regarder : ni la saisie, ni l'invitation.
    expect(find.textContaining('SMTP'), findsOneWidget);
  });

  testWidgets('le lien de secours mène à l’application, pas ailleurs', (
    tester,
  ) async {
    await pump(
      tester,
      _DepotDInvitation(
        reponse: (email) => nonPartie(email, InvitationError.emailNotSent),
      ),
    );

    await tester.tap(find.text('Envoyer l’invitation'));
    await tester.pumpAndSettle();

    final lien = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .map((t) => t.data ?? '')
        .firstWhere((t) => t.contains('accept-invitation'), orElse: () => '');

    expect(lien, startsWith('https://app.wousson.com/accept-invitation'));
    expect(lien, isNot(contains('netlify')));
    expect(find.text('Copier le lien'), findsOneWidget);
  });

  testWidgets('un refus du serveur reste le message du serveur', (
    tester,
  ) async {
    await pump(
      tester,
      _DepotDInvitation(
        panne: const InvitationFailure(
          InvitationError.forbidden,
          'Vous n’avez pas le droit d’inviter dans cette organisation.',
        ),
      ),
    );

    await tester.tap(find.text('Envoyer l’invitation'));
    await tester.pumpAndSettle();

    expect(find.textContaining('pas le droit d’inviter'), findsOneWidget);
    expect(find.text('Invitation envoyée'), findsNothing);
  });

  testWidgets('une coupure réseau se dit, et n’invente pas un envoi', (
    tester,
  ) async {
    await pump(
      tester,
      _DepotDInvitation(panne: Exception('SocketException: hote injoignable')),
    );

    await tester.tap(find.text('Envoyer l’invitation'));
    await tester.pumpAndSettle();

    expect(find.text('Invitation envoyée'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  group('Le constat ouvre sur un geste', () {
    // La console disait « Aucun responsable actif » en rouge et s'arretait
    // la. Le seul recours etait d'ouvrir un second client, avec le
    // doublon, la seconde ferme et la seconde facturation qui suivent.
    Future<void> pumpFiche(
      WidgetTester tester,
      List<PlatformMember> membres,
    ) async {
      tester.view
        ..physicalSize = const Size(600, 2000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final organisation = PlatformOrganization(
        id: 'org-a',
        name: 'Ferme Demo',
        slug: 'ferme-demo',
        farms: const <PlatformFarm>[],
        members: membres,
        pendingInvitations: 1,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            usersRepositoryProvider.overrideWithValue(
              _DepotDInvitation(reponse: partie),
            ),
            platformOrganizationsProvider.overrideWith(
              (ref) async => <PlatformOrganization>[organisation],
            ),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: WoussonTheme.light,
            home: const OrganizationDetailScreen(organizationId: 'org-a'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    PlatformMember responsable(MemberStatus statut) => PlatformMember(
      userId: 'u1',
      role: OrgRole.farmManager,
      status: statut,
      email: 'responsable@demo.invalid',
    );

    testWidgets('sans responsable actif, la fiche propose de réinviter', (
      tester,
    ) async {
      await pumpFiche(tester, const <PlatformMember>[]);

      expect(find.textContaining('Aucun responsable actif'), findsOneWidget);
      expect(find.text('Réinviter le responsable'), findsOneWidget);
    });

    testWidgets('un responsable écarte laisse l’action disponible', (
      tester,
    ) async {
      await pumpFiche(tester, <PlatformMember>[
        responsable(MemberStatus.disabled),
      ]);

      expect(find.text('Réinviter le responsable'), findsOneWidget);
    });

    testWidgets('avec un responsable actif, ni alerte ni action', (
      tester,
    ) async {
      await pumpFiche(tester, <PlatformMember>[
        responsable(MemberStatus.active),
      ]);

      expect(find.textContaining('Aucun responsable actif'), findsNothing);
      expect(find.text('Réinviter le responsable'), findsNothing);
    });
  });

  testWidgets('une adresse invalide est refusée avant tout appel', (
    tester,
  ) async {
    final depot = _DepotDInvitation(reponse: partie);
    await pump(tester, depot);

    await tester.enterText(find.byType(TextField), 'pas-une-adresse');
    await tester.tap(find.text('Envoyer l’invitation'));
    await tester.pumpAndSettle();

    expect(depot.emailDemande, isNull);
    expect(find.textContaining('n’est pas valide'), findsOneWidget);
  });
}
