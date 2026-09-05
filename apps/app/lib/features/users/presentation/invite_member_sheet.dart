import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/invitation.dart';
import 'member_labels.dart';
import 'users_providers.dart';

/// Formulaire d'invitation.
///
/// Deux temps : la saisie, puis le lien. Le lien est TOUJOURS affiche, meme
/// quand le courriel est parti : le SMTP par defaut de Supabase plafonne a
/// quelques envois par heure, et un responsable qui ne peut pas transmettre
/// l'invitation autrement serait bloque sans comprendre pourquoi.
class InviteMemberSheet extends ConsumerStatefulWidget {
  const InviteMemberSheet({super.key});

  @override
  ConsumerState<InviteMemberSheet> createState() => _InviteMemberSheetState();
}

class _InviteMemberSheetState extends ConsumerState<InviteMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  OrgRole _role = OrgRole.fieldAgent;

  /// Ferme de rattachement. Obligatoire sauf pour le responsable.
  String? _farmId;

  bool _submitting = false;
  String? _error;
  IssuedInvitation? _issued;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  /// Ce que le role permet, en une phrase.
  ///
  /// LE LIBELLE SEUL NE SUFFIT PAS. « Gestionnaire » et « Responsable » se
  /// ressemblent au point qu'on invite l'un pour l'autre, et l'erreur ne se
  /// voit qu'au premier ecran refuse. La phrase dit le geste, pas le rang.
  static String _roleDescription(OrgRole role) => switch (role) {
    OrgRole.fieldAgent =>
      'Compte les oeufs, declare les mortalites, sort l aliment. Ne voit '
          'aucun montant.',
    OrgRole.farmOperator =>
      'Tient les stocks, les ventes et les depenses d une ferme. Ne touche '
          'pas au cheptel.',
    OrgRole.farmManager =>
      'Lit les indicateurs de toutes les fermes, gere le cheptel et invite '
          'les membres.',
  };

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // UN AGENT SANS FERME N'A RIEN A OUVRIR. Son perimetre est une ferme :
    // sans rattachement, il se connecte et RLS ne lui rend aucune ligne --
    // il voit un produit vide sans savoir pourquoi.
    if (_role.needsFarm && _farmId == null) {
      setState(() => _error = 'Choisissez la ferme de rattachement.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final issued = await ref
          .read(usersRepositoryProvider)
          .invite(
            email: _emailController.text.trim(),
            role: _role,
            // Transmis a `create_invitation`, qui le verifie ; a
            // l'acceptation, `accept_invitation` cree la ligne
            // `farm_members` correspondante.
            farmId: _role.needsFarm ? _farmId : null,
          );

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _issued = issued;
      });
      ref.invalidate(organizationInvitationsProvider);
    } on InvitationFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = _explain(failure);
      });
    } on Object catch (error) {
      // CE CHEMIN VOIT PLUS QUE DU RESEAU. `invite` retombe sur
      // `create_invitation` quand l'Edge Function ne repond pas, et cet
      // appel-la leve une `PostgrestException` que rien ne convertit en
      // `InvitationFailure`. Son `toString()` porte le champ `details`,
      // ou PostgreSQL recopie la ligne refusee.
      //
      // Le detail part au journal, ou il sert au diagnostic ; l'ecran
      // recoit ce que la couche commune sait en dire.
      final failure = describeFailure(
        error,
        action: 'L invitation n a pas pu etre creee.',
      );
      debugPrint('invite_member: ${failure.kind.name} -- ${failure.technical}');

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = failure.message;
      });
    }
  }

  /// Ce que l'utilisateur doit FAIRE, pas seulement ce qui a rate.
  ///
  /// Chaque cas appelle une conduite differente : changer l'adresse,
  /// attendre, rattacher une ferme, ou prevenir Wousson. Un message unique
  /// laissait le responsable sans rien a tenter.
  static String _explain(InvitationFailure failure) => switch (failure.reason) {
    InvitationError.unauthenticated =>
      'Votre session a expire. Reconnectez-vous, puis reessayez.',
    InvitationError.forbidden =>
      "Vous n'avez pas le droit d'inviter dans cette organisation.",
    InvitationError.alreadyMember =>
      'Cette adresse appartient deja a un membre. Utilisez-en une autre, ou '
          'reactivez le compte existant depuis la liste.',
    InvitationError.invalidEmail =>
      "Cette adresse n'est pas valide. Verifiez la saisie.",
    InvitationError.invalidRequest => failure.message,
    InvitationError.emailRateLimited =>
      'Le quota de courriels est atteint pour le moment. Reessayez plus '
          'tard, ou transmettez le lien a la main.',
    InvitationError.emailNotSent =>
      'Le courriel n a pas pu partir. Transmettez le lien a la main.',
    // LES TROIS CAUSES SE CORRIGENT CHEZ WOUSSON, pas chez le client. Le
    // dire evite qu il cherche la faute dans sa saisie.
    InvitationError.emailProviderRefused =>
      'Le service d envoi a refuse le message. Transmettez le lien a la '
          'main, et prevenez Wousson : le SMTP du projet est en cause.',
    InvitationError.emailKeyRejected =>
      'Le service d envoi a refuse notre cle. Transmettez le lien a la '
          'main, et prevenez Wousson.',
    InvitationError.emailLinkRefused =>
      'L adresse d arrivee du lien n est pas autorisee. Transmettez le lien '
          'a la main, et prevenez Wousson.',
    InvitationError.misconfigured =>
      "Le service d'invitation n'est pas configure. Prevenez Wousson : ce "
          "n'est pas quelque chose que vous pouvez corriger.",
    InvitationError.serverError =>
      'L invitation n a pas pu etre creee. Reessayez dans un moment.',
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: _issued == null ? _buildForm(context) : _buildResult(context),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Inviter un membre',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.lg),
          WoussonTextField(
            label: 'Adresse e-mail',
            controller: _emailController,
            enabled: !_submitting,
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icons.mail_outline,
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.isEmpty) return 'Saisissez une adresse.';
              if (!text.contains('@') || text.length < 5) {
                return 'Cette adresse ne semble pas valide.';
              }
              return null;
            },
          ),
          const SizedBox(height: WoussonSpacing.md),
          Text('Role', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: WoussonSpacing.xs),
          // UNE LISTE, PAS TROIS SEGMENTS. « Responsable », « Gestionnaire »
          // et « Agent terrain » font onze a treize caracteres : dans un
          // `SegmentedButton` sur telephone, ils se tronquaient en
          // « Respons… », et le role choisi devenait illisible -- sur le
          // champ qui decide de ce que la personne pourra faire.
          //
          // La liste deroulante donne au libelle toute la largeur, et lui
          // laisse la place de dire ce que le role fait.
          DropdownButtonFormField<OrgRole>(
            initialValue: _role,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Role',
              border: OutlineInputBorder(),
            ),
            items: <DropdownMenuItem<OrgRole>>[
              for (final role in OrgRole.values)
                DropdownMenuItem<OrgRole>(
                  value: role,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(roleLabel(role), overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
            ],
            onChanged: _submitting
                ? null
                : (chosen) {
                    if (chosen != null) setState(() => _role = chosen);
                  },
          ),
          const SizedBox(height: WoussonSpacing.sm),
          Text(
            _roleDescription(_role),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
          ),

          // LE RATTACHEMENT SUIT LE ROLE. Un agent et un gestionnaire
          // travaillent DANS une ferme ; le responsable arbitre ENTRE ses
          // fermes. Le selecteur n'apparait donc que pour les deux
          // premiers, et il est obligatoire.
          if (_role.needsFarm) ...<Widget>[
            const SizedBox(height: WoussonSpacing.lg),
            _FarmPicker(
              value: _farmId,
              enabled: !_submitting,
              onChanged: (id) => setState(() => _farmId = id),
            ),
          ] else ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              'Un responsable couvre toutes les fermes de l organisation.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
            ),
          ],

          if (_error != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonNotification.error(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
          ],
          const SizedBox(height: WoussonSpacing.lg),
          WoussonButton.primary(
            label: 'Envoyer l invitation',
            onPressed: _submit,
            loading: _submitting,
            expanded: true,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          WoussonButton.secondary(
            label: 'Annuler',
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            expanded: true,
          ),
        ],
      ),
    );
  }

  Widget _buildResult(BuildContext context) {
    final issued = _issued!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          issued.deliveredByEmail ? 'Invitation envoyee' : 'Invitation creee',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonNotification(
          tone: issued.deliveredByEmail
              ? WoussonNotificationTone.success
              : WoussonNotificationTone.warning,
          message: issued.deliveredByEmail
              ? 'Un courriel a ete envoye a ${issued.email}. Il contient le '
                    'lien pour rejoindre votre organisation.'
              : deliveryFailureMessage(issued.deliveryProblem, issued.email),
        ),
        // LE LIEN N'APPARAIT QU'EN CAS D'ECHEC. Quand le courriel part, le
        // recopier a la main n'aurait aucun sens. Quand il ne part pas,
        // c'est le seul moyen de ne pas perdre l'invitation.
        if (!issued.deliveredByEmail) ...<Widget>[
          DeliveryNote(note: issued.deliveryNote),
          const SizedBox(height: WoussonSpacing.md),
          // UN LIEN, JAMAIS UN JETON NU. L'ecran retombait sur le jeton
          // quand l'adresse manquait : le responsable copiait alors une
          // suite hexadecimale, et son invite ne pouvait rien en faire.
          if (issued.acceptUrl case final lien?)
            _InvitationLink(
              link: lien,
              expiresAt: issued.expiresAt,
              email: issued.email,
            ),
        ],
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.secondary(
          label: 'Terminer',
          expanded: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Ce qu'on dit quand le courriel n'est pas parti.
/// CHAQUE CAUSE SE CORRIGE AILLEURS. Un quota s attend, un relais absent se
/// regle dans le tableau de bord, une cle refusee se repose. Un message
/// unique laissait chercher la panne du cote de l invitation, qui est
/// pourtant bien creee dans les quatre cas.
String deliveryFailureMessage(InvitationError? problem, String email) =>
    switch (problem) {
      InvitationError.emailRateLimited =>
        'Le quota de courriels est atteint : rien n a ete envoye a $email. '
            'L invitation existe, transmettez le lien ci-dessous.',
      InvitationError.emailProviderRefused =>
        'Le service d envoi a refuse le message : rien n est parti vers '
            '$email. Verifiez le SMTP du projet et le modele « Invite user ». '
            'L invitation existe, transmettez le lien ci-dessous.',
      InvitationError.emailKeyRejected =>
        'La cle serveur a ete refusee : rien n a ete envoye a $email. '
            'L invitation existe, transmettez le lien ci-dessous.',
      InvitationError.emailLinkRefused =>
        'L adresse d arrivee du lien n est pas autorisee par le projet : '
            'rien n a ete envoye a $email. L invitation existe, transmettez '
            'le lien ci-dessous.',
      InvitationError.misconfigured =>
        'L envoi de courriels n est pas configure : rien n a ete envoye a '
            '$email. L invitation existe, transmettez le lien ci-dessous.',
      _ =>
        'Le courriel n a pas pu partir vers $email. L invitation existe, '
            'transmettez le lien ci-dessous.',
    };

/// La reponse du serveur de courriel, quand il en a donne une.
///
/// Repliee par defaut : elle ne sert qu'a celui qui regle le SMTP, et
/// encombrerait tous les autres.
class DeliveryNote extends StatelessWidget {
  const DeliveryNote({required this.note, super.key});

  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = note?.trim();
    if (text == null || text.isEmpty) return const SizedBox.shrink();

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
        title: Text(
          'Detail technique',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
        ),
        children: <Widget>[
          SelectableText(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontFamily: 'monospace',
              color: WoussonColors.blueLight,
            ),
          ),
        ],
      ),
    );
  }
}

