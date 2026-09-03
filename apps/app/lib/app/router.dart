import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/permissions/access_control.dart';
import '../features/auth/presentation/new_password_screen.dart';
import '../features/auth/presentation/sign_in_screen.dart';
import '../features/users/presentation/accept_invitation_screen.dart';
import '../shared/widgets/wousson_empty_state.dart';
import 'providers.dart';
import 'shell/app_shell.dart';
import 'shell/navigation_layout.dart';
import 'shell/shell_routes.dart';

/// Routes connues, hors coquille.
abstract final class AppRoutes {
  const AppRoutes._();

  static const String signIn = '/sign-in';
  static const String noAccess = '/no-access';
  static const String acceptInvitation = '/accept-invitation';
  static const String resetPassword = '/reset-password';
}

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
    ..onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.signIn,
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(authUserProvider);
      final scopeAsync = ref.read(accessScopeProvider);
      final path = state.uri.path;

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
        return path == AppRoutes.signIn ? null : AppRoutes.signIn;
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

      final home = homePathFor(access);
      if (home == null) {
        return path == AppRoutes.noAccess ? null : AppRoutes.noAccess;
      }

      if (path == AppRoutes.signIn || path == AppRoutes.noAccess) return home;
      if (path == '/') return home;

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
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: AppRoutes.noAccess,
        builder: (context, state) => const _NoAccessScreen(),
      ),
      // Hors coquille : l'invite n'a pas encore de navigation, il n'a pas
      // encore de perimetre.
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) => const NewPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.acceptInvitation,
        builder: (context, state) =>
            AcceptInvitationScreen(token: state.uri.queryParameters['token']),
      ),
      ShellRoute(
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
});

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
        title: 'Aucun acces',
        description:
            'Votre compte existe mais n est rattache a aucune ferme active. '
            'Contactez le responsable de votre organisation.',
        actionLabel: 'Se deconnecter',
        onAction: () => ref.read(authRepositoryProvider).signOut(),
      ),
    );
  }
}
