import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../documents/application/document_pdf.dart';
import '../domain/report_document.dart';

const PdfColor _ink = PdfColor.fromInt(0xFF124483);
const PdfColor _muted = PdfColor.fromInt(0xFF6B7280);
const PdfColor _rule = PdfColor.fromInt(0xFFC0D9F6);
const PdfColor _wash = PdfColor.fromInt(0xFFE9F1FC);
const PdfColor _warning = PdfColor.fromInt(0xFF9A3412);

/// Rend un rapport en PDF, avec l'en-tête et la police des pièces.
Future<Uint8List> buildReportPdf(ReportDocument report) async {
  final pdf = pw.Document(
    title: report.title,
    author: report.issuer.headerName,
    producer: 'Wousson',
    theme: await documentPdfTheme(),
  );

  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.symmetric(horizontal: 36, vertical: 40),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          '${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
      ),
      build: (context) => <pw.Widget>[
        issuerHeader(
          issuer: report.issuer,
          heading: report.heading,
          dateLine: report.dateLine,
        ),
        pw.SizedBox(height: 20),
        pw.Text(
          report.title,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
        ),
        if (report.notice != null) ...<pw.Widget>[
          pw.SizedBox(height: 6),
          pw.Text(
            report.notice!,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _warning,
            ),
          ),
        ],
        for (final section in report.sections) ...<pw.Widget>[
          pw.SizedBox(height: 18),
          pw.Text(
            section.title,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          switch (section) {
            ReportFacts(:final facts) => _facts(facts),
            ReportTable() => _table(section),
          },
        ],
      ],
    ),
  );

  return pdf.save();
}

pw.Widget _facts(List<(String, String)> facts) => pw.Column(
  children: <pw.Widget>[
    for (final (label, value) in facts)
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.5)),
        ),
        child: pw.Row(
          children: <pw.Widget>[
            pw.Expanded(
              child: pw.Text(
                label,
                style: const pw.TextStyle(fontSize: 10, color: _muted),
              ),
            ),
            pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
          ],
        ),
      ),
  ],
);

pw.Widget _table(ReportTable table) {
  pw.Widget cell(String text, int column, {bool bold = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    child: pw.Text(
      text,
      textAlign: column == 0 ? pw.TextAlign.left : pw.TextAlign.right,
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: bold ? _ink : null,
      ),
    ),
  );

  pw.TableRow row(
    List<String> values, {
    bool bold = false,
    bool wash = false,
  }) => pw.TableRow(
    decoration: wash ? const pw.BoxDecoration(color: _wash) : null,
    children: <pw.Widget>[
      for (var i = 0; i < values.length; i++) cell(values[i], i, bold: bold),
    ],
  );

  return pw.Table(
    border: const pw.TableBorder(
      horizontalInside: pw.BorderSide(color: _rule, width: 0.5),
      bottom: pw.BorderSide(color: _rule, width: 0.5),
    ),
    columnWidths: <int, pw.TableColumnWidth>{0: const pw.FlexColumnWidth(2)},
    defaultColumnWidth: const pw.FlexColumnWidth(),
    children: <pw.TableRow>[
      row(table.headers, bold: true, wash: true),
      for (final r in table.rows) row(r),
      if (table.total != null) row(table.total!, bold: true, wash: true),
    ],
  );
}
