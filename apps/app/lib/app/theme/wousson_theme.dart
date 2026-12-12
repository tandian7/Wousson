import 'package:flutter/material.dart';

import 'wousson_colors.dart';
import 'wousson_typography.dart';

/// Echelle d'espacement.
///
/// `docs/design-system.md` : « espacements reguliers issus d'une echelle
/// unique ». Aucun `EdgeInsets` arbitraire dans un ecran.
abstract final class WoussonSpacing {
  const WoussonSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// Ce que couvre un bouton flottant : 56 px de bouton, 16 de marge, et
  /// 16 de jour. Sans elle, la derniere ligne d'une liste reste dessous.
  static const double underFloatingButton = 88;
}

/// Marges d'une liste.
abstract final class WoussonInsets {
  const WoussonInsets._();

  /// Liste d'un ecran a bouton flottant : la fin de la liste defile
  /// au-dessus du bouton au lieu de rester cachee dessous.
  static const EdgeInsets listUnderFloatingButton = EdgeInsets.fromLTRB(
    WoussonSpacing.lg,
    WoussonSpacing.lg,
    WoussonSpacing.lg,
    WoussonSpacing.underFloatingButton,
  );
}

/// Ombre des cartes : a peine un contour, jamais un relief.
abstract final class WoussonShadows {
  const WoussonShadows._();

  static const List<BoxShadow> card = <BoxShadow>[
    BoxShadow(color: WoussonColors.shadow, blurRadius: 3, offset: Offset(0, 1)),
  ];
}

/// Rayons de coins. « Coins legerement arrondis. »
abstract final class WoussonRadius {
  const WoussonRadius._();

  static const double control = 6;
  static const double card = 8;
  static const double sheet = 12;

  /// Grand panneau illustre, a cote d'un formulaire sur ecran large.
  static const double panel = 24;

  /// Controle en pilule : le navigateur de periode.
  static const double pill = 24;

  /// Champs, bouton et encart de la connexion, seul ecran ou un controle
  /// est plus grand que la normale.
  static const double large = 12;

  static const BorderRadius largeBorder = BorderRadius.all(
    Radius.circular(large),
  );

  static const BorderRadius controlBorder = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius cardBorder = BorderRadius.all(
    Radius.circular(card),
  );
}

/// Seuils de mise en page.
///
/// `docs/architecture.md` decrit trois comportements : navigation basse en
/// mobile, navigation intermediaire en tablette, barre laterale en
/// desktop. Le metier reste identique, seule l'interface change.
enum WoussonLayout {
  mobile,
  tablet,
  desktop;

  /// En dessous : barre basse, navigation de telephone.
  static const double tabletBreakpoint = 900;

  /// Au-dessus : sidebar verticale groupee par domaine metier.
  ///
  /// 1200 px et non 1024 : une sidebar deployee de 208 px sur un ecran de
  /// 1024 laisse trop peu de place au contenu, qui est ce qu'on est venu
  /// lire. Voir `docs/architecture/ADR-007-navigation-web-groupee.md`.
  static const double desktopBreakpoint = 1200;

  static WoussonLayout of(double width) {
    if (width >= desktopBreakpoint) return WoussonLayout.desktop;
    if (width >= tabletBreakpoint) return WoussonLayout.tablet;
    return WoussonLayout.mobile;
  }

  bool get isMobile => this == WoussonLayout.mobile;
  bool get isDesktop => this == WoussonLayout.desktop;
}

/// Theme de l'application.
///
/// Construit entierement a partir des tokens. Aucune valeur visuelle n'est
/// ecrite dans un ecran : si un token manque, on l'ajoute ici.
abstract final class WoussonTheme {
  const WoussonTheme._();

  /// Cible tactile minimale sur mobile, imposee par
  /// `docs/design-system.md`. On saisit debout, parfois avec des gants.
  static const double minimumTouchTarget = 44;

  /// Hauteur commune des controles d.une barre de filtres : liste, bascule
  /// et navigateur s.alignent sur une meme ligne.
  static const double controlHeight = 48;

  /// Hauteur du bouton de connexion.
  static const double signInButtonHeight = 58;

