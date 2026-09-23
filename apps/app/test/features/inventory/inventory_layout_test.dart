import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/inventory/data/inventory_repository.dart';
import 'package:wousson/features/inventory/domain/inventory.dart';
import 'package:wousson/features/inventory/presentation/inventory_screen.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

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
              movementsList: <InventoryMovement>[movement],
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

    // Le bouton d'ajout est en bas a droite, comme sur les autres ecrans.
    // Le titre, lui, reste a la coquille.
    expect(
      find.widgetWithText(FloatingActionButton, 'Article'),
      findsOneWidget,
    );

    expect(find.text('Stock actuel'), findsOneWidget);
    expect(find.text('Seuil'), findsOneWidget);

    // AUCUN EN-TETE NE PASSE A LA LIGNE. « Actions » coupe en deux
    // grandissait la bande entiere et decalait la colonne d'une
    // demi-hauteur.
    //
    // Deux libelles seulement : « Categorie » et « Etat » nomment aussi
    // les listes de filtres, et un finder sur le texte ne saurait pas
    // lequel des deux il mesure.
    for (final header in <String>['Seuil', 'Actions']) {
      expect(
        tester.getSize(find.text(header)).height,
        lessThan(_twoLines),
        reason: header,
      );
    }

    expect(find.text('Son de ble'), findsOneWidget);
    expect(find.text('Mais'), findsOneWidget);
    expect(find.text('Eau'), findsOneWidget);

    // La saisie n'est PAS sur la ligne : c'est elle qui gonflait la carte.
    expect(find.widgetWithText(OutlinedButton, 'Entrée'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Sortie'), findsNothing);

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
    expect(find.byType(TextField), findsOneWidget);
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

  testWidgets('le panneau latéral porte la saisie et l’historique', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1400, 900));

    await tester.tap(find.text('Son de ble'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Entrée'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Sortie'), findsOneWidget);

    expect(find.text('Informations'), findsOneWidget);
    expect(find.text('Historique récent'), findsOneWidget);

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

    // L'annulation vit dans l'historique complet, pas dans l'apercu.
    expect(find.byTooltip('Annuler ce mouvement'), findsNothing);
    await tester.tap(find.textContaining('Voir tout l’historique'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Annuler ce mouvement'), findsOneWidget);
  });

  testWidgets('un article sans mouvement le dit', (tester) async {
    await pumpAt(tester, const Size(1400, 900));

    await tester.tap(find.text('Mais'));
    await tester.pumpAndSettle();

    expect(find.text('Aucun mouvement sur cet article.'), findsOneWidget);
  });

  testWidgets('le responsable lit les stocks sans pouvoir les ecrire', (
    tester,
  ) async {
    await pumpAt(tester, const Size(1400, 900), role: OrgRole.farmManager);

    expect(find.text('Son de ble'), findsOneWidget);

    // Ni creation, ni raccourci de mouvement : `inventory.create` ne lui
    // appartient pas, et PostgreSQL le refuserait.
    expect(find.byType(FloatingActionButton), findsNothing);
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
    this.names = const <String, String>{},
  });

  final List<StockLine> stockLines;
  final List<InventoryMovement> movementsList;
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
    int limit = 50,
  }) async {
    if (itemIds != null && itemIds.isEmpty) return const <InventoryMovement>[];

    return movementsList
        .where((m) => itemId == null || m.itemId == itemId)
        .where((m) => itemIds == null || itemIds.contains(m.itemId))
        .toList(growable: false);
  }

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
