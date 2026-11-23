import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../data/finance_repository.dart';
import '../domain/finance.dart';
import '../domain/justificatif.dart';
import 'finance_providers.dart';

/// Une image choisie, réduite, prête à partir.
@immutable
class PickedJustificatif {
  const PickedJustificatif({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String fileName;
  final String? mimeType;
}

/// Demande la source, puis l'image. `null` si l'utilisateur renonce.
///
/// Le poids n'est pas contrôlé ici : le dépôt le fait, après la réduction,
/// parce que sur le Web elle peut ne pas avoir eu lieu (ADR-048).
Future<PickedJustificatif?> pickJustificatif(BuildContext context) async {
  final l = context.l10n;
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(l.finProofCamera),
            onTap: () => Navigator.of(context).pop(ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l.finProofGallery),
            onTap: () => Navigator.of(context).pop(ImageSource.gallery),
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],
      ),
    ),
  );
  if (source == null) return null;

  final picked = await ImagePicker().pickImage(
    source: source,
    maxWidth: justificatifMaxWidth,
    imageQuality: justificatifQuality,
  );
  if (picked == null) return null;

  return PickedJustificatif(
    bytes: await picked.readAsBytes(),
    fileName: picked.name,
    mimeType: picked.mimeType ?? _mimeFromName(picked.name),
  );
}

String? _mimeFromName(String name) =>
    switch (name.split('.').last.toLowerCase()) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' => 'image/heic',
      _ => null,
    };

/// Message d'un échec d'envoi, déjà traduit.
String justificatifUploadError(BuildContext context, Object error) =>
    switch (error) {
      JustificatifTooLarge() => context.l10n.finProofTooLarge,
      _ => describeFailure(
        error,
        action: context.l10n.finProofUploadFailed,
      ).message,
    };

Future<void> showJustificatifsSheet(
  BuildContext context, {
  required Expense expense,
  required bool canWrite,
  required bool monthClosed,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _JustificatifsSheet(
    expense: expense,
    canWrite: canWrite,
    monthClosed: monthClosed,
  ),
);

class _JustificatifsSheet extends ConsumerStatefulWidget {
  const _JustificatifsSheet({
    required this.expense,
    required this.canWrite,
    required this.monthClosed,
  });

  final Expense expense;
  final bool canWrite;
  final bool monthClosed;

  @override
  ConsumerState<_JustificatifsSheet> createState() =>
      _JustificatifsSheetState();
}

class _JustificatifsSheetState extends ConsumerState<_JustificatifsSheet> {
  bool _busy = false;
  String? _error;

  ({String organizationId, String expenseId}) get _key => (
    organizationId: widget.expense.organizationId,
    expenseId: widget.expense.id,
  );

  void _refresh() {
    ref
      ..invalidate(expenseAttachmentsProvider(_key))
      ..invalidate(expensesProvider);
  }

  Future<void> _add() async {
    final picked = await pickJustificatif(context);
    if (picked == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(financeRepositoryProvider)
          .attachToExpense(
            organizationId: widget.expense.organizationId,
            expenseId: widget.expense.id,
            fileName: picked.fileName,
            bytes: picked.bytes,
            mimeType: picked.mimeType,
          );
      _refresh();
      if (mounted) setState(() => _busy = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = justificatifUploadError(context, error);
      });
    }
  }

  Future<void> _remove(AttachmentLink link) async {
    final l = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l.finProofRemoveConfirm),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.finProofRemove),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(financeRepositoryProvider).removeAttachment(link.id);
      _refresh();
      if (mounted) setState(() => _busy = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (error) {
          JustificatifNotRemovable() => l.finProofNotRemovable,
          _ => describeFailure(error, action: l.finProofRemoveFailed).message,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final links = ref.watch(expenseAttachmentsProvider(_key));
    final count = links.value?.length ?? 0;
    final canAdd = widget.canWrite && count < maxJustificatifsPerExpense;
    final canRemove = widget.canWrite && !widget.monthClosed;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          WoussonSpacing.lg,
          0,
          WoussonSpacing.lg,
          WoussonSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l.finProofTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.md),
            if (widget.monthClosed && widget.canWrite) ...<Widget>[
              WoussonNotification(message: l.finProofClosedMonth),
              const SizedBox(height: WoussonSpacing.md),
            ],
            links.when(
              loading: () => const WoussonLoader.inline(),
              error: (_, _) =>
                  WoussonNotification.error(message: l.finProofLoadFailed),
              data: (list) => list.isEmpty
                  ? Text(
                      l.finProofNone,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    )
                  : Wrap(
                      spacing: WoussonSpacing.sm,
                      runSpacing: WoussonSpacing.sm,
                      children: <Widget>[
                        for (final link in list)
                          _Thumbnail(
                            link: link,
                            onRemove: canRemove && !_busy
                                ? () => _remove(link)
                                : null,
                          ),
                      ],
                    ),
            ),
            if (widget.canWrite &&
                count >= maxJustificatifsPerExpense) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              Text(
                l.finProofLimit,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
              ),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],
            if (canAdd) ...<Widget>[
              const SizedBox(height: WoussonSpacing.lg),
              WoussonButton.secondary(
                label: l.finProofAdd,
                icon: Icons.add_a_photo_outlined,
                loading: _busy,
                expanded: true,
                onPressed: _busy || links.isLoading ? null : _add,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.link, required this.onRemove});

  static const double _size = 96;

  final AttachmentLink link;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        InkWell(
          borderRadius: BorderRadius.circular(WoussonRadius.control),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => _FullScreenJustificatif(link: link),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(WoussonRadius.control),
            child: Image.network(
              link.signedUrl,
              width: _size,
              height: _size,
              fit: BoxFit.cover,
              semanticLabel: link.fileName,
              errorBuilder: (_, _, _) => const SizedBox(
                width: _size,
                height: _size,
                child: Icon(
                  Icons.broken_image_outlined,
                  color: WoussonColors.textMuted,
                ),
              ),
            ),
          ),
        ),
        if (onRemove != null)
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: context.l10n.finProofRemove,
              icon: const Icon(Icons.close, size: 18),
              style: IconButton.styleFrom(backgroundColor: WoussonColors.white),
              onPressed: onRemove,
            ),
          ),
      ],
    );
  }
}

class _FullScreenJustificatif extends StatelessWidget {
  const _FullScreenJustificatif({required this.link});

  final AttachmentLink link;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.finProofTitle)),
      body: Center(
        child: InteractiveViewer(
          maxScale: 5,
          child: Image.network(
            link.signedUrl,
            semanticLabel: link.fileName,
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : const WoussonLoader.inline(),
            errorBuilder: (_, _, _) => const Icon(
              Icons.broken_image_outlined,
              size: 48,
              color: WoussonColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
