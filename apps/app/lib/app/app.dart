import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
      routerConfig: ref.watch(routerProvider),
    );
  }
}
