/// Configuration d'execution de l'application.
///
/// Toutes les valeurs proviennent de `--dart-define-from-file=.env`, jamais
/// d'un fichier commite. Voir `apps/app/.env.example` et
/// `docs/security/environment-variables.md`.
///
/// Regle absolue : tout ce qui est lu ici finit dans le binaire livre.
/// Un APK se decompile, un bundle Web se lit dans le navigateur. Seules des
/// valeurs publiques par conception transitent par cette classe.
///
/// La `service_role key` Supabase, la cle secrete Stripe et les secrets
/// mobile money n'ont leur place que dans les Edge Functions.
library;

/// Environnement de deploiement.
enum AppEnvironment {
  local,
  staging,
  production;

  static AppEnvironment fromName(String value) {
    return AppEnvironment.values.firstWhere(
      (env) => env.name == value,
      orElse: () => AppEnvironment.local,
    );
  }

  bool get isProduction => this == AppEnvironment.production;
}

/// Valeurs de configuration lues au moment de la compilation.
abstract final class AppConfig {
  const AppConfig._();

  // --- Backend -------------------------------------------------------------

  /// URL du projet Supabase.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Cle publique Supabase. Protegee par RLS cote PostgreSQL.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  // --- Environnement et version -------------------------------------------

  /// Environnement courant. `local` par defaut.
  static AppEnvironment get environment =>
      AppEnvironment.fromName(_environmentName);

  /// Version produit, derivee de `pubspec.yaml` par la CI.
  ///
  /// Source de verite unique : le champ `version` du pubspec. Cette valeur
  /// n'est jamais saisie a la main. Voir `docs/workflow.md`, section Versions.
  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: 'dev',
  );

  // --- Site public ---------------------------------------------------------

  /// Racine du site public Wousson.
  ///
  /// L'application y renvoie pour le guide, le centre d'aide, les mentions
  /// legales et les notes de plateforme : ces textes n'ont qu'un seul
  /// exemplaire, dans `apps/web`. Voir `core/links/public_site.dart`.
  ///
  /// Publique par nature -- c'est une adresse qu'on lit dans un navigateur.
  static const String publicSiteUrl = String.fromEnvironment(
    'PUBLIC_SITE_URL',
    defaultValue: 'https://wousson.com',
  );

  // --- Observabilite -------------------------------------------------------

  /// Ou renvoyer l'utilisateur apres un lien de reinitialisation.
  ///
  /// Vide en developpement : Supabase retombe alors sur l'URL du site
  /// configuree dans le tableau de bord. En production, cette valeur doit
  /// pointer vers `/reset-password` du site public, et l'URL doit figurer
  /// dans la liste des redirections autorisees du projet -- sinon Supabase
  /// refuse le lien, et l'utilisateur reste dehors.
  ///
  /// Rien de secret ici : c'est une URL publique, visible dans le courriel.
  static const String passwordResetRedirect = String.fromEnvironment(
    'PASSWORD_RESET_REDIRECT',
  );

  /// DSN Sentry. Vide desactive l'envoi. Public par conception : ce jeton
  /// n'autorise que l'ecriture d'evenements, jamais la lecture.
  static const String sentryDsn = String.fromEnvironment('SENTRY_DSN');

  static bool get isSentryEnabled => sentryDsn.isNotEmpty;

  // --- Analytics produit ---------------------------------------------------

  /// Cle PROJET PostHog, publique et embarquee dans le client.
  /// Ce n'est pas la cle personnelle PostHog, qui est secrete.
  static const String posthogApiKey = String.fromEnvironment('POSTHOG_API_KEY');

  static const String posthogHost = String.fromEnvironment(
    'POSTHOG_HOST',
    defaultValue: 'https://eu.i.posthog.com',
  );

  static bool get isAnalyticsEnabled => posthogApiKey.isNotEmpty;

  // --- Garde-fou ----------------------------------------------------------

  /// Noms de variables qui ne doivent jamais etre passes en `--dart-define`.
  ///
  /// Si l'une d'elles est definie, la configuration du build est compromise :
  /// un secret serveur a ete injecte dans un binaire client.
  /// Verifie par `test/core/config/no_server_secrets_test.dart`.
  static const List<String> forbiddenKeys = <String>[
    'SUPABASE_SERVICE_ROLE_KEY',
    'SUPABASE_DB_URL',
    'STRIPE_SECRET_KEY',
    'STRIPE_WEBHOOK_SECRET',
    'MOBILE_MONEY_API_SECRET',
    'MOBILE_MONEY_WEBHOOK_SECRET',
    // Cle SMTP Brevo. GoTrue l'emploie cote serveur pour envoyer les
    // courriels d'authentification ; le client n'a aucune raison de la
    // connaitre, et l'embarquer permettrait d'envoyer du courrier au nom
    // du domaine.
    'BREVO_SMTP_KEY',
  ];

  /// Secrets serveur presents par erreur dans ce build.
  ///
  /// Ne retourne que des NOMS de variables. Une valeur secrete ne doit jamais
  /// atteindre un log, un rapport de test ou un message d'erreur.
  static List<String> get leakedServerSecrets => <String>[
    if (_serviceRoleKey.isNotEmpty) 'SUPABASE_SERVICE_ROLE_KEY',
    if (_dbUrl.isNotEmpty) 'SUPABASE_DB_URL',
    if (_stripeSecretKey.isNotEmpty) 'STRIPE_SECRET_KEY',
    if (_stripeWebhookSecret.isNotEmpty) 'STRIPE_WEBHOOK_SECRET',
    if (_mobileMoneyApiSecret.isNotEmpty) 'MOBILE_MONEY_API_SECRET',
    if (_mobileMoneyWebhookSecret.isNotEmpty) 'MOBILE_MONEY_WEBHOOK_SECRET',
  ];

  // --- Etat de la configuration -------------------------------------------

  /// Vrai lorsque la configuration minimale pour joindre le backend est fournie.
  static bool get hasBackendConfig =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Cles manquantes, pour un message de demarrage exploitable.
  static List<String> get missingKeys => <String>[
    if (supabaseUrl.isEmpty) 'SUPABASE_URL',
    if (supabaseAnonKey.isEmpty) 'SUPABASE_ANON_KEY',
  ];

  // --- Interne -------------------------------------------------------------

  static const String _environmentName = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'local',
  );

  // Ces constantes ne sont lues que pour detecter une fuite de configuration.
  // Elles ne sont jamais exposees publiquement et ne sont jamais journalisees.
  static const String _serviceRoleKey = String.fromEnvironment(
    'SUPABASE_SERVICE_ROLE_KEY',
  );
  static const String _dbUrl = String.fromEnvironment('SUPABASE_DB_URL');
  static const String _stripeSecretKey = String.fromEnvironment(
    'STRIPE_SECRET_KEY',
  );
  static const String _stripeWebhookSecret = String.fromEnvironment(
    'STRIPE_WEBHOOK_SECRET',
  );
  static const String _mobileMoneyApiSecret = String.fromEnvironment(
    'MOBILE_MONEY_API_SECRET',
  );
  static const String _mobileMoneyWebhookSecret = String.fromEnvironment(
    'MOBILE_MONEY_WEBHOOK_SECRET',
  );
}
