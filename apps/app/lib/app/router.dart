import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_link_failure.dart';
import '../core/auth/email_change_link.dart';
import '../core/auth/recovery_link.dart';
import '../core/auth/signup_link.dart';
import '../core/i18n/l10n.dart';
import '../core/permissions/access_control.dart';
import '../features/auth/presentation/confirm_email_screen.dart';
import '../features/auth/presentation/new_password_screen.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/billing/presentation/billing_providers.dart'
    show kSubscriptionLocation;
import '../features/insights/presentation/insights_providers.dart'
    show selectedPeriodProvider;
import '../features/onboarding/presentation/confirm_signup_screen.dart';
import '../features/onboarding/presentation/create_organization_screen.dart';
import '../features/onboarding/presentation/legal_acceptance_screen.dart';
import '../features/onboarding/presentation/sign_up_screen.dart';
import '../features/users/presentation/accept_invitation_screen.dart';
import '../shared/widgets/wousson_empty_state.dart';
import 'providers.dart';
import 'shell/app_shell.dart';
import 'shell/browser_back.dart';
import 'shell/navigation_layout.dart';
import 'shell/shell_routes.dart';

/// Routes connues, hors coquille.
abstract final class AppRoutes {
  const AppRoutes._();

  /// Racine du site.
  ///
  /// C'est la ou Supabase depose l'utilisateur quand aucune redirection
  /// n'est demandee, et c'est ce qu'on tape dans un navigateur.
  static const String root = '/';

  static const String signIn = '/sign-in';
  static const String noAccess = '/no-access';
  static const String acceptInvitation = '/accept-invitation';
  static const String resetPassword = '/reset-password';

  /// Confirmation d'un changement d'adresse de connexion. Voir ADR-017.
  static const String confirmEmail = '/confirm-email';

  // L'inscription en libre-service (ADR-023).
  static const String signUp = '/sign-up';
  static const String confirmSignup = '/confirm-signup';
  static const String legal = '/conditions';
  static const String createOrganization = '/bienvenue';
}

/// Parametre qui transporte la raison d'un lien refuse jusqu'a l'ecran de
/// connexion.
const String _linkFailureParameter = 'lien';

/// Parametre qui transporte un jeton d'invitation A TRAVERS la connexion.
///
/// UNE INVITATION SURVIT A SON LIEN. Le lien de courriel ne vaut qu'une
/// fois, un antivirus de messagerie l'ouvre parfois avant son
/// destinataire, et Supabase renvoie alors `otp_expired`. L'invitation,
/// elle, reste valable une semaine ou deux. Sans ce parametre, le jeton
/// disparaissait au premier detour par l'ecran de connexion, et il ne
/// restait plus qu'a en redemander une.
const String _invitationParameter = 'invitation';

/// Adresse de connexion qui ramene a l'invitation une fois la session
/// ouverte.
String signInWithInvitation(String token) => Uri(
  path: AppRoutes.signIn,
  queryParameters: <String, String>{_invitationParameter: token},
).toString();

