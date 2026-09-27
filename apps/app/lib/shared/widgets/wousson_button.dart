import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';

/// Niveau d'importance d'un bouton.
///
/// `docs/design-system.md` : le rouge est un accent parcimonieux, reserve
/// aux actions importantes et aux alertes. Il n'est jamais dominant.
enum WoussonButtonKind {
  /// Action principale de l'ecran. Une seule par vue, en regle generale.
  primary,

  /// Action secondaire. Contour, fond transparent.
  secondary,

  /// Action lourde ou irreversible : supprimer, contre-passer, revoquer.
  /// C'est le seul emploi du rouge dans un bouton.
  action,
}

/// Bouton de l'application.
///
/// Decline les etats exiges par `docs/design-system.md` : normal, survol,
/// actif, desactive, chargement, succes, erreur. Aucun ecran ne restyle un
/// bouton : il choisit un [kind] et un etat.
class WoussonButton extends StatelessWidget {
  const WoussonButton({
    required this.label,
    required this.onPressed,
    this.kind = WoussonButtonKind.primary,
    this.icon,
    this.trailingIcon,
    this.loading = false,
    this.expanded = false,
    super.key,
  });

  const WoussonButton.primary({
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
    IconData? trailingIcon,
    bool loading = false,
    bool expanded = false,
    Key? key,
  }) : this(
         label: label,
         onPressed: onPressed,
         kind: WoussonButtonKind.primary,
         icon: icon,
         trailingIcon: trailingIcon,
         loading: loading,
         expanded: expanded,
         key: key,
       );

  const WoussonButton.secondary({
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
    bool loading = false,
    bool expanded = false,
    Key? key,
  }) : this(
         label: label,
         onPressed: onPressed,
         kind: WoussonButtonKind.secondary,
         icon: icon,
         loading: loading,
         expanded: expanded,
         key: key,
       );

  const WoussonButton.action({
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
    bool loading = false,
    bool expanded = false,
    Key? key,
  }) : this(
         label: label,
         onPressed: onPressed,
         kind: WoussonButtonKind.action,
         icon: icon,
         loading: loading,
         expanded: expanded,
         key: key,
       );

  final String label;

  /// `null` desactive le bouton.
  final VoidCallback? onPressed;

  final WoussonButtonKind kind;
  final IconData? icon;

  /// Apres le libelle : le bouton mene quelque part.
  final IconData? trailingIcon;

  /// Pendant le chargement, le bouton reste a sa taille et n'est plus
  /// actionnable : un bouton qui retrecit deplace ce qui l'entoure, et un
  /// bouton encore cliquable produit des doublons.
  final bool loading;

  /// Occupe toute la largeur disponible. Usage courant sur mobile.
  final bool expanded;

  bool get _enabled => onPressed != null && !loading;

  @override
  Widget build(BuildContext context) {
    final button = switch (kind) {
      WoussonButtonKind.primary => FilledButton(
        onPressed: _enabled ? onPressed : null,
        child: _content(WoussonColors.white),
      ),
      WoussonButtonKind.secondary => OutlinedButton(
        onPressed: _enabled ? onPressed : null,
        child: _content(WoussonColors.bluePrimary),
      ),
      WoussonButtonKind.action => FilledButton(
        onPressed: _enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: WoussonColors.redAccent,
          foregroundColor: WoussonColors.white,
          disabledBackgroundColor: WoussonColors.redLight2,
          disabledForegroundColor: WoussonColors.white,
          minimumSize: const Size(0, WoussonTheme.minimumTouchTarget),
          shape: const RoundedRectangleBorder(
            borderRadius: WoussonRadius.controlBorder,
          ),
        ),
        child: _content(WoussonColors.white),
      ),
    };

    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }

  Widget _content(Color foreground) {
    if (loading) {
      return SizedBox.square(
        dimension: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
      );
    }

    if (icon == null && trailingIcon == null) return Text(label);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(icon, size: 18),
          const SizedBox(width: WoussonSpacing.sm),
        ],
        Text(label),
        if (trailingIcon != null) ...<Widget>[
          const SizedBox(width: WoussonSpacing.sm),
          Icon(trailingIcon, size: 18),
        ],
      ],
    );
  }
}
