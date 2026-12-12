import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/l10n.dart';

/// Compteur a gros boutons, pour la saisie de terrain.
///
/// `docs/roles-access.md` demande pour les ecrans de saisie : « gros boutons,
/// aucun clavier obligatoire quand c'est evitable ». La raison est
/// concrete, on saisit debout dans un poulailler, parfois sous la pluie,
/// avec des mains sales.
///
/// Les cibles font 56 px, bien au-dela des 44 px minimum du design system.
///
/// DEUX FACONS DE SAISIR, et il en faut deux. Les boutons `+` et `−`
/// conviennent a un ajustement, une poule morte de plus, deux alveoles
/// de moins. Ils ne conviennent PAS a une valeur precise : atteindre 340 kg
/// par pas de dix demanderait trente-quatre appuis.
///
/// La valeur est donc un champ : on la touche, on tape le chiffre exact.
/// Obliger a choisir entre les deux ferait perdre l'un des deux usages, et
/// les deux existent sur le terrain.
///
/// Deux tailles seulement : [WoussonCounterSize.large] pour la valeur
/// principale d'un ecran, [WoussonCounterSize.compact] pour les valeurs
/// secondaires qu'on ajuste rarement.
enum WoussonCounterSize {
  large(56, 48),
  compact(44, 28);

  const WoussonCounterSize(this.button, this.valueSize);

  final double button;
  final double valueSize;
}

class WoussonCounter extends StatefulWidget {
  const WoussonCounter({
    required this.value,
    required this.onChanged,
    this.minimum = 0,
    this.maximum = 9999,
    this.step = 1,
    this.size = WoussonCounterSize.large,
    this.enabled = true,
    this.label,
    super.key,
  });

  final int value;
  final ValueChanged<int> onChanged;

  /// Plancher. Vaut 1 la ou zero n'aurait pas de sens : declarer zero
  /// mortalite n'est pas une declaration.
  final int minimum;
  final int maximum;

  /// Pas d'incrementation. Les alveoles se comptent une par une, mais un
  /// ecran qui compterait en dizaines peut le demander.
  final int step;

  final WoussonCounterSize size;
  final bool enabled;
  final String? label;

  @override
  State<WoussonCounter> createState() => _WoussonCounterState();
}

class _WoussonCounterState extends State<WoussonCounter> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.value}',
  );
  final FocusNode _focus = FocusNode();

  /// Borne a laquelle la derniere frappe a ete ramenee, sinon null.
  int? _clampedTo;

  @override
  void initState() {
    super.initState();
    // A la sortie du champ, on remet ce que le parent a reellement accepte.
    // Sans cela, une saisie hors bornes resterait affichee alors qu'elle a
    // ete ramenee, l'utilisateur croirait avoir saisi 500 quand la valeur
    // retenue est 340.
    _focus.addListener(() {
      if (!_focus.hasFocus) _syncFromWidget();
    });
  }

  @override
  void didUpdateWidget(WoussonCounter old) {
    super.didUpdateWidget(old);
    // Les boutons `+` et `−` changent la valeur depuis l'exterieur : le
    // champ doit suivre. On ne touche pas au texte pendant la frappe, sans
    // quoi le curseur sauterait a chaque caractere.
    if (widget.value != old.value && !_focus.hasFocus) _syncFromWidget();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _syncFromWidget() {
    final text = '${widget.value}';
    if (_controller.text != text) _controller.text = text;
  }

  /// Applique une saisie clavier, ramenee dans les bornes.
  ///
  /// UN CHAMP VIDE N'EST PAS ZERO pendant la frappe : effacer pour retaper
  /// est un geste normal, et forcer zero a chaque caractere efface
  /// empecherait de saisir quoi que ce soit. On ne remonte donc rien tant
  /// que le champ est vide ; la sortie du champ remettra la valeur courante.
  void _onTyped(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    final parsed = int.tryParse(trimmed);
    if (parsed == null) return;

    final clamped = parsed.clamp(widget.minimum, widget.maximum);
    // Hors bornes, le champ affiche tout de suite la valeur retenue et dit
    // pourquoi. Laisser « 1000 » a l'ecran quand 495 part au serveur a fait
    // declarer tout un cheptel mort en recette.
    if (clamped != parsed) {
      final text = '$clamped';
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    setState(() => _clampedTo = clamped != parsed ? clamped : null);
    if (clamped != widget.value) widget.onChanged(clamped);
  }

  void _step(int value) {
    setState(() => _clampedTo = null);
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = widget;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (w.label != null) ...<Widget>[
          Text(
            w.label!,
            style: theme.textTheme.labelSmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],
        Row(
          children: <Widget>[
            _CounterButton(
              icon: Icons.remove,
              dimension: w.size.button,
              semanticLabel:
                  '${context.l10n.commonDecrease}${w.label == null ? '' : ' ${w.label}'}',
              onPressed: w.enabled && w.value - w.step >= w.minimum
                  ? () => _step(w.value - w.step)
                  : null,
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                enabled: w.enabled,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                // Le clavier se ferme sur « Terminer » plutot que de
                // masquer le bouton d'enregistrement, qui est juste en
                // dessous sur tous les ecrans de saisie.
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _focus.unfocus(),
                onChanged: _onTyped,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontSize: w.size.valueSize,
                ),
                decoration: const InputDecoration(
                  // Sans cadre : le champ se lit comme un nombre, pas comme
                  // un formulaire. Les deux boutons de part et d'autre
                  // suffisent a dire qu'il est reglable.
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            _CounterButton(
              icon: Icons.add,
              dimension: w.size.button,
              semanticLabel:
                  '${context.l10n.commonIncrease}${w.label == null ? '' : ' ${w.label}'}',
              onPressed: w.enabled && w.value + w.step <= w.maximum
                  ? () => _step(w.value + w.step)
                  : null,
            ),
          ],
        ),
        if (_clampedTo != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            _clampedTo == w.maximum
                ? context.l10n.commonCounterAtMost(w.maximum)
                : context.l10n.commonCounterAtLeast(w.minimum),
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.redAccent,
            ),
          ),
        ],
      ],
    );
  }
}

class _CounterButton extends StatelessWidget {
  const _CounterButton({
    required this.icon,
    required this.dimension,
    required this.semanticLabel,
    required this.onPressed,
  });

  final IconData icon;
  final double dimension;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: dimension,
      child: Material(
        color: onPressed == null
            ? WoussonColors.border
            : WoussonColors.bluePrimary,
        borderRadius: WoussonRadius.controlBorder,
        child: InkWell(
          onTap: onPressed,
          borderRadius: WoussonRadius.controlBorder,
          child: Icon(
            icon,
            semanticLabel: semanticLabel,
            color: onPressed == null
                ? WoussonColors.textMuted
                : WoussonColors.white,
          ),
        ),
      ),
    );
  }
}
