import 'package:flutter/material.dart';

import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/brand/wousson_logo.dart';
import '../../../shared/widgets/wousson_language_menu.dart';

/// Le cadre des ecrans d'accueil hors coquille : logo, langue dans le coin,
/// une colonne etroite au centre. Le meme que la connexion.
class OnboardingFrame extends StatelessWidget {
  const OnboardingFrame({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const Align(
              alignment: Alignment.topRight,
              child: WoussonLanguageMenu(),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(WoussonSpacing.lg),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Center(child: WoussonLogo.vertical(height: 56)),
                        const SizedBox(height: WoussonSpacing.lg),
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
