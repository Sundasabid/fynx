import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:csv/csv.dart' show Csv;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../domain/entities/transaction.dart';
import 'analytics_aggregator.dart';
import 'package:penny/core/money/money.dart';
import 'local_dates.dart';

enum ExportDataset { history, analytics }

enum ExportFileFormat { csv, pdf }

/// Turns already-loaded, already-filtered data into a CSV or PDF file and
/// hands it to the OS share sheet. No new backend call, no new Firestore
/// read — everything here operates on data the app already has in memory
/// via `TransactionBloc`, scoped to the signed-in user the same way every
/// other screen already is.
class ExportService {
  ExportService._();

  // Through LocalDates, so an exported row reads as the day the person
  // spent the money and not as the UTC instant it is stored at. A late
  // evening entry used to export under the day before (CLAUDE.md §5).
  static String _date(DateTime when) => LocalDates.format(when, 'yyyy-MM-dd');
  static String _dateTime(DateTime when) =>
      LocalDates.format(when, 'yyyy-MM-dd HH:mm');
  static String _month(DateTime when) => LocalDates.format(when, 'MMMM yyyy');

  // ---------------------------------------------------------------------
  // CSV generation — pure string building, safe to unit test directly.
  // ---------------------------------------------------------------------

  static String historyCsv(List<TransactionEntity> transactions) {
    final rows = <List<dynamic>>[
      ['Date', 'Merchant', 'Category', 'Type', 'Amount', 'Payment Method'],
      for (final t in transactions)
        [
          _dateTime(t.dateTime),
          t.merchant,
          t.category,
          t.isIncome ? 'Income' : 'Expense',
          Money.toInput(t.amountMinor),
          t.paymentMethod,
        ],
    ];
    return Csv().encode(rows);
  }

  static String analyticsSummaryCsv({
    required List<CategoryTotal> categoryTotals,
    required List<MonthlyTotal> monthlyTotals,
    required String currencyCode,
  }) {
    final rows = <List<dynamic>>[
      ['Category Breakdown'],
      ['Category', 'Total Expense'],
      for (final c in categoryTotals) [c.category, Money.toInput(c.totalMinor)],
      [],
      ['Monthly Trends'],
      ['Month', 'Income', 'Expense'],
      for (final m in monthlyTotals)
        [
          _month(m.month),
          Money.toInput(m.incomeMinor),
          Money.toInput(m.expenseMinor),
        ],
    ];
    return Csv().encode(rows);
  }

  // ---------------------------------------------------------------------
  // PDF generation
  // ---------------------------------------------------------------------

