import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_colors.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/shared/widgets/wousson_badge.dart';
import 'package:wousson/shared/widgets/wousson_button.dart';
import 'package:wousson/shared/widgets/wousson_card.dart';
import 'package:wousson/shared/widgets/wousson_empty_state.dart';
import 'package:wousson/shared/widgets/wousson_error_state.dart';
import 'package:wousson/shared/widgets/wousson_loader.dart';
import 'package:wousson/shared/widgets/wousson_notification.dart';
import 'package:wousson/shared/widgets/wousson_progress_bar.dart';
import 'package:wousson/shared/widgets/wousson_text_field.dart';

Widget host(Widget child) => MaterialApp(
  theme: WoussonTheme.light,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('WoussonButton', () {
    testWidgets('un bouton primaire declenche son action', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        host(
          WoussonButton.primary(label: 'Enregistrer', onPressed: () => taps++),
        ),
      );

      await tester.tap(find.text('Enregistrer'));
      expect(taps, 1);
    });

    testWidgets('onPressed null desactive le bouton', (tester) async {
      await tester.pumpWidget(
        host(
          const WoussonButton.primary(label: 'Enregistrer', onPressed: null),
        ),
      );

      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
        isFalse,
      );
    });

    testWidgets('en chargement, le bouton n est plus actionnable', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        host(
          WoussonButton.primary(
            label: 'Enregistrer',
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.text('Enregistrer'),
        findsNothing,
        reason: 'le libelle cede la place au chargement',
      );

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(
        taps,
        0,
        reason: 'un bouton encore cliquable pendant l envoi cree des doublons',
      );
    });

    testWidgets('seul le bouton d action emploie le rouge', (tester) async {
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              WoussonButton.primary(label: 'Primaire', onPressed: () {}),
              WoussonButton.secondary(label: 'Secondaire', onPressed: () {}),
              WoussonButton.action(label: 'Supprimer', onPressed: () {}),
            ],
          ),
        ),
      );

      final buttons = tester
          .widgetList<FilledButton>(find.byType(FilledButton))
          .toList();
      final backgrounds = buttons
          .map((b) => b.style?.backgroundColor?.resolve(<WidgetState>{}))
          .toList();

      expect(
        backgrounds.where((c) => c == WoussonColors.redAccent),
        hasLength(1),
        reason: 'le rouge est un accent, jamais une couleur dominante',
      );
    });

    testWidgets('un bouton etendu occupe toute la largeur', (tester) async {
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 300,
            child: WoussonButton.primary(
              label: 'Se connecter',
              expanded: true,
              onPressed: () {},
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(FilledButton)).width, 300);
    });

    testWidgets('la cible tactile respecte le minimum de 44 px', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(WoussonButton.primary(label: 'Ok', onPressed: () {})),
      );

      expect(
        tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(WoussonTheme.minimumTouchTarget),
      );
    });
  });

  group('WoussonTextField', () {
    testWidgets('affiche libelle et erreur', (tester) async {
      await tester.pumpWidget(
        host(
          const WoussonTextField(
            label: 'Alveoles',
            errorText: 'Valeur obligatoire',
          ),
        ),
      );

      expect(find.text('Alveoles'), findsOneWidget);
      expect(find.text('Valeur obligatoire'), findsOneWidget);
    });

    testWidgets('la recherche garde son libelle sans le faire flotter', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        host(const WoussonTextField.search(label: 'Rechercher un article')),
      );

      // Le libelle devient texte d'invite : il ne monte pas au-dessus du
      // champ, ce qui ferait sauter d'une ligne la barre de filtres et le
      // tableau avec elle.
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.decoration?.labelText, isNull);
      expect(field.decoration?.hintText, 'Rechercher un article');

      // Sans libelle visible, un lecteur d'ecran n'a plus de nom pour ce
      // champ : l'etiquette prend le relais.
      expect(
        find.bySemanticsLabel('Rechercher un article'),
        findsAtLeastNWidgets(1),
      );

      semantics.dispose();
    });

    testWidgets('l erreur prend le pas sur l aide et sur le succes', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const WoussonTextField(
            label: 'Alveoles',
            helper: 'Alveoles de 30 oeufs',
            successText: 'Verifie',
            errorText: 'Valeur obligatoire',
          ),
        ),
      );

      expect(find.text('Valeur obligatoire'), findsOneWidget);
      expect(find.text('Alveoles de 30 oeufs'), findsNothing);
      expect(find.text('Verifie'), findsNothing);
    });

    testWidgets('un champ desactive se distingue d un champ vide', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(const WoussonTextField(label: 'Lot', enabled: false)),
      );

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.enabled, isFalse);
      expect(field.decoration!.fillColor, WoussonColors.neutralPaper);
    });

    testWidgets('le champ numerique ouvre le pave numerique', (tester) async {
      await tester.pumpWidget(
        host(const WoussonTextField.number(label: 'Oeufs')),
      );

      expect(
        tester.widget<TextField>(find.byType(TextField)).keyboardType,
        TextInputType.number,
      );
    });
  });

  group('WoussonCard', () {
    testWidgets('affiche titre, sous-titre et contenu', (tester) async {
      await tester.pumpWidget(
        host(
          const WoussonCard(
            title: 'Lot A1',
            subtitle: '988 poules',
            child: Text('Taux de ponte : 91,8 %'),
          ),
        ),
      );

      expect(find.text('Lot A1'), findsOneWidget);
      expect(find.text('988 poules'), findsOneWidget);
      expect(find.text('Taux de ponte : 91,8 %'), findsOneWidget);
    });

    testWidgets('une carte cliquable reagit', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        host(
          WoussonCard(
            title: 'Lot A1',
            onTap: () => taps++,
            child: const Text('contenu'),
          ),
        ),
      );

      await tester.tap(find.text('contenu'));
      expect(taps, 1);
    });

    testWidgets('une carte non cliquable n a pas de zone tactile', (
      tester,
    ) async {
      await tester.pumpWidget(host(const WoussonCard(child: Text('contenu'))));

      expect(find.byType(InkWell), findsNothing);
    });
  });

  group('WoussonBadge', () {
    testWidgets('les quatre tons rendent leur libelle', (tester) async {
      for (final tone in WoussonBadgeTone.values) {
        await tester.pumpWidget(
          host(WoussonBadge(label: tone.name, tone: tone)),
        );
        expect(find.text(tone.name), findsOneWidget);
      }
    });

    testWidgets('seul le ton critique emploie le rouge', (tester) async {
      final reds = <WoussonBadgeTone>[];
      for (final tone in WoussonBadgeTone.values) {
        await tester.pumpWidget(host(WoussonBadge(label: 'x', tone: tone)));
        final decoration =
            tester.widget<Container>(find.byType(Container)).decoration
                as BoxDecoration;
        if (decoration.color == WoussonColors.redLightest) reds.add(tone);
      }

      expect(reds, <WoussonBadgeTone>[WoussonBadgeTone.critical]);
    });

    testWidgets('un libelle trop long se coupe au lieu de deborder', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const SizedBox(
            width: 80,
            child: WoussonBadge(label: 'Sante animale'),
          ),
        ),
      );

      // Un badge vit dans une cellule de tableau, dont la largeur est
      // fixee par la colonne : il s'y coupe proprement.
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text('Sante animale'));
      expect(text.overflow, TextOverflow.ellipsis);
    });
  });

  group('WoussonProgressBar', () {
    testWidgets('affiche le pourcentage quand il est connu', (tester) async {
      await tester.pumpWidget(
        host(const WoussonProgressBar(value: 0.58, label: 'Envoi')),
      );

      expect(find.text('58 %'), findsOneWidget);
      expect(find.text('Envoi'), findsOneWidget);
    });

    testWidgets('sans valeur, aucun pourcentage n est invente', (tester) async {
      await tester.pumpWidget(host(const WoussonProgressBar(label: 'Envoi')));

      expect(find.textContaining('%'), findsNothing);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        isNull,
      );
    });

    testWidgets('une valeur hors bornes est ramenee dans l intervalle', (
      tester,
    ) async {
      await tester.pumpWidget(host(const WoussonProgressBar(value: 1.8)));

      expect(find.text('100 %'), findsOneWidget);
    });
  });

  group('WoussonNotification', () {
    testWidgets('une erreur peut etre fermee', (tester) async {
      var dismissed = 0;
      await tester.pumpWidget(
        host(
          WoussonNotification.error(
            title: 'Conflit',
            message: 'Une collecte existe deja pour aujourd hui.',
            onDismiss: () => dismissed++,
          ),
        ),
      );

      expect(find.text('Conflit'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      expect(dismissed, 1);
    });

    testWidgets('sans onDismiss, aucun bouton de fermeture', (tester) async {
      await tester.pumpWidget(
        host(const WoussonNotification(message: 'Information')),
      );

      expect(find.byIcon(Icons.close), findsNothing);
    });

    testWidgets('une notification est annoncee aux lecteurs d ecran', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(const WoussonNotification(message: 'Enregistre')),
      );

      final semantics = tester.getSemantics(find.byType(WoussonNotification));
      expect(
        semantics.flagsCollection.isLiveRegion,
        isTrue,
        reason:
            'un conflit de synchronisation doit etre annonce, pas seulement '
            'colore',
      );
    });
  });

  group('WoussonLoader', () {
    testWidgets('le message accompagne l indicateur', (tester) async {
      await tester.pumpWidget(
        host(const WoussonLoader(message: 'Envoi des saisies en attente')),
      );

      expect(find.text('Envoi des saisies en attente'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('la version compacte se limite a l indicateur', (tester) async {
      await tester.pumpWidget(host(const WoussonLoader.inline()));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(Text), findsNothing);
    });
  });

  group('WoussonEmptyState', () {
    testWidgets('propose une action quand il y en a une', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        host(
          WoussonEmptyState(
            title: 'Aucun lot',
            description: 'Creez un lot pour commencer le suivi.',
            actionLabel: 'Creer un lot',
            onAction: () => taps++,
          ),
        ),
      );

      await tester.tap(find.text('Creer un lot'));
      expect(taps, 1);
    });

    testWidgets('sans action, aucun bouton', (tester) async {
      await tester.pumpWidget(
        host(
          const WoussonEmptyState(
            title: 'Aucun lot',
            description: 'Rien a afficher.',
          ),
        ),
      );

      expect(find.byType(WoussonButton), findsNothing);
    });
  });

  group('WoussonErrorState', () {
    testWidgets('la variante hors ligne ne promet rien qui soit faux', (
      tester,
    ) async {
      // Elle annoncait « vos saisies sont conservees sur cet appareil ».
      // Depuis ADR-008 il n y a plus de file locale : cette phrase ferait
      // quitter l ecran a quelqu un dont la saisie serait perdue.
      await tester.pumpWidget(host(const WoussonErrorState.offline()));

      expect(find.text('Serveur injoignable'), findsOneWidget);
      expect(find.textContaining('conservees sur cet appareil'), findsNothing);
      expect(find.textContaining('besoin du reseau'), findsOneWidget);
    });

    testWidgets('le detail technique est replie par defaut', (tester) async {
      await tester.pumpWidget(
        host(
          const WoussonErrorState(
            title: 'Echec',
            description: 'Impossible d enregistrer.',
            details: 'PostgrestException 23505',
          ),
        ),
      );

      expect(find.text('Detail technique'), findsOneWidget);
      expect(
        find.text('PostgrestException 23505'),
        findsNothing,
        reason: "l'exploitant n'a pas a lire une trace technique",
      );

      await tester.tap(find.text('Detail technique'));
      await tester.pumpAndSettle();
      expect(find.text('PostgrestException 23505'), findsOneWidget);
    });

    testWidgets('le bouton de reessai n apparait que si une reprise existe', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const WoussonErrorState(
            title: 'Echec',
            description: 'Impossible d enregistrer.',
          ),
        ),
      );

      expect(find.text('Reessayer'), findsNothing);
    });
  });
}
