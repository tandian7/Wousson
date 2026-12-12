import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/l10n.dart';
import '../../features/livestock/domain/livestock_event.dart'
    show productionDay;

/// Le plancher du calendrier, et rien d'autre.
///
/// `showDatePicker` EXIGE UNE PREMIERE DATE : il n'existe pas de calendrier
/// sans debut. Ce n'est pas une regle metier, le serveur n'en tient plus,
/// voir ADR-015, mais la borne d'un widget, posee assez loin pour qu'aucun
/// cahier de ferme ne la rencontre.
final DateTime woussonCalendarFloor = DateTime(2000);

/// Le calendrier d'une saisie. Le seul chemin vers `showDatePicker`.
///
/// LE CHAMP QUI AVAIT LA MAIN LA RENDAIT AVANT D'OUVRIR. Sinon le
/// calendrier, en se fermant, la lui rendait : sur le Web, le clic suivant
/// dans un autre champ servait a la lui reprendre, et il fallait cliquer
/// deux fois pour saisir.
Future<DateTime?> showWoussonDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? errorInvalidText,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate,
    lastDate: lastDate,
    errorInvalidText: errorInvalidText,
  );
}

/// Le jour d'une saisie.
///
/// UNE SAISIE PORTE LA DATE DE CE QU'ELLE DECRIT, pas celle du moment ou on
/// la tape. Une vente du samedi enregistree le lundi reste une vente du
/// samedi : sans ce champ, la marge du samedi serait fausse et celle du
/// lundi aussi.
class WoussonDateField extends StatelessWidget {
  const WoussonDateField({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onPicked,
    super.key,
  });

  final String label;
  final DateTime value;
  final bool enabled;
  final ValueChanged<DateTime> onPicked;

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
              color: WoussonColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final picked = await showWoussonDatePicker(
      context: context,
      initialDate: value,
      // AUCUNE LIMITE VERS LE PASSE : une ferme arrive avec le cahier
      // qu'elle tient, et il ne commence pas il y a trois mois.
      firstDate: woussonCalendarFloor,
      // JAMAIS DEMAIN. On enregistre ce qui a eu lieu ; une date future
      // ferait apparaitre une vente dans un mois qui n'a pas commence.
      // Le declencheur `enforce_not_in_future` refuse la meme chose.
      lastDate: productionDay(DateTime.now()),
      errorInvalidText: context.l10n.dateInFutureRefused,
    );
    if (picked != null) onPicked(productionDay(picked));
  }
}