  static Future<Uint8List> historyPdf({
    required List<TransactionEntity> transactions,
    required DateTime start,
    required DateTime end,
    required String currencyCode,
  }) async {
    final doc = pw.Document();
    final totalIncomeMinor = transactions
        .where((t) => t.isIncome)
        .fold(0, (total, t) => total + t.amountMinor);
    final totalExpenseMinor = transactions
        .where((t) => !t.isIncome)
        .fold(0, (total, t) => total + t.amountMinor);

    doc.addPage(
      pw.MultiPage(
        header: (context) => _pdfHeader('Transaction History', start, end),
        build: (context) => [
          _pdfSummaryRow({
            'Total Income': '${Money.format(totalIncomeMinor)} $currencyCode',
            'Total Expense': '${Money.format(totalExpenseMinor)} $currencyCode',
            'Net':
                '${Money.format(totalIncomeMinor - totalExpenseMinor)} '
                '$currencyCode',
            'Transactions': '${transactions.length}',
          }),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellAlignment: pw.Alignment.centerLeft,
            headers: ['Date', 'Merchant', 'Category', 'Type', 'Amount'],
            data: [
              for (final t in transactions)
                [
                  _date(t.dateTime),
                  t.merchant,
                  t.category,
                  t.isIncome ? 'Income' : 'Expense',
                  '${t.isIncome ? '+' : '-'}'
                      '${Money.format(t.amountMinor)}',
                ],
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  static Future<Uint8List> analyticsSummaryPdf({
    required List<CategoryTotal> categoryTotals,
    required List<MonthlyTotal> monthlyTotals,
    required DateTime start,
    required DateTime end,
    required String currencyCode,
  }) async {
    final doc = pw.Document();
    final totalExpenseMinor = categoryTotals.fold(
      0,
      (total, c) => total + c.totalMinor,
    );

    doc.addPage(
      pw.MultiPage(
        header: (context) => _pdfHeader('Analytics Summary', start, end),
        build: (context) => [
          pw.Text(
            'Spending by Category',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headers: ['Category', 'Total', '% of Spend'],
            data: [
              for (final c in categoryTotals)
                [
                  c.category,
                  '${Money.format(c.totalMinor)} $currencyCode',
                  totalExpenseMinor == 0
                      ? '0%'
                      : '${(c.totalMinor / totalExpenseMinor * 100).round()}%',
                ],
            ],
          ),
          pw.SizedBox(height: 24),
          pw.Text(
            'Monthly Trends',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headers: ['Month', 'Income', 'Expense'],
            data: [
              for (final m in monthlyTotals)
                [
                  _month(m.month),
                  '${Money.format(m.incomeMinor)} $currencyCode',
                  '${Money.format(m.expenseMinor)} $currencyCode',
                ],
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _pdfHeader(String title, DateTime start, DateTime end) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Fynx',
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 20,
                color: PdfColor.fromHex('#18B27A'),
              ),
            ),
            pw.Text(
              _date(DateTime.now()),
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
            ),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          title,
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16),
        ),
        pw.Text(
          '${_date(start)} to ${_date(end)}',
          style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey600),
        ),
        pw.Divider(height: 20),
      ],
    );
  }

  static pw.Widget _pdfSummaryRow(Map<String, String> stats) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        for (final entry in stats.entries)
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                entry.key,
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey600,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                entry.value,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------
  // Orchestration: generate + write to a temp file + hand off to the OS
  // share sheet. No storage permission needed — the share sheet is the
  // one place the user chooses where the file actually ends up.
  // ---------------------------------------------------------------------

  static Future<void> exportAndShare({
    required ExportDataset dataset,
    required ExportFileFormat format,
    required DateTime start,
    required DateTime end,
    required List<TransactionEntity> allTransactions,

    /// The code the amounts are written in. The export used to say `PKR`
    /// whatever currency the account was set to (audit H18).
    required String currencyCode,
  }) async {
    final inRange = AnalyticsAggregator.filterByRange(
      allTransactions,
      start,
      end,
    );
    final fileStamp = '${_date(start)}_to_${_date(end)}';
    final baseName = dataset == ExportDataset.history
        ? 'fynx_history_$fileStamp'
        : 'fynx_analytics_$fileStamp';

    late final String path;
    late final String mimeType;

    if (format == ExportFileFormat.csv) {
      // On another isolate: building the CSV for a 200-row window measures
      // about 23 ms in the Dart VM, which is more than a frame (audit M8).
      final content = await Isolate.run(
        () => dataset == ExportDataset.history
            ? historyCsv(inRange)
            : analyticsSummaryCsv(
                categoryTotals: AnalyticsAggregator.categoryBreakdown(inRange),
                monthlyTotals: AnalyticsAggregator.monthlyTrends(
                  allTransactions,
                ),
                currencyCode: currencyCode,
              ),
      );
      final dir = await getTemporaryDirectory();
      path = '${dir.path}/$baseName.csv';
      await File(path).writeAsString(content);
      mimeType = 'text/csv';
    } else {
      // The one that really needed it. Laying out and rendering the PDF for
      // the same window measures over two seconds in the Dart VM; on the UI
      // isolate that is a frozen screen, a tapped button that looks dead, and
      // an ANR warning on a slower Android phone (audit M8).
      //
      // Safe to send: the `pdf` package's default Helvetica is built in, so
      // nothing here reads an asset through the root bundle, which an isolate
      // with no binary messenger could not do.
      final bytes = await Isolate.run(
        () => dataset == ExportDataset.history
            ? historyPdf(
                transactions: inRange,
                start: start,
                end: end,
                currencyCode: currencyCode,
              )
            : analyticsSummaryPdf(
                categoryTotals: AnalyticsAggregator.categoryBreakdown(inRange),
                monthlyTotals: AnalyticsAggregator.monthlyTrends(
                  allTransactions,
                ),
                start: start,
                end: end,
                currencyCode: currencyCode,
              ),
      );
      final dir = await getTemporaryDirectory();
      path = '${dir.path}/$baseName.pdf';
      await File(path).writeAsBytes(bytes);
      mimeType = 'application/pdf';
    }

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: mimeType)],
        subject: dataset == ExportDataset.history
            ? 'Fynx Transaction History'
            : 'Fynx Analytics Summary',
      ),
    );
  }
}
