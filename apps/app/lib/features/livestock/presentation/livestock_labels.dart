import '../../../core/i18n/l10n.dart';
import '../domain/livestock_event.dart';

/// Le nom d'un mouvement de cheptel, tel qu'une liste l'affiche.
///
/// UNE SEULE ECRITURE pour l'ecran Effectif et la feuille des mouvements :
/// « Mise en place » et « Arrivage » ne doivent pas s'appeler autrement
/// d'un ecran a l'autre.
String eventLabel(LivestockEvent event, AppLocalizations l) =>
    switch (event.type) {
      LivestockEventType.arrival =>
        event.isInitial ? l.lsEvInitial : l.lsEvArrival,
      LivestockEventType.mortality => l.lsEvMortality,
      LivestockEventType.culling => l.lsEvCulling,
      LivestockEventType.transferIn => l.lsEvTransferIn,
      LivestockEventType.transferOut => l.lsEvTransferOut,
      LivestockEventType.layingStartOut ||
      LivestockEventType.layingStartIn => l.lsEvLayingStart,
    };
