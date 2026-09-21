import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/core/auth/supabase_auth_repository.dart';

/// Ce qui part reellement sur le reseau, et ce qui en revient.
///
/// LE DEFAUT ETAIT INVISIBLE AUX TESTS D'ECRAN. Ceux-ci passent par un faux
/// depot : ils ne diraient rien si l'implementation reelle appelait
/// `updateUser(UserAttributes(email:))`. C'est pourtant exactement ce qui
/// cassait le parcours -- le SDK Dart y joint un defi PKCE, et le jeton
/// `pkce_...` que GoTrue range n'est verifiable par aucun serveur.
///
/// On monte donc un vrai serveur HTTP local et on regarde ce que le depot
/// lui envoie : l'adresse appelee, le corps, et rien d'autre.

class RequeteRecue {
  RequeteRecue(this.methode, this.chemin, this.corps);

  final String methode;
  final String chemin;
  final Map<String, dynamic> corps;
}

/// Faux Supabase : enregistre ce qu'on lui envoie, repond ce qu'on lui dit.
class FauxSupabase {
  FauxSupabase._(this._serveur);

  final HttpServer _serveur;
  final List<RequeteRecue> recues = <RequeteRecue>[];

  int statut = 200;
  Map<String, dynamic> corpsReponse = <String, dynamic>{'ok': true};

  static Future<FauxSupabase> demarrer() async {
    final serveur = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final faux = FauxSupabase._(serveur);
    unawaited(faux._servir());
    return faux;
  }

  String get url => 'http://127.0.0.1:${_serveur.port}';

  Future<void> _servir() async {
    await for (final requete in _serveur) {
      final brut = await utf8.decoder.bind(requete).join();
      recues.add(
        RequeteRecue(
          requete.method,
          requete.uri.path,
          brut.isEmpty
              ? <String, dynamic>{}
              : jsonDecode(brut) as Map<String, dynamic>,
        ),
      );

      requete.response
        ..statusCode = statut
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(corpsReponse));
      await requete.response.close();
    }
  }

  Future<void> fermer() => _serveur.close(force: true);
}

