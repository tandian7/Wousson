import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import 'billing_providers.dart';

/// Ouvre le portail du fournisseur : carte, factures, résiliation.
///
/// L'adresse vient du serveur (`billing-portal`), qui vérifie le rôle.
class ManageSubscriptionButton extends ConsumerStatefulWidget {
  const ManageSubscriptionButton({super.key});

  @override
  ConsumerState<ManageSubscriptionButton> createState() =>
      _ManageSubscriptionButtonState();
}

class _ManageSubscriptionButtonState
    extends ConsumerState<ManageSubscriptionButton> {
  bool _enCours = false;

  Future<void> _ouvrir() async {
    setState(() => _enCours = true);
    try {
      final url = await ref.read(billingRepositoryProvider).portalUrl();
      await launchUrl(url, webOnlyWindowName: '_self');
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: context.l10n.billPortalFailedAction,
            ).message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WoussonButton.primary(
      label: context.l10n.billManage,
      icon: Icons.open_in_new,
      expanded: true,
      loading: _enCours,
      onPressed: _enCours ? null : _ouvrir,
    );
  }
}
