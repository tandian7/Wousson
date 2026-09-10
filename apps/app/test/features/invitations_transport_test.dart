import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/platform/data/platform_repository.dart';
import 'package:wousson/features/users/data/users_repository.dart';
import 'package:wousson/features/users/domain/invitation.dart';

/// Ce que les depots font de la reponse de `invite-user`.
///
/// POURQUOI CES TESTS EXISTENT. Le 4 septembre 2026, ouvrir un client a
/// cree DEUX organisations du meme nom, a une seconde d intervalle, en
/// annoncant que le courriel n etait pas parti -- alors qu il l etait.
///
/// La fonction ne renvoie le jeton QUE lorsque l envoi a echoue (audit
/// API-2). Les deux depots le lisaient en champ obligatoire : sur le
/// chemin nominal la lecture jetait, le repli attrapait tout, et recreait.
/// Rien ne testait cette reponse-la.

/// Faux Supabase : enregistre les chemins appeles, repond au scenario.
class FauxSupabase {
  FauxSupabase._(this._serveur);

  final HttpServer _serveur;

  /// Chemins recus, dans l ordre. C est la preuve du non-doublon.
  final List<String> chemins = <String>[];

  /// Reponse a servir, par chemin exact.
  final Map<String, (int, Object)> reponses = <String, (int, Object)>{};

  /// Chemins auxquels le serveur ne repond pas du tout.
  final Set<String> injoignables = <String>{};

  static Future<FauxSupabase> demarrer() async {
    final serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final faux = FauxSupabase._(serveur);
    unawaited(faux._servir());
    return faux;
  }

  String get url => 'http://127.0.0.1:${_serveur.port}';

  Future<void> _servir() async {
    await for (final requete in _serveur) {
      await utf8.decoder.bind(requete).join();
      final chemin = requete.uri.path;
      chemins.add(chemin);

      if (injoignables.contains(chemin)) {
        // On COUPE la connexion. Repondre 200 vide serait une reponse, et
        // le depot doit distinguer « rien n a repondu » de « la reponse
        // est illisible » : le premier autorise le repli, le second non.
        (await requete.response.detachSocket()).destroy();
        continue;
      }

      final (statut, corps) =
          reponses[chemin] ?? (404, <String, Object?>{'message': 'inconnu'});

      requete.response
        ..statusCode = statut
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(corps));
      await requete.response.close();
    }
  }

  Future<void> fermer() => _serveur.close(force: true);
}

const _fonction = '/functions/v1/invite-user';
const _rpcInvitation = '/rest/v1/rpc/create_invitation';
const _rpcProvision = '/rest/v1/rpc/provision_organization';
const _racine = 'https://app.wousson.com/accept-invitation?token=';

/// Session factice, pour franchir le controle « etes-vous connecte ».
Future<void> poserSession(SupabaseClient client) async {
  final expiration =
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000;

  await client.auth.recoverSession(
    jsonEncode(<String, Object?>{
      'access_token': 'jeton-de-test',
      'token_type': 'bearer',
      'refresh_token': 'rafraichissement-de-test',
      'expires_at': expiration,
      'expires_in': 3600,
      'user': <String, Object?>{
        'id': '00000000-0000-0000-0000-000000000001',
        'aud': 'authenticated',
        'role': 'authenticated',
        'email': 'responsable@demo.invalid',
        'app_metadata': <String, Object?>{},
        'user_metadata': <String, Object?>{},
        'created_at': '2026-09-01T00:00:00Z',
      },
    }),
  );
}