void main() {
  late FauxSupabase serveur;
  late SupabaseClient client;
  late SupabaseAuthRepository depot;

  setUp(() async {
    serveur = await FauxSupabase.demarrer();
    client = SupabaseClient(serveur.url, 'sb_publishable_pour-les-tests');
    depot = SupabaseAuthRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await serveur.fermer();
  });

  group('Demande de changement d’adresse', () {
    test('elle passe par l’Edge Function, pas par GoTrue', () async {
      serveur.corpsReponse = <String, dynamic>{
        'ok': true,
        'pending_email': 'nouvelle@demo.invalid',
      };

      final resultat = await depot.requestEmailChange(
        email: 'Nouvelle@Demo.Invalid',
        currentPassword: 'motdepasseactuel',
      );

      expect(resultat, isA<EmailChangeRequested>());
      expect(
        (resultat as EmailChangeRequested).pendingEmail,
        'nouvelle@demo.invalid',
      );

      final appel = serveur.recues.single;
      expect(appel.methode, 'POST');
      expect(
        appel.chemin,
        '/functions/v1/request-email-change',
        reason:
            'un chemin /auth/v1/user signifierait que le SDK a repris la '
            'main, et donc un jeton PKCE que le serveur ne peut pas vérifier',
      );
    });

    test('l’adresse et le mot de passe partent, normalisés', () async {
      await depot.requestEmailChange(
        email: '  Nouvelle@Demo.Invalid  ',
        currentPassword: 'motdepasseactuel',
      );

      final corps = serveur.recues.single.corps;
      expect(corps, <String, dynamic>{
        'email': 'nouvelle@demo.invalid',
        'password': 'motdepasseactuel',
      });
    });

    test('un mot de passe refusé est classe comme tel', () async {
      serveur
        ..statut = 403
        ..corpsReponse = <String, dynamic>{
          'code': 'invalid_password',
          'error': 'Le mot de passe actuel ne correspond pas.',
        };

      expect(
        await depot.requestEmailChange(
          email: 'nouvelle@demo.invalid',
          currentPassword: 'faux',
        ),
        isA<EmailChangePasswordRefused>(),
      );
    });

    test('une adresse déjà prise se dit sans se confondre', () async {
      serveur
        ..statut = 409
        ..corpsReponse = <String, dynamic>{
          'code': 'email_taken',
          'error': 'Cette adresse est déjà utilisée.',
        };

      final resultat = await depot.requestEmailChange(
        email: 'occupee@demo.invalid',
        currentPassword: 'motdepasseactuel',
      );

      // PAS UN ECHEC DE MOT DE PASSE. Les confondre enverrait quelqu'un
      // retaper un mot de passe correct jusqu'a douter de lui.
      expect(resultat, isA<EmailChangeAddressRefused>());
    });

    test('un quota atteint ne prétend pas que le courriel est parti', () async {
      serveur
        ..statut = 429
        ..corpsReponse = <String, dynamic>{
          'code': 'email_rate_limited',
          'error': 'Trop d’envois.',
        };

      expect(
        await depot.requestEmailChange(
          email: 'nouvelle@demo.invalid',
          currentPassword: 'motdepasseactuel',
        ),
        isA<EmailChangeRequestUnavailable>(),
      );
    });
  });

  group('Confirmation par jeton', () {
    test('le jeton part à confirm-email-change, et rien d’autre', () async {
      serveur.corpsReponse = <String, dynamic>{
        'ok': true,
        'email': 'nouvelle@demo.invalid',
      };

      final resultat = await depot.confirmEmailChange('condensat-abc');

      expect(resultat, isA<EmailChangeConfirmed>());
      expect((resultat as EmailChangeConfirmed).email, 'nouvelle@demo.invalid');

      final appel = serveur.recues.single;
      expect(appel.chemin, '/functions/v1/confirm-email-change');
      expect(appel.corps, <String, dynamic>{'token_hash': 'condensat-abc'});
    });

    test('aucun appel à GoTrue n’accompagne la confirmation', () async {
      await depot.confirmEmailChange('condensat-abc');

      // `/auth/v1/verify` serait `verifyOtp` : c'est lui qui OUVRE la
      // session que l'utilisateur obtenait a la place de son changement.
      expect(
        serveur.recues.map((r) => r.chemin),
        everyElement(startsWith('/functions/v1/')),
      );
    });

    test('une confirmation sur deux à son propre cas', () async {
      serveur
        ..statut = 409
        ..corpsReponse = <String, dynamic>{
          'code': 'pending_other_confirmation',
          'error': 'Un second lien attend.',
        };

      // SANS CE CAS, L'ECRAN ANNONCERAIT UN CHANGEMENT FAIT alors qu'il est
      // a moitie fait. C'est le silence qui a coute le bogue.
      expect(
        await depot.confirmEmailChange('condensat-abc'),
        isA<EmailChangeAwaitingOther>(),
      );
    });

    test('un jeton refusé est classe comme tel', () async {
      serveur
        ..statut = 400
        ..corpsReponse = <String, dynamic>{
          'code': 'invalid_token',
          'error': 'Ce lien a expiré.',
        };

      expect(
        await depot.confirmEmailChange('condensat-mort'),
        isA<EmailChangeTokenRefused>(),
      );
    });
  });

  group('Le SDK ne reprend pas la main', () {
    test('aucun UserAttributes ne porte d’adresse dans lib/', () {
      // LE TEST DE TRANSPORT NE COUVRE QU UN APPELANT. Un second ecran qui
      // rappellerait le SDK reintroduirait le jeton PKCE sans faire rougir
      // quoi que ce soit.
      final fautifs = <String>[];
      for (final entree in Directory('lib').listSync(recursive: true)) {
        if (entree is! File || !entree.path.endsWith('.dart')) continue;

        // Les commentaires sont retires : ce fichier-ci et le depot NOMMENT
        // l'appel pour dire pourquoi il est proscrit, et un garde qui
        // refuse qu'on explique l'interdit se fait contourner en effacant
        // l'explication.
        final code = entree
            .readAsLinesSync()
            .map((ligne) {
              final debut = ligne.indexOf('//');
              return debut == -1 ? ligne : ligne.substring(0, debut);
            })
            .join(' ');

        if (RegExp(r'UserAttributes\([^;]{0,300}?\bemail\s*:').hasMatch(code)) {
          fautifs.add(entree.path);
        }
      }

      expect(
        fautifs,
        isEmpty,
        reason:
            'Le changement d’adresse passe par l’Edge Function '
            'request-email-change. `updateUser` avec une adresse joint un '
            'defi PKCE : GoTrue range alors un jeton que ni le serveur ni un '
            'autre appareil ne peuvent vérifier, et le lien de confirmation '
            'redevient un lien de connexion.',
      );
    });
  });
}
