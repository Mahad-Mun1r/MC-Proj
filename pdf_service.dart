import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/expense.dart';
import '../models/expense_category.dart';
import '../models/financial_summary.dart';
import '../utils/formatters.dart';

/// Everything that goes into one PDF report. The Reports screen fills this in
/// from its current filters, so the PDF always matches what is on screen.
class ReportData {
  final FactorySummary factory; // KPIs (whole factory or filtered departments)
  final List<String> activeFilters; // human-readable filter lines
  final Map<ExpenseCategory, double> categoryTotals;
  final List<Expense> expenses; // itemised list (already filtered + sorted)

  const ReportData({
    required this.factory,
    required this.activeFilters,
    required this.categoryTotals,
    required this.expenses,
  });
}

/// Builds the PDF with the `pdf` package, then previews / shares / saves it
/// with `printing` and `path_provider`.
///
/// Storage: files go to the app's own documents folder
/// (getApplicationDocumentsDirectory). That needs NO storage permission on
/// any Android version. To put a copy somewhere else (Downloads, Drive,
/// WhatsApp...) the user picks it in the system share sheet.
class PdfService {
  PdfService._();

  static const _brand = PdfColor.fromInt(0xFF1E5AA8);
  static const _green = PdfColor.fromInt(0xFF2E7D32);
  static const _red = PdfColor.fromInt(0xFFC62828);
  static const _light = PdfColor.fromInt(0xFFEEF3FA);

