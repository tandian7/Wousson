import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/i18n/app_language.dart';
import '../../../../core/i18n/l10n.dart';
import '../../../../core/i18n/language_controller.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import 'settings_shared.dart';

/// Français ou English (ADR-022).
///
/// Chaque langue s'écrit dans sa propre langue : celui qui a basculé par
/// erreur en anglais doit retrouver « Français » sans lire l'anglais.
class LanguagePanel extends ConsumerStatefulWidget {
  const LanguagePanel({super.key});

  @override
  ConsumerState<LanguagePanel> createState() => _LanguagePanelState();
}

class _LanguagePanelState extends ConsumerState<LanguagePanel> {
  bool _notSaved = false;

  Future<void> _choose(AppLanguage? language) async {
    if (language == null) return;
    setState(() => _notSaved = false);
    try {
      await ref.read(languageProvider.notifier).choose(language);
    } on Object {
      if (mounted) setState(() => _notSaved = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(languageProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PanelHeader(title: context.l10n.languageTitle),
        RadioGroup<AppLanguage>(
          groupValue: current,
          onChanged: _choose,
          child: Column(
            children: <Widget>[
              for (final language in AppLanguage.values)
                RadioListTile<AppLanguage>(
                  value: language,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    language.nativeName,
                    // Le lecteur d'écran prononce le nom dans sa langue.
                    locale: language.locale,
                  ),
                ),
            ],
          ),
        ),
        if (_notSaved)
          WoussonNotification.error(
            message: context.l10n.languageNotSaved,
            onDismiss: () => setState(() => _notSaved = false),
          ),
      ],
    );
  }
}
