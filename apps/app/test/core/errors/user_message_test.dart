import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wousson/core/errors/user_message.dart';

/// L-2 : ce que l'exploitant lit quand le serveur refuse.
///
/// DEUX EXIGENCES OPPOSEES, et c'est tout l'interet de ce fichier.
///
/// Rien de ce que PostgreSQL redige ne doit atteindre l'ecran : ses
/// messages nomment des tables, des colonnes et des contraintes, et son
/// champ `details` recopie la ligne refusee -- donc des montants, des
/// effectifs, des adresses.
///
/// Mais tout ce que les fonctions du projet redigent doit l'atteindre :
/// « abonnement echu : la saisie est suspendue » est la seule phrase qui
/// dise a l'exploitant quoi faire, et aucune reformulation generique ne la
/// remplace.
///
/// Les messages PostgreSQL cites ici sont recopies de sa sortie reelle, pas
/// inventes : un test ecrit sur une phrase approximative ne prouverait rien.
void main() {
  group('Ce que PostgreSQL écrit ne sort jamais', () {
    /// Chaque cas : le message brut, et le nom d'objet qui ne doit pas
    /// suivre jusqu'a l'ecran.
    const fuites = <(String, String, String)>[
      (
        '42501',
        'new row violates row-level security policy for table "expenses"',
        'expenses',
      ),
      (
        '42501',
        'new row violates row-level security policy (USING expression) '
            'for table "sales"',
        'sales',
      ),
      ('42501', 'permission denied for function delete_farm', 'delete_farm'),
      (
        '23505',
        'duplicate key value violates unique constraint '
            '"invitations_email_key"',
        'invitations_email_key',
      ),
      (
        '23503',
        'insert or update on table "payments" violates foreign key '
            'constraint "payments_sale_id_fkey"',
        'payments_sale_id_fkey',
      ),
      (
        '23514',
        'new row for relation "collections" violates check constraint '
            '"collections_trays_check"',
        'collections_trays_check',
      ),
      (
        '23502',
        'null value in column "amount" of relation "expenses" violates '
            'not-null constraint',
        'amount',
      ),
      (
        '22P02',
        'invalid input syntax for type uuid: "pas-un-uuid"',
        'pas-un-uuid',
      ),
    ];

    for (final (code, brut, objet) in fuites) {
      test('$code ne laisse pas passer « $objet »', () {
        final failure = describeFailure(
          PostgrestException(message: brut, code: code),
          action: 'La saisie a échoué.',
        );

        expect(
          failure.message,
          isNot(contains(objet)),
          reason: 'le nom d’objet ne doit pas atteindre l’écran',
        );
        expect(failure.message, isNot(contains(brut)));
        expect(failure.message, isNotEmpty);

        // LE DIAGNOSTIC RESTE DISPONIBLE. Le support en a besoin ; ce qui
        // change, c'est qu'il est replie au lieu d'etre impose.
        expect(failure.technical, contains(brut));
      });
    }

    test('la ligne refusée ne fuit pas par le champ détails', () {
      // PostgreSQL recopie la ligne entiere dans `details`. Une seule
      // interpolation de l'exception suffisait a afficher un montant, un
      // effectif et un identifiant de ferme.
      final failure = describeFailure(
        const PostgrestException(
          message:
              'new row violates row-level security policy for table '
              '"expenses"',
          code: '42501',
          details: 'Failing row contains (a1b2, 1500000, Aliment, ferme-3).',
        ),
        action: 'La dépense n’a pas pu être enregistrée.',
      );

      expect(failure.message, isNot(contains('1500000')));
      expect(failure.message, isNot(contains('ferme-3')));
      expect(failure.kind, FailureKind.forbidden);
    });
  });

  group('Ce que les fonctions du projet ecrivent passe tel quel', () {
    /// Recopies des `raise exception` des migrations. Chacune est la seule
    /// information qui permette a l'exploitant d'agir.
    const dites = <(String, String, FailureKind)>[
      (
        '42501',
        'abonnement echu : la saisie est suspendue, vos données restent '
            'consultables',
        FailureKind.forbidden,
      ),
      (
        '42501',
        'vous ne pouvez pas modifier votre propre rôle',
        FailureKind.forbidden,
      ),
      (
        '42501',
        'réserve au responsable de l’organisation',
        FailureKind.forbidden,
      ),
      (
        '22023',
        'dernier responsable actif : nommez-en un autre avant de le retirer',
        FailureKind.validation,
      ),
      ('22023', 'invitation expirée', FailureKind.validation),
      (
        '23514',
        'ce règlement porterait le total encaisse au-delà du montant de la '
            'vente',
        FailureKind.businessRule,
      ),
    ];

    for (final (code, message, kind) in dites) {
      test('« ${message.split(':').first.trim()} » atteint l ecran', () {
        final failure = describeFailure(
          PostgrestException(message: message, code: code),
          action: 'L’opération a échoué.',
        );

        expect(failure.message, message);
        expect(failure.kind, kind);
      });
    }
  });

  group('Classification', () {
    test('un refus RLS se distingue d’une saisie invalide', () {
      final refus = describeFailure(
        const PostgrestException(
          message: 'permission denied for table farms',
          code: '42501',
        ),
        action: 'X.',
      );
      final saisie = describeFailure(
        const PostgrestException(
          message: 'invalid input syntax for type numeric: "abc"',
          code: '22P02',
        ),
        action: 'X.',
      );

      expect(refus.kind, FailureKind.forbidden);
      expect(saisie.kind, FailureKind.validation);
      expect(refus.message, isNot(saisie.message));
    });

    test('PGRST116 : la ligne attendue n’existe pas', () {
      final failure = describeFailure(
        const PostgrestException(
          message: 'JSON object requested, multiple (or no) rows returned',
          code: 'PGRST116',
        ),
        action: 'La lecture a échoué.',
      );

      expect(failure.kind, FailureKind.missing);
      expect(failure.message, isNot(contains('JSON')));
    });

    test('le réseau se nomme, parce qu’il se rattrape', () {
      // LE CAS LE PLUS FREQUENT SUR LE TERRAIN. « Erreur inattendue »
      // enverrait l utilisateur chercher un responsable ; « verifiez votre
      // connexion » l envoie chercher du reseau.
      final failure = describeFailure(
        const SocketException('Failed host lookup: xyz.supabase.co'),
        action: 'La collecte n’a pas pu être enregistrée.',
      );

      expect(failure.kind, FailureKind.network);
      expect(failure.message, contains('connexion'));
      expect(failure.message, isNot(contains('xyz.supabase.co')));
    });

    test('une exception quelconque ne montre pas sa trace', () {
      final failure = describeFailure(
        StateError('Bad state: _collectionId was null at line 412'),
        action: 'La collecte n’a pas pu être enregistrée.',
      );

      expect(failure.kind, FailureKind.server);
      expect(failure.message, isNot(contains('_collectionId')));
      expect(failure.message, isNot(contains('412')));
      expect(failure.message, startsWith('La collecte n’a pas pu être'));
      expect(failure.technical, contains('_collectionId'));
    });

    test('le fichier refusé par le stockage ne cite pas le bucket', () {
      final failure = describeFailure(
        const StorageException(
          'The object exceeded the maximum allowed size',
          statusCode: '413',
        ),
        action: 'La photo n’a pas pu être enregistrée.',
      );

      expect(failure.kind, FailureKind.server);
      expect(failure.message, startsWith('La photo n’a pas pu être'));
    });
  });

  test('aucun message ne se termine par une exception', () {
    // LA PROPRIETE QUI FERME L-2, prise sur l ensemble : quelle que soit
    // l entree, la sortie ne contient jamais la representation de
    // l exception.
    final entrees = <Object>[
      const PostgrestException(
        message: 'new row violates row-level security policy for table "x"',
        code: '42501',
      ),
      const AuthApiException('Invalid login credentials', statusCode: '400'),
      const StorageException('mime type text/html is not supported'),
      const SocketException('Connection refused'),
      ArgumentError('null'),
    ];

    for (final entree in entrees) {
      final failure = describeFailure(entree, action: 'Test.');
      expect(
        failure.message,
        isNot(contains(entree.toString())),
        reason: 'l’exception brute ne doit jamais être le message',
      );
      expect(failure.message.contains('Exception('), isFalse);
      expect(failure.message.contains('Error('), isFalse);
    }
  });
}
