import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/farms/domain/farm.dart';
import 'package:wousson/features/users/data/users_repository.dart';
import 'package:wousson/features/users/domain/invitation.dart';
import 'package:wousson/features/users/domain/organization_member.dart';
import 'package:wousson/features/users/presentation/invite_member_sheet.dart';
import 'package:wousson/features/users/presentation/users_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// L-2 residuel : ce que la feuille d'invitation montre quand ca rate.
///
/// CE CHEMIN VOYAIT PLUS QUE DU RESEAU, et c'est ce qui l'avait fait
/// classer a tort. `invite` retombe sur `create_invitation` lorsque
/// l'Edge Function ne repond pas, et cet appel-la leve une
/// `PostgrestException` que rien ne convertit en `InvitationFailure` : elle
/// atterrissait dans le `on Object catch`, puis dans un champ nomme
/// `_details`, un nom qui promettait un canal replie, que le rendu
/// concatenait au message visible.
///
/// `PostgrestException.toString()` porte le champ `details`, ou PostgreSQL
/// recopie la ligne refusee. L'ecran affichait donc un nom de table, un nom
/// de contrainte, et des valeurs.
class _DepotQuiEchoue implements UsersRepository {
  _DepotQuiEchoue(this.panne);

  final Exception panne;

  @override
  Future<IssuedInvitation> invite({
    required String email,
    required OrgRole role,
    String? farmId,
    String? organizationId,
    Set<MemberDuty>? duties,
  }) async => throw panne;

  @override
  Future<List<OrganizationMember>> members() async =>
      const <OrganizationMember>[];

  @override
  Future<List<Invitation>> invitations() async => const <Invitation>[];

  @override
  Future<void> revokeInvitation(String invitationId) async {}

  @override
  Future<AcceptedInvitation> acceptInvitation(String token) async =>
      throw UnimplementedError();

  @override
  Future<InvitationPreview> previewInvitation(String token) async =>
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

/// Tout le texte que la feuille rend, mis bout a bout.
String _texteAffiche(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .join(' | ');

void main() {
  Future<void> monter(WidgetTester tester, Exception panne) async {
    tester.view
      ..physicalSize = const Size(520, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersRepositoryProvider.overrideWithValue(_DepotQuiEchoue(panne)),
          accessibleFarmsProvider.overrideWith(
            (ref) async => const <Farm>[Farm(id: 'farm-1', name: 'Ferme Un')],
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(child: InviteMemberSheet()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> envoyer(WidgetTester tester) async {
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adresse e-mail'),
      'nouvelle@demo.invalid',
    );
    await tester.pumpAndSettle();

    // Le role par defaut est gestionnaire : il exige une ferme, et la
    // feuille refuserait l'envoi sans elle.
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ferme Un').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Envoyer l’invitation'));
    await tester.pumpAndSettle();
  }

  testWidgets('un refus PostgreSQL ne montre ni table ni ligne refusée', (
    tester,
  ) async {
    // Recopie de la sortie reelle de PostgreSQL : le message nomme la
    // relation et la contrainte, `details` recopie la ligne.
    await monter(
      tester,
      const PostgrestException(
        message:
            'new row for relation "invitations" violates check constraint '
            '"invitations_scope_guard"',
        code: '23514',
        details:
            'Failing row contains (7c1e, org-a, farm-1, '
            'nouvelle@demo.invalid, farm_operator).',
      ),
    );
    await envoyer(tester);

    final rendu = _texteAffiche(tester);

    expect(rendu, isNot(contains('invitations_scope_guard')));
    expect(rendu, isNot(contains('relation')));
    expect(rendu, isNot(contains('Failing row')));
    expect(rendu, isNot(contains('org-a')));
    expect(rendu, isNot(contains('PostgrestException')));
    expect(rendu, isNot(contains('23514')));

    // ET L'EXPLOITANT N'EST PAS LAISSE SANS RIEN : il doit lire une
    // phrase, sinon le correctif aurait remplace une fuite par un silence.
    expect(rendu, contains('L’invitation n’a pas pu être créée.'));
  });

  testWidgets('un refus de droit ne nomme pas la fonction refusée', (
    tester,
  ) async {
    await monter(
      tester,
      const PostgrestException(
        message: 'permission denied for function create_invitation',
        code: '42501',
      ),
    );
    await envoyer(tester);

    final rendu = _texteAffiche(tester);

    expect(rendu, isNot(contains('create_invitation')));
    expect(rendu, isNot(contains('permission denied')));
    expect(rendu, contains('droit'));
  });

  testWidgets('le message que le projet écrit, lui, atteint l’écran', (
    tester,
  ) async {
    // LA CONTRE-EPREUVE. Un correctif qui remplacerait TOUT par « operation
    // impossible » passerait les deux tests precedents et rendrait le
    // produit inutilisable. `create_invitation` leve ses propres refus,
    // rediges pour l'utilisateur.
    await monter(
      tester,
      const PostgrestException(
        message: 'cette adresse ne peut pas être invitée',
        code: '42501',
      ),
    );
    await envoyer(tester);

    expect(
      _texteAffiche(tester),
      contains('cette adresse ne peut pas être invitée'),
    );
  });

  testWidgets('une coupure réseau se dit, sans nommer l’hote', (tester) async {
    await monter(
      tester,
      Exception('SocketException: Failed host lookup: xyz.supabase.co'),
    );
    await envoyer(tester);

    final rendu = _texteAffiche(tester);

    expect(rendu, contains('connexion'));
    expect(rendu, isNot(contains('xyz.supabase.co')));
    expect(rendu, isNot(contains('SocketException')));
  });
}
