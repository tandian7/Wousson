import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/models/measurement_unit.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../documents/domain/business_document.dart';
import '../../documents/domain/document_assembly.dart';
import '../../documents/presentation/document_action.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'payment_sheet.dart';
import 'sale_sheet.dart';

/// Ventes de la ferme.
///
/// CHAQUE LIGNE DIT SON RESTE DU. « Payee » et « reste 840 000 » repondent a
/// la question que le gestionnaire se pose en regardant la liste ; l'obliger
/// a ouvrir chaque vente pour la connaitre rendrait l'ecran inutile.
class SalesScreen extends ConsumerWidget {
  const SalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _SalesBody(farmId: farmId),
    );
  }
}

class _SalesBody extends ConsumerWidget {
  const _SalesBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sales = ref.watch(salesProvider(farmId));
    final balances = ref.watch(saleBalancesProvider(farmId)).value;
    final canWrite = ref.watch(accessProvider).can(Permissions.financeCreate);

    return Scaffold(
      body: sales.when(
        loading: () => const WoussonLoader(message: 'Chargement des ventes'),
        error: (error, _) => WoussonErrorState(
          title: 'Ventes indisponibles',
          description:
              'Les ventes n ont pas pu etre lues. Verifiez votre connexion, '
              'puis reessayez.',
          details: '$error',
          onRetry: () => ref.invalidate(salesProvider(farmId)),
        ),
        data: (list) {
          if (list.isEmpty) {
            return WoussonEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Aucune vente',
              description:
                  'Oeufs, poules de reforme, fiente. Le client se saisit au '
                  'moment de la vente.',
              actionLabel: canWrite ? 'Enregistrer une vente' : null,
              onAction: canWrite ? () => _open(context, farmId) : null,
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref
                ..invalidate(salesProvider(farmId))
                ..invalidate(saleBalancesProvider(farmId));
              await ref.read(salesProvider(farmId).future);
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              itemCount: list.length,
              itemBuilder: (context, index) {
                final sale = list[index];
                return _SaleCard(
                  sale: sale,
                  balance: balances?[sale.id],
                  farmId: farmId,
                  canWrite: canWrite,
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => _open(context, farmId),
              icon: const Icon(Icons.add),
              label: const Text('Vente'),
            )
          : null,
    );
  }

  static void _open(BuildContext context, String farmId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SaleSheet(farmId: farmId),
    );
  }
}

class _SaleCard extends StatelessWidget {
  const _SaleCard({
    required this.sale,
    required this.balance,
    required this.farmId,
    required this.canWrite,
  });

  final Sale sale;
  final SaleBalance? balance;
  final String farmId;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Toucher une vente ouvre ses reglements : pour encaisser ce qui reste
    // du, et -- une fois soldee -- pour retrouver le recu d'un reglement
    // que le client conteste. Une vente confirmee ne se modifie toujours
    // pas ; la feuille n'en propose pas le moyen.
    final owing = balance != null && !balance!.isSettled;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: WoussonCard(
        onTap: canWrite && balance != null
            ? () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) =>
                    PaymentSheet(sale: sale, balance: balance!, farmId: farmId),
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
                    // « 12 alveoles », et non « 12 alveole » suivi d'un
                    // separateur et de « Oeufs ». L'unite dit deja ce qui
                    // est vendu quand elle lui est propre ; repeter le
                    // produit ajoutait un mot sans ajouter une information.
                    _describeSale(sale),
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                Text(
                  formatAmount(sale.totalAmount, sale.currency),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: WoussonColors.bluePrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Row(
              children: <Widget>[
                Text(
                  _shortDate(sale.occurredOn),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                ),
                if (sale.customerName != null)
                  Expanded(
                    child: Text(
                      ', vendu a ${sale.customerName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: WoussonColors.blueLight,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                _SettlementBadge(balance: balance),

                // LA FACTURE N'EXISTE QU'APRES CONFIRMATION. Un brouillon
                // n'a pas de numero, donc rien a imprimer : le bouton ne
                // s'affiche pas plutot que de s'afficher inerte.
                //
                // RESERVE AU GESTIONNAIRE. C'est lui qui tient les comptes ;
                // le responsable lit les ventes en lecture seule et n'a pas
                // a emettre les pieces qu'il n'a pas enregistrees.
                if (canWrite && sale.documentNumber != null)
                  DocumentAction(
                    farmId: farmId,
                    compact: true,
                    kind: DocumentKind.invoice,
                    compose: (issuer, farmName) => invoiceFor(
                      sale: sale,
                      issuer: issuer,
                      farmName: farmName,
                      balance: balance,
                    ),
                  ),
              ],
            ),
            if (owing) ...<Widget>[
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                'Reste du : '
                '${formatAmount(balance!.outstanding, balance!.currency)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.redAccent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

/// Payee, partielle, ou a credit.
///
/// TROIS ETATS, PAS DEUX. « Partielle » est le cas le plus frequent sur un
/// marche : le confondre avec « a credit » ferait relancer un client qui a
/// deja paye la moitie, et avec « payee » ferait oublier le reste.
class _SettlementBadge extends StatelessWidget {
  const _SettlementBadge({required this.balance});

  final SaleBalance? balance;

  @override
  Widget build(BuildContext context) {
    final b = balance;

    // Pas de solde : la vente est en brouillon, donc absente de la vue des
    // creances. On ne dit ni « payee » ni « due » -- on dit ce qu'elle est.
    if (b == null) {
      return const WoussonBadge(
        label: 'Brouillon',
        tone: WoussonBadgeTone.neutral,
      );
    }

    if (b.isSettled) {
      return const WoussonBadge(
        label: 'Payee',
        tone: WoussonBadgeTone.positive,
      );
    }
    if (b.isPartial) {
      return const WoussonBadge(
        label: 'Partielle',
        tone: WoussonBadgeTone.pending,
      );
    }
    return const WoussonBadge(
      label: 'A credit',
      tone: WoussonBadgeTone.critical,
    );
  }
}

/// « 12 alveoles », « 8 poules », « 40 kg de fiente ».
///
/// LE PRODUIT N'EST NOMME QUE S'IL AJOUTE QUELQUE CHOSE. « Alveoles » et
/// « poules » designent deja ce qui est vendu ; « 40 kg », non -- il faut
/// alors dire de quoi. La regle est la meme partout : on n'ecrit pas deux
/// fois la meme information de part et d'autre d'un separateur.
String _describeSale(Sale sale) {
  final quantity = MeasurementUnit.describe(sale.quantity, sale.unit);
  final unit = MeasurementUnit.fromWire(sale.unit);

  final speaksForItself =
      unit == MeasurementUnit.tray || unit == MeasurementUnit.hen;

  if (speaksForItself) return quantity;

  // « 40 kg d oeufs », pas « 40 kg de oeufs ». L'elision se fait ici parce
  // que le libelle du produit vient d'un enum, pas d'une phrase.
  final produit = sale.type.label.toLowerCase();
  final elide = <String>['a', 'e', 'i', 'o', 'u', 'y'].contains(produit[0]);

  return '$quantity ${elide ? "d" : "de"} $produit';
}