  /// Un bouton plein desactive, en couleurs opaques. Material l'aurait
  /// dessine en transparence, texte compris, et il ne se lisait plus.
  static final ButtonStyle disabledFilled = ButtonStyle(
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? WoussonColors.background
          : null,
    ),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? WoussonColors.textMuted
          : null,
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? const BorderSide(color: WoussonColors.border)
          : null,
    ),
  );

  /// Le theme de la connexion : champs d'environ 68 px, bouton de 58 px,
  /// coins de 12 px. On y vient une fois, on y tape une adresse et un mot
  /// de passe, parfois sur un telephone d'entree de gamme : des cibles plus
  /// grandes que dans l'application, ou l'ecran doit rester dense.
  static ThemeData signIn(ThemeData base) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: WoussonRadius.largeBorder,
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: WoussonSpacing.md,
          vertical: 22,
        ),
        border: border(WoussonColors.border),
        enabledBorder: border(WoussonColors.border),
        focusedBorder: border(WoussonColors.bluePrimary, 2),
        errorBorder: border(WoussonColors.redAccent),
        focusedErrorBorder: border(WoussonColors.redAccent, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: base.filledButtonTheme.style?.copyWith(
          minimumSize: const WidgetStatePropertyAll<Size>(
            Size(0, signInButtonHeight),
          ),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: WoussonRadius.largeBorder),
          ),
        ),
      ),
    );
  }

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: WoussonColors.bluePrimary,
      primary: WoussonColors.bluePrimary,
      onPrimary: WoussonColors.white,
      primaryContainer: WoussonColors.bluePrimary,
      onPrimaryContainer: WoussonColors.white,
      error: WoussonColors.redAccent,
      onError: WoussonColors.white,
      errorContainer: WoussonColors.redAccent,
      onErrorContainer: WoussonColors.white,
      surface: WoussonColors.white,
      onSurface: WoussonColors.neutralInk,
      outline: WoussonColors.border,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: WoussonTypography.fontFamily,
      textTheme: WoussonTypography.textTheme,
      scaffoldBackgroundColor: WoussonColors.background,

      appBarTheme: const AppBarTheme(
        backgroundColor: WoussonColors.background,
        foregroundColor: WoussonColors.bluePrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),

      // « Ombres tres discretes, bordures fines. »
      cardTheme: CardThemeData(
        color: WoussonColors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(
          borderRadius: WoussonRadius.cardBorder,
          side: BorderSide(color: WoussonColors.border),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, minimumTouchTarget),
          shape: const RoundedRectangleBorder(
            borderRadius: WoussonRadius.controlBorder,
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ).merge(WoussonTheme.disabledFilled),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, minimumTouchTarget),
          foregroundColor: WoussonColors.bluePrimary,
          side: const BorderSide(color: WoussonColors.border),
          shape: const RoundedRectangleBorder(
            borderRadius: WoussonRadius.controlBorder,
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: WoussonColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: WoussonSpacing.md,
          vertical: WoussonSpacing.md,
        ),
        border: const OutlineInputBorder(
          borderRadius: WoussonRadius.controlBorder,
          borderSide: BorderSide(color: WoussonColors.border),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: WoussonRadius.controlBorder,
          borderSide: BorderSide(color: WoussonColors.border),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: WoussonRadius.controlBorder,
          borderSide: BorderSide(color: WoussonColors.bluePrimary, width: 2),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: WoussonRadius.controlBorder,
          borderSide: BorderSide(color: WoussonColors.redAccent),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: WoussonColors.border,
        thickness: 1,
        space: 1,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: WoussonColors.white,
        indicatorColor: WoussonColors.bluePrimary,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? WoussonColors.white
                : WoussonColors.textMuted,
          ),
        ),
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        surfaceTintColor: Colors.transparent,
      ),

      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: WoussonColors.white,
        indicatorColor: WoussonColors.bluePrimary,
        selectedIconTheme: IconThemeData(color: WoussonColors.white),
        unselectedIconTheme: IconThemeData(color: WoussonColors.textMuted),
      ),

      snackBarTheme: const SnackBarThemeData(
        backgroundColor: WoussonColors.neutralInk,
        contentTextStyle: TextStyle(color: WoussonColors.white),
        behavior: SnackBarBehavior.floating,
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: WoussonColors.bluePrimary,
        linearTrackColor: WoussonColors.border,
      ),
    );
  }
}
