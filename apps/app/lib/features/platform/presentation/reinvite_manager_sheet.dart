import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../users/domain/invitation.dart';
import '../../users/presentation/invite_member_sheet.dart'
    show DeliveryNote, deliveryFailureMessage;
import '../../users/presentation/users_providers.dart';
import 'organizations_screen.dart';

/// Reinvite le responsable d'une organisation cliente.
///
/// SANS RESPONSABLE ACTIF, UN CLIENT EST UN CUL-DE-SAC : seul un
/// responsable peut inviter, donc personne ne peut plus rien y faire. La
/// console le signalait en rouge sans rien proposer, et le seul geste
/// disponible etait d'ouvrir un SECOND client, avec le doublon que cela
/// suppose.
///
/// L'AUTORISATION RESTE CELLE DU SERVEUR. L'ecran n'envoie qu'une adresse
/// et une organisation ; `create_invitation` n'honore l'organisation
/// designee que pour l'equipe plateforme, et refuse tout le reste.
///
/// UNE SEULE INVITATION VIVANTE. La fonction revoque l'invitation en
/// attente pour la meme adresse avant d'en poser une nouvelle : l'ancien
/// lien cesse de valoir au moment ou le nouveau part.
class ReinviteManagerSheet extends ConsumerStatefulWidget {
  const ReinviteManagerSheet({
    required this.organizationId,
    required this.organizationName,
    this.initialEmail,
    super.key,
  });

  final String organizationId;
  final String organizationName;

  /// Adresse deja connue, celle d'un responsable devenu inactif. Vide
  /// quand l'organisation n'a jamais eu que son invitation.
  final String? initialEmail;

  @override
  ConsumerState<ReinviteManagerSheet> createState() =>
      _ReinviteManagerSheetState();
}

class _ReinviteManagerSheetState extends ConsumerState<ReinviteManagerSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.initialEmail ?? '',
  );

  bool _submitting = false;
  String? _error;
  IssuedInvitation? _issued;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final issued = await ref
          .read(usersRepositoryProvider)
          .invite(
            email: _email.text.trim(),
            role: OrgRole.farmManager,
            organizationId: widget.organizationId,
          );

      ref.invalidate(platformOrganizationsProvider);

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _issued = issued;
      });
    } on InvitationFailure catch (failure) {
      // Le serveur a ecrit ce message pour l'utilisateur : role refuse,
      // adresse deja membre, service non configure. On ne le reformule pas.
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = failure.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.platReinviteFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: _issued == null ? _form(context) : _result(context),
      ),
    );
  }

  Widget _form(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            context.l10n.platReinviteSupervisor,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            widget.organizationName,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: WoussonSpacing.md),
          Text(
            context.l10n.platReinviteRevokes,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
          ),
          const SizedBox(height: WoussonSpacing.lg),
          WoussonTextField(
            label: context.l10n.platSupervisorAddress,
            controller: _email,
            enabled: !_submitting,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icons.alternate_email,
            validator: (value) {
              final saisie = value?.trim() ?? '';
              if (saisie.isEmpty) return context.l10n.platAddressRequired;
              // Meme regle que la fonction serveur : une adresse plausible.
              // La seule preuve qu'elle existe est qu'un courriel y arrive.
              if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(saisie)) {
                return context.l10n.platAddressInvalid;
              }
              return null;
            },
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonNotification.error(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
          ],
          const SizedBox(height: WoussonSpacing.lg),
          WoussonButton.primary(
            label: context.l10n.invSend,
            icon: Icons.mail_outline,
            expanded: true,
            loading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          WoussonButton.secondary(
            label: context.l10n.cancel,
            expanded: true,
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  /// ON N'ANNONCE PAS UN ENVOI QUI N'A PAS EU LIEU. `deliveredByEmail` vient
  /// du serveur, qui ne le pose que si GoTrue a accepte le message.
  Widget _result(BuildContext context) {
    final issued = _issued!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        WoussonNotification(
          tone: issued.deliveredByEmail
              ? WoussonNotificationTone.success
              : WoussonNotificationTone.warning,
          title: issued.deliveredByEmail
              ? context.l10n.invSent
              : context.l10n.platInvitationCreatedNotSent,
          message: issued.deliveredByEmail
              ? context.l10n.platReinviteEmailSent(
                  issued.email,
                  widget.organizationName,
                )
              : deliveryFailureMessage(
                  issued.deliveryProblem,
                  issued.email,
                  context.l10n,
                ),
        ),
        if (!issued.deliveredByEmail && issued.acceptUrl != null) ...<Widget>[
          DeliveryNote(note: issued.deliveryNote),
          const SizedBox(height: WoussonSpacing.md),
          Text(
            context.l10n.platLinkShownOnce,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
          ),
          const SizedBox(height: WoussonSpacing.sm),
          Container(
            padding: const EdgeInsets.all(WoussonSpacing.sm),
            decoration: BoxDecoration(
              color: WoussonColors.blueLightest,
              borderRadius: WoussonRadius.controlBorder,
              border: Border.all(color: WoussonColors.blueLight2),
            ),
            child: SelectableText(
              issued.acceptUrl!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
                color: WoussonColors.bluePrimary,
              ),
            ),
          ),
          const SizedBox(height: WoussonSpacing.md),
          WoussonButton.primary(
            label: context.l10n.invCopyLink,
            icon: Icons.copy_outlined,
            expanded: true,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: issued.acceptUrl!));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(context.l10n.invLinkCopied)),
              );
            },
          ),
        ],
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.secondary(
          label: context.l10n.invDone,
          expanded: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
