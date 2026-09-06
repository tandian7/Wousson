import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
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
import '../domain/period_closure.dart';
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
    final closures = ref.watch(closureCalendarProvider(farmId));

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
                  monthClosed: closures.isClosed(sale.occurredOn),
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
    required this.monthClosed,
  });

  final Sale sale;
  final SaleBalance? balance;
  final String farmId;
  final bool canWrite;

  /// Le mois de la vente a ete arrete par le responsable (ADR-016).
  final bool monthClosed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Toucher une vente ouvre ses reglements : pour encaisser ce qui reste
    // du, et -- une fois soldee -- pour retrouver le recu d'un reglement
    // que le client conteste. La correction de la vente elle-meme passe par
    // le menu, parce qu'elle est plus rare et plus lourde de consequences.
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

                if (canWrite && sale.isEditable && !monthClosed)
                  _SaleMenu(sale: sale, farmId: farmId),
              ],
            ),

            // LE MOIS CLOS SE DIT. Sans cette ligne, l'absence de menu
            // passerait pour un droit manquant.
            if (monthClosed) ...<Widget>[
              const SizedBox(height: WoussonSpacing.xs),
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.lock_outline,
                    size: 14,
                    color: WoussonColors.blueLight,
                  ),
                  const SizedBox(width: WoussonSpacing.xs),
                  Text(
                    '${formatMonth(sale.occurredOn)} est cloture',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ],
              ),
            ],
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

/// Corriger une vente, ou la sortir des comptes.
///
/// SORTIR UNE VENTE DEJA ENCAISSEE EST REFUSE PAR LE SERVEUR
/// (`app.guard_sale_covers_payments`) : l'argent recu se retrouverait
/// rattache a une vente que plus aucun total ne compte. Le message le dit,
/// et l'ecran le laisse passer tel quel plutot que de le reformuler ici --
/// deux redactions de la meme regle finissent par diverger.
class _SaleMenu extends ConsumerStatefulWidget {
  const _SaleMenu({required this.sale, required this.farmId});

  final Sale sale;
  final String farmId;

  @override
  ConsumerState<_SaleMenu> createState() => _SaleMenuState();
}

class _SaleMenuState extends ConsumerState<_SaleMenu> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    if (_busy) {
      return const Padding(
        padding: EdgeInsets.all(WoussonSpacing.sm),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final cancelled = widget.sale.status == FinancialStatus.cancelled;

    return PopupMenuButton<_SaleAction>(
      tooltip: 'Actions',
      icon: const Icon(
        Icons.more_vert,
        size: 20,
        color: WoussonColors.blueLight,
      ),
      onSelected: _run,
      itemBuilder: (context) => <PopupMenuEntry<_SaleAction>>[
        const PopupMenuItem<_SaleAction>(
          value: _SaleAction.edit,
          child: Text('Corriger'),
        ),
        if (cancelled)
          const PopupMenuItem<_SaleAction>(
            value: _SaleAction.restore,
            child: Text('Retablir'),
          )
        else
          const PopupMenuItem<_SaleAction>(
            value: _SaleAction.cancel,
            child: Text('Annuler la vente'),
          ),
      ],
    );
  }

  Future<void> _run(_SaleAction action) async {
    if (action == _SaleAction.edit) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => SaleSheet(farmId: widget.farmId, existing: widget.sale),
      );
      return;
    }

    if (action == _SaleAction.cancel) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Annuler cette vente ?'),
          content: const Text(
            'Elle sortira du chiffre d affaires et des creances. Elle '
            'restera visible dans la liste : une vente ne s efface pas, et '
            'son numero de facture reste emis.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Revenir'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Annuler la vente'),
            ),
          ],
        ),
      );
      if (accepted != true) return;
    }

    if (!mounted) return;
    setState(() => _busy = true);

    final repository = ref.read(financeRepositoryProvider);

    try {
      await switch (action) {
        _SaleAction.cancel => repository.cancelSale(widget.sale),
        _SaleAction.restore => repository.restoreSale(widget.sale),
        _SaleAction.edit => Future<void>.value(),
      };
      ref
        ..invalidate(salesProvider(widget.farmId))
        ..invalidate(saleBalancesProvider(widget.farmId))
        ..invalidate(receivablesProvider(widget.farmId));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: 'La vente n a pas pu etre modifiee.',
            ).message,
          ),
        ),
      );
    }
  }
}

enum _SaleAction { edit, cancel, restore }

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
