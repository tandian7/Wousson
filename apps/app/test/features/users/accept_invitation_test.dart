import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/profile/data/profile_repository.dart';
import 'package:wousson/features/profile/domain/user_profile.dart';
import 'package:wousson/features/users/data/users_repository.dart';
import 'package:wousson/features/users/domain/invitation.dart';
import 'package:wousson/features/users/domain/organization_member.dart';
import 'package:wousson/features/users/presentation/accept_invitation_screen.dart';
import 'package:wousson/features/users/presentation/users_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// La premiere inscription par invitation.
///
/// POURQUOI CE FICHIER EXISTE. L'ecran decidait « personne n'est
/// connecte » en lisant `authUserProvider.value` dans un callback de fin
/// de premiere image. Le flux de session emet dans une micro-tache, et les
/// callbacks de fin d'image passent AVANT : la valeur etait donc `null`
/// pour tout le monde, session valide comprise.
///
/// Chaque invite lisait « connectez-vous d'abord », son seul bouton le
/// deposait sur l'accueil, et il y trouvait « Aucun acces », alors que
/// son invitation etait bonne et son compte authentifie.
///
/// Le premier test rejoue exactement cette situation : un flux qui porte
/// une session mais ne l'a pas encore emise.

const _user = AuthUser(id: 'invite-1', email: 'recrue@test.invalid');

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this._user);

  final AuthUser? _user;

  /// Mots de passe reellement enregistres. C'est la preuve que l'invite
  /// repart avec de quoi revenir.
  final List<String> passwords = <String>[];

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get userChanges => Stream<AuthUser?>.value(_user);

  @override
  Stream<void> get passwordRecoveries => const Stream<void>.empty();

  @override
  Future<SignInResult> signInWithPassword({
    required String email,
    required String password,
  }) async => const SignInRejected();

  @override
  Future<PasswordResetResult> requestPasswordReset(String email) async =>
      const PasswordResetRequested();

  @override
  Future<PasswordChangeResult> changePasswordWithToken({
    required String tokenHash,
    required String password,
  }) async => const PasswordChanged();

  @override
  Future<void> updatePassword(
    String password, {
    String? currentPassword,
  }) async => passwords.add(password);

  @override
  Future<EmailChangeRequestResult> requestEmailChange({
    required String email,
    required String currentPassword,
  }) async => EmailChangeRequested(email);

  @override
  Future<EmailChangeConfirmResult> confirmEmailChange(String tokenHash) async =>
      const EmailChangeConfirmed(null);

  @override
  Future<void> signOutOtherSessions() async {}

  @override
  Future<void> signOut() async {}
}

class FakeUsersRepository implements UsersRepository {
  FakeUsersRepository({this.preview, this.refusal});

  final InvitationPreview? preview;

  /// Ce qui fait echouer la lecture, le cas echeant.
  final InvitationRefusal? refusal;

  /// Jetons reellement presentes au serveur, dans l'ordre.
  final List<String> read = <String>[];
  final List<String> accepted = <String>[];

  @override
  Future<InvitationPreview> previewInvitation(String token) async {
    read.add(token);
    if (refusal != null) throw InvitationNotAccepted(refusal!);
    return preview!;
  }

  @override
  Future<AcceptedInvitation> acceptInvitation(String token) async {
    accepted.add(token);
    return const AcceptedInvitation(
      organizationId: 'org-1',
      organizationName: 'Ferme Kankan SA',
      role: OrgRole.farmManager,
    );
  }

  @override
  Future<List<OrganizationMember>> members() async =>
      const <OrganizationMember>[];

  @override
  Future<List<Invitation>> invitations() async => const <Invitation>[];

  @override
  Future<IssuedInvitation> invite({
    required String email,
    required OrgRole role,
    String? farmId,
    String? organizationId,
    Set<MemberDuty>? duties,
  }) async => throw UnimplementedError();

  @override
  Future<void> revokeInvitation(String invitationId) async {}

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

/// Profil sans reseau.
///
/// `implements` plutot que `extends` : construire un vrai
/// `SupabaseClient`, meme jamais appele, ouvre un minuteur de
/// rafraichissement periodique que le harnais de test refuse de laisser
/// pendre. Meme choix que les doubles de `test/features/profile`.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.existing});

  final UserProfile? existing;

  final List<(String?, String?)> identities = <(String?, String?)>[];

  @override
  Future<UserProfile?> current() async => existing;

  @override
  Future<void> updateLocale(String code) async {}

