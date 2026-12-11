import '../domain/billing.dart';
import 'hosted_overlay_stub.dart'
    if (dart.library.js_interop) 'hosted_overlay_web.dart'
    as platform;

/// Comment la page de paiement s'est refermee.
enum OverlayOutcome {
  /// Le fournisseur a dit « paye ». Ce n'est PAS une confirmation : seul le
  /// serveur confirme, par webhook signe.
  completed,

  /// Fermee sans paiement.
  closed,

  /// Le script du fournisseur n'a pas pu se charger ou s'ouvrir (reseau
  /// coupe, bloqueur de publicites, domaine non approuve).
  unavailable,
}

/// La page de paiement du fournisseur, en superposition sur le Web.
///
/// Aucune donnee de carte ne passe par Wousson : le fournisseur la saisit
/// dans son propre cadre. L'application ne recoit qu'un evenement.
abstract interface class HostedOverlay {
  /// Faux hors navigateur : Android et iOS ouvrent le navigateur du systeme.
  bool get isSupported;

  Future<OverlayOutcome> open(
    CheckoutOverlay overlay, {
    required String locale,
  });
}

HostedOverlay createHostedOverlay() => platform.createPlatformOverlay();
