import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../domain/farm_population.dart';
import '../domain/livestock_event.dart';
import 'livestock_providers.dart';

/// Declaration de mortalite.
///
/// Ecran d'agent terrain : gros boutons, pas de clavier obligatoire, une
/// seule action principale. `docs/roles-access.md` le demande nommement, et
/// la raison est concrete - on saisit debout, dans un poulailler, parfois
/// sous la pluie.
///
/// PLUS DE CHOIX DE LOT (ADR-009). La ferme porte le cheptel : l'agent
/// compte ses poules mortes et declare, sans designer quoi que ce soit.
///
/// EXIGE LE RESEAU (ADR-008). La declaration part directement dans
/// PostgreSQL, et l'effectif confirme est celui que le serveur renvoie. En
/// echange, ce que l'agent lit apres sa saisie est vrai : plus d'effectif
/// « en attente » qui pouvait encore etre refuse a l'envoi.
///
/// En cas d'echec, l'ecran le dit et garde la saisie a l'ecran : l'agent
/// reessaie sans recompter.
class MortalityScreen extends ConsumerStatefulWidget {
  const MortalityScreen({super.key});

  @override
  ConsumerState<MortalityScreen> createState() => _MortalityScreenState();
}

class _MortalityScreenState extends ConsumerState<MortalityScreen> {
  int _quantity = 1;
  String? _cause;
  bool _submitting = false;
  String? _error;
  FarmPopulation? _confirmed;

  Future<void> _submit(String farmId) async {
    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n a pas pu etre determinee.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final population = await ref
          .read(livestockRepositoryProvider)
          .recordEvent(
            organizationId: organizationId,
            farmId: farmId,
            type: LivestockEventType.mortality,
            quantity: _quantity,
            occurredOn: DateTime.now(),
            notes: _cause,
          );

      // L'effectif affiche ailleurs vient de la meme vue : sans cela, le
      // cheptel continuerait d'annoncer le nombre d'avant la declaration.
      ref
        ..invalidate(farmPopulationProvider(farmId))
        ..invalidate(livestockEventsProvider(farmId));

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _confirmed = population;
        _quantity = 1;
        _cause = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'La declaration n a pas pu etre enregistree. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return CurrentFarmGuard(builder: (context, farmId) => _body(farmId));
  }

  Widget _body(String farmId) {
    final population = ref.watch(farmPopulationProvider(farmId));

    // Vide si la lecture echoue. L'ecran reste utilisable : la cause est
    // facultative, une mortalite se declare sans elle.
    final causes = ref.watch(mortalityCausesProvider).value ?? const <String>[];

    return population.when(
      loading: () => const WoussonLoader(message: 'Chargement du cheptel'),
      error: (error, _) => WoussonErrorState(
        title: 'Cheptel indisponible',
        description:
            'L effectif n a pas pu etre lu. Verifiez votre connexion, puis '
            'reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(farmPopulationProvider(farmId)),
      ),
      data: (current) {
        if (current.currentCount == 0 && _confirmed == null) {
          return const WoussonEmptyState(
            icon: Icons.pets_outlined,
            title: 'Aucune poule',
            description:
                'Il n y a rien a declarer tant que la mise en place du '
                'cheptel n est pas enregistree.',
          );
        }

        return ListView(
          padding: const EdgeInsets.all(WoussonSpacing.lg),
          children: <Widget>[
            if (_confirmed != null) ...<Widget>[
              WoussonNotification.success(
                title: 'Declaration enregistree',
                message:
                    'Effectif restant : ${_confirmed!.currentCount} poules.',
                onDismiss: () => setState(() => _confirmed = null),
              ),
              const SizedBox(height: WoussonSpacing.lg),
            ],

            _PopulationHeader(population: current),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: 'Combien de poules mortes',
              value: _quantity,
              // Declarer zero mortalite n'est pas une declaration.
              minimum: 1,
              // On ne peut pas perdre plus de poules qu'il n'y en a. Le
              // serveur laisserait passer -- l'effectif deviendrait
              // negatif, ce qui n'a aucun sens et se propagerait a tous les
              // taux.
              maximum: current.currentCount,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _quantity = value),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            // Les causes viennent de la base, par organisation. Une liste
            // vide n'empeche PAS de declarer : la cause est un complement
            // utile, jamais une condition. Une poule morte se constate ;
            // savoir pourquoi vient parfois plus tard.
            if (causes.isNotEmpty) ...<Widget>[
              Text(
                'CAUSE PRESUMEE',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: WoussonColors.blueLight,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: WoussonSpacing.sm),
              Wrap(
                spacing: WoussonSpacing.sm,
                runSpacing: WoussonSpacing.sm,
                children: <Widget>[
                  for (final cause in causes)
                    ChoiceChip(
                      label: Text(cause),
                      selected: _cause == cause,
                      onSelected: _submitting
                          ? null
                          : (picked) =>
                                setState(() => _cause = picked ? cause : null),
                    ),
                ],
              ),
            ],

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),
            WoussonButton.action(
              label: 'Declarer',
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting ? null : () => _submit(farmId),
            ),
          ],
        );
      },
    );
  }
}

/// Effectif courant, relu apres chaque declaration.
class _PopulationHeader extends StatelessWidget {
  const _PopulationHeader({required this.population});

  final FarmPopulation population;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final age = population.ageInWeeksAt(DateTime.now());

    return WoussonCard(
      title: 'Cheptel',
      subtitle: age == null ? null : '$age semaines',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Text(
            '${population.currentCount}',
            style: theme.textTheme.displaySmall?.copyWith(
              color: WoussonColors.bluePrimary,
            ),
          ),
          const SizedBox(width: WoussonSpacing.sm),
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
            child: Text(
              'poules presentes',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