/// Routeur de l'application.
///
/// Il porte les redirections liees a la session et aux permissions. Ce
/// n'est pas de la securite : un utilisateur qui forcerait une URL verrait
/// un ecran vide, car RLS refuserait les donnees. C'est de la coherence
/// d'interface.
final routerProvider = Provider<GoRouter>((ref) {
  // GoRouter ne relit ses redirections que lorsqu'on l'en informe. On lui
  // signale les changements de session et de perimetre sans reconstruire
  // le routeur, ce qui perdrait la pile de navigation.
  final refresh = ValueNotifier<int>(0);
  ref
    ..listen(authUserProvider, (_, _) => refresh.value++)
    ..listen(accessScopeProvider, (_, _) => refresh.value++)
    ..listen(passwordRecoveryProvider, (_, _) => refresh.value++)
    ..onDispose(refresh.dispose);

  final rootNavigator = GlobalKey<NavigatorState>(debugLabel: 'racine');
  final shellNavigator = GlobalKey<NavigatorState>(debugLabel: 'coquille');
  late final GoRouter router;
  ref.onDispose(
    installBrowserBack(
      router: () => router,
      navigators: <GlobalKey<NavigatorState>>[rootNavigator, shellNavigator],
    ),
  );

  router = GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: AppRoutes.signIn,
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(authUserProvider);
      final scopeAsync = ref.read(accessScopeProvider);
      final path = state.uri.path;

      // UN LIEN REFUSE SE LIT AVANT TOUT LE RESTE. Supabase ramene
      // l'utilisateur sur la racine avec sa raison en parametres, et cette
      // adresse ne correspond a aucune route : sans ce detour, il lisait
      // « no routes for location » suivi de l'adresse brute.
      //
      // Avant meme la session : la raison ne depend pas d'elle, et
      // attendre laisserait l'exception a l'ecran le temps du chargement.
      final failure = authLinkFailure(state.uri);
      if (failure != null) {
        // Le jeton d'invitation voyage avec la raison de l'echec : le lien
        // est mort, l'invitation ne l'est pas.
        final carried = state.uri.queryParameters['token'];
        return Uri(
          path: AppRoutes.signIn,
          queryParameters: <String, String>{
            _linkFailureParameter: failure,
            if (carried != null && carried.isNotEmpty)
              _invitationParameter: carried,
          },
        ).toString();
      }

      // UN LIEN DE REINITIALISATION NE MENE QU'A UN SEUL ECRAN. La session
      // qu'il ouvre est vraie, donc le routeur menait son porteur a
      // l'accueil comme n'importe qui, et l'y laissait sans issue :
      // changer son mot de passe depuis son compte exige l'ancien, celui
      // qu'il ne connait plus.
      //
      // Independant de l'adresse d'arrivee, qui depend d'un reglage de
      // tableau de bord.
      if (ref.read(passwordRecoveryProvider) &&
          path != AppRoutes.resetPassword) {
        return AppRoutes.resetPassword;
      }

      // Session pas encore etablie : on laisse l'ecran courant, le splash
      // natif est encore affiche.
      if (session.isLoading) return null;

      // L'acceptation d'une invitation echappe a toutes les redirections.
      //
      // Un invite arrive ici sans organisation : le renvoyer vers « aucun
      // acces » lui retirerait le jeton juste avant qu'il ne s'en serve, et
      // le laisserait devant un mur alors qu'il tenait la cle. L'ecran gere
      // lui-meme le cas ou la session n'est pas etablie.
      if (path == AppRoutes.acceptInvitation) return null;

      // La confirmation d'un changement d'adresse echappe a toutes les
      // redirections, connecte ou non.
      //
      // Le lien s'ouvre dans la NOUVELLE boite, souvent sur un appareil qui
      // n'a aucune session : sans exemption, le routeur enverrait son
      // porteur a l'ecran de connexion et le jeton serait perdu. Et avec
      // session, il l'enverrait a son accueil sans que rien ne confirme.
      if (path == AppRoutes.confirmEmail) return null;

      // Meme regle pour la confirmation d'une inscription : le lien
      // s'ouvre sans session, parfois sur un autre appareil (ADR-023).
      if (path == AppRoutes.confirmSignup) return null;

      // Le choix d'un nouveau mot de passe echappe lui aussi aux
      // redirections.
      //
      // Le lien de reinitialisation OUVRE une session : sans exemption, le
      // routeur enverrait aussitot l'utilisateur vers son accueil, et il
      // n'aurait jamais l'occasion de changer le mot de passe qu'il ne
      // connait plus.
      if (path == AppRoutes.resetPassword) return null;

      final signedIn = session.value != null;
      if (!signedIn) {
        return path == AppRoutes.signIn || path == AppRoutes.signUp
            ? null
            : AppRoutes.signIn;
      }

      // Connecte, avec une invitation en attente : on la termine AVANT
      // toute autre chose. Le perimetre n'est pas encore consulte, et
      // c'est voulu, l'invite n'en a justement pas, et le renvoyer vers
      // « Aucun acces » lui retirerait la cle qu'il tient en main.
      final pending = state.uri.queryParameters[_invitationParameter];
      if (path == AppRoutes.signIn && pending != null && pending.isNotEmpty) {
        return Uri(
          path: AppRoutes.acceptInvitation,
          queryParameters: <String, String>{'token': pending},
        ).toString();
      }

      // Connecte, mais le perimetre n'est pas encore charge.
      if (scopeAsync.isLoading) return null;

      // Le controle d'acces est construit ici plutot que lu depuis
      // `accessProvider` : une lecture ponctuelle d'un provider derive peut
      // renvoyer une valeur mise en cache avant le chargement du perimetre,
      // et l'utilisateur se retrouverait redirige vers « aucun acces »
      // alors que ses droits viennent d'arriver.
      final scope = scopeAsync.value;
      final access = scope == null
          ? const AccessControl.signedOut()
          : AccessControl(scope);

      // LES CONDITIONS D'ABORD. Une version non acceptee passe avant tout
      // ecran, creation d'organisation comprise (ADR-023).
      if (scope?.legalPending ?? false) {
        return path == AppRoutes.legal ? null : AppRoutes.legal;
      }

      final home = homePathFor(access);
      if (home == null) {
        // UN COMPTE NEUF CREE SON ORGANISATION ; un membre suspendu, lui,
        // lit « aucun acces ». Le serveur fait la difference.
        final target = (scope?.canCreateOrganization ?? false)
            ? AppRoutes.createOrganization
            : AppRoutes.noAccess;
        return path == target ? null : target;
      }

      if (path == AppRoutes.signIn ||
          path == AppRoutes.signUp ||
          path == AppRoutes.noAccess ||
          path == AppRoutes.legal ||
          path == AppRoutes.createOrganization) {
        return home;
      }
      if (path == AppRoutes.root) return home;

      // Une route dont la permission manque renvoie a l'accueil plutot que
      // d'afficher un ecran vide sans explication.
      //
      // Le controle porte sur la permission de la route, PAS sur son
      // appartenance aux onglets : un responsable atteint `/users` depuis
      // son onglet Compte alors que ce n'est pas une destination de sa
      // barre de navigation. Voir ADR-005.
      final route = routeForPath(path);
      if (route != null && !access.can(route.permission)) return home;

      return null;
    },
    // Une adresse inconnue est une chose qui arrive : lien tronque par une
    // messagerie, favori d'une version precedente. Ce qui ne doit pas
    // arriver, c'est que l'utilisateur lise le nom d'une exception.
    errorBuilder: (context, state) => const _UnknownLocationScreen(),
    routes: <RouteBase>[
      // La racine ne s'affiche qu'entre deux redirections, le temps que la
      // session se prononce. Sans route, cet instant est une exception.
      GoRoute(
        path: AppRoutes.root,
        builder: (context, state) => const _StartingScreen(),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) =>
            SignInScreen(notice: _noticeFrom(state.uri)),
      ),
      GoRoute(
        path: AppRoutes.noAccess,
        builder: (context, state) => const _NoAccessScreen(),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: AppRoutes.confirmSignup,
        builder: (context, state) =>
            ConfirmSignupScreen(tokenHash: signupTokenIn(state.uri)),
      ),
      GoRoute(
        path: AppRoutes.legal,
        builder: (context, state) => const LegalAcceptanceScreen(),
      ),
      GoRoute(
        path: AppRoutes.createOrganization,
        builder: (context, state) => const CreateOrganizationScreen(),
      ),
      // Hors coquille : l'invite n'a pas encore de navigation, il n'a pas
      // encore de perimetre.
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) =>
            NewPasswordScreen(tokenHash: recoveryTokenIn(state.uri)),
      ),
      GoRoute(
        path: AppRoutes.confirmEmail,
        builder: (context, state) =>
            ConfirmEmailScreen(tokenHash: emailChangeTokenIn(state.uri)),
      ),
      GoRoute(
        path: AppRoutes.acceptInvitation,
        builder: (context, state) =>
            AcceptInvitationScreen(token: state.uri.queryParameters['token']),
      ),
      // L'ancien ecran Aliment vit dans Stocks (ADR-034). Un favori qui y
      // menait arrive sur la page qui l'a remplace.
      GoRoute(path: '/feed', redirect: (context, state) => '/inventory'),
      // L'abonnement vit dans Paramètres. `/subscription` reste l'adresse de
      // retour donnée au fournisseur de paiement : elle y mène.
      GoRoute(
        path: '/subscription',
        redirect: (context, state) => kSubscriptionLocation,
      ),
      ShellRoute(
        navigatorKey: shellNavigator,
        builder: (context, state, child) => AppShell(child: child),
        routes: <RouteBase>[
          for (final route in shellRoutes)
            GoRoute(
              path: route.path,
              builder: (context, state) =>
                  route.builder?.call() ??
                  route.paramBuilder!(state.pathParameters),
            ),
        ],
      ),
    ],
  );

  // Chaque ecran repart du mois en cours, sauf periode transmise. Apres
  // la navigation, jamais pendant : un provider ne change pas en cours de
  // construction.
  var disposed = false;
  void followScreen() {
    final path = router.routerDelegate.currentConfiguration.uri.path;
    Future<void>.microtask(() {
      if (!disposed) {
        ref.read(selectedPeriodProvider.notifier).enterScreen(path);
      }
    });
  }

  router.routerDelegate.addListener(followScreen);
  ref.onDispose(() {
    disposed = true;
    router.routerDelegate.removeListener(followScreen);
  });

  return router;
});

