import 'package:flutter/foundation.dart';

import 'livestock_category.dart';

/// Nature d'un mouvement de cheptel.
///
/// Miroir de l'enum PostgreSQL `flock_event_type`. Les `wireName`
/// correspondent exactement : une divergence produirait un evenement
/// refuse a l'ecriture, sur le terrain, apres coup.
///
/// L'enum PostgreSQL garde son nom historique : il decrit la NATURE d'un
/// mouvement, pas l'objet qui le porte. Le renommer aurait casse les
/// colonnes qui le referencent sans rien clarifier.
///
/// LE SENS DE CHAQUE TYPE N'EST PAS ICI, ET C'EST VOLONTAIRE. Savoir
/// qu'une mortalite retranche et qu'un arrivage ajoute est la regle du
/// calcul d'effectif ; elle vit dans la vue `farm_populations`, une seule
/// fois. Voir ADR-008 et ADR-009.
enum LivestockEventType {
  /// Arrivage, y compris la mise en place initiale du cheptel.
  arrival('arrival'),

  /// Mortalite.
  mortality('mortality'),

  /// Reforme : la poule quitte l'exploitation pour la vente.
  culling('culling'),

  /// Entree par transfert depuis une autre ferme.
  transferIn('transfer_in'),

  /// Sortie par transfert vers une autre ferme.
  transferOut('transfer_out'),

  /// Mise en ponte, cote poussins. Ecrit avec [layingStartIn] par
  /// `record_laying_start`.
  layingStartOut('laying_start_out'),

  /// Mise en ponte, cote pondeuses.
  layingStartIn('laying_start_in');

  const LivestockEventType(this.wireName);

  final String wireName;

  /// Le mouvement fait-il entrer des betes dans sa categorie ?
  ///
  /// Affichage seulement. L'effectif se calcule dans la vue
  /// `farm_populations`, qui n'a pas de jumelle ici.
  bool get isEntry =>
      this == arrival || this == transferIn || this == layingStartIn;

  static LivestockEventType fromWire(String value) => values.firstWhere(
    (type) => type.wireName == value,
    orElse: () =>
        throw ArgumentError.value(value, 'value', 'type d’événement inconnu'),
  );
}

/// Un mouvement de cheptel, rattache a une FERME.
///
/// Ni lot ni batiment : la ferme est l'unite de gestion (ADR-009).
///
/// Seul l'arrivage se corrige ou s'annule, par le serveur (ADR-037).
@immutable
class LivestockEvent {
  const LivestockEvent({
    required this.id,
    required this.organizationId,
    required this.farmId,
    required this.category,
    required this.type,
    required this.quantity,
    required this.occurredOn,
    required this.operationId,
    this.isInitial = false,
    this.breed,
    this.hatchDate,
    this.notes,
    this.cancelledAt,
  }) : assert(
         quantity > 0,
         'un événement porte une quantité strictement positive',
       );

  factory LivestockEvent.fromRow(Map<String, dynamic> row) => LivestockEvent(
    id: row['id'] as String,
    organizationId: row['organization_id'] as String,
    farmId: row['farm_id'] as String,
    category: LivestockCategory.fromWire(row['category'] as String),
    type: LivestockEventType.fromWire(row['event_type'] as String),
    quantity: (row['quantity'] as num).toInt(),
    occurredOn: DateTime.parse(row['occurred_on'] as String),
    operationId: row['operation_id'] as String,
    isInitial: row['is_initial'] as bool? ?? false,
    breed: row['breed'] as String?,
    hatchDate: row['hatch_date'] == null
        ? null
        : DateTime.parse(row['hatch_date'] as String),
    notes: row['notes'] as String?,
    cancelledAt: row['cancelled_at'] == null
        ? null
        : DateTime.parse(row['cancelled_at'] as String),
  );

  final String id;
  final String organizationId;
  final String farmId;

  /// Sans valeur par defaut, en base comme ici.
  final LivestockCategory category;

  final LivestockEventType type;

  /// Toujours positive. C'est le TYPE qui porte le sens, pas le signe de la
  /// quantite : « moins trois mortalites » n'aurait aucun sens, et une
  /// saisie negative passerait inapercue.
  final int quantity;

  /// Journee de l'evenement, distincte de l'horodatage d'enregistrement.
  final DateTime occurredOn;

  /// Cle d'idempotence, generee avant l'appel.
  ///
  /// Le reseau peut couper APRES que le serveur a ecrit mais AVANT que la
  /// reponse arrive. L'utilisateur reessaie, et sans cette cle il creerait
  /// un doublon. La contrainte d'unicite le refuse a la place.
  final String operationId;

  /// Mise en place initiale du cheptel. Ne vaut que pour un arrivage.
  final bool isInitial;

  /// Race des poules de cet arrivage. Nulle pour tout autre type.
  final String? breed;

  /// Eclosion des poules de cet arrivage. Nulle pour tout autre type.
  ///
  /// C'EST ELLE QUI DONNE L'AGE DU CHEPTEL, et l'age est ce qui rend un
  /// taux de ponte interpretable : 60 % a 25 semaines est faible, a 75
  /// semaines c'est normal.
  final DateTime? hatchDate;

  final String? notes;

  /// Arrivage annule : affiche barre, il ne compte plus (ADR-037).
  final DateTime? cancelledAt;

  bool get isCancelled => cancelledAt != null;

  /// Charge utile envoyee a PostgREST.
  Map<String, Object?> toPayload() => <String, Object?>{
    'organization_id': organizationId,
    'farm_id': farmId,
    'category': category.wireName,
    'event_type': type.wireName,
    'quantity': quantity,
    'occurred_on': asDate(occurredOn),
    'is_initial': isInitial,
    'operation_id': operationId,
    if (breed != null) 'breed': breed,
    if (hatchDate != null) 'hatch_date': asDate(hatchDate!),
    if (notes != null) 'notes': notes,
  };
}

/// Format `date` de PostgreSQL. Sans heure ni fuseau : la journee de
/// production ne depend pas de l'heure a laquelle on a saisi.
String asDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Ramene une date a sa seule journee.
DateTime productionDay(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day);
