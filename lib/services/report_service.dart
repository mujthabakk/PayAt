import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../core/constants.dart';
import '../models/payment.dart';

/// Builds, downloads, prints and shares reports.
class ReportService {
  static final _num = NumberFormat('#,##,##0.00', 'en_IN');
  static String _rs(double v) => '${AppConfig.currency} ${_num.format(v)}';
  static final _d = DateFormat('dd-MM-yyyy');

  static String fileName(String ext) =>
      'payment-report-${DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now())}.$ext';

  static pw.ThemeData? _cachedTheme;
  static bool _fontFailed = false;

  /// Loads Noto Sans once (needs internet the first time).
  static Future<pw.ThemeData?> _theme() async {
    if (_cachedTheme != null || _fontFailed) return _cachedTheme;
    try {
      final fonts = await Future.wait([
        PdfGoogleFonts.notoSansRegular(),
        PdfGoogleFonts.notoSansBold(),
      ]).timeout(const Duration(seconds: 8));
      return _cachedTheme = pw.ThemeData.withFont(
        base: fonts[0],
        bold: fonts[1],
      );
    } catch (_) {
      _fontFailed = true;
      return null;
    }
  }

  /// Entries in the report are listed by S.No ascending.
  static List<Payment> _ordered(List<Payment> list) =>
      [...list]..sort((a, b) => a.sn.compareTo(b.sn));

  static Future<Uint8List> buildPdf({
    required List<Payment> payments,
    required String period,
    required String generatedBy,
  }) async {
    final stats = PaymentStats.from(payments);
    final rows = _ordered(payments);
    const primary = PdfColor.fromInt(0xFF4F46E5);
    const light = PdfColor.fromInt(0xFFEEF2FF);
    const grey = PdfColor.fromInt(0xFF6B7280);

    // With a Unicode font, names in any language print correctly; without one
    // (offline) we fall back to plain Latin text.
    final theme = await _theme();
    const cur = AppConfig.pdfCurrency;
    String rs(double v) => '$cur ${_num.format(v)}';
    String c(String s) {
      final plain = s.replaceAll(RegExp('[—–]'), '-');
      return theme != null
          ? plain
          : plain.replaceAll(RegExp(r'[^\x00-\xFF]'), '?');
    }

    final doc = pw.Document(
      title: 'Payment Report',
      author: AppConfig.appName,
      theme: theme,
    );

    pw.Widget stat(String label, String value) => pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        margin: const pw.EdgeInsets.only(right: 8),
        decoration: pw.BoxDecoration(
          color: light,
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: grey)),
            pw.SizedBox(height: 4),
            pw.Text(
              value,
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      ),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (ctx) => ctx.pageNumber == 1
            ? pw.SizedBox()
            : pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 10),
                child: pw.Text(
                  c('Payment Report — $period'),
                  style: const pw.TextStyle(fontSize: 9, color: grey),
                ),
              ),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Generated ${DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now())} by ${c(generatedBy)}',
              style: const pw.TextStyle(fontSize: 8, color: grey),
            ),
            pw.Text(
              'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: grey),
            ),
          ],
        ),
        build: (ctx) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: primary,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      AppConfig.appName,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Payment Report',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  c(period),
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            children: [
              stat('TOTAL AMOUNT', rs(stats.total)),
              stat('PERSONS', '${stats.persons}'),
              stat('ENTRIES', '${stats.entries}'),
              stat('AVERAGE', rs(stats.average)),
            ],
          ),
          pw.SizedBox(height: 10),
          if (stats.byMode.isNotEmpty)
            pw.Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in stats.byMode.entries)
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(
                      c(
                        '${e.key}: ${rs(e.value)} (${stats.countByMode[e.key]})',
                      ),
                      style: const pw.TextStyle(fontSize: 8.5),
                    ),
                  ),
              ],
            ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: ['S.No', 'Name', 'Phone', 'Amount', 'Mode', 'Date'],
            data: [
              for (final p in rows)
                [
                  '${p.sn}',
                  c(p.name),
                  c(p.phone),
                  _num.format(p.amount),
                  c(p.mode),
                  _d.format(p.createdAt),
                ],
            ],
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9.5,
            ),
            headerDecoration: const pw.BoxDecoration(color: primary),
            cellStyle: const pw.TextStyle(fontSize: 9),
            oddRowDecoration: const pw.BoxDecoration(color: light),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            border: null,
            columnWidths: {
              0: const pw.FixedColumnWidth(36),
              1: const pw.FlexColumnWidth(3),
              2: const pw.FlexColumnWidth(2.2),
              3: const pw.FlexColumnWidth(1.8),
              4: const pw.FlexColumnWidth(1.6),
              5: const pw.FlexColumnWidth(1.6),
            },
            cellAlignments: {
              0: pw.Alignment.center,
              3: pw.Alignment.centerRight,
            },
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: const pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: primary, width: 1.5)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'GRAND TOTAL  (${stats.entries} entries)',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
                pw.Text(
                  rs(stats.total),
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Web: downloads the file. Phone: opens the share/save sheet.
  static Future<void> downloadPdf(Uint8List bytes) =>
      Printing.sharePdf(bytes: bytes, filename: fileName('pdf'));

  static Future<void> printPdf(Uint8List bytes) =>
      Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName('pdf'));

  static Future<void> sharePdf(Uint8List bytes, String summary) {
    final name = fileName('pdf');
    return SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
        fileNameOverrides: [name],
        subject: 'Payment Report',
        text: summary,
      ),
    );
  }

  static String csv(List<Payment> payments) {
    String esc(String s) =>
        s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
    final b = StringBuffer('S.No,Name,Phone,Amount,Payment Mode,Date,Note\n');
    for (final p in _ordered(payments)) {
      b.writeln(
        [
          '${p.sn}',
          esc(p.name),
          esc(p.phone),
          p.amount.toStringAsFixed(2),
          esc(p.mode),
          _d.format(p.createdAt),
          esc(p.note),
        ].join(','),
      );
    }
    return b.toString();
  }

  /// Excel-friendly CSV (UTF-8 with BOM so Excel reads ₹ and names correctly).
  static Future<void> shareCsv(List<Payment> payments) {
    final name = fileName('csv');
    final bytes = Uint8List.fromList([
      0xEF,
      0xBB,
      0xBF,
      ...utf8.encode(csv(payments)),
    ]);
    return SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'text/csv', name: name)],
        fileNameOverrides: [name],
        subject: 'Payment Report (CSV)',
      ),
    );
  }

  /// Plain-text report that pastes well into WhatsApp, SMS or email.
  static String text(List<Payment> payments, String period) {
    final s = PaymentStats.from(payments);
    final b = StringBuffer()
      ..writeln('*${AppConfig.appName} — Payment Report*')
      ..writeln(period)
      ..writeln()
      ..writeln('Total: ${_rs(s.total)}')
      ..writeln('Persons: ${s.persons}   Entries: ${s.entries}')
      ..writeln();
    for (final e in s.byMode.entries) {
      b.writeln('${e.key}: ${_rs(e.value)} (${s.countByMode[e.key]})');
    }
    b.writeln('\nS.No | Name | Phone | Amount | Mode');
    for (final p in _ordered(payments)) {
      b.writeln(
        '${p.sn}. ${p.name} | ${p.phone} | ${_rs(p.amount)} | ${p.mode}',
      );
    }
    return b.toString();
  }

  static Future<void> shareText(List<Payment> payments, String period) =>
      SharePlus.instance.share(
        ShareParams(text: text(payments, period), subject: 'Payment Report'),
      );
}
