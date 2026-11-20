import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_list_row.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/farm.dart';

/// Les fermes que cet utilisateur peut lire.
///
/// SON PERIMETRE, PAS L'ANNUAIRE. La liste vient de `accessibleFarms()`,
/// donc de ce que les politiques RLS laissent passer. Aucun filtre n'est
/// pose ici : l'ajouter laisserait croire que c'est lui qui protege.
///
/// LA FERME COURANTE EST MARQUEE. C'est elle que lisent tous les autres
/// ecrans.
///
/// LE RESPONSABLE OUVRE SES FERMES (ADR-042). La ferme nait vide ; l'ecran
/// la rend courante et mene au Cheptel, ou s'enregistre l'effectif de
/// depart. Sans pondeuse, elle ne reclame aucune collecte.
class FarmsScreen extends ConsumerWidget {
  const FarmsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(accessibleFarmsProvider);
    final currentFarmId = ref.watch(currentFarmIdProvider);
    final canCreate = ref.watch(accessProvider).can(Permissions.farmsCreate);
    final add = canCreate
        ? WoussonButton.primary(
            label: context.l10n.farmAdd,
            icon: Icons.add,
            onPressed: () => _openNewFarm(context, ref),
          )
        : null;

    return farms.when(
      loading: () => WoussonLoader(message: context.l10n.farmsLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.farmsUnavailableTitle,
        description: context.l10n.farmsUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(accessibleFarmsProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return Column(
            children: <Widget>[
              Expanded(
                child: WoussonEmptyState(
                  glyph: WoussonGlyph.fermes,
                  title: context.l10n.farmNoneTitle,
                  description: context.l10n.farmsNoneDescription,
                ),
              ),
              if (add != null)
                Padding(
                  padding: const EdgeInsets.all(WoussonSpacing.lg),
                  child: add,
                ),
            ],
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(accessibleFarmsProvider);
            await ref.read(accessibleFarmsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              if (add != null) ...<Widget>[
                Align(alignment: Alignment.centerRight, child: add),
                const SizedBox(height: WoussonSpacing.md),
              ],
              for (final farm in list)
                _FarmCard(farm: farm, isCurrent: farm.id == currentFarmId),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _openNewFarm(BuildContext context, WidgetRef ref) async {
  final created = await showModalBottomSheet<({String id, String name})>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _NewFarmSheet(),
  );
  if (created == null || !context.mounted) return;

  // Le perimetre vient du contexte serveur : la ferme n'y figure qu'apres
  // relecture, et ne peut devenir courante qu'ensuite.
  ref
    ..invalidate(userContextProvider)
    ..invalidate(accessibleFarmsProvider);
  await ref.read(userContextProvider.future);
  ref.read(currentFarmIdProvider.notifier).select(created.id);

  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(context.l10n.farmAdded(created.name))));
  context.go('/livestock');
}

/// Nom et localite : le reste de la mise en service se fait au Cheptel.
class _NewFarmSheet extends ConsumerStatefulWidget {
  const _NewFarmSheet();

  @override
  ConsumerState<_NewFarmSheet> createState() => _NewFarmSheetState();
}

class _NewFarmSheetState extends ConsumerState<_NewFarmSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();

  /// Le meme d'un essai a l'autre : un second appui apres une reponse
  /// perdue retrouve la ferme deja ouverte.
  final String _operationId = const Uuid().v4();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final organizationId = ref.read(userContextProvider).value?.organizationId;
    if (organizationId == null) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final location = _locationController.text.trim();
      final id = await ref
          .read(farmsRepositoryProvider)
          .createFarm(
            organizationId: organizationId,
            name: _nameController.text,
            operationId: _operationId,
            location: location.isEmpty ? null : location,
          );
      if (!mounted) return;
      Navigator.of(context).pop((id: id, name: _nameController.text.trim()));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = describeFailure(
          error,
          action: context.l10n.farmAddFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.farmAdd, style: theme.textTheme.titleLarge),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              l.farmAddHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),
            WoussonTextField(
              label: l.farmAddName,
              controller: _nameController,
              enabled: !_busy,
              autofocus: true,
              prefixIcon: Icons.warehouse_outlined,
              textInputAction: TextInputAction.next,
              validator: (value) => (value?.trim().isEmpty ?? true)
                  ? l.onboardingFieldRequired
                  : null,
            ),
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: l.farmAddLocation,
              controller: _locationController,
              enabled: !_busy,
              prefixIcon: Icons.place_outlined,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],
            const SizedBox(height: WoussonSpacing.lg),
            WoussonButton.primary(
              label: l.farmAddSubmit,
              loading: _busy,
              expanded: true,
              onPressed: _busy ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({required this.farm, required this.isCurrent});

  final Farm farm;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonListRow(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(farm.name, style: theme.textTheme.bodyLarge),
                if (farm.location != null && farm.location!.isNotEmpty) ...[
                  const SizedBox(height: WoussonSpacing.xs),
                  Text(
                    farm.location!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Une ferme fermee n'est pas une ferme absente : elle garde son
          // historique, et le dire evite de croire a une disparition.
          if (!farm.isActive)
            WoussonBadge(
              label: context.l10n.farmClosed,
              tone: WoussonBadgeTone.pending,
            )
          else if (isCurrent)
            WoussonBadge(
              label: context.l10n.farmCurrent,
              tone: WoussonBadgeTone.positive,
            ),
        ],
      ),
    );
  }
}
