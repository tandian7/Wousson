import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../profile/presentation/settings/settings_shared.dart';

/// Le numéro relié au membre connecté (ADR-052).
final myWhatsappPhoneProvider = FutureProvider<String?>((ref) async {
  final userId = (await ref.watch(userContextProvider.future)).userId;
  if (userId == null) return null;
  return ref.watch(whatsappLinkRepositoryProvider).myPhone(userId);
});

/// « Saisir par WhatsApp » : relier son numéro, ou le délier.
///
/// LE CODE PART D'ICI ET REVIENT PAR WHATSAPP. Le bouton ouvre WhatsApp vers
/// le numéro Wousson, le code déjà écrit ; c'est le membre qui l'envoie. Le
/// compte et le numéro sont ainsi prouvés tous les deux.
class WhatsappSection extends ConsumerStatefulWidget {
  const WhatsappSection({super.key});

  @override
  ConsumerState<WhatsappSection> createState() => _WhatsappSectionState();
}

class _WhatsappSectionState extends ConsumerState<WhatsappSection> {
  bool _busy = false;
  String? _code;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final phone = ref.watch(myWhatsappPhoneProvider);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: WoussonColors.textMuted,
    );

    return Padding(
      padding: const EdgeInsets.only(top: WoussonSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PanelSection(label: l.waSection),
          if (AppConfig.whatsappNumber.isEmpty)
            Text(l.waNotOpen, style: muted)
          else
            ...phone.when(
              loading: () => <Widget>[],
              error: (_, _) => <Widget>[
                WoussonNotification.error(message: l.waUnreadable),
              ],
              data: (linked) => linked == null
                  ? _unlinked(l, muted)
                  : _linked(l, linked, muted),
            ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonNotification.error(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _unlinked(AppLocalizations l, TextStyle? muted) => <Widget>[
    Text(l.waExplain, style: muted),
    const SizedBox(height: WoussonSpacing.md),
    if (_code != null) ...<Widget>[
      Text(
        l.waCodeShown(_code!),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: WoussonSpacing.xs),
      Text(l.waCodeHelp, style: muted),
      const SizedBox(height: WoussonSpacing.md),
      WoussonButton.primary(
        label: l.waOpen,
        onPressed: () => _openWhatsapp(_code!),
      ),
      const SizedBox(height: WoussonSpacing.sm),
      WoussonButton.secondary(
        label: l.waLinkedCheck,
        onPressed: () => ref.invalidate(myWhatsappPhoneProvider),
      ),
    ] else
      WoussonButton.primary(
        label: l.waLink,
        loading: _busy,
        onPressed: _busy ? null : _createCode,
      ),
  ];

  List<Widget> _linked(
    AppLocalizations l,
    String phone,
    TextStyle? muted,
  ) => <Widget>[
    Text(l.waLinkedTo(phone), style: Theme.of(context).textTheme.bodyMedium),
    const SizedBox(height: WoussonSpacing.xs),
    Text(l.waLinkedHelp, style: muted),
    const SizedBox(height: WoussonSpacing.md),
    WoussonButton.secondary(
      label: l.waUnlink,
      loading: _busy,
      onPressed: _busy ? null : _unlink,
    ),
  ];

  Future<void> _createCode() async {
    final l = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = await ref.read(whatsappLinkRepositoryProvider).createCode();
      if (!mounted) return;
      setState(() => _code = code);
      await _openWhatsapp(code);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = describeFailure(error, action: l.waFailed).message,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openWhatsapp(String code) async {
    final number = AppConfig.whatsappNumber.replaceFirst('+', '');
    final uri = Uri.parse(
      'https://wa.me/$number?text=${Uri.encodeComponent('WOUSSON $code')}',
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      // Le code reste affiché : il se tape à la main dans WhatsApp.
    }
  }

  Future<void> _unlink() async {
    final l = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final userId = (await ref.read(userContextProvider.future)).userId;
      if (userId != null) {
        await ref.read(whatsappLinkRepositoryProvider).unlink(userId);
      }
      ref.invalidate(myWhatsappPhoneProvider);
      if (mounted) setState(() => _code = null);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = describeFailure(error, action: l.waFailed).message,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
