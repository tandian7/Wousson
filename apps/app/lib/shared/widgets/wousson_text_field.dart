import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';

/// Champ de saisie.
///
/// L'agent de terrain saisit debout, parfois avec des gants, souvent au
/// crepuscule. D'ou une cible tactile confortable, un libelle toujours
/// visible et un message d'erreur explicite plutot qu'une bordure rouge
/// muette.
class WoussonTextField extends StatelessWidget {
  const WoussonTextField({
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.errorText,
    this.successText,
    this.prefixIcon,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.autofillHints,
    super.key,
  });

  /// Champ numerique. Sur mobile, ouvre directement le pave numerique.
  const WoussonTextField.number({
    required String label,
    TextEditingController? controller,
    String? hint,
    String? helper,
    String? errorText,
    bool enabled = true,
    bool decimal = false,
    ValueChanged<String>? onChanged,
    FormFieldValidator<String>? validator,
    Key? key,
  }) : this(
         label: label,
         controller: controller,
         hint: hint,
         helper: helper,
         errorText: errorText,
         enabled: enabled,
         keyboardType: decimal
             ? const TextInputType.numberWithOptions(decimal: true)
             : TextInputType.number,
         onChanged: onChanged,
         validator: validator,
         key: key,
       );

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;

  /// Message d'erreur. Prend le pas sur [helper] et sur [successText].
  final String? errorText;

  /// Confirmation discrete, par exemple apres une verification reussie.
  final String? successText;

  final IconData? prefixIcon;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final bool autofocus;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  final List<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null;
    final hasSuccess = !hasError && successText != null;

    return TextFormField(
      controller: controller,
      enabled: enabled,
      readOnly: readOnly,
      autofocus: autofocus,
      obscureText: obscureText,
      maxLines: obscureText ? 1 : maxLines,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      inputFormatters: inputFormatters,
      autofillHints: autofillHints,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: errorText,
        helperText: hasSuccess ? successText : helper,
        helperStyle: hasSuccess
            ? const TextStyle(color: WoussonColors.bluePrimary)
            : null,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
        suffixIcon: hasSuccess
            ? const Icon(
                Icons.check_circle_outline,
                size: 20,
                color: WoussonColors.bluePrimary,
              )
            : suffix,
        // Un champ desactive doit se distinguer d'un champ vide : sans ce
        // fond neutre, l'utilisateur croit pouvoir ecrire.
        fillColor: enabled
            ? WoussonColors.blueLightest
            : WoussonColors.neutralPaper,
        constraints: const BoxConstraints(
          minHeight: WoussonTheme.minimumTouchTarget,
        ),
      ),
    );
  }
}
