import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/app_language.dart';
import '../../core/i18n/l10n.dart';
import '../../core/i18n/language_controller.dart';

/// Le choix de la langue, dans le coin des écrans d'avant la connexion
/// (ADR-022).
///
/// Une fois connecté, la langue se change dans Paramètres, et nulle part
/// ailleurs : ce menu n'a pas sa place dans l'application elle-même.
class WoussonLanguageMenu extends ConsumerWidget {
  const WoussonLanguageMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(languageProvider);
    final color = Theme.of(context).colorScheme.onSurface;

    return PopupMenuButton<AppLanguage>(
      tooltip: context.l10n.languageMenuTooltip,
      initialValue: current,
      onSelected: (language) async {
        final messenger = ScaffoldMessenger.maybeOf(context);
        final notSaved = context.l10n.languageNotSaved;
        try {
          await ref.read(languageProvider.notifier).choose(language);
        } on Object {
          messenger?.showSnackBar(SnackBar(content: Text(notSaved)));
        }
      },
      itemBuilder: (_) => <PopupMenuEntry<AppLanguage>>[
        for (final language in AppLanguage.values)
          PopupMenuItem<AppLanguage>(
            value: language,
            // Chaque langue s'écrit dans sa propre langue.
            child: Text(language.nativeName, locale: language.locale),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: WoussonSpacing.md,
          vertical: WoussonSpacing.sm,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.translate_outlined,
              size: 18,
              color: WoussonColors.blueLight,
            ),
            const SizedBox(width: WoussonSpacing.xs),
            Text(
              current.nativeName,
              locale: current.locale,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: color),
            ),
            Icon(Icons.arrow_drop_down, size: 20, color: color),
          ],
        ),
      ),
    );
  }
}
