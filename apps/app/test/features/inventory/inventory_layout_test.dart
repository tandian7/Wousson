import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_colors.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/inventory/data/inventory_repository.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';
import 'package:wousson/features/inventory/presentation/inventory_screen.dart';
import 'package:wousson/features/inventory/presentation/item_detail_panel.dart';
import 'package:wousson/features/inventory/presentation/stock_pagination.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_card.dart';
import 'package:wousson/shared/widgets/wousson_counter.dart';

/// La densite de l'ecran Stocks, et ce qu'il ne perd pas en chemin.
///
/// CE TEST EXISTE PARCE QUE LA DENSITE SE PERD SANS BRUIT. Une carte par
/// article passait la revue de code, elle est jolie sur trois references
/// et inutilisable sur cinquante. Rien dans la compilation ne dit qu'un
/// ecran ne montre plus que quatre lignes.
/// Hauteur a partir de laquelle un texte a forcement passe a la ligne.
/// La police de test rend chaque glyphe dans un carre du corps demande.
const double _twoLines = 24;

void main() {
  InventoryItem item(
    String id,
    String name, {
    InventoryCategory category = InventoryCategory.feed,
    String unit = 'kg',
    double? threshold,
  }) => InventoryItem(
    id: id,
    organizationId: 'org',
    farmId: 'farm-1',
    name: name,
    category: category,
    unit: unit,
    reorderThreshold: threshold,
  );

  StockLine line(InventoryItem i, double? quantity) => StockLine(
    item: i,
    level: quantity == null
        ? null
        : InventoryLevel(itemId: i.id, quantity: quantity),
  );

  final son = item('i-1', 'Son de ble', threshold: 20);
  final mais = item('i-2', 'Mais', threshold: 600);
  final eau = item(
    'i-3',
    'Eau',
    unit: 'litre',
    category: InventoryCategory.other,
    threshold: 50,
  );

  final lines = <StockLine>[line(son, -30), line(mais, -30), line(eau, 120)];

  final movement = InventoryMovement(
    id: 'm-1',
    organizationId: 'org',
    farmId: 'farm-1',
    itemId: son.id,
    type: InventoryMovementType.loss,
    quantity: 50,
    occurredOn: DateTime.utc(2026, 9, 2),
    operationId: 'op-1',
    createdAt: DateTime(2026, 9, 2, 10, 30),
    createdBy: 'u-2',
  );

  Future<void> pumpAt(
    WidgetTester tester,
    Size size, {
    List<StockLine>? stock,
    List<InventoryMovement>? movements,
    // Le gestionnaire ferme, pas le responsable : c'est lui qui tient les
    // stocks. Voir `permissions.dart`.
    OrgRole role = OrgRole.farmOperator,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(
            FakeInventoryRepository(
              stockLines: stock ?? lines,
              movementsList: movements ?? <InventoryMovement>[movement],
              // L'historique de la page ne lit que ce qu'un test lui donne :
              // sans cela, chaque nom d'article s'afficherait deux fois.
              historyList: movements ?? const <InventoryMovement>[],
              names: const <String, String>{'u-2': 'Mamadou Bah'},
            ),
          ),
          currentFarmIdProvider.overrideWith(StubCurrentFarm.new),
          farmPopulationProvider.overrideWith(
            (ref, farmId) async => FarmPopulation(farmId: farmId, layers: 500),
          ),
          userContextProvider.overrideWith(
            (ref) async => UserContext(
              userId: 'u',
              isPlatformAdmin: false,
              organizationId: 'org',
              organizationName: 'Ferme test',
              role: role,
              duties: role == OrgRole.farmOperator
                  ? MemberDuty.values.toSet()
                  : const <MemberDuty>{},
              status: MemberStatus.active,
              farmIds: const <String>{'farm-1'},
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const InventoryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sur grand écran, une ligne par article et des colonnes', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1400, 900));

    // Le bouton d'ajout est en haut du bloc, a cote de son titre.
    expect(find.widgetWithText(FilledButton, 'Article'), findsOneWidget);

    expect(find.text('Stock actuel'), findsOneWidget);
    expect(find.text('Seuil d’alerte'), findsOneWidget);

    // AUCUN EN-TETE NE PASSE A LA LIGNE. Un en-tete coupe en deux
    // grandissait la bande entiere et decalait la colonne d'une
    // demi-hauteur.
    //
    // « Categorie » et « Etat » nomment aussi les listes de filtres, et un
    // finder sur le texte ne saurait pas lequel des deux il mesure.
    for (final header in <String>['Seuil d’alerte', 'Stock actuel']) {
      expect(
        tester.getSize(find.text(header)).height,
        lessThan(_twoLines),
        reason: header,
      );
    }

    expect(find.text('Son de ble'), findsOneWidget);
    expect(find.text('Mais'), findsOneWidget);
    expect(find.text('Eau'), findsOneWidget);

    // Entree et Sortie sur chaque ligne ; a cette largeur, en icones.
    expect(find.byTooltip('Entrée'), findsNWidgets(3));
    expect(find.byTooltip('Sortie'), findsNWidgets(3));
    // « + Sortie » d'aliment reste en tete de l'historique.
    expect(find.widgetWithText(OutlinedButton, 'Sortie'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('une ligne reste dense et cliquable', (tester) async {
    final many = <StockLine>[
      for (var i = 0; i < 30; i++)
        line(item('i-$i', 'Article ${i.toString().padLeft(2, '0')}'), 40),
    ];
    await pumpAt(tester, const Size(1400, 900), stock: many);

    // LE PAS DE LA LISTE, separateur compris. Il ne descend pas sous la
    // cible tactile, on saisit debout, et il ne monte pas au-dessus
    // de 64 : c'est ce plafond qui separe une liste dense d'une pile de
    // cartes.
    final pitch =
        tester.getTopLeft(find.text('Article 01')).dy -
        tester.getTopLeft(find.text('Article 00')).dy;
    expect(pitch, greaterThanOrEqualTo(WoussonTheme.minimumTouchTarget));
    expect(pitch, lessThanOrEqualTo(64));

    expect(find.text('Affichage de 1 à 10 sur 30 articles'), findsOneWidget);
    expect(find.text('Article 09'), findsOneWidget);
    expect(find.text('Article 10'), findsNothing);
  });

  testWidgets('la pagination change de page sans toucher aux filtres', (
    tester,
  ) async {
    final many = <StockLine>[
      for (var i = 0; i < 30; i++)
        line(item('i-$i', 'Article ${i.toString().padLeft(2, '0')}'), 40),
    ];
    await pumpAt(tester, const Size(1400, 900), stock: many);

    expect(find.text('1 / 3'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Page suivante'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Page suivante'));
    await tester.pumpAndSettle();

    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('Affichage de 11 à 20 sur 30 articles'), findsOneWidget);
    expect(find.text('Article 00'), findsNothing);
    expect(find.text('Article 10'), findsOneWidget);
  });

  testWidgets('le tri par stock range le plus bas en tête', (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    await tester.tap(find.text('Stock actuel'));
    await tester.pumpAndSettle();

    // -30 avant 120 : le tri porte sur le niveau, pas sur le libelle.
    expect(
      tester.getTopLeft(find.text('Son de ble')).dy,
      lessThan(tester.getTopLeft(find.text('Eau')).dy),
    );

    await tester.tap(find.text('Stock actuel'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Eau')).dy,
      lessThan(tester.getTopLeft(find.text('Son de ble')).dy),
    );
  });

  testWidgets('sur téléphone, le nom, le stock, l’unité et l’état restent', (
    tester,
  ) async {
    await pumpAt(tester, const Size(360, 800));

    expect(find.text('Son de ble'), findsOneWidget);
    expect(find.text('Eau'), findsOneWidget);

    // Le nombre et son unite sont dans le meme Text.rich : sans l unite,
    // « 120 » ne dit pas si la ferme a de quoi tenir.
    expect(find.textContaining('120', findRichText: true), findsOneWidget);
    expect(find.textContaining('litres', findRichText: true), findsOneWidget);

    expect(find.text('Sous le seuil'), findsNWidgets(2));
    expect(find.text('Normal'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('la recherche réduit la liste sans toucher au stock', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1400, 900));

    await tester.enterText(find.byType(TextField).first, 'eau');
    await tester.pumpAndSettle();

    expect(find.text('Eau'), findsOneWidget);
    expect(find.text('Son de ble'), findsNothing);
    expect(find.text('Mais'), findsNothing);
    expect(find.text('Affichage de 1 à 1 sur 1 article'), findsOneWidget);
  });

  testWidgets('le commutateur ne garde que ce qui manque', (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('Son de ble'), findsOneWidget);
    expect(find.text('Mais'), findsOneWidget);
    expect(find.text('Eau'), findsNothing);
  });

  testWidgets('sur téléphone, les filtres passent derriere un bouton', (
    tester,
  ) async {
    await pumpAt(tester, const Size(360, 800));

    // La recherche garde la ligne ; le reste n'y tiendrait pas. Et le
    // commutateur disparait : la liste « Etat » dit deja la meme chose.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is TextField && w.decoration?.hintText == 'Rechercher un article',
      ),
      findsOneWidget,
    );
    expect(find.byType(Switch), findsNothing);
    expect(
      find.byType(DropdownButtonFormField<InventoryCategory?>),
      findsNothing,
    );

    await tester.tap(find.byTooltip('Filtrer'));
    await tester.pumpAndSettle();

    expect(find.text('Filtrer les articles'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Sous le seuil'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Voir les articles'));
    await tester.pumpAndSettle();

    expect(find.text('Son de ble'), findsOneWidget);
    expect(find.text('Mais'), findsOneWidget);
    expect(find.text('Eau'), findsNothing);

    // Le bouton porte le compte : une liste filtree ne doit pas se
    // confondre avec une liste vide.
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('1')),
      findsOneWidget,
    );
  });

  testWidgets('sur grand écran, les filtres restent à plat', (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    expect(find.byTooltip('Filtrer'), findsNothing);
    expect(find.byType(Switch), findsOneWidget);
  });

  testWidgets('le détail d’un article porte la saisie et l’historique', (
    tester,
  ) async {
    await pumpAt(
      tester,
      const Size(1400, 900),
      movements: <InventoryMovement>[movement],
    );

    // Le nom figure aussi dans l'historique de la ferme : la ligne d'abord.
    await tester.tap(find.text('Son de ble').first);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Entrée'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Sortie'), findsOneWidget);

    expect(find.text('Article sélectionné'), findsOneWidget);
    expect(find.text('Informations'), findsOneWidget);
    expect(find.text('Historique des mouvements'), findsOneWidget);

    // L'heure vient de `created_at`, pas de la date nue du mouvement.
    expect(find.text('02/09/2026 10:30'), findsOneWidget);
    expect(find.text('02/09/2026'), findsOneWidget);
    expect(find.text('−50 kg'), findsOneWidget);
    expect(find.text('Mamadou Bah'), findsOneWidget);

    // UNE LIGNE D'HISTORIQUE TIENT SUR UNE LIGNE. La date repliee en deux
    // faisait grandir la rangee, et le type, centre par defaut, passait
    // sous la date au lieu d'etre a cote.
    final date = find.text('02/09/2026');
    expect(tester.getSize(date).height, lessThan(_twoLines));

    final top = tester.getTopLeft(date).dy;
    expect(tester.getTopLeft(find.text('−50 kg')).dy, top);
    expect(tester.getTopLeft(find.text('Mamadou Bah')).dy, top);

    // Les six colonnes : motif et origine se lisent sur la ligne.
    expect(find.text('Perte'), findsOneWidget);
    expect(find.text('Manuel'), findsOneWidget);

    // Corriger et annuler vivent dans le detail du mouvement (ADR-036).
    await tester.ensureVisible(find.text('−50 kg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('−50 kg'));
    await tester.pumpAndSettle();
    expect(find.text('Détail du mouvement'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Corriger'), findsOneWidget);
    expect(
      find.widgetWithText(OutlinedButton, 'Annuler le mouvement'),
      findsOneWidget,
    );
  });

  testWidgets('un article sans mouvement le dit', (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    await tester.tap(find.text('Mais'));
    await tester.pumpAndSettle();

    expect(find.text('Aucun mouvement sur cet article.'), findsOneWidget);
  });

  // --- La page Stocks reunie (ADR-034) -------------------------------

  final today = DateTime.now();
  InventoryMovement exit(String id, InventoryMovementType type, int daysAgo) =>
      InventoryMovement(
        id: id,
        organizationId: 'org',
        farmId: 'farm-1',
        itemId: son.id,
        type: type,
        quantity: 12,
        occurredOn: DateTime(today.year, today.month, today.day - daysAgo),
        operationId: 'op-$id',
      );

  testWidgets('trois indicateurs en haut de la page', (tester) async {
    await pumpAt(
      tester,
      const Size(1400, 900),
      movements: <InventoryMovement>[
        exit('e1', InventoryMovementType.consumption, 0),
        exit('e2', InventoryMovementType.loss, 3),
        // Hors des sept jours : ne compte pas dans « recentes ».
        exit('e3', InventoryMovementType.consumption, 20),
      ],
    );

    Finder tile(String label) =>
        find.ancestor(of: find.text(label), matching: find.byType(WoussonCard));

    // Trois articles ; Son de ble et Mais sous leur seuil ; deux sorties
    // sur les sept derniers jours.
    for (final (label, value) in <(String, String)>[
      ('Articles', '3'),
      ('Alertes de stock', '2'),
      ('Sorties sur 7 jours', '2'),
    ]) {
      expect(
        find.descendant(of: tile(label), matching: find.text(value)),
        findsOneWidget,
        reason: label,
      );
    }
  });

  testWidgets('sur grand écran, les deux blocs sont côte à côte', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1400, 900));

    final inventory = tester.getRect(
      find.ancestor(
        of: find.text('Son de ble'),
        matching: find.byType(StockCard),
      ),
    );
    final panel = tester.getRect(find.byType(StockSidePanel));

    // Les deux cartes alignees en haut, le panneau a droite et plus etroit.
    expect(panel.top, inventory.top);
    expect(panel.left, greaterThan(inventory.right));
    expect(panel.width / (panel.width + inventory.width), closeTo(0.38, 0.02));

    // « + Article » est en tete de page, au-dessus des deux cartes.
    expect(
      tester.getRect(find.widgetWithText(FilledButton, 'Article')).bottom,
      lessThan(inventory.top),
    );
    expect(find.text('Gestion des stocks, entrées et sorties'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sur téléphone, l’historique passe sous l’inventaire', (
    tester,
  ) async {
    await pumpAt(tester, const Size(360, 800));

    await tester.scrollUntilVisible(
      find.text('Historique des mouvements'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.getRect(find.text('Historique des mouvements')).top,
      greaterThan(tester.getRect(find.text('Eau')).bottom),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('une sortie se lit en rouge, avec un signe moins', (
    tester,
  ) async {
    await pumpAt(
      tester,
      const Size(1400, 900),
      movements: <InventoryMovement>[
        exit('e1', InventoryMovementType.consumption, 0),
        exit('e2', InventoryMovementType.loss, 1),
      ],
    );

    expect(find.text('Consommation'), findsOneWidget);
    expect(find.text('Perte'), findsOneWidget);

    final quantities = tester
        .widgetList<Text>(find.text('−12 kg'))
        .toList(growable: false);
    expect(quantities, hasLength(2));

    for (final quantity in quantities) {
      expect(quantity.style?.color, WoussonColors.redAccent);
    }
  });

  testWidgets('le sens filtre l’historique, entrées comprises', (tester) async {
    final entree = InventoryMovement(
      id: 'in-1',
      organizationId: 'org',
      farmId: 'farm-1',
      itemId: son.id,
      type: InventoryMovementType.adjustmentIn,
      quantity: 7,
      occurredOn: DateTime(today.year, today.month, today.day),
      operationId: 'op-in-1',
      notes: 'sac retrouvé',
    );
    await pumpAt(
      tester,
      const Size(1400, 900),
      movements: <InventoryMovement>[
        exit('e1', InventoryMovementType.consumption, 0),
        entree,
      ],
    );

    // Tous : l'entree et la sortie.
    expect(find.text('+7 kg'), findsOneWidget);
    expect(find.text('−12 kg'), findsOneWidget);

    await tester.tap(find.text('Sorties'));
    await tester.pumpAndSettle();
    expect(find.text('+7 kg'), findsNothing);
    expect(find.text('−12 kg'), findsOneWidget);

    await tester.tap(find.text('Entrées'));
    await tester.pumpAndSettle();
    expect(find.text('+7 kg'), findsOneWidget);
    expect(find.text('−12 kg'), findsNothing);
  });

  testWidgets('choisir un article filtre l’historique, et on revient à tous', (
    tester,
  ) async {
    final autre = InventoryMovement(
      id: 'mais-1',
      organizationId: 'org',
      farmId: 'farm-1',
      itemId: mais.id,
      type: InventoryMovementType.consumption,
      quantity: 3,
      occurredOn: DateTime(today.year, today.month, today.day),
      operationId: 'op-mais-1',
    );
    await pumpAt(
      tester,
      const Size(1400, 900),
      movements: <InventoryMovement>[
        exit('e1', InventoryMovementType.consumption, 0),
        autre,
      ],
    );
    // Sans article choisi, l'historique de toute la ferme.
    expect(find.text('Tous les articles'), findsNothing);
    expect(find.text('Article sélectionné'), findsNothing);

    await tester.tap(find.text('Mais').first);
    await tester.pumpAndSettle();

    expect(find.text('Article sélectionné'), findsOneWidget);
    expect(find.text('−3 kg'), findsOneWidget);
    expect(find.text('−12 kg'), findsNothing);

    await tester.tap(find.text('Tous les articles'));
    await tester.pumpAndSettle();
    expect(find.text('Article sélectionné'), findsNothing);
    expect(find.text('−12 kg'), findsOneWidget);
    expect(find.text('−3 kg'), findsOneWidget);
  });

  testWidgets('une sortie au-delà du stock est refusée avant l’envoi', (
    tester,
  ) async {
    final sac = item('i-9', 'Ponte', threshold: 5);
    await pumpAt(
      tester,
      const Size(1400, 900),
      stock: <StockLine>[line(sac, 40)],
      movements: const <InventoryMovement>[],
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'Sortie'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choisir l’aliment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ponte').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byType(WoussonCounter),
        matching: find.byType(TextField),
      ),
      '50',
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'La quantité demandée (50 kg) dépasse le stock disponible (40 kg).',
      ),
      findsOneWidget,
    );
    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Enregistrer'),
    );
    expect(save.onPressed, isNull);
  });

  testWidgets('la ligne choisie se distingue des autres', (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    Finder frame(String name) => find.ancestor(
      of: find.text(name),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color ==
                WoussonColors.blueLightest,
      ),
    );

    expect(frame('Son de ble'), findsNothing);
    await tester.tap(find.text('Son de ble'));
    await tester.pumpAndSettle();
    expect(frame('Son de ble'), findsOneWidget);
    expect(frame('Eau'), findsNothing);
  });

  testWidgets('Entrée sur une ligne ouvre l’entrée de cet article', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1400, 900));

    await tester.tap(find.byTooltip('Entrée').first);
    await tester.pumpAndSettle();
    expect(find.text('Entrée de stock'), findsOneWidget);
  });

  testWidgets('sur très grand écran, Entrée et Sortie gardent leur libellé', (
    tester,
  ) async {
    await pumpAt(tester, const Size(2000, 1000));

    expect(find.widgetWithText(FilledButton, 'Entrée'), findsNWidgets(3));
    expect(find.widgetWithText(OutlinedButton, 'Sortie'), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sur téléphone, choisir un article déroule son détail', (
    tester,
  ) async {
    await pumpAt(tester, const Size(360, 800));

    await tester.tap(find.text('Eau'));
    await tester.pumpAndSettle();

    expect(find.text('Article sélectionné'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Entrée'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le responsable lit les stocks sans pouvoir les ecrire', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1400, 900), role: OrgRole.farmManager);

    expect(find.text('Son de ble'), findsOneWidget);

    // Ni creation, ni sortie, ni raccourci de mouvement : le bloc
    // `inventory` ne lui appartient pas, et PostgreSQL le refuserait.
    expect(find.widgetWithText(FilledButton, 'Article'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Sortie'), findsNothing);
    expect(find.byTooltip('Entrée'), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);

    await tester.tap(find.text('Son de ble'));
    await tester.pumpAndSettle();

    expect(find.text('Informations'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Entrée'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Sortie'), findsNothing);
  });
}

/// Ferme courante figee : l'ecran est garde par `CurrentFarmGuard`.
class StubCurrentFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}

/// Depot sans reseau. Contrairement au faux de `feed_movements_test.dart`,
/// celui-ci honore `itemId` : c'est ce filtre que le detail d'un article
/// envoie au serveur.
class FakeInventoryRepository implements InventoryRepository {
  FakeInventoryRepository({
    required this.stockLines,
    required this.movementsList,
    this.historyList = const <InventoryMovement>[],
    this.names = const <String, String>{},
  });

  final List<StockLine> stockLines;
  final List<InventoryMovement> movementsList;
  final List<InventoryMovement> historyList;
  final Map<String, String> names;

  @override
  Future<List<StockLine>> stock(
    String farmId, {
    InventoryCategory? category,
  }) async => stockLines
      .where((line) => category == null || line.item.category == category)
      .toList(growable: false);

  @override
  Future<List<InventoryMovement>> movements(
    String farmId, {
    String? itemId,
    List<String>? itemIds,
    List<InventoryMovementType>? types,
    DateTime? since,
    int limit = 50,
  }) async {
    if (itemIds != null && itemIds.isEmpty) return const <InventoryMovement>[];

    return movementsList
        .where((m) => itemId == null || m.itemId == itemId)
        .where((m) => itemIds == null || itemIds.contains(m.itemId))
        .where((m) => types == null || types.contains(m.type))
        .where((m) => since == null || !m.occurredOn.isBefore(since))
        .toList(growable: false);
  }

  @override
  Future<List<InventoryMovement>> history(
    String farmId, {
    String? itemId,
    bool? entries,
    String? search,
    Iterable<String> searchItemIds = const <String>[],
    int limit = 50,
  }) async =>
      historyList
          .where((m) => itemId == null || m.itemId == itemId)
          .where((m) => entries == null || m.type.isEntry == entries)
          .toList()
        ..sort((a, b) => b.occurredOn.compareTo(a.occurredOn));

  @override
  Future<List<InventoryMovement>> related(String originalId) async =>
      movementsList
          .where(
            (m) =>
                m.id == originalId ||
                m.correctsMovementId == originalId ||
                m.reversesMovementId == originalId,
          )
          .toList(growable: false);

  @override
  String newOperationId() => 'op';

  @override
  Future<Map<String, String>> authors(Iterable<String> userIds) async =>
      <String, String>{
        for (final id in userIds)
          if (names[id] != null) id: names[id]!,
      };

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<dynamic>.value(const <dynamic>[]);
}
