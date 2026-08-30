import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_notification.dart';

/// Parametres.
///
/// Meme contenu pour tous les profils : ce sont des reglages personnels et
/// applicatifs, sans rapport avec le role. Un agent terrain y trouve les
/// memes six sections qu'un administrateur Wousson.
///
/// AUCUNE n'est encore implementee. Elles sont declarees ici plutot que
/// cachees, parce que chacune porte des contraintes qui doivent etre
/// tranchees avant d'ecrire une ligne de code — elles sont ecrites en
/// toutes lettres sous chaque section.
///
/// TODO(PRODUCTION): implementer les six sections. Aucune ne se resume a un
/// interrupteur : « informations du profil » et « parametres du compte »
/// ecrivent dans `profiles` et dans Supabase Auth, donc avec leurs propres
/// regles RLS et une re-authentification pour les operations sensibles.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const List<_Setting> _sections = <_Setting>[
    _Setting(
      icon: Icons.badge_outlined,
      label: 'Informations du profil',
      description: 'Nom, prenom et photo. Ecrit dans `profiles`, donc RLS.',
    ),
    _Setting(
      icon: Icons.lock_outline,
      label: 'Parametres du compte',
      description:
          'Adresse de connexion et mot de passe. Passe par Supabase Auth, '
          'et exigera une re-authentification.',
    ),
    _Setting(
      icon: Icons.notifications_outlined,
      label: 'Notifications',
      description:
          'Alertes de rupture de stock, creances en retard, collecte du '
          'jour non saisie.',
    ),
    _Setting(
      icon: Icons.translate_outlined,
      label: 'Langue',
      description:
          'Francais aujourd hui. Toute autre langue demande d abord '
          'l internationalisation de l application.',
    ),
    _Setting(
      icon: Icons.dark_mode_outlined,
      label: 'Mode sombre',
      description:
          'Suivre le systeme, ou forcer clair ou sombre. Le choix doit '
          'survivre au redemarrage, donc etre stocke localement.',
    ),
    _Setting(
      icon: Icons.privacy_tip_outlined,
      label: 'Confidentialite',
      description:
          'Donnees collectees, duree de conservation, export et suppression '
          'du compte.',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      children: <Widget>[
        const WoussonNotification(
          message:
              'Ces reglages sont prevus mais pas encore actifs. Rien ici ne '
              'modifie votre compte pour le moment.',
        ),
        const SizedBox(height: WoussonSpacing.lg),
        for (final section in _sections) ...<Widget>[
          WoussonCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(section.icon, color: WoussonColors.blueLight, size: 22),
                const SizedBox(width: WoussonSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(section.label, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: WoussonSpacing.xs),
                      Text(
                        section.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: WoussonColors.blueLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],
      ],
    );
  }
}

class _Setting {
  const _Setting({
    required this.icon,
    required this.label,
    required this.description,
  });

  final IconData icon;
  final String label;
  final String description;
}
