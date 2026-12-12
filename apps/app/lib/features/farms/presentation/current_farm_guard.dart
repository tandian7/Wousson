import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_loader.dart';

/// N'affiche son contenu qu'une fois la ferme de travail connue.
///
/// TROIS ETATS, ET NON UN SEUL. Les ecrans lisaient
/// `ref.watch(currentFarmIdProvider).value` et traitaient `null` comme
/// « aucune ferme ». Or `null` couvre trois situations sans rapport :
///
///   * le perimetre n'est pas encore resolu, normal au demarrage, le
///     temps de lire la session puis le reglage local ;
///   * la resolution a ECHOUE, base locale illisible, serveur
///     injoignable, session expiree ;
///   * l'utilisateur n'a reellement aucune ferme.
///
/// Les confondre affichait « Votre compte n'est rattache a aucune ferme »
/// dans les trois cas. Le message est faux dans deux d'entre eux, et
/// surtout il ETEIGNAIT l'erreur : impossible de savoir ce qui n'allait
/// pas, ni pour l'utilisateur, ni pour celui qui debogue.
///
/// Un ecran qui ment sur la cause d'un probleme coute plus cher qu'un ecran
/// qui plante.
class CurrentFarmGuard extends ConsumerWidget {
  const CurrentFarmGuard({required this.builder, super.key});

  final Widget Function(BuildContext context, String farmId) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Le perimetre vient du contexte serveur. Tant qu'il n'est pas resolu,
    // on ne peut pas dire si l'utilisateur a une ferme, et on ne le
    // pretend pas.
    final scope = ref.watch(accessScopeProvider);

    return scope.when(
      loading: () => WoussonLoader(message: context.l10n.farmScopeLoading),

      error: (error, stack) => WoussonErrorState(
        title: context.l10n.farmScopeUnavailableTitle,
        description: context.l10n.farmScopeUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(userContextProvider),
      ),

      data: (resolved) {
        final farmId = ref.watch(currentFarmIdProvider);

        // Plusieurs fermes : le choix par defaut attend leur liste.
        if (farmId == null && resolved.farmIds.isNotEmpty) {
          return WoussonLoader(message: context.l10n.farmScopeLoading);
        }

        return farmId == null
            ? WoussonEmptyState(
                glyph: WoussonGlyph.fermes,
                title: context.l10n.farmNoneTitle,
                description: context.l10n.farmNoneAttached,
              )
            : builder(context, farmId);
      },
    );
  }
}
