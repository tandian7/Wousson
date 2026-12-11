import '../domain/billing.dart';
import 'hosted_overlay.dart';

/// Hors navigateur : rien ne s'ouvre en superposition.
HostedOverlay createPlatformOverlay() => const _NoOverlay();

class _NoOverlay implements HostedOverlay {
  const _NoOverlay();

  @override
  bool get isSupported => false;

  @override
  Future<OverlayOutcome> open(
    CheckoutOverlay overlay, {
    required String locale,
  }) async => OverlayOutcome.unavailable;
}
