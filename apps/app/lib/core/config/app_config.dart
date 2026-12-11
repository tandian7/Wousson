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

  /// Cle publiable Supabase (`sb_publishable_...`). Protegee par RLS.
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  /// Ancienne cle `anon`, au format JWT. Supabase la retire fin 2026.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// La cle que le client presente reellement.
  ///
  /// La publiable l'emporte des qu'elle est fournie, sans quoi la bascule
  /// exigerait de changer le code et la configuration au meme instant.
  static String get supabaseClientKey => supabasePublishableKey.isNotEmpty
      ? supabasePublishableKey
      : supabaseAnonKey;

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
  /// Publique par nature, c'est une adresse qu'on lit dans un navigateur.
  static const String publicSiteUrl = String.fromEnvironment(
    'PUBLIC_SITE_URL',
    defaultValue: 'https://wousson.com',
  );

  /// Racine de l'application elle-meme.
  ///
  /// Sert a composer un lien d'invitation quand l'Edge Function n'a pas
  /// repondu : sans elle, l'ecran affichait un jeton nu sous un bouton
  /// « Copier le lien », et le destinataire recevait une suite hexadecimale
  /// dont il ne pouvait rien faire.
  ///
  /// Publique par nature, c'est l'adresse qu'on lit dans la barre du
  /// navigateur en se servant du produit.
  static const String appUrl = String.fromEnvironment(
    'APP_URL',
    defaultValue: 'https://app.wousson.com',
  );

  /// Le numéro WhatsApp de Wousson, au format international (ADR-052).
  ///
  /// Vide tant que Meta ne l’a pas attribué : l’écran de liaison dit alors
  /// que la saisie par WhatsApp n’est pas encore ouverte. Public par nature.
  static const String whatsappNumber = String.fromEnvironment(
    'WHATSAPP_NUMBER',
  );

  /// Lien d'acceptation d'une invitation portant [token].
  static String acceptInvitationUrl(String token) =>
      '$appUrl/accept-invitation?token=$token';

  // --- Observabilite -------------------------------------------------------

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
    // Le nom que prend la cle serveur apres la migration. Sans cette
    // entree, le garde laissait passer la nouvelle sous son nouveau nom.
    'SUPABASE_SECRET_KEY',
    'SUPABASE_DB_URL',
    'STRIPE_SECRET_KEY',
    'STRIPE_WEBHOOK_SECRET',
    'PADDLE_API_KEY',
    'PADDLE_WEBHOOK_SECRET',
    'BREVO_API_KEY',
    // Cle du fournisseur de transcription des vocaux WhatsApp (ADR-056).
    'STT_API_KEY',
    // Un jeu de secrets par fournisseur (ADR-019). `MOBILE_MONEY_*` a
    // disparu avec le webhook generique qu'il servait : Orange Money a son
    // propre adaptateur, et les deux autres n'ont jamais partage de cle.
    'PAYPAL_CLIENT_SECRET',
    'ORANGE_CLIENT_SECRET',
    'ORANGE_MERCHANT_KEY',
    'ORANGE_WEBHOOK_SECRET',
    // Cle SMTP Brevo. GoTrue l'emploie cote serveur pour envoyer les
    // courriels d'authentification ; le client n'a aucune raison de la
    // connaitre, et l'embarquer permettrait d'envoyer du courrier au nom
    // du domaine.
    'BREVO_SMTP_KEY',
  ];

  /// Ce que le garde sait reconnaitre, nom par nom.
  ///
  /// UNE SEULE SOURCE, PARCE QUE LES DEUX LISTES AVAIENT DIVERGE.
  /// `forbiddenKeys` declarait sept noms ; la detection, ecrite a cote,
  /// n'en couvrait que six. `BREVO_SMTP_KEY` etait donc interdite sur le
  /// papier et invisible en pratique : injectee dans un build, elle
  /// partait dans le bundle et le controle restait vert.
  ///
  /// Les valeurs ne sortent jamais d'ici : seules les CLES sont exposees.
  static const Map<String, String> _serverSecrets = <String, String>{
    'SUPABASE_SERVICE_ROLE_KEY': _serviceRoleKey,
    'SUPABASE_SECRET_KEY': _secretKey,
    'SUPABASE_DB_URL': _dbUrl,
    'STRIPE_SECRET_KEY': _stripeSecretKey,
    'STRIPE_WEBHOOK_SECRET': _stripeWebhookSecret,
    'PADDLE_API_KEY': _paddleApiKey,
    'PADDLE_WEBHOOK_SECRET': _paddleWebhookSecret,
    'BREVO_API_KEY': _brevoApiKey,
    'STT_API_KEY': _sttApiKey,
    'PAYPAL_CLIENT_SECRET': _paypalClientSecret,
    'ORANGE_CLIENT_SECRET': _orangeClientSecret,
    'ORANGE_MERCHANT_KEY': _orangeMerchantKey,
    'ORANGE_WEBHOOK_SECRET': _orangeWebhookSecret,
    'BREVO_SMTP_KEY': _brevoSmtpKey,
  };

  /// Noms que le garde est capable de detecter.
  ///
  /// Un test exige que cet ensemble couvre `forbiddenKeys` en entier : une
  /// cle interdite qu'on ne sait pas reconnaitre est une interdiction
  /// decorative.
  static Iterable<String> get detectableKeys => _serverSecrets.keys;

  /// Secrets serveur presents par erreur dans ce build.
  ///
  /// Ne retourne que des NOMS de variables. Une valeur secrete ne doit jamais
  /// atteindre un log, un rapport de test ou un message d'erreur.
  static List<String> get leakedServerSecrets => <String>[
    for (final entry in _serverSecrets.entries)
      if (entry.value.isNotEmpty) entry.key,
  ];

  // --- Etat de la configuration -------------------------------------------

  /// Vrai lorsque la configuration minimale pour joindre le backend est fournie.
  static bool get hasBackendConfig =>
      supabaseUrl.isNotEmpty && supabaseClientKey.isNotEmpty;

  /// Cles manquantes, pour un message de demarrage exploitable.
  static List<String> get missingKeys => <String>[
    if (supabaseUrl.isEmpty) 'SUPABASE_URL',
    if (supabaseClientKey.isEmpty) 'SUPABASE_PUBLISHABLE_KEY',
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
  static const String _secretKey = String.fromEnvironment(
    'SUPABASE_SECRET_KEY',
  );
  static const String _dbUrl = String.fromEnvironment('SUPABASE_DB_URL');
  static const String _stripeSecretKey = String.fromEnvironment(
    'STRIPE_SECRET_KEY',
  );
  static const String _stripeWebhookSecret = String.fromEnvironment(
    'STRIPE_WEBHOOK_SECRET',
  );
  static const String _paddleApiKey = String.fromEnvironment('PADDLE_API_KEY');
  static const String _paddleWebhookSecret = String.fromEnvironment(
    'PADDLE_WEBHOOK_SECRET',
  );
  static const String _brevoApiKey = String.fromEnvironment('BREVO_API_KEY');
  static const String _sttApiKey = String.fromEnvironment('STT_API_KEY');
  static const String _paypalClientSecret = String.fromEnvironment(
    'PAYPAL_CLIENT_SECRET',
  );
  static const String _orangeClientSecret = String.fromEnvironment(
    'ORANGE_CLIENT_SECRET',
  );
  static const String _orangeMerchantKey = String.fromEnvironment(
    'ORANGE_MERCHANT_KEY',
  );
  static const String _orangeWebhookSecret = String.fromEnvironment(
    'ORANGE_WEBHOOK_SECRET',
  );

  /// Cle SMTP Brevo. Elle n'etait pas lue, donc pas detectable : c'est la
  /// faille que cette ligne ferme.
  static const String _brevoSmtpKey = String.fromEnvironment('BREVO_SMTP_KEY');
}
