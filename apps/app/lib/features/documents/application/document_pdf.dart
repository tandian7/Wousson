import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/i18n/l10n.dart';
import '../../../shared/models/measurement_unit.dart';
import '../domain/business_document.dart';
import '../domain/document_format.dart';
import '../domain/legal_identity.dart';

/// Rend une piece en PDF.
///
/// LA POLICE EST EMBARQUEE : Inter, celle de l’application. Les polices
/// standard du format (Helvetica) n’ont ni « Œ » ni « ’ » : « Œufs »
/// sortait « ufs » sur presque chaque facture, sans aucune erreur. Le moteur
/// n’embarque que les glyphes utilises, le fichier reste leger.
///
/// A4 PORTRAIT, une seule fois. Les trois pieces partagent la meme mise en
/// page : l'exploitant les classe dans le meme dossier, et une facture qui
/// ne ressemble pas au recu de la meme vente se lit deux fois plus mal.
Future<Uint8List> buildDocumentPdf(BusinessDocument document) async {
  final pdf = pw.Document(
    title: document.number,
    author: document.issuer.headerName,
    producer: 'Wousson',
    theme: await documentPdfTheme(),
  );

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.symmetric(horizontal: 36, vertical: 40),
      footer: (context) => _footer(context, document),
      build: (context) => <pw.Widget>[
        _header(document),
        pw.SizedBox(height: 24),
        _parties(document),
        pw.SizedBox(height: 20),
        _lines(document),
        if (document.total != null) ...<pw.Widget>[
          pw.SizedBox(height: 12),
          _total(document),
        ],
        if (document.fields.isNotEmpty) ...<pw.Widget>[
          pw.SizedBox(height: 20),
          _fields(document.fields),
        ],
        pw.SizedBox(height: 32),
        _signatures(document),
      ],
    ),
  );

  return pdf.save();
}

Future<pw.ThemeData>? _theme;

/// Chargee une fois par session. Un echec n’est pas garde en cache : la
/// piece suivante retente.
/// Inter, partagée par les pièces et les rapports (ADR-051).
Future<pw.ThemeData> documentPdfTheme() => _theme ??= _loadTheme();

Future<pw.ThemeData> _loadTheme() async {
  try {
    final regular = await rootBundle.load('assets/fonts/Inter-Regular.ttf');
    final bold = await rootBundle.load('assets/fonts/Inter-Bold.ttf');
    return pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
    );
  } catch (_) {
    _theme = null;
    rethrow;
  }
}

// Bleu de marque, repris de `WoussonColors.bluePrimary`. Redeclare ici
// plutot qu'importe : un `Color` Flutter n'est pas un `PdfColor`, et la
// conversion couterait un import de la couche theme dans un module qui ne
// dessine aucun widget.
const PdfColor _ink = PdfColor.fromInt(0xFF124483);
const PdfColor _muted = PdfColor.fromInt(0xFF6B7280);
const PdfColor _rule = PdfColor.fromInt(0xFFC0D9F6);
const PdfColor _wash = PdfColor.fromInt(0xFFE9F1FC);

pw.Widget _header(BusinessDocument document) => issuerHeader(
  issuer: document.issuer,
  heading: document.kind.headingIn(currentL10n),
  reference: document.number,
  dateLine: currentL10n.docDateOn(formatDocumentDate(document.issuedOn)),
);