  @override
  Future<void> updateIdentity({String? fullName, String? phone}) async {
    identities.add((fullName, phone));
  }

  @override
  Future<bool> verifyPassword(String password) async => true;

  @override
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String extension,
  }) async => '';

  @override
  Future<void> removeAvatar() async {}

  @override
  Future<String?> avatarUrl(String? path) async => null;
}

const _invitationAsOperator = InvitationPreview(
  email: 'recrue@test.invalid',
  profileComplete: false,
  organizationName: 'Ferme Kankan SA',
  role: OrgRole.farmOperator,
  farmName: 'Ferme Conakry',
);

/// Monte l'ecran derriere un routeur minimal.
Future<GoRouter> pumpAccept(
  WidgetTester tester, {
  required FakeUsersRepository users,
  AuthUser? user = _user,
  FakeAuthRepository? auth,
  FakeProfileRepository? profiles,
  String? token = 'jeton-valide',
}) async {
  final router = GoRouter(
    initialLocation: token == null
        ? '/accept-invitation'
        : '/accept-invitation?token=$token',
    routes: <RouteBase>[
      GoRoute(path: '/', builder: (context, state) => const Text('accueil')),
      GoRoute(
        path: '/sign-in',
        builder: (context, state) => const Text('connexion'),
      ),
      GoRoute(
        path: '/accept-invitation',
        builder: (context, state) =>
            AcceptInvitationScreen(token: state.uri.queryParameters['token']),
      ),
    ],
  );
  addTearDown(router.dispose);

  final profileRepository = profiles ?? FakeProfileRepository();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // LE FLUX N'A PAS ENCORE EMIS AU PREMIER RENDU, exactement comme
        // celui du SDK. C'est cette asynchronie qui faisait la panne.
        authUserProvider.overrideWith((ref) => Stream<AuthUser?>.value(user)),
        authRepositoryProvider.overrideWithValue(
          auth ?? FakeAuthRepository(user),
        ),
        usersRepositoryProvider.overrideWithValue(users),
        profileRepositoryProvider.overrideWithValue(profileRepository),
        userProfileProvider.overrideWith((ref) async => null),
        userContextProvider.overrideWith(
          (ref) async => const UserContext.signedOut(),
        ),
      ],
      child: MaterialApp.router(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> fillForm(
  WidgetTester tester, {
  String password = 'un-mot-de-passe',
  String? confirmation,
}) async {
  await tester.enterText(find.widgetWithText(TextField, 'Prénom'), 'Lamine');
  await tester.enterText(find.widgetWithText(TextField, 'Nom'), 'CISSE');
  await tester.enterText(
    find.widgetWithText(TextField, 'Mot de passe'),
    password,
  );
  await tester.enterText(
    find.widgetWithText(TextField, 'Confirmer le mot de passe'),
    confirmation ?? password,
  );
  await tester.pump();
}

void main() {
  group('Une invitation valide ouvre la première inscription', () {
    testWidgets(
      'la session du lien est attendue, pas constatée au premier rendu',
      (tester) async {
        final users = FakeUsersRepository(preview: _invitationAsOperator);
        await pumpAccept(tester, users: users);

        // LA REGRESSION. Avant correction, l'ecran affichait « Connexion
        // requise » sans meme presenter le jeton.
        expect(users.read, <String>[
          'jeton-valide',
        ], reason: 'le jeton doit atteindre le serveur');
        expect(find.text('Connexion requise'), findsNothing);
        expect(find.text('Créer votre compte'), findsOneWidget);
      },
    );

    testWidgets('le formulaire montre ce qu’on rejoint', (tester) async {
      await pumpAccept(
        tester,
        users: FakeUsersRepository(preview: _invitationAsOperator),
      );

      expect(
        find.text('Ferme Kankan SA - Gestionnaire - Ferme Conakry'),
        findsOneWidget,
      );
      // L'adresse vient de l'invitation : elle s'affiche, elle ne se
      // saisit pas.
      expect(find.text('recrue@test.invalid'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Adresse'),
        findsNothing,
        reason: 'la changer ferait de l’invitation celle de quelqu’un d’autre',
      );
    });

    testWidgets('rien n’est écrit tant que le formulaire n’est pas validé', (
      tester,
    ) async {
      final users = FakeUsersRepository(preview: _invitationAsOperator);
      final auth = FakeAuthRepository(_user);
      final profiles = FakeProfileRepository();
      await pumpAccept(tester, users: users, auth: auth, profiles: profiles);

      final bouton = find.widgetWithText(FilledButton, 'Créer mon compte');
      expect(tester.widget<FilledButton>(bouton).onPressed, isNull);

      // Deux saisies differentes : une faute de frappe fermerait le compte
      // de quelqu'un qui n'a aucune autre cle.
      await fillForm(tester, confirmation: 'autre-chose');
      expect(tester.widget<FilledButton>(bouton).onPressed, isNull);
      expect(find.text('Les deux saisies diffèrent.'), findsOneWidget);

      // Trop court : meme regle que le serveur, huit caracteres.
      await fillForm(tester, password: 'court');
      expect(tester.widget<FilledButton>(bouton).onPressed, isNull);

      expect(
        users.accepted,
        isEmpty,
        reason:
            'une invitation refusée par le formulaire doit rester pending : '
            'le lien doit encore servir',
      );
      expect(auth.passwords, isEmpty);
      expect(profiles.identities, isEmpty);
    });

    testWidgets('mot de passe, puis identité, puis acceptation', (
      tester,
    ) async {
      final users = FakeUsersRepository(preview: _invitationAsOperator);
      final auth = FakeAuthRepository(_user);
      final profiles = FakeProfileRepository();
      await pumpAccept(tester, users: users, auth: auth, profiles: profiles);

      await fillForm(tester);
      // Le formulaire depasse la hauteur de l ecran de test : sans ce
      // defilement, le geste tombe a cote du bouton.
      final valider = find.widgetWithText(FilledButton, 'Créer mon compte');
      await tester.ensureVisible(valider);
      await tester.pumpAndSettle();
      await tester.tap(valider);
      await tester.pumpAndSettle();

      expect(auth.passwords, <String>['un-mot-de-passe']);
      expect(profiles.identities, <(String?, String?)>[('Lamine CISSE', '')]);
      expect(
        users.accepted,
        <String>['jeton-valide'],
        reason: 'l’acceptation vient EN DERNIER, une fois le compte constitue',
      );

      // Et surtout : pas « Aucun acces ».
      expect(find.text('Ouvrir mon espace'), findsOneWidget);
    });

    testWidgets('un compte déjà constitue n’a qu’à rejoindre', (tester) async {
      final users = FakeUsersRepository(
        preview: const InvitationPreview(
          email: 'recrue@test.invalid',
          profileComplete: true,
          organizationName: 'Ferme Kankan SA',
          role: OrgRole.farmManager,
        ),
      );
      await pumpAccept(tester, users: users);

      expect(find.text('Créer votre compte'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'Rejoindre'));
      await tester.pumpAndSettle();

      expect(users.accepted, <String>['jeton-valide']);
    });
  });

  group('Un lien qui n’ouvre pas de session ne perd pas l’invitation', () {
    testWidgets('l’invite est renvoyé à la connexion, jeton en main', (
      tester,
    ) async {
      final users = FakeUsersRepository(preview: _invitationAsOperator);
      final router = await pumpAccept(tester, users: users, user: null);

      expect(find.text('Connexion requise'), findsOneWidget);
      expect(users.read, isEmpty, reason: 'sans session, rien à lire');

      await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
      await tester.pumpAndSettle();

      // C'EST LE JETON QUI COMPTE. Sans lui, l'invitation est perdue :
      // elle reste valable des jours, mais plus personne ne peut la
      // presenter.
      expect(router.state.uri.toString(), '/sign-in?invitation=jeton-valide');
    });
  });

  group('Chaque refus dit quoi faire', () {
    // QUATRE REFUS, QUATRE CONDUITES. Un message unique, « expiree ou
    // deja utilisee », laissait l'invite sans rien a tenter.
    final cas = <(InvitationRefusal, String)>[
      (InvitationRefusal.expired, 'Cette invitation a expiré.'),
      (InvitationRefusal.alreadyUsed, 'déjà été utilisée'),
      (InvitationRefusal.otherOrganization, 'une autre organisation'),
      (InvitationRefusal.unknownOrOtherAccount, 'ne concerne pas ce compte'),
      (InvitationRefusal.unavailable, 'Serveur injoignable'),
    ];

    for (final (reason, extrait) in cas) {
      testWidgets(reason.name, (tester) async {
        final users = FakeUsersRepository(refusal: reason);
        await pumpAccept(tester, users: users);

        expect(find.text('Invitation non acceptée'), findsOneWidget);
        expect(find.textContaining(extrait), findsOneWidget);
        expect(
          users.accepted,
          isEmpty,
          reason: 'un refus n’écrit rien, et ne consomme pas l’invitation',
        );
      });
    }
  });
}
