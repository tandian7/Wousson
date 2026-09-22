import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/app_language.dart';
import '../core/i18n/l10n.dart';
import '../core/i18n/language_controller.dart';
import 'router.dart';
import 'theme/wousson_theme.dart';

/// Racine de l'application.
///
/// Ne fait que trois choses : poser le theme, poser le routeur, et laisser
/// le reste au graphe de providers. Aucune logique ici.
class WoussonApp extends ConsumerWidget {
  const WoussonApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Wousson',
      debugShowCheckedModeBanner: false,
      theme: WoussonTheme.light,
      // Changer de langue reconstruit l'arbre entier, sans redemarrage.
      locale: ref.watch(languageProvider).locale,
      supportedLocales: <Locale>[
        for (final language in AppLanguage.values) language.locale,
      ],
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
    );
  }
}
