import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Le retour du navigateur ferme d'abord la feuille ou la fenetre ouverte.
///
/// SUR LE WEB, LE RETOUR N'EST PAS UN « POP » : c'est une adresse, celle de
/// l'ecran precedent, que le routeur applique. Une feuille ouverte sur les
/// Ventes partait donc avec l'ecran entier. Android, lui, envoie un vrai
/// retour, que le routeur donne d'abord au navigateur le plus haut : la
/// feuille s'y ferme seule.
///
/// Cet observateur passe avant celui du routeur. S'il trouve une fenetre,
/// une feuille ou un menu, il le ferme, garde l'ecran, et remet son adresse
/// dans l'historique du navigateur. Sinon, il laisse faire le routeur.
class OverlayBackGuard with WidgetsBindingObserver {
  OverlayBackGuard({required this.navigators, required this.keepLocation});

  /// Du plus haut au plus bas : la racine porte les fenetres, la coquille
  /// les feuilles ouvertes depuis un ecran.
  final List<GlobalKey<NavigatorState>> navigators;

  /// Remet l'adresse de l'ecran garde dans l'historique du navigateur.
  final VoidCallback keepLocation;

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) {
    final navigator = _overlaid();
    if (navigator == null) return SynchronousFuture<bool>(false);

    // `maybePop` et non `pop` : une fenetre qui protege une saisie en
    // cours garde la main.
    navigator.maybePop();
    keepLocation();
    return SynchronousFuture<bool>(true);
  }

  /// Le navigateur dont la route du dessus n'est pas une page du routeur.
  NavigatorState? _overlaid() {
    for (final key in navigators) {
      final navigator = key.currentState;
      if (navigator == null) continue;

      Route<dynamic>? top;
      navigator.popUntil((route) {
        top = route;
        return true;
      });
      if (top != null && top!.settings is! Page<Object?>) return navigator;
    }
    return null;
  }
}

/// Repousse l'adresse courante du routeur dans l'historique du navigateur.
void keepBrowserLocation(GoRouter router) {
  final current = router.routeInformationProvider.value;
  SystemNavigator.routeInformationUpdated(
    uri: current.uri,
    state: current.state,
  );
}

/// Pose [OverlayBackGuard] sur le Web seulement. Sur Android et iOS, une
/// adresse poussee est un lien profond, pas un retour.
///
/// A appeler AVANT que l'application construise le routeur : le premier
/// observateur inscrit est le premier servi.
VoidCallback installBrowserBack({
  required GoRouter Function() router,
  required List<GlobalKey<NavigatorState>> navigators,
}) {
  if (!kIsWeb) return () {};

  final guard = OverlayBackGuard(
    navigators: navigators,
    keepLocation: () => keepBrowserLocation(router()),
  );
  WidgetsBinding.instance.addObserver(guard);
  return () => WidgetsBinding.instance.removeObserver(guard);
}
