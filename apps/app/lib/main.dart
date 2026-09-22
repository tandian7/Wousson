import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/i18n/language_controller.dart';
import 'core/i18n/language_store.dart';

/// Point d'entree.
///
/// Trois responsabilites, et rien d'autre : verifier la configuration,
/// initialiser Supabase, lancer l'application.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ADRESSES SANS DIESE SUR LE WEB. Par defaut Flutter sert
  // `/#/accept-invitation`, et un lien d ouverture de compte pointe vers
  // `/accept-invitation` : sans cette ligne, l invite atterrit sur
  // l ecran de connexion et son jeton est perdu.
  //
  // Sans effet hors Web. Exige une regle de reecriture cote hebergeur :
  // toute adresse doit servir index.html.
  usePathUrlStrategy();

  if (!AppConfig.hasBackendConfig) {
    // Sans URL ni cle, l'application ne peut rien faire. Mieux vaut le
    // dire clairement que de laisser l'utilisateur devant un ecran de
    // connexion qui echouera sans explication.
    runApp(MisconfiguredApp(missing: AppConfig.missingKeys));
    return;
  }

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    // `publishableKey` remplace `anonKey`, deprecie. La variable
    // d'environnement garde son nom : c'est celui qu'affiche le tableau de
    // bord Supabase pour les cles existantes, et le meme champ accepte le
    // nouveau format `sb_publishable_...` le jour d'une rotation.
    publishableKey: AppConfig.supabaseClientKey,
    authOptions: const FlutterAuthClientOptions(
      // La session survit au redemarrage : on ne ressaisit pas son mot de
      // passe chaque matin dans un poulailler, surtout hors reseau.
      autoRefreshToken: true,
    ),
  );

  // La langue que l'appareil garde, lue avant le premier ecran : sans
  // elle, l'ecran de connexion s'afficherait en francais une fraction de
  // seconde avant de changer (ADR-022).
  final preferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        languageStoreProvider.overrideWithValue(
          SharedPreferencesLanguageStore(preferences),
        ),
      ],
      child: const WoussonApp(),
    ),
  );
}

/// Ecran affiche lorsque la configuration de compilation est incomplete.
class MisconfiguredApp extends StatelessWidget {
  const MisconfiguredApp({required this.missing, super.key});

  final List<String> missing;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('Configuration incomplete'),
                const SizedBox(height: 8),
                Text('Cles manquantes : ${missing.join(', ')}'),
                const SizedBox(height: 8),
                const Text(
                  'Lancer avec --dart-define-from-file=.env. '
                  'Voir docs/security/environment-variables.md',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
