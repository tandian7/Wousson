import 'package:flutter/material.dart';

import '../models/measurement_unit.dart';

/// Choix d'une unite de mesure.
///
/// LA QUANTITE SE SAISIT, L'UNITE SE CHOISIT. Les deux etaient confondues
/// dans un seul libelle -- « Quantite (kg) » -- ce qui rendait l'unite
/// invisible et non modifiable. Un champ pour le nombre, une liste pour
/// l'unite : ce sont deux informations differentes, elles se donnent
/// separement.
///
/// PROPOSE, N'IMPOSE PAS. La liste vient de [MeasurementUnit], mais la base
/// accepte n'importe quel texte : une valeur existante hors liste reste
/// selectionnee et selectionnable plutot que d'etre remplacee en silence.
class WoussonUnitField extends StatelessWidget {
  const WoussonUnitField({
    required this.value,
    required this.onChanged,
    this.label = 'Unite',
    this.enabled = true,
    super.key,
  });

  /// Unite courante, telle qu'elle sera ecrite en base.
  final String value;

  final ValueChanged<String> onChanged;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final options = MeasurementUnit.optionsWith(value);

    return DropdownButtonFormField<String>(
      initialValue: options.contains(value) ? value : options.first,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: <DropdownMenuItem<String>>[
        for (final option in options)
          DropdownMenuItem<String>(
            value: option,
            child: Text(
              MeasurementUnit.labelFor(option),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: enabled
          ? (chosen) {
              if (chosen != null) onChanged(chosen);
            }
          : null,
    );
  }
}
