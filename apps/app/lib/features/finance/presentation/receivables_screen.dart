import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../contacts/presentation/reminder_button.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/presentation/metric_widgets.dart'
    show formatAmount, formatAmountValue;
import '../domain/finance.dart';
import 'finance_providers.dart';
import 'payment_sheet.dart';

/// Creances : ce qui reste du a la ferme.
///
/// LA PLUS ANCIENNE EN PREMIER, et c'est ce qui distingue cet ecran de la
/// liste des ventes. Une creance de trois mois se relance avant une creance
/// d'hier, et le tri par date de vente decroissant, celui de l'ecran
/// Ventes, la mettrait en dernier.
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
    final canWrite = ref.watch(accessProvider).can(Permissions.salesCreate);

    return receivables.when(
      loading: () => WoussonLoader(message: context.l10n.finRecLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.finRecUnavailableTitle,
        description: context.l10n.finRecUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(receivablesProvider(farmId)),
      ),
      data: (list) {
        if (list.isEmpty) {
          return WoussonEmptyState(
            icon: Icons.verified_outlined,
            title: context.l10n.finRecNoneTitle,
            description: context.l10n.finRecNoneDescription,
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

              // UN TABLEAU PAR DEVISE. Elle passe en tete plutot que d'etre
              // repetee sur chaque montant, et deux monnaies ne se
              // retrouvent jamais dans une meme colonne, elles s'y
              // compareraient a l'oeil sans etre comparables.
              for (final currency in byCurrency.keys) ...<Widget>[
                _ReceivableTable(
                  currency: currency,
                  balances: ordered
                      .where((b) => b.currency == currency)
                      .toList(growable: false),
                  sales: sales,
                  farmId: farmId,
                  canWrite: canWrite,
                ),
                const SizedBox(height: WoussonSpacing.lg),
              ],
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
      title: context.l10n.finTotalDue,
      subtitle: count > 1
          ? context.l10n.finUnpaidSalesMany(count)
          : context.l10n.finUnpaidSaleOne,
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

/// Les creances en colonnes : client, regle, restant, duree.
///
/// UN TABLEAU PLUTOT QUE DES CARTES. Relancer un client, c'est comparer des
/// lignes entre elles, qui doit le plus, qui attend depuis le plus
/// longtemps. Des cartes empilees obligent a relire quatre libelles avant
/// d'atteindre le chiffre suivant.
///
/// DEUX PRESENTATIONS, LES MEMES QUATRE FAITS. Les colonnes alignees ne
/// tiennent pas dans 360 px. Elles ont d'abord glisse horizontalement,
/// et c'etait un defaut : rien n'indique qu'un tableau defile, si bien que
/// « regle », « restant » et « duree » restaient invisibles sur un
/// telephone. Or c'est precisement ce qu'on vient lire.
///
/// Sous 460 px, chaque creance devient donc un bloc : le client sur une
/// ligne, les trois chiffres sur celle d'en dessous. Rien a faire glisser,
/// rien de cache.
class _ReceivableTable extends StatelessWidget {
  const _ReceivableTable({
    required this.currency,
    required this.balances,
    required this.sales,
    required this.farmId,
    required this.canWrite,
  });

  final String currency;
  final List<SaleBalance> balances;
  final List<Sale>? sales;
  final String farmId;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      title: context.l10n.finRecIn(currency),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // La largeur du tableau aligne : client, deux montants, duree.
          final wide =
              constraints.maxWidth >=
              _clientWidth + _amountWidth * 2 + _ageWidth + _actionWidth;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (wide) ...<Widget>[
                const _TableHeader(),
                const Divider(height: WoussonSpacing.md),
              ],
              for (final balance in balances)
                if (wide)
                  _ReceivableRow(
                    balance: balance,
                    sale: sales
                        ?.where((s) => s.id == balance.saleId)
                        .firstOrNull,
                    farmId: farmId,
                    canWrite: canWrite,
                  )
                else
                  _ReceivableBlock(
                    balance: balance,
                    sale: sales
                        ?.where((s) => s.id == balance.saleId)
                        .firstOrNull,
                    farmId: farmId,
                    canWrite: canWrite,
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// Une creance sur telephone : le client, puis ses trois chiffres.
///
/// LES QUATRE FAITS SONT VISIBLES D'UN COUP. C'est la seule exigence de cet
/// ecran, savoir qui doit, combien il a deja verse, ce qu'il reste et
/// depuis quand. Aucun des trois chiffres ne se merite en faisant glisser
/// quoi que ce soit.
///
/// LES LIBELLES SONT SUR CHAQUE BLOC, et non en tete comme dans le
/// tableau. Trois montants nus alignes sans en-tete se confondent : le
/// deuxieme se lirait comme le total.
class _ReceivableBlock extends StatelessWidget {
  const _ReceivableBlock({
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
    final late = ageInDays >= 30;

    return InkWell(
      onTap: canWrite && sale != null
          ? () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) =>
                  PaymentSheet(sale: sale!, balance: balance, farmId: farmId),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    balance.customerName ?? context.l10n.finCustomerUnknown,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: balance.customerName == null
                          ? WoussonColors.textMuted
                          : null,
                    ),
                  ),
                ),
                if (sale?.contactId != null)
                  ReminderButton(contactId: sale!.contactId!, compact: true),
              ],
            ),
            if (sale?.customerPhone != null)
              Text(
                sale!.customerPhone!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
            if (sale?.contactId != null)
              LastReminderLine(contactId: sale!.contactId!),
            const SizedBox(height: WoussonSpacing.sm),

            // TROIS LIGNES, UN LIBELLE PAR LIGNE. Les chiffres se lisent
            // l'un sous l'autre, libelle a gauche, valeur a sa droite. Cote
            // a cote, les libelles etaient trop courts pour qu'on sache
            // lequel allait avec quel nombre.
            _Figure(
              label: context.l10n.finPaid,
              value: _plain(balance.paidAmount, balance.currency),
              tone: WoussonColors.textMuted,
            ),
            _Figure(
              label: context.l10n.finRemaining,
              value: _plain(balance.outstanding, balance.currency),
              tone: WoussonColors.redAccent,
            ),
            _Figure(
              label: context.l10n.finAge,
              value: ageInDays == 0
                  ? context.l10n.finToday
                  : ageInDays > 1
                  ? context.l10n.finDaysMany(ageInDays)
                  : context.l10n.finDayOne,
              tone: late ? WoussonColors.redAccent : WoussonColors.textMuted,
            ),
            const Divider(height: WoussonSpacing.lg),
          ],
        ),
      ),
    );
  }
}

