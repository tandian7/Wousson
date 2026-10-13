import 'package:flutter/foundation.dart';

import '../../../core/i18n/l10n.dart';

/// Une carte de l'accueil du responsable (ADR-035).
///
/// [wireName] est ce que la base garde : le renommer perdrait le choix de
/// chacun. [wideSpan] et [mediumSpan] sont les colonnes qu'elle occupe sur
/// une grille de quatre et de deux.
enum HomeCard {
  eggs('eggs'),
  laying('laying'),
  headcount('headcount'),
  margin('margin'),
  production('production', wideSpan: 2, mediumSpan: 2),
  finance('finance'),
  watch('watch'),
  trayCost('tray_cost'),
  activity('activity', wideSpan: 3);

  const HomeCard(this.wireName, {this.wideSpan = 1, this.mediumSpan = 1});

  final String wireName;
  final int wideSpan;
  final int mediumSpan;

  String labelIn(AppLocalizations l) => switch (this) {
    HomeCard.eggs => l.homeCardEggs,
    HomeCard.laying => l.homeCardLaying,
    HomeCard.headcount => l.homeCardHeadcount,
    HomeCard.margin => l.homeCardMargin,
    HomeCard.production => l.homeCardProduction,
    HomeCard.finance => l.homeCardFinance,
    HomeCard.watch => l.homeCardWatch,
    HomeCard.trayCost => l.homeCardTrayCost,
    HomeCard.activity => l.homeCardActivity,
  };

  static HomeCard? tryFromWire(String value) =>
      values.where((c) => c.wireName == value).firstOrNull;
}

/// L'ordre des cartes et celles qui sont masquees.
@immutable
class HomeLayout {
  const HomeLayout({required this.order, this.hidden = const <HomeCard>{}});

  /// L'accueil tel qu'il etait avant d'etre personnalisable.
  static const HomeLayout standard = HomeLayout(order: HomeCard.values);

  /// Lit la ligne de la base.
  ///
  /// Une carte inconnue est ignoree ; une carte absente s'ajoute a la fin,
  /// visible. Une carte nouvelle apparait donc sans qu'on la cherche.
  factory HomeLayout.fromRow(Map<String, dynamic> row) {
    final stored = <HomeCard>[
      for (final name in (row['card_order'] as List<dynamic>? ?? const []))
        ?HomeCard.tryFromWire(name as String),
    ];
    final order = <HomeCard>[
      ...stored.toSet(),
      for (final card in HomeCard.values)
        if (!stored.contains(card)) card,
    ];
    return HomeLayout(
      order: order,
      hidden: <HomeCard>{
        for (final name in (row['hidden_cards'] as List<dynamic>? ?? const []))
          ?HomeCard.tryFromWire(name as String),
      },
    );
  }

  /// Toutes les cartes, dans l'ordre choisi.
  final List<HomeCard> order;
  final Set<HomeCard> hidden;

  /// Les cartes a afficher, dans l'ordre.
  List<HomeCard> get visible => <HomeCard>[
    for (final card in order)
      if (!hidden.contains(card)) card,
  ];

  @override
  bool operator ==(Object other) =>
      other is HomeLayout &&
      listEquals(other.order, order) &&
      setEquals(other.hidden, hidden);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(order), Object.hashAllUnordered(hidden));
}

/// Range [cards] en lignes de [columns] colonnes, dans l'ordre.
///
/// Une carte qui ne tient plus dans la ligne commence la suivante. La
/// largeur d'une carte plus grande que la grille est ramenee a la grille.
List<List<({HomeCard card, int span})>> packHomeRows(
  List<HomeCard> cards, {
  required int columns,
  required int Function(HomeCard) spanOf,
}) {
  final rows = <List<({HomeCard card, int span})>>[];
  var current = <({HomeCard card, int span})>[];
  var used = 0;

  for (final card in cards) {
    final span = spanOf(card).clamp(1, columns);
    if (used + span > columns && current.isNotEmpty) {
      rows.add(current);
      current = <({HomeCard card, int span})>[];
      used = 0;
    }
    current.add((card: card, span: span));
    used += span;
  }
  if (current.isNotEmpty) rows.add(current);
  return rows;
}
