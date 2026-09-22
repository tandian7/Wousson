import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/features/users/domain/invitation.dart';
import 'package:wousson/features/users/presentation/invite_member_sheet.dart';

/// Ce que l'ecran dit apres une invitation.
///
/// LE LIEN N'EST PAS UN RESULTAT NORMAL. Quand le courriel part, celui qui
/// invite n'a rien a transmettre : il recoit une confirmation. Le lien
/// n'existe que comme recours, quand l'envoi a manque, sans lui,
/// l'invitation serait creee et injoignable.
void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));

  group('Message d’échec', () {
    test('un quota atteint se distingue d’une panne', () {
      final message = deliveryFailureMessage(
        InvitationError.emailRateLimited,
        'mamadou@example.com',
        fr,
      );

      expect(message, contains('quota'));
      expect(message, contains('mamadou@example.com'));
      expect(
        message,
        contains('existe'),
        reason: 'l’invitation est créée même quand le courriel ne part pas',
      );
    });

    test('un envoi non configuré le dit', () {
      final message = deliveryFailureMessage(
        InvitationError.misconfigured,
        'fatou@example.com',
        fr,
      );

      expect(message, contains('n’est pas configuré'));
    });

    test('une cause inconnue reste exploitable', () {
      final message = deliveryFailureMessage(null, 'agent@example.com', fr);

      expect(message, contains('agent@example.com'));
      expect(message, contains('lien'));
    });

    test('aucun message d’échec ne prétend que le courriel est parti', () {
      for (final problem in <InvitationError?>[
        null,
        ...InvitationError.values,
      ]) {
        final message = deliveryFailureMessage(problem, 'x@example.com', fr);
        // La forme affirmative est celle du succes. « rien n a ete
        // envoye » dit l'inverse, et doit rester permise.
        expect(
          message.contains('Un courriel a été envoyé'),
          isFalse,
          reason: 'échec $problem',
        );
        expect(
          message.toLowerCase(),
          contains('lien'),
          reason: 'échec $problem',
        );
      }
    });
  });

  group('Chaque cause d’échec se corrige ailleurs', () {
    // `email_not_sent` couvrait tout ce qui n etait pas un quota. Trois
    // pannes qui se reglent a trois endroits differents, SMTP du projet,
    // cle serveur, liste de redirections, portaient le meme mot, et
    // aucune ne se distinguait de l autre a l ecran.
    test('le serveur nomme la cause, et le client la traduit', () {
      expect(
        InvitationError.fromCode('email_provider_refused'),
        InvitationError.emailProviderRefused,
      );
      expect(
        InvitationError.fromCode('email_key_rejected'),
        InvitationError.emailKeyRejected,
      );
      expect(
        InvitationError.fromCode('email_link_refused'),
        InvitationError.emailLinkRefused,
      );
    });

    test('un code inconnu reste une erreur serveur, jamais un succès', () {
      expect(
        InvitationError.fromCode('quelque_chose_de_neuf'),
        InvitationError.serverError,
      );
      expect(InvitationError.fromCode(null), isNull);
    });

    test('un relais refusant le message renvoie au SMTP et au modèle', () {
      final message = deliveryFailureMessage(
        InvitationError.emailProviderRefused,
        'responsable@example.com',
        fr,
      );

      expect(message, contains('SMTP'));
      expect(message, contains('Invite user'));
      expect(message, contains('responsable@example.com'));
    });

    test('une clé refusée ne se confond pas avec un quota', () {
      final cle = deliveryFailureMessage(
        InvitationError.emailKeyRejected,
        'responsable@example.com',
        fr,
      );
      final quota = deliveryFailureMessage(
        InvitationError.emailRateLimited,
        'responsable@example.com',
        fr,
      );

      expect(cle, contains('clé serveur'));
      expect(cle, isNot(equals(quota)));
    });

    test('une redirection refusée le dit', () {
      expect(
        deliveryFailureMessage(
          InvitationError.emailLinkRefused,
          'responsable@example.com',
          fr,
        ),
        contains('adresse d’arrivée'),
      );
    });

    test('les cinq causes d’envoi produisent cinq messages distincts', () {
      const causes = <InvitationError>[
        InvitationError.emailRateLimited,
        InvitationError.emailNotSent,
        InvitationError.emailProviderRefused,
        InvitationError.emailKeyRejected,
        InvitationError.emailLinkRefused,
      ];

      final messages = causes
          .map((c) => deliveryFailureMessage(c, 'x@example.com', fr))
          .toSet();

      expect(messages.length, causes.length);
    });
  });

  group('Ce que porte une invitation issue', () {
    test('un envoi réussi ne porte aucun problème de livraison', () {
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
        reason: 'sans lien, l’invitation serait créée et injoignable',
      );
    });
  });
}