/// Un libelle et son chiffre, sur une ligne.
///
/// LE LIBELLE A UNE LARGEUR FIXE. C'est ce qui aligne les trois valeurs
/// l'une sous l'autre : « Regle », « Restant » et « Duree » n'ont pas la
/// meme longueur, et sans cette colonne les nombres formeraient un
/// escalier.
class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.tone});

  final String label;
  final String value;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ),
          // Le chiffre RETRECIT plutot que de deborder ou d'etre tronque :
          // un montant coupe se lit comme un autre montant.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: theme.textTheme.bodyMedium?.copyWith(color: tone),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Montant sans devise, groupe par milliers.
///
/// La devise est nommee une fois, en tete de carte. La repeter a chaque
/// cellule mangerait la largeur de trois chiffres par ligne, sur un ecran
/// qui n'en a pas.
String _plain(double amount, String currency) =>
    formatAmountValue(amount, currency);

/// Largeurs partagees par l'en-tete et les lignes.
///
/// Fixes, et non `Expanded` : dans un defilement horizontal la largeur
/// disponible est infinie, et une colonne souple n'aurait rien a quoi se
/// rapporter. Ce sont ces trois nombres qui alignent les colonnes.
const double _clientWidth = 150;
const double _amountWidth = 110;
const double _ageWidth = 90;

/// La relance (ADR-050) : une cible tactile, a toutes les largeurs.
const double _actionWidth = 48;

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: WoussonColors.textMuted);

    return Row(
      children: <Widget>[
        SizedBox(
          width: _clientWidth,
          child: Text(context.l10n.finCustomer, style: style),
        ),
        SizedBox(
          width: _amountWidth,
          child: Text(
            context.l10n.finPaid,
            style: style,
            textAlign: TextAlign.end,
          ),
        ),
        SizedBox(
          width: _amountWidth,
          child: Text(
            context.l10n.finRemaining,
            style: style,
            textAlign: TextAlign.end,
          ),
        ),
        SizedBox(
          width: _ageWidth,
          child: Text(
            context.l10n.finAge,
            style: style,
            textAlign: TextAlign.end,
          ),
        ),
        const SizedBox(width: _actionWidth),
      ],
    );
  }
}

class _ReceivableRow extends StatelessWidget {
  const _ReceivableRow({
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

    // Au-dela d'un mois, la creance change de nature : ce n'est plus un
    // delai de paiement, c'est un impaye. La couleur le dit sans un mot.
    final late = ageInDays >= 30;

    return InkWell(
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
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: _clientWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    balance.customerName ?? context.l10n.finCustomerUnknown,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: balance.customerName == null
                          ? WoussonColors.textMuted
                          : null,
                    ),
                  ),
                  if (sale?.customerPhone != null)
                    Text(
                      sale!.customerPhone!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: _amountWidth,
              child: Text(
                // Montants nus : la devise est en tete de tableau. La
                // repeter a chaque cellule mangerait la largeur de trois
                // chiffres par ligne.
                _plain(balance.paidAmount, balance.currency),
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
            ),
            SizedBox(
              width: _amountWidth,
              child: Text(
                _plain(balance.outstanding, balance.currency),
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: WoussonColors.redAccent,
                ),
              ),
            ),
            SizedBox(
              width: _ageWidth,
              child: Text(
                // L'AGE, PAS LA DATE. « 47 jours » dit tout de suite s'il
                // faut relancer ; une date oblige a compter de tete.
                ageInDays == 0
                    ? context.l10n.finToday
                    : ageInDays > 1
                    ? context.l10n.finDaysMany(ageInDays)
                    : context.l10n.finDayOne,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: late
                      ? WoussonColors.redAccent
                      : WoussonColors.textMuted,
                ),
              ),
            ),
            SizedBox(
              width: _actionWidth,
              child: sale?.contactId == null
                  ? null
                  : ReminderButton(contactId: sale!.contactId!, compact: true),
            ),
          ],
        ),
      ),
    );
  }
}