/// Message a poser sur l'ecran de connexion, ou `null`.
String? _noticeFrom(Uri uri) {
  final failure = uri.queryParameters[_linkFailureParameter];
  return failure == null ? null : authLinkFailureMessage(failure);
}

/// Racine, le temps que la session se prononce.
class _StartingScreen extends StatelessWidget {
  const _StartingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

/// Adresse qui ne correspond a aucune route.
class _UnknownLocationScreen extends StatelessWidget {
  const _UnknownLocationScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: WoussonEmptyState(
        icon: Icons.link_off,
        title: context.l10n.routerUnknownTitle,
        description: context.l10n.routerUnknownDescription,
        actionLabel: context.l10n.routerUnknownAction,
        onAction: () => context.go(AppRoutes.signIn),
      ),
    );
  }
}

/// Compte valide, mais sans acces.
///
/// Cas d'un membre suspendu ou desactive : `docs/roles-access.md` demande
/// que son historique reste attribuable, donc son compte existe encore.
class _NoAccessScreen extends ConsumerWidget {
  const _NoAccessScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: WoussonEmptyState(
        icon: Icons.lock_outline,
        title: context.l10n.routerNoAccessTitle,
        description: context.l10n.routerNoAccessDescription,
        actionLabel: context.l10n.commonSignOut,
        onAction: () => ref.read(authRepositoryProvider).signOut(),
      ),
    );
  }
}