/// Le lien d'acceptation, montre seulement quand l'envoi a echoue.
class _InvitationLink extends StatelessWidget {
  const _InvitationLink({
    required this.link,
    required this.expiresAt,
    required this.email,
  });

  final String link;
  final DateTime expiresAt;
  final String email;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Ce lien ne sera plus affiche. Il expire le '
          '${expiresAt.toLocal().toString().split(' ').first} et ne '
          'fonctionne que pour $email.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Container(
          padding: const EdgeInsets.all(WoussonSpacing.sm),
          decoration: BoxDecoration(
            color: WoussonColors.blueLightest,
            borderRadius: WoussonRadius.controlBorder,
            border: Border.all(color: WoussonColors.blueLight2),
          ),
          child: SelectableText(
            link,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontFamily: 'monospace',
              color: WoussonColors.bluePrimary,
            ),
          ),
        ),
        const SizedBox(height: WoussonSpacing.md),
        WoussonButton.primary(
          label: 'Copier le lien',
          icon: Icons.copy_outlined,
          expanded: true,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (!context.mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Lien copie')));
          },
        ),
      ],
    );
  }
}

/// Choix de la ferme de rattachement.
///
/// LES FERMES VIENNENT DU SERVEUR, filtrees par RLS : on ne peut rattacher
/// quelqu'un qu'a une ferme qu'on lit soi-meme. Aucun filtre client n'est
/// pose -- ce serait faire du filtre une frontiere de securite.
class _FarmPicker extends ConsumerWidget {
  const _FarmPicker({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String? value;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(accessibleFarmsProvider);

    return farms.when(
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => Text(
        'Les fermes n ont pas pu etre lues. Sans elles, impossible de '
        'rattacher ce membre.',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.redAccent),
      ),
      data: (list) {
        if (list.isEmpty) {
          return Text(
            'Aucune ferme a proposer. Ouvrez-en une avant d inviter un '
            'agent ou un gestionnaire.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.redAccent),
          );
        }

        return DropdownButtonFormField<String>(
          initialValue: list.any((f) => f.id == value) ? value : null,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Ferme de rattachement',
            border: OutlineInputBorder(),
          ),
          hint: const Text('Choisir la ferme'),
          items: <DropdownMenuItem<String>>[
            for (final farm in list)
              DropdownMenuItem<String>(
                value: farm.id,
                child: Text(farm.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: enabled ? onChanged : null,
        );
      },
    );
  }
}
