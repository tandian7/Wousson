import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/users/domain/invitation.dart';
import 'package:wousson/features/users/presentation/invite_member_sheet.dart';

/// Ce que l'ecran dit apres une invitation.
///
/// LE LIEN N'EST PAS UN RESULTAT NORMAL. Quand le courriel part, celui qui
/// invite n'a rien a transmettre : il recoit une confirmation. Le lien
/// n'existe que comme recours, quand l'envoi a manque -- sans lui,
/// l'invitation serait creee et injoignable.
void main() {
  group('Message d echec', () {
    test('un quota atteint se distingue d une panne', () {
      final message = deliveryFailureMessage(
        InvitationError.emailRateLimited,
        'mamadou@example.com',
      );

      expect(message, contains('quota'));
      expect(message, contains('mamadou@example.com'));
      expect(
        message,
        contains('existe'),
        reason: 'l invitation est creee meme quand le courriel ne part pas',
      );
    });

    test('un envoi non configure le dit', () {
      final message = deliveryFailureMessage(
        InvitationError.misconfigured,
        'fatou@example.com',
      );

      expect(message, contains('n est pas configure'));
    });

    test('une cause inconnue reste exploitable', () {
      final message = deliveryFailureMessage(null, 'agent@example.com');

      expect(message, contains('agent@example.com'));
      expect(message, contains('lien'));
    });

    test('aucun message d echec ne pretend que le courriel est parti', () {
      for (final problem in <InvitationError?>[
        null,
        ...InvitationError.values,
      ]) {
        final message = deliveryFailureMessage(problem, 'x@example.com');
        // La forme affirmative est celle du succes. « rien n a ete
        // envoye » dit l'inverse, et doit rester permise.
        expect(
          message.contains('Un courriel a ete envoye'),
          isFalse,
          reason: 'echec $problem',
        );
        expect(
          message.toLowerCase(),
          contains('lien'),
          reason: 'echec $problem',
        );
      }
    });
  });

  group('Ce que porte une invitation issue', () {
    test('un envoi reussi ne porte aucun probleme de livraison', () {
      final issued = IssuedInvitation(
        invitationId: 'i1',
        email: 'mamadou@example.com',
        token: 'tok',
        expiresAt: DateTime.utc(2026, 9, 7),
        deliveredByEmail: true,
        acceptUrl: 'https://app.wousson.com/accept-invitation?token=tok',
      );

      expect(issued.deliveredByEmail, isTrue);
      expect(issued.deliveryProblem, isNull);
    });

    test('un envoi manque porte de quoi rattraper', () {
      final issued = IssuedInvitation(
        invitationId: 'i1',
        email: 'mamadou@example.com',
        token: 'tok',
        expiresAt: DateTime.utc(2026, 9, 7),
        deliveryProblem: InvitationError.emailNotSent,
        acceptUrl: 'https://app.wousson.com/accept-invitation?token=tok',
      );

      expect(issued.deliveredByEmail, isFalse);
      expect(
        issued.acceptUrl,
        isNotNull,
        reason: 'sans lien, l invitation serait creee et injoignable',
      );
    });
  });
}
