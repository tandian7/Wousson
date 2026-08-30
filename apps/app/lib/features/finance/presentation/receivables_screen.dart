import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'payment_sheet.dart';

/// Creances : ce qui reste du a la ferme.
///
/// LA PLUS ANCIENNE EN PREMIER, et c'est ce qui distingue cet ecran de la
/// liste des ventes. Une creance de trois mois se relance avant une creance
/// d'hier, et le tri par date de vente decroissant -- celui de l'ecran
/// Ventes -- la mettrait en dernier.
class ReceivablesScreen extends ConsumerWidget {
  const ReceivablesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _ReceivablesBody(farmId: farmId),
    );
  }
}

class _ReceivablesBody extends ConsumerWidget {
  const _ReceivablesBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receivables = ref.watch(receivablesProvider(farmId));
    final sales = ref.watch(salesProvider(farmId)).value;
    final canWrite = ref.watch(accessProvider).can(Permissions.financeCreate);

    return receivables.when(
      loading: () => const WoussonLoader(message: 'Chargement des creances'),
      error: (error, _) => WoussonErrorState(
        title: 'Creances indisponibles',
        description:
            'Les creances n ont pas pu etre lues. Verifiez votre connexion, '
            'puis reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(receivablesProvider(farmId)),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const WoussonEmptyState(
            icon: Icons.verified_outlined,
            title: 'Aucune creance',
            description:
                'Toutes les ventes confirmees sont reglees. C est la bonne '
                'nouvelle que cet ecran peut donner.',
          );
        }

        // Du plus ancien au plus recent : l'ordre de relance.
        final ordered = <SaleBalance>[...list]
          ..sort((a, b) => a.occurredOn.compareTo(b.occurredOn));

        final byCurrency = <String, double>{};
        for (final b in ordered) {
          byCurrency[b.currency] =
              (byCurrency[b.currency] ?? 0) + b.outstanding;
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref
              ..invalidate(receivablesProvider(farmId))
              ..invalidate(saleBalancesProvider(farmId));
            await ref.read(receivablesProvider(farmId).future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              _Total(byCurrency: byCurrency, count: ordered.length),
              const SizedBox(height: WoussonSpacing.lg),
              for (final balance in ordered)
                _ReceivableCard(
                  balance: balance,
                  sale: sales?.where((s) => s.id == balance.saleId).firstOrNull,
                  farmId: farmId,
                  canWrite: canWrite,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.byCurrency, required this.count});

  /// UN TOTAL PAR DEVISE. `docs/finance-billing.md` interdit d'additionner
  /// deux monnaies : un total qui aurait l'air juste et serait faux est
  /// pire que deux lignes separees.
  final Map<String, double> byCurrency;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonCard(
      title: 'Total du',
      subtitle:
          '$count vente${count > 1 ? 's' : ''} non soldee'
          '${count > 1 ? 's' : ''}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final entry in byCurrency.entries)
            Text(
              formatAmount(entry.value, entry.key),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: WoussonColors.redAccent,
              ),
            ),
        ],
      ),
    );
  }
}

class _ReceivableCard extends StatelessWidget {
  const _ReceivableCard({
    required this.balance,
    required this.sale,
    required this.farmId,
    required this.canWrite,
  });

  final SaleBalance balance;
  final Sale? sale;
  final String farmId;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ageInDays = DateTime.now().difference(balance.occurredOn).inDays;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: WoussonCard(
        // La vente est necessaire pour encaisser : elle porte la devise que
        // PostgreSQL verrouille sur le reglement. Sans elle, on n'ouvre pas
        // une feuille qui echouerait a l'envoi.
        onTap: canWrite && sale != null
            ? () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) =>
                    PaymentSheet(sale: sale!, balance: balance, farmId: farmId),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    balance.customerName ?? 'Client non renseigne',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: balance.customerName == null
                          ? WoussonColors.blueLight
                          : null,
                    ),
                  ),
                ),
                Text(
                  formatAmount(balance.outstanding, balance.currency),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: WoussonColors.redAccent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Row(
              children: <Widget>[
                Text(
                  // L'age de la creance, pas seulement sa date : « 47 jours »
                  // dit tout de suite s'il faut relancer, ce qu'une date
                  // oblige a calculer de tete.
                  ageInDays == 0
                      ? 'Aujourd hui'
                      : 'Depuis $ageInDays jour${ageInDays > 1 ? 's' : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: ageInDays >= 30
                        ? WoussonColors.redAccent
                        : WoussonColors.blueLight,
                  ),
                ),
                const Spacer(),
                if (balance.paidAmount > 0)
                  Text(
                    'Deja regle : '
                    '${formatAmount(balance.paidAmount, balance.currency)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
              ],
            ),
            if (sale?.customerPhone != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                sale!.customerPhone!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
