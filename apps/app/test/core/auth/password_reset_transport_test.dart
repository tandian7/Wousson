import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/core/auth/supabase_auth_repository.dart';

/// Ce qui part reellement sur le reseau, et ce qui en revient.
///
/// Les tests d'ecran passent par un faux depot : ils ne diraient rien si
/// l'implementation reelle appelait `resetPasswordForEmail` du SDK. C'est
/// pourtant exactement le defaut corrige ici -- le SDK Dart est en flux
/// PKCE, et le jeton `pkce_...` qu'il fait ranger n'est verifiable par
/// aucun serveur.
///
/// On monte donc un vrai serveur HTTP local et on regarde ce que le depot
/// lui envoie : l'adresse appelee, le corps, et rien d'autre.

/// Requete recue par le faux Supabase.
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

  /// Reponse a servir. Modifiable entre deux appels.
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

  group('Demande de reinitialisation', () {
    test('elle passe par l Edge Function, pas par GoTrue', () async {
      final resultat = await depot.requestPasswordReset('AGENT@Demo.Invalid');

      expect(resultat, isA<PasswordResetRequested>());
      expect(serveur.recues, hasLength(1));

      final appel = serveur.recues.single;
      expect(appel.methode, 'POST');
      expect(
        appel.chemin,
        '/functions/v1/request-password-reset',
        reason:
            'un chemin /auth/v1/recover signifierait que le SDK a repris la '
            'main, et donc un jeton PKCE que le serveur ne peut pas verifier',
      );
    });

    test('seule l adresse sort, normalisee', () async {
      await depot.requestPasswordReset('  AGENT@Demo.Invalid  ');

      final corps = serveur.recues.single.corps;
      expect(corps, <String, dynamic>{'email': 'agent@demo.invalid'});
      expect(
        corps.keys,
        <String>['email'],
        reason: 'ni mot de passe, ni jeton, ni cle ne doivent partir d ici',
      );
    });

    test('une adresse inconnue rend la meme chose qu une adresse connue', () {
      // Le serveur repond `ok` dans les deux cas : rien a distinguer ici.
      // Le test garde la propriete cote client, ou une regression serait
      // invisible autrement.
      expect(
        depot.requestPasswordReset('inconnu@demo.invalid'),
        completion(isA<PasswordResetRequested>()),
      );
    });

    test('un quota atteint se dit', () async {
      serveur
        ..statut = 429
        ..corpsReponse = <String, dynamic>{
          'code': 'rate_limited',
          'error': 'Trop de demandes en peu de temps.',
        };

      final resultat = await depot.requestPasswordReset('agent@demo.invalid');

      expect(resultat, isA<PasswordResetUnavailable>());
      expect(
        (resultat as PasswordResetUnavailable).reason,
        contains('Trop de demandes'),
      );
    });

    test(
      'une erreur serveur ne pretend pas que le courriel est parti',
      () async {
        serveur
          ..statut = 503
          ..corpsReponse = <String, dynamic>{
            'code': 'misconfigured',
            'error': 'Variables absentes : SUPABASE_SECRET_KEYS.',
          };

        final resultat = await depot.requestPasswordReset('agent@demo.invalid');

        expect(resultat, isA<PasswordResetUnavailable>());
        expect(
          (resultat as PasswordResetUnavailable).reason,
          isNot(contains('SUPABASE')),
          reason: 'le detail de configuration reste au journal du serveur',
        );
      },
    );
  });

  group('Changement par jeton', () {
    test('le jeton et le mot de passe partent a reset-password', () async {
      final resultat = await depot.changePasswordWithToken(
        tokenHash: 'condensat-abc',
        password: 'nouveaumotdepasse',
      );

      expect(resultat, isA<PasswordChanged>());

      final appel = serveur.recues.single;
      expect(appel.chemin, '/functions/v1/reset-password');
      expect(appel.corps, <String, dynamic>{
        'token_hash': 'condensat-abc',
        'password': 'nouveaumotdepasse',
      });
    });

    test('aucun appel a GoTrue n accompagne le changement', () async {
      await depot.changePasswordWithToken(
        tokenHash: 'condensat-abc',
        password: 'nouveaumotdepasse',
      );

      // `/auth/v1/user` serait `updateUser`, `/auth/v1/verify` serait
      // `verifyOtp` : les deux supposent ou ouvrent une session.
      expect(
        serveur.recues.map((r) => r.chemin),
        everyElement(startsWith('/functions/v1/')),
      );
    });

    test('un jeton refuse est classe comme tel', () async {
      serveur
        ..statut = 400
        ..corpsReponse = <String, dynamic>{
          'code': 'invalid_token',
          'error': 'Ce lien a expire ou a deja servi.',
        };

      final resultat = await depot.changePasswordWithToken(
        tokenHash: 'condensat-mort',
        password: 'nouveaumotdepasse',
      );

      expect(resultat, isA<PasswordChangeTokenRefused>());
    });
  });

  group('Le SDK ne reprend pas la main', () {
    test('resetPasswordForEmail n est appele nulle part dans lib/', () {
      // LE TEST DE TRANSPORT NE COUVRE QU UN APPELANT. Un second ecran qui
      // rappellerait le SDK reintroduirait le jeton PKCE sans faire rougir
      // quoi que ce soit.
      final fautifs = <String>[];
      for (final entree in Directory('lib').listSync(recursive: true)) {
        if (entree is! File || !entree.path.endsWith('.dart')) continue;

        // Les commentaires sont retires : ce fichier-ci NOMME la methode
        // pour dire pourquoi elle est proscrite, et un garde qui refuse
        // qu'on explique l'interdit se fait contourner en effacant
        // l'explication.
        final code = entree
            .readAsLinesSync()
            .map((ligne) {
              final debut = ligne.indexOf('//');
              return debut == -1 ? ligne : ligne.substring(0, debut);
            })
            .join(' ');

        if (code.contains('resetPasswordForEmail')) fautifs.add(entree.path);
      }

      expect(
        fautifs,
        isEmpty,
        reason:
            'La demande de reinitialisation passe par l Edge Function '
            'request-password-reset. Le SDK Dart est en flux PKCE : le jeton '
            'qu il fait ranger n est verifiable par aucun serveur, et le '
            'parcours sans session cesse alors de fonctionner.',
      );
    });
  });
}
