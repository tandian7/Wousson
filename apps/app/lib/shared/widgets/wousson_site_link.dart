import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/shell/navigation_layout.dart';
import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';
import '../../core/i18n/l10n.dart';
import '../../core/links/public_site.dart';
import 'wousson_card.dart';
import 'wousson_notification.dart';

/// Groupe d'entrees qui ouvrent le site public.
///
/// Se presente comme un groupe de liens interne, avec l'icone qui dit qu'on
/// sort : le contenu s'ouvre dans le navigateur, et mieux vaut l'annoncer
/// avant la pression qu'apres.
class WoussonSiteLinkGroup extends StatelessWidget {
  const WoussonSiteLinkGroup({required this.entries, super.key});

  final List<SiteEntry> entries;

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < entries.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 1, indent: WoussonSpacing.xl),
            WoussonSiteLink(entry: entries[i]),
          ],
        ],
      ),
    );
  }
}

/// Une entree qui ouvre une page du site.
///
/// L'ECHEC SE VOIT. Une pression qui n'ouvre rien laisse croire que
/// l'application est bloquee ; le message reste affiche, avec l'adresse,
/// pour que la page reste joignable autrement.
class WoussonSiteLink extends ConsumerStatefulWidget {
  const WoussonSiteLink({required this.entry, super.key});

  final SiteEntry entry;

  @override
  ConsumerState<WoussonSiteLink> createState() => _WoussonSiteLinkState();
}

class _WoussonSiteLinkState extends ConsumerState<WoussonSiteLink> {
  PublicSiteFailure? _failure;
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;

    setState(() {
      _opening = true;
      _failure = null;
    });

    final failure = await ref.read(publicSiteProvider).open(widget.entry.page);

    // L'ecran a pu etre quitte pendant que le systeme ouvrait le
    // navigateur.
    if (!mounted) return;

    setState(() {
      _opening = false;
      _failure = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final failure = _failure;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InkWell(
          onTap: _opening ? null : _open,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: WoussonSpacing.md,
              vertical: WoussonSpacing.md,
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  widget.entry.icon,
                  color: WoussonColors.bluePrimary,
                  size: 22,
                ),
                const SizedBox(width: WoussonSpacing.md),
                Expanded(
                  child: Text(
                    widget.entry.label.of(context.l10n),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const Icon(
                  Icons.open_in_new,
                  color: WoussonColors.blueLight,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        if (failure != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              WoussonSpacing.md,
              0,
              WoussonSpacing.md,
              WoussonSpacing.md,
            ),
            child: WoussonNotification.error(
              title: context.l10n.siteLinkNotOpened,
              message: ref
                  .read(publicSiteProvider)
                  .explain(failure, widget.entry.page, context.l10n),
              onDismiss: () => setState(() => _failure = null),
            ),
          ),
      ],
    );
  }
}
