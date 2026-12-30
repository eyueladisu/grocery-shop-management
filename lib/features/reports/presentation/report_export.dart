import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_saver/file_saver.dart';
import 'package:pdf/widgets.dart' as pw;

/// One table inside a report.
class ReportSection {
  const ReportSection({
    required this.title,
    required this.headers,
    required this.rows,
  });

  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

/// Builds the report and opens the phone's "Save as" screen.
/// Returns null if the user closes that screen without saving.
Future<String?> saveReport({
  required bool asPdf,
  required String fileName,
  required String title,
  required List<ReportSection> sections,
}) async {
  final bytes = asPdf
      ? await _buildPdf(title, sections)
      : _buildExcel(title, sections);

  return FileSaver.instance.saveAs(
    name: fileName,
    bytes: bytes,
    fileExtension: asPdf ? 'pdf' : 'xlsx',
    mimeType: asPdf ? MimeType.pdf : MimeType.microsoftExcel,
  );
}

Future<Uint8List> _buildPdf(String title, List<ReportSection> sections) {
  final document = pw.Document();
  document.addPage(
    pw.MultiPage(
      maxPages: 500,
      build: (context) => [
        pw.Text(
          title,
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        for (final section in sections) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            section.title,
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (section.rows.isEmpty)
            pw.Text('Nothing recorded.')
          else
            pw.TableHelper.fromTextArray(
              headers: section.headers,
              data: section.rows,
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
        ],
      ],
    ),
  );
  return document.save();
}

Uint8List _buildExcel(String title, List<ReportSection> sections) {
  final excel = Excel.createExcel();
  final sheet = excel['Report'];
  excel.setDefaultSheet('Report');
  excel.delete('Sheet1');

  List<CellValue> cells(List<String> values) => [
    for (final value in values) TextCellValue(value),
  ];

  sheet.appendRow(cells([title]));
  for (final section in sections) {
    sheet.appendRow(cells(['']));
    sheet.appendRow(cells([section.title]));
    sheet.appendRow(cells(section.headers));
    for (final row in section.rows) {
      sheet.appendRow(cells(row));
    }
  }

  return Uint8List.fromList(excel.encode()!);
}