/// L’en-tête commun aux pièces et aux rapports : l’émetteur à gauche,
/// le titre du document à droite.
pw.Widget issuerHeader({
  required LegalIdentity issuer,
  required String heading,
  required String dateLine,
  String? reference,
}) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: <pw.Widget>[
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Text(
              issuer.headerName,
              style: pw.TextStyle(
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
              ),
            ),
            if (issuer.legalForm != null)
              pw.Text(
                issuer.legalForm!,
                style: const pw.TextStyle(fontSize: 9, color: _muted),
              ),
            if (!issuer.isComplete)
              pw.Text(
                currentL10n.docIncompleteMentions,
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
            pw.SizedBox(height: 6),
            ...issuerLines(issuer).map(
              (line) => pw.Text(
                line,
                style: const pw.TextStyle(fontSize: 9, color: _muted),
              ),
            ),
          ],
        ),
      ),
      pw.SizedBox(width: 16),
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: const pw.BoxDecoration(color: _wash),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: <pw.Widget>[
            pw.Text(
              heading,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
              ),
            ),
            if (reference != null) ...<pw.Widget>[
              pw.SizedBox(height: 4),
              pw.Text(
                reference,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
            pw.SizedBox(height: 2),
            pw.Text(
              dateLine,
              style: const pw.TextStyle(fontSize: 9, color: _muted),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Les mentions qui rendent l'emetteur identifiable.
///
/// Une mention obligatoire absente s'imprime « Xxxxx » (ADR-029). Une
/// mention facultative absente disparait.
@visibleForTesting
List<String> issuerLines(LegalIdentity issuer) => <String>[
  issuer.address ?? LegalIdentity.placeholder,
  if (issuer.phone != null || issuer.contactEmail != null)
    <String>[
      if (issuer.phone != null) issuer.phone!,
      if (issuer.contactEmail != null) issuer.contactEmail!,
    ].join('  -  '),
  currentL10n.docTaxId(issuer.taxId ?? LegalIdentity.placeholder),
  currentL10n.docTradeRegister(
    issuer.tradeRegister ?? LegalIdentity.placeholder,
  ),
  if (issuer.taxRegime != null) currentL10n.docTaxRegime(issuer.taxRegime!),
];

pw.Widget _parties(BusinessDocument document) {
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: <pw.Widget>[
      pw.Expanded(
        child: _block(currentL10n.docFarm, <String>[document.farmName]),
      ),
      if (document.counterpartyName != null) ...<pw.Widget>[
        pw.SizedBox(width: 16),
        pw.Expanded(
          child: _block(
            document.counterpartyLabel ?? currentL10n.docRecipient,
            <String>[
              document.counterpartyName!,
              if (document.counterpartyPhone != null)
                document.counterpartyPhone!,
            ],
          ),
        ),
      ],
    ],
  );
}

pw.Widget _block(String label, List<String> values) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: <pw.Widget>[
    pw.Text(
      label.toUpperCase(),
      style: const pw.TextStyle(fontSize: 8, color: _muted, letterSpacing: 0.8),
    ),
    pw.SizedBox(height: 3),
    ...values.map(
      (value) => pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
    ),
  ],
);

pw.Widget _lines(BusinessDocument document) {
  // LES COLONNES DE PRIX N'APPARAISSENT QUE SI ELLES ONT UN SENS. Un bon de
  // sortie d'aliment n'a pas de prix unitaire ; afficher une colonne vide
  // ferait croire a une information perdue.
  final priced = document.lines.any((l) => l.unitPrice != null);
  final quantified = document.lines.any((l) => l.quantity != null);

  return pw.Table(
    border: const pw.TableBorder(
      horizontalInside: pw.BorderSide(color: _rule, width: 0.5),
      top: pw.BorderSide(color: _rule),
      bottom: pw.BorderSide(color: _rule),
    ),
    columnWidths: <int, pw.TableColumnWidth>{
      0: const pw.FlexColumnWidth(4),
      1: const pw.FlexColumnWidth(1.4),
      2: const pw.FlexColumnWidth(1.6),
      3: const pw.FlexColumnWidth(1.6),
    },
    children: <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _wash),
        children: <pw.Widget>[
          _cell(currentL10n.docDesignation, header: true),
          _cell(
            quantified ? currentL10n.docQuantity : '',
            header: true,
            right: true,
          ),
          _cell(
            priced ? currentL10n.docUnitPrice : '',
            header: true,
            right: true,
          ),
          _cell(currentL10n.docAmount, header: true, right: true),
        ],
      ),
      ...document.lines.map(
        (line) => pw.TableRow(
          children: <pw.Widget>[
            _cell(line.designation),
            _cell(
              line.quantity == null
                  ? ''
                  : '${formatDocumentQuantity(line.quantity!)}'
                        '${line.unit == null ? '' : ' ${MeasurementUnit.fromWire(line.unit!)?.pluralIn(currentL10n).toLowerCase() ?? line.unit}'}',
              right: true,
            ),
            _cell(
              line.unitPrice == null || document.currency == null
                  ? ''
                  : formatDocumentAmount(line.unitPrice!, document.currency!),
              right: true,
            ),
            _cell(
              line.total == null || document.currency == null
                  ? ''
                  : formatDocumentAmount(line.total!, document.currency!),
              right: true,
            ),
          ],
        ),
      ),
    ],
  );
}

pw.Widget _cell(String text, {bool header = false, bool right = false}) =>
    pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: pw.Text(
        text,
        textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: header ? 9 : 10,
          color: header ? _ink : PdfColors.black,
          fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );

pw.Widget _total(BusinessDocument document) {
  final currency = document.currency;
  if (currency == null) return pw.SizedBox();

  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.end,
    children: <pw.Widget>[
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: const pw.BoxDecoration(color: _wash),
        child: pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          children: <pw.Widget>[
            pw.Text(
              '${document.totalLabel ?? currentL10n.docTotal}  ',
              style: const pw.TextStyle(fontSize: 10, color: _muted),
            ),
            pw.Text(
              formatDocumentAmount(document.total!, currency),
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

pw.Widget _fields(List<DocumentField> fields) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: fields
      .map(
        (field) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 3),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.SizedBox(
                width: 120,
                child: pw.Text(
                  field.label,
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ),
              pw.Expanded(
                child: pw.Text(
                  field.value,
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      )
      .toList(),
);

/// Deux emplacements de signature.
///
/// UNE PIECE SE SIGNE. Un bon de sortie sans signature du receveur ne prouve
/// pas la remise, et c'est precisement ce qu'on demande a un bon.
pw.Widget _signatures(BusinessDocument document) {
  final droite = switch (document.kind) {
    DocumentKind.invoice => currentL10n.docSignCustomer,
    DocumentKind.receipt => currentL10n.docSignCustomer,
    DocumentKind.entryVoucher => currentL10n.docSignDeliverer,
    DocumentKind.exitVoucher => currentL10n.docSignReceiver,
  };

  return pw.Row(
    children: <pw.Widget>[
      pw.Expanded(child: _signature(currentL10n.docSignFarm)),
      pw.SizedBox(width: 40),
      pw.Expanded(child: _signature(droite)),
    ],
  );
}

pw.Widget _signature(String label) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: <pw.Widget>[
    pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: _muted)),
    pw.SizedBox(height: 34),
    pw.Container(height: 0.5, color: _rule),
  ],
);

pw.Widget _footer(pw.Context context, BusinessDocument document) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 12),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: <pw.Widget>[
      pw.Text(
        '${document.kind.headingIn(currentL10n)} ${document.number}',
        style: const pw.TextStyle(fontSize: 8, color: _muted),
      ),
      pw.Text(
        currentL10n.docPageOf(context.pageNumber, context.pagesCount),
        style: const pw.TextStyle(fontSize: 8, color: _muted),
      ),
    ],
  ),
);