  static String fileName() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'factory_report_${n.year}${two(n.month)}${two(n.day)}_'
        '${two(n.hour)}${two(n.minute)}.pdf';
  }

  /// Turns ReportData into PDF bytes.
  /// MultiPage breaks long expense tables over several pages automatically.
  static Future<Uint8List> build(ReportData data,
      [PdfPageFormat format = PdfPageFormat.a4]) async {
    final doc = pw.Document(
      title: 'Factory Expense & Revenue Report',
      author: 'Factory Tracker',
    );
    final f = data.factory;

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => _header(),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
        ),
        build: (ctx) => [
          // 1. Factory KPIs
          _title('Factory summary'),
          pw.Row(children: [
            _kpi('Total revenue', Fmt.money(f.totalRevenue), _brand),
            _kpi('Total expenses', Fmt.money(f.totalExpenses), PdfColors.orange800),
            _kpi(f.netProfit >= 0 ? 'Net profit' : 'Net loss',
                Fmt.money(f.netProfit.abs()), f.netProfit >= 0 ? _green : _red),
            _kpi('Remaining investment', Fmt.money(f.remainingInvestment),
                PdfColors.purple700),
          ]),
          pw.SizedBox(height: 6),
          pw.Text(
            'Total investment ${Fmt.money(f.totalInvestment)}  |  '
            'Surplus ${Fmt.money(f.totalSurplus)}  |  '
            'Deficit ${Fmt.money(f.totalDeficit)}  |  '
            'Net exposure ${Fmt.money(f.totalExposure)}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),

          // 2. Active filters
          _title('Active filters'),
          pw.Text(
            data.activeFilters.isEmpty
                ? 'None (all departments, all categories, all dates)'
                : data.activeFilters.join('   |   '),
            style: const pw.TextStyle(fontSize: 10),
          ),

          // 3. Department profit/loss + investment offset
          _title('Department profit / loss and investment offset'),
          _table(
            headers: const [
              'Department', 'Revenue', 'Expenses', 'Profit / Deficit',
              'Investment', 'Offset', 'Remaining', 'Surplus'
            ],
            rows: [
              for (final d in f.departments)
                [
                  '${d.department.name} (${d.department.code})',
                  Fmt.money(d.allocatedRevenue),
                  Fmt.money(d.totalExpenses),
                  Fmt.signed(d.profit),
                  Fmt.money(d.initialInvestment),
                  Fmt.percent(d.offsetProgress),
                  Fmt.money(d.effectiveInvestment),
                  Fmt.money(d.surplus),
                ],
            ],
            numericFrom: 1,
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Profit = Revenue - Expenses.  Remaining = max(0, Investment - Profit).  '
            'Surplus = profit left after the investment is fully recovered.',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),

          // 4. Category breakdown with simple bars
          _title('Expenses by category'),
          ..._categoryBars(data.categoryTotals),

          // 5. Itemised expenses
          _title('Itemised expenses (${data.expenses.length})'),
          if (data.expenses.isEmpty)
            pw.Text('No expenses match the selected filters.')
          else
            _table(
              headers: const ['Date', 'Department', 'Category', 'Title', 'Amount'],
              rows: [
                for (final e in data.expenses)
                  [
                    Fmt.date(e.expenseDate),
                    e.departmentName ?? '-',
                    e.category.label,
                    e.title,
                    Fmt.money(e.amount),
                  ],
              ],
              numericFrom: 4,
            ),
          pw.SizedBox(height: 6),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Total: ${Fmt.money(data.expenses.fold(0.0, (s, e) => s + e.amount))}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  // ---- Actions ----------------------------------------------------------

  /// Opens the Android share sheet (save to Files/Drive, email, WhatsApp...).
  static Future<void> share(Uint8List bytes) =>
      Printing.sharePdf(bytes: bytes, filename: fileName());

  /// Opens the system print dialog (also offers "Save as PDF").
  static Future<void> printDoc(Uint8List bytes) =>
      Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName());

  /// Saves into the app's documents folder. No permission needed.
  /// Returns the full path so the UI can show it.
  static Future<String> saveLocally(Uint8List bytes) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, fileName()));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  // ---- Small layout helpers ---------------------------------------------

  static pw.Widget _header() => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        margin: const pw.EdgeInsets.only(bottom: 8),
        decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _brand, width: 2))),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Factory Expense & Revenue Report',
                style: pw.TextStyle(
                    fontSize: 16, fontWeight: pw.FontWeight.bold, color: _brand)),
            pw.Text('Generated ${Fmt.date(DateTime.now())}',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          ],
        ),
      );

  static pw.Widget _title(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
        child: pw.Text(text,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      );

  static pw.Widget _kpi(String label, String value, PdfColor color) =>
      pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 6),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: _light,
            border: pw.Border(left: pw.BorderSide(color: color, width: 3)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(label,
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
              pw.SizedBox(height: 3),
              pw.Text(value,
                  style: pw.TextStyle(
                      fontSize: 11, fontWeight: pw.FontWeight.bold, color: color)),
            ],
          ),
        ),
      );

  /// Striped table; columns from [numericFrom] onwards are right-aligned.
  static pw.Widget _table({
    required List<String> headers,
    required List<List<String>> rows,
    required int numericFrom,
  }) =>
      pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows,
        border: null,
        headerStyle: pw.TextStyle(
            fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: _brand),
        cellStyle: const pw.TextStyle(fontSize: 8),
        oddRowDecoration: const pw.BoxDecoration(color: _light),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        cellAlignments: {
          for (var i = 0; i < headers.length; i++)
            i: i >= numericFrom ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
        },
      );

  /// Horizontal bars drawn with plain containers (no chart package needed).
  static List<pw.Widget> _categoryBars(Map<ExpenseCategory, double> totals) {
    if (totals.isEmpty) return [pw.Text('No data.')];
    final max = totals.values.reduce((a, b) => a > b ? a : b);
    final sum = totals.values.fold(0.0, (a, b) => a + b);
    return [
      for (final e in totals.entries)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Row(children: [
            pw.SizedBox(
                width: 90,
                child: pw.Text(e.key.label, style: const pw.TextStyle(fontSize: 9))),
            pw.Expanded(
              // Bar length = share of the biggest category (flex out of 1000).
              child: pw.Builder(builder: (_) {
                final filled = (e.value / max * 1000).round().clamp(1, 1000);
                return pw.Row(children: [
                  pw.Expanded(
                    flex: filled,
                    child: pw.Container(height: 10, color: _brand),
                  ),
                  if (filled < 1000)
                    pw.Expanded(flex: 1000 - filled, child: pw.SizedBox()),
                ]);
              }),
            ),
            pw.SizedBox(
              width: 130,
              child: pw.Text(
                '${Fmt.money(e.value)} (${Fmt.percent(e.value / sum)})',
                textAlign: pw.TextAlign.right,
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
          ]),
        ),
    ];
  }
}
