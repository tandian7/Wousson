import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../application/home_layout_provider.dart';
import '../domain/home_layout.dart';

/// Choisir les cartes de l'accueil et leur ordre (ADR-035).
///
/// LE BROUILLON VIT ICI, L'ACCUEIL NE BOUGE QU'A L'ENREGISTREMENT. Une
/// disposition appliquee a chaque coche ferait sauter la page derriere la
/// feuille, et un reseau coupe laisserait croire a un choix garde.
class HomeLayoutSheet extends ConsumerStatefulWidget {
  const HomeLayoutSheet({required this.initial, super.key});

  final HomeLayout initial;

  @override
  ConsumerState<HomeLayoutSheet> createState() => _HomeLayoutSheetState();
}

class _HomeLayoutSheetState extends ConsumerState<HomeLayoutSheet> {
  late List<HomeCard> _order = List<HomeCard>.of(widget.initial.order);
  late Set<HomeCard> _hidden = Set<HomeCard>.of(widget.initial.hidden);

  bool _saving = false;
  String? _error;

  bool get _noneVisible => _order.every(_hidden.contains);

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref
          .read(homeLayoutRepositoryProvider)
          .save(HomeLayout(order: _order, hidden: _hidden));
      ref.invalidate(homeLayoutProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = describeFailure(
          error,
          action: context.l10n.homeCustomizeSaveFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Padding(
          padding: const EdgeInsets.all(WoussonSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l.homeCustomizeTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                l.homeCustomizeHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
              const SizedBox(height: WoussonSpacing.md),
              Flexible(
                child: ReorderableListView(
                  shrinkWrap: true,
                  // La poignee porte le geste : sur telephone, un appui long
                  // sur toute la ligne entrerait en conflit avec la coche.
                  buildDefaultDragHandles: false,
                  onReorder: _saving
                      ? (_, _) {}
                      : (from, to) => setState(() {
                          final card = _order.removeAt(from);
                          _order.insert(to > from ? to - 1 : to, card);
                        }),
                  children: <Widget>[
                    for (final (i, card) in _order.indexed)
                      Material(
                        key: ValueKey<HomeCard>(card),
                        color: WoussonColors.white,
                        child: CheckboxListTile(
                          value: !_hidden.contains(card),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          title: Text(card.labelIn(l)),
                          onChanged: _saving
                              ? null
                              : (shown) => setState(() {
                                  if (shown ?? false) {
                                    _hidden.remove(card);
                                  } else {
                                    _hidden.add(card);
                                  }
                                }),
                          secondary: ReorderableDragStartListener(
                            index: i,
                            enabled: !_saving,
                            child: Tooltip(
                              message: l.homeCustomizeMove,
                              child: const Padding(
                                padding: EdgeInsets.all(WoussonSpacing.sm),
                                child: Icon(
                                  Icons.drag_handle,
                                  color: WoussonColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (_noneVisible) ...<Widget>[
                const SizedBox(height: WoussonSpacing.sm),
                WoussonNotification(message: l.homeCustomizeAtLeastOne),
              ],
              if (_error != null) ...<Widget>[
                const SizedBox(height: WoussonSpacing.sm),
                WoussonNotification.error(
                  message: _error!,
                  onDismiss: () => setState(() => _error = null),
                ),
              ],
              const SizedBox(height: WoussonSpacing.md),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _order = List<HomeCard>.of(HomeCard.values);
                          _hidden = <HomeCard>{};
                        }),
                  child: Text(l.homeCustomizeReset),
                ),
              ),
              const SizedBox(height: WoussonSpacing.sm),
              WoussonButton.primary(
                label: l.commonSave,
                icon: Icons.check,
                expanded: true,
                loading: _saving,
                onPressed: _saving || _noneVisible ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ouvre la personnalisation sur la disposition actuelle.
Future<void> showHomeLayoutSheet(BuildContext context, HomeLayout current) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => HomeLayoutSheet(initial: current),
  );
}
