import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../application/document_pdf.dart';
import '../domain/business_document.dart';
import '../domain/document_assembly.dart';
import '../domain/legal_identity.dart';
import 'document_providers.dart';

/// Compose la piece une fois l'en-tete connu.
typedef DocumentComposer =
    BusinessDocument Function(LegalIdentity issuer, String farmName);

/// Bouton d'emission d'une piece : facture, recu, bon d'entree, bon de
/// sortie.
///
/// IL REFUSE D'IMPRIMER UNE PIECE INOPPOSABLE. Tant que l'organisation n'a
/// ni raison sociale, ni NIF, ni RCCM, ni adresse, le document sorti ne
/// vaudrait rien devant une banque ou la DGI, et il aurait pourtant l'air
/// officiel, ce qui est pire que pas de document du tout. L'ecran dit alors
/// exactement ce qui manque et a qui le demander.
class DocumentAction extends ConsumerStatefulWidget {
  const DocumentAction({
    required this.farmId,
    required this.compose,
    required this.kind,
    this.compact = false,
    super.key,
  });

  final String farmId;
  final DocumentComposer compose;
  final DocumentKind kind;

  /// Icone seule, pour une ligne de liste deja chargee.
  final bool compact;

  @override
  ConsumerState<DocumentAction> createState() => _DocumentActionState();
}

class _DocumentActionState extends ConsumerState<DocumentAction> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      return IconButton(
        tooltip: widget.kind.labelIn(context.l10n),
        icon: _busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.description_outlined, size: 20),
        onPressed: _busy ? null : _emit,
      );
    }

    return TextButton.icon(
      icon: const Icon(Icons.print_outlined, size: 18),
      label: Text(
        _busy ? context.l10n.docPreparing : widget.kind.labelIn(context.l10n),
      ),
      onPressed: _busy ? null : _emit,
    );
  }

  Future<void> _emit() async {
    final l10n = context.l10n;
    setState(() => _busy = true);

    try {
      final issuer = await ref.read(legalIdentityProvider.future);
      final farmName = await ref.read(
        documentFarmNameProvider(widget.farmId).future,
      );

      if (issuer == null) {
        _say(l10n.docNoIssuer);
        return;
      }

      if (!issuer.isComplete) {
        _say(l10n.docMissingMentions(_enumerate(issuer.missingIn(l10n), l10n)));
        return;
      }

      final document = widget.compose(issuer, farmName);
      final bytes = await buildDocumentPdf(document);

      if (!mounted) return;

      // `layoutPdf` ouvre l'apercu du systeme : de la, l'exploitant imprime,
      // enregistre ou partage. Un seul appel pour Web, Android et iOS.
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: document.fileName,
      );
    } on DocumentNotIssued catch (error) {
      _say(error.message);
    } on Object catch (error) {
      _say(describeFailure(error, action: l10n.docIssueFailedAction).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }

  /// « le NIF, le RCCM et l adresse ». Une enumeration lisible vaut mieux
  /// qu'une liste a puces dans un message court.
  static String _enumerate(List<String> items, AppLocalizations l) {
    if (items.length == 1) return items.single;
    return l.docAnd(items.sublist(0, items.length - 1).join(', '), items.last);
  }
}
