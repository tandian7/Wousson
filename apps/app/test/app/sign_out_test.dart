import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/app.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/auth/presentation/sign_in_screen.dart';

/// La deconnexion doit RAMENER A L'ECRAN DE CONNEXION.
///
/// Signale comme ne fonctionnant pas. Ce fichier sert d'abord a reproduire :
/// on ne corrige pas un defaut qu'on n'a pas vu echouer.
///
/// Le faux depot imite le comportement reel du SDK Supabase : la session
/// locale est effacee et l'evenement emis AVANT tout appel reseau, et un
/// echec reseau survient ensuite sans annuler la deconnexion.
///
/// UN TEST A DISPARU ICI, et c'est une bonne nouvelle. « Une base locale en
/// panne n'empeche pas de se deconnecter » verifiait que l'effacement du
/// reglage local ne pouvait pas retenir quelqu'un dans sa session. Depuis
/// ADR-008, il n'y a plus de reglage local a effacer : la propriete n'est
/// plus a defendre par un test, elle tient par construction.
class ControllableAuthRepository implements AuthRepository {
  ControllableAuthRepository(this._user);

  AuthUser? _user;
  final _controller = StreamController<AuthUser?>.broadcast();

  /// Motif d'echec de l'appel serveur, survenant apres l'effacement local.
  String? failAfterLocalClear;

  bool signOutCalled = false;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get userChanges async* {
    yield _user;
    yield* _controller.stream;
  }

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
  Future<void> updatePassword(
    String password, {
    String? currentPassword,
  }) async {}

  @override
  Future<PasswordChangeResult> changePasswordWithToken({
    required String tokenHash,
    required String password,
  }) async => const PasswordChanged();

  /// AUTH-1 : compte par defaut, la portee locale. Les doubles n'ont rien
  /// a simuler de plus tant qu'ils ne testent pas la reprise de controle.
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
  Future<void> signOut() async {
    signOutCalled = true;

    // Comme le SDK : on efface d'abord, on previent ensuite, et l'appel
    // serveur ne vient qu'apres.
    _user = null;
    _controller.add(null);

    final failure = failAfterLocalClear;
    if (failure != null) throw Exception(failure);
  }

  void dispose() => _controller.close();
}

const _user = AuthUser(id: 'user-1', email: 'gestionnaire@test.invalid');

UserContext _memberContext() => const UserContext(
  userId: 'user-1',
  isPlatformAdmin: false,
  email: 'gestionnaire@test.invalid',
  fullName: 'Fatoumata Camara',
  organizationId: 'org-a',
  organizationName: 'Ferme Demo',
  role: OrgRole.farmOperator,
  duties: <MemberDuty>{
    MemberDuty.collection,
    MemberDuty.inventory,
    MemberDuty.sales,
    MemberDuty.expenses,
  },
  status: MemberStatus.active,
  // Sans ferme, volontairement. Ce fichier verifie la deconnexion, pas la
  // collecte : donner un perimetre lancerait les requetes Supabase de
  // l'ecran d'accueil, qui echoueraient faute de client initialise.
  farmIds: <String>{},
);

/// Ouvre l'onglet Compte et fait defiler jusqu'a la deconnexion.
///
/// Le bouton vit en bas de l'ecran, apres le profil, les autres
/// fonctionnalites, l'aide et les parametres. Sur un telephone il faut donc
/// defiler pour l'atteindre, et un test qui l'ignore ne prouve rien de
/// l'usage reel.
///
/// LA PREMIERE LISTE, PAS LA DERNIERE. Depuis que l'ecran porte le profil
/// modifiable, chaque champ de saisie apporte son propre defilement
/// interne : `.last` designait celui d'un champ de texte, qui ne mene nulle
/// part.
Future<void> openAccountAndReachSignOut(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Se déconnecter'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  late ControllableAuthRepository auth;

  setUp(() => auth = ControllableAuthRepository(_user));
  tearDown(() => auth.dispose());

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          // Le contexte suit la session : sans session, plus de contexte.
          // C'est ce que fait le serveur, qui refuse le RPC sans jeton.
          userContextProvider.overrideWith((ref) async {
            final user = await ref.watch(authUserProvider.future);
            return user == null
                ? const UserContext.signedOut()
                : _memberContext();
          }),
        ],
        child: const WoussonApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('un gestionnaire connecte atteint son écran Compte', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byType(SignInScreen), findsNothing);

    await tester.tap(find.text('Compte'));
    await tester.pumpAndSettle();

    await openAccountAndReachSignOut(tester);
    expect(find.text('Se déconnecter'), findsOneWidget);
  });

  // SUR TELEPHONE, LE COMPTE NE SE MODIFIE PAS ICI. L'onglet se touche a
  // chaque passage d'un ecran a l'autre : y deposer trois champs de saisie
  // mettait un formulaire sous le pouce de quelqu'un qui voulait seulement
  // verifier sous quel nom il travaille. La modification est dans
  // Parametres.
  testWidgets('sans sidebar, le compte est une fiche en lecture', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('Compte'));
    await tester.pumpAndSettle();

    expect(find.text('Fatoumata Camara'), findsOneWidget);
    expect(find.text('Gestionnaire ferme'), findsOneWidget);

    expect(find.text('Enregistrer les modifications'), findsNothing);
    expect(find.text('Nom'), findsNothing);
    expect(find.text('Téléphone'), findsNothing);
  });

  testWidgets('se déconnecter ramène à l’écran de connexion', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Compte'));
    await tester.pumpAndSettle();
    await openAccountAndReachSignOut(tester);

    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();

    expect(auth.signOutCalled, isTrue);
    expect(
      find.byType(SignInScreen),
      findsOneWidget,
      reason: 'la session est fermée : plus aucun écran métier ne doit rester',
    );
  });

  // SUR GRAND ECRAN LA PAGE S'ARRETE AU BOUTON D'ENREGISTREMENT. L'aide,
  // les textes legaux et la deconnexion sont dans le menu du profil : les
  // repeter sous le formulaire faisait une page qui n'en finissait pas.
  testWidgets('avec la sidebar, le compte ne repete pas le menu', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpApp(tester, size: const Size(1400, 900));

    await tester.tap(find.text('Mon profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mon profil').last);
    await tester.pumpAndSettle();

    expect(find.text('Enregistrer les modifications'), findsOneWidget);
    expect(
      find.text('Se déconnecter'),
      findsNothing,
      reason:
          'la déconnexion est dans le menu du profil, pas sous le '
          'formulaire',
    );
  });

  testWidgets('un serveur injoignable n’empeche pas de se déconnecter', (
    tester,
  ) async {
    // Cas du gestionnaire hors zone. La session locale est deja
    // effacee : le rester connecte parce que le serveur ne repond pas
    // serait le pire resultat, il croirait avoir quitte l'application.
    auth.failAfterLocalClear = 'réseau injoignable';

    await pumpApp(tester);

    await tester.tap(find.text('Compte'));
    await tester.pumpAndSettle();
    await openAccountAndReachSignOut(tester);

    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();

    expect(find.byType(SignInScreen), findsOneWidget);
  });
}