void main() {
  late FauxSupabase serveur;
  late SupabaseClient client;

  setUp(() async {
    serveur = await FauxSupabase.demarrer();
    client = SupabaseClient(serveur.url, 'sb_publishable_pour-les-tests');
    await poserSession(client);
  });

  tearDown(() async {
    await client.dispose();
    await serveur.fermer();
  });

  group('Un responsable invite un membre', () {
    test('un courriel parti ne fait creer aucune seconde invitation', () async {
      // LA REPONSE DU CHEMIN NOMINAL : ni `token`, ni `accept_url`.
      serveur.reponses[_fonction] = (
        200,
        <String, Object?>{
          'invitation_id': 'inv-1',
          'email': 'agent@demo.invalid',
          'role': 'farm_operator',
          'expires_at': '2026-09-11T00:00:00Z',
          'delivered_by_email': true,
          'delivery_code': null,
          'delivery_note': null,
        },
      );

      final issued = await SupabaseUsersRepository(
        client,
      ).invite(email: 'agent@demo.invalid', role: OrgRole.farmOperator);

      expect(issued.deliveredByEmail, isTrue);
      expect(issued.token, isNull, reason: 'le serveur ne le renvoie pas');
      expect(issued.acceptUrl, isNull, reason: 'rien a transmettre a la main');
      expect(
        serveur.chemins.where((c) => c == _rpcInvitation),
        isEmpty,
        reason:
            'rejouer create_invitation apres un envoi reussi creerait une '
            'seconde invitation',
      );
    });

    test('un envoi manque rend le jeton et un lien', () async {
      serveur.reponses[_fonction] = (
        200,
        <String, Object?>{
          'invitation_id': 'inv-2',
          'email': 'agent@demo.invalid',
          'expires_at': '2026-09-11T00:00:00Z',
          'delivered_by_email': false,
          'delivery_code': 'email_rate_limited',
          'delivery_note': 'Le quota est atteint.',
          'token': 'jeton-en-clair',
          'accept_url': '${_racine}jeton-en-clair',
        },
      );

      final issued = await SupabaseUsersRepository(
        client,
      ).invite(email: 'agent@demo.invalid', role: OrgRole.farmOperator);

      expect(issued.deliveredByEmail, isFalse);
      expect(issued.deliveryProblem, InvitationError.emailRateLimited);
      expect(issued.acceptUrl, '${_racine}jeton-en-clair');
    });

    test('sans adresse fournie, le depot compose le lien', () async {
      // Une reponse ou le serveur ne renvoie que le jeton.
      serveur.reponses[_fonction] = (
        200,
        <String, Object?>{
          'invitation_id': 'inv-3',
          'email': 'agent@demo.invalid',
          'expires_at': '2026-09-11T00:00:00Z',
          'delivered_by_email': false,
          'token': 'jeton-en-clair',
        },
      );

      final issued = await SupabaseUsersRepository(
        client,
      ).invite(email: 'agent@demo.invalid', role: OrgRole.farmOperator);

      expect(
        issued.acceptUrl,
        '${_racine}jeton-en-clair',
        reason: 'un jeton nu ne se transmet pas : il faut une adresse',
      );
    });

    test('une adresse deja membre ne se rejoue pas en repli', () async {
      serveur.reponses[_fonction] = (
        409,
        <String, Object?>{
          'code': 'already_member',
          'error': 'Cette adresse est deja membre de votre organisation.',
        },
      );

      await expectLater(
        SupabaseUsersRepository(
          client,
        ).invite(email: 'agent@demo.invalid', role: OrgRole.farmOperator),
        throwsA(
          isA<InvitationFailure>().having(
            (e) => e.reason,
            'reason',
            InvitationError.alreadyMember,
          ),
        ),
      );

      expect(
        serveur.chemins.where((c) => c == _rpcInvitation),
        isEmpty,
        reason:
            'le repli remplacerait un message ecrit pour l utilisateur par '
            'une erreur de base brute',
      );
    });

    test('une fonction injoignable retombe sur la creation directe', () async {
      serveur.injoignables.add(_fonction);
      serveur.reponses[_rpcInvitation] = (
        200,
        <String, Object?>{
          'invitation_id': 'inv-4',
          'email': 'agent@demo.invalid',
          'expires_at': '2026-09-11T00:00:00Z',
          'token': 'jeton-de-repli',
        },
      );

      final issued = await SupabaseUsersRepository(
        client,
      ).invite(email: 'agent@demo.invalid', role: OrgRole.farmOperator);

      expect(issued.deliveredByEmail, isFalse);
      expect(issued.deliveryProblem, InvitationError.emailNotSent);
      expect(issued.acceptUrl, '${_racine}jeton-de-repli');
    });
    test('une fonction non deployee retombe sur la creation directe', () async {
      // 404 vient de la passerelle Supabase : la fonction n a pas tourne.
      serveur.reponses[_fonction] = (
        404,
        <String, Object?>{'message': 'Function not found'},
      );
      serveur.reponses[_rpcInvitation] = (
        200,
        <String, Object?>{
          'invitation_id': 'inv-6',
          'email': 'agent@demo.invalid',
          'expires_at': '2026-09-11T00:00:00Z',
          'token': 'jeton-de-repli',
        },
      );

      final issued = await SupabaseUsersRepository(
        client,
      ).invite(email: 'agent@demo.invalid', role: OrgRole.farmOperator);

      expect(issued.acceptUrl, '${_racine}jeton-de-repli');
    });

    test('une reponse illisible ne fait pas recreer', () async {
      // La fonction A REPONDU. Ce qu elle a fait est inconnu, donc on ne
      // rejoue rien : on le dit, et on renvoie verifier la liste.
      serveur.reponses[_fonction] = (200, <String, Object?>{'inattendu': true});

      await expectLater(
        SupabaseUsersRepository(
          client,
        ).invite(email: 'agent@demo.invalid', role: OrgRole.farmOperator),
        throwsA(isA<InvitationFailure>()),
      );

      expect(serveur.chemins.where((c) => c == _rpcInvitation), isEmpty);
    });
  });

  group('La plateforme ouvre un client', () {
    test('un courriel parti n ouvre pas une SECONDE organisation', () async {
      serveur.reponses[_fonction] = (
        200,
        <String, Object?>{
          'organization_id': 'org-1',
          'organization_name': 'Lamine CISSE',
          'email': 'responsable@demo.invalid',
          'farm_id': 'farm-1',
          'invitation_id': 'inv-1',
          'expires_at': '2026-09-11T00:00:00Z',
          'delivered_by_email': true,
        },
      );

      final created = await SupabasePlatformRepository(client)
          .provisionOrganization(
            name: 'Lamine CISSE',
            managerEmail: 'responsable@demo.invalid',
          );

      expect(created.deliveredByEmail, isTrue);
      expect(created.invitationToken, isNull);
      expect(created.acceptUrl, isNull);
      expect(
        serveur.chemins.where((c) => c == _rpcProvision),
        isEmpty,
        reason:
            'C EST LE DOUBLON DU 4 SEPTEMBRE : deux organisations du meme '
            'nom, parce que la lecture de la reponse retombait sur la '
            'creation',
      );
    });

    test('un envoi manque montre un lien, pas un jeton nu', () async {
      serveur.reponses[_fonction] = (
        200,
        <String, Object?>{
          'organization_id': 'org-2',
          'organization_name': 'Lamine CISSE',
          'email': 'responsable@demo.invalid',
          'delivered_by_email': false,
          'delivery_code': 'email_not_sent',
          'token': 'jeton-en-clair',
        },
      );

      final created = await SupabasePlatformRepository(client)
          .provisionOrganization(
            name: 'Lamine CISSE',
            managerEmail: 'responsable@demo.invalid',
          );

      expect(created.acceptUrl, '${_racine}jeton-en-clair');
    });

    test('une fonction injoignable ouvre quand meme le client', () async {
      serveur.injoignables.add(_fonction);
      serveur.reponses[_rpcProvision] = (
        200,
        <String, Object?>{
          'organization_id': 'org-3',
          'organization_name': 'Lamine CISSE',
          'farm_id': null,
          'invitation': <String, Object?>{
            'invitation_id': 'inv-5',
            'email': 'responsable@demo.invalid',
            'token': 'jeton-de-repli',
            'expires_at': '2026-09-11T00:00:00Z',
          },
        },
      );

      final created = await SupabasePlatformRepository(client)
          .provisionOrganization(
            name: 'Lamine CISSE',
            managerEmail: 'responsable@demo.invalid',
          );

      expect(created.deliveredByEmail, isFalse);
      expect(created.acceptUrl, '${_racine}jeton-de-repli');
    });
  });
}
