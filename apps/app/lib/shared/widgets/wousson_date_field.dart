import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../features/livestock/domain/livestock_event.dart'
    show productionDay;

/// Le jour d'une saisie.
///
/// UNE SAISIE PORTE LA DATE DE CE QU'ELLE DECRIT, pas celle du moment ou on
/// la tape. Une vente du samedi enregistree le lundi reste une vente du
/// samedi : sans ce champ, la marge du samedi serait fausse et celle du
/// lundi aussi.
///
/// LA FENETRE SE PASSE EN PARAMETRE. Elle vient du reglage de
/// l'organisation, lu par `backfillDaysProvider` : elle ne releve pas de ce
/// widget, qui ne fait que l'appliquer.
class WoussonDateField extends StatelessWidget {
  const WoussonDateField({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onPicked,
    required this.earliest,
    super.key,
  });

  final String label;
  final DateTime value;
  final bool enabled;
  final ValueChanged<DateTime> onPicked;

  /// Le jour le plus ancien acceptable.
  final DateTime earliest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: enabled ? () => _pick(context) : null,
      borderRadius: WoussonRadius.controlBorder,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
            Text(
              '${value.day.toString().padLeft(2, '0')}/'
              '${value.month.toString().padLeft(2, '0')}/${value.year}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.bluePrimary,
              ),
            ),
            const SizedBox(width: WoussonSpacing.sm),
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: WoussonColors.blueLight,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: earliest,
      // JAMAIS DEMAIN. On enregistre ce qui a eu lieu ; une date future
      // ferait apparaitre une vente dans un mois qui n'a pas commence.
      lastDate: productionDay(DateTime.now()),
    );
    if (picked != null) onPicked(productionDay(picked));
  }
}

/// Le premier jour qu'une saisie peut porter.
///
/// LA MEME REGLE QUE `app.assert_within_backfill_window`, cote serveur, et
/// c'est voulu : un calendrier qui proposerait une date que le declencheur
/// refuse ferait echouer la saisie apres que l'agent a tout tape.
///
/// `- 1` : la fenetre COMPTE aujourd'hui. Sept jours signifie « cette
/// journee et les six precedentes », pas huit dates ouvertes.
///
/// `from` n'existe que pour les tests : sans lui, la regle ne se verifie
/// qu'en la reecrivant, et une reecriture ne prouve rien du code reel.
DateTime backfillEarliestDay(int backfillDays, {DateTime? from}) =>
    productionDay(
      from ?? DateTime.now(),
    ).subtract(Duration(days: backfillDays - 1));
