import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/expense_category.dart';
import '../models/expense_filter.dart';
import '../models/financial_summary.dart';
import '../providers/finance_provider.dart';
import '../services/pdf_service.dart';
import '../utils/formatters.dart';
import '../widgets/bar_breakdown.dart';
import '../widgets/common_widgets.dart';
import '../widgets/expense_filter_bar.dart';

/// Screen 6: Reports and PDF export.
///
/// - Filter by department, category and date range (same bar as Explorer).
/// - Bar charts: spending by category (SQL GROUP BY) and by department.
/// - Department profit/loss and investment-offset table.
/// - Export the same data as a PDF: preview, share, print, or save.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

/// Both query results the screen needs, loaded together.
class _ReportResult {
  final List<Expense> expenses;
  final Map<ExpenseCategory, double> categoryTotals;
  const _ReportResult(this.expenses, this.categoryTotals);
}

class _ReportsScreenState extends State<ReportsScreen> {
  ExpenseFilter _filter = const ExpenseFilter();
  Future<_ReportResult>? _data;
  int _loadedRevision = -1;
  bool _busy = false;

  Future<_ReportResult> _load(FinanceProvider p, ExpenseFilter f) async {
    final results = await Future.wait([
      p.searchExpenses(f),
      p.categoryTotals(f),
    ]);
    return _ReportResult(results[0] as List<Expense>,
        results[1] as Map<ExpenseCategory, double>);
  }

  void _setFilter(ExpenseFilter f) => setState(() {
        _filter = f;
        _data = _load(context.read<FinanceProvider>(), f);
      });

  /// Profit/offset table: all departments, or just the filtered one.
  /// Profit uses ALL of a department's expenses, since revenue is not dated.
  FactorySummary _summaryFor(FinanceProvider p) => FactorySummary(
        _filter.departmentId == null
            ? p.summaries
            : p.summaries
                .where((s) => s.department.id == _filter.departmentId)
                .toList(),
      );

  /// Builds ReportData from what is on screen and runs one PDF action.
  Future<void> _export(String action) async {
    final p = context.read<FinanceProvider>();
    final data = await _data;
    if (data == null || !mounted) return;
    final report = ReportData(
      factory: _summaryFor(p),
      activeFilters: describeFilter(_filter, p.departments),
      categoryTotals: data.categoryTotals,
      expenses: data.expenses,
    );

    if (action == 'preview') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _PdfPreviewScreen(report: report)),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final bytes = await PdfService.build(report);
      switch (action) {
        case 'share':
          await PdfService.share(bytes);
        case 'print':
          await PdfService.printDoc(bytes);
        case 'save':
          final path = await PdfService.saveLocally(bytes);
          if (mounted) showSnack(context, 'Saved to $path');
      }
    } catch (e) {
      if (mounted) showSnack(context, 'PDF failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    if (provider.revision != _loadedRevision) {
      _loadedRevision = provider.revision;
      _data = _load(provider, _filter);
    }
    final summary = _summaryFor(provider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 32),
        children: [
          ExpenseFilterBar(
            filter: _filter,
            departments: provider.departments,
            onChanged: _setFilter,
          ),

          // ---- PDF export buttons ----
          Card(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Icon(Icons.picture_as_pdf_outlined),
                    const SizedBox(width: 8),
                    Text('Export PDF report',
                        style: Theme.of(context).textTheme.titleSmall),
                  ]),
                  const SizedBox(height: 4),
                  Text('Uses the filters above.',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton.icon(
                        onPressed: _busy ? null : () => _export('preview'),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('Preview')),
                    OutlinedButton.icon(
                        onPressed: _busy ? null : () => _export('share'),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Share')),
                    OutlinedButton.icon(
                        onPressed: _busy ? null : () => _export('save'),
                        icon: const Icon(Icons.save_alt),
                        label: const Text('Save')),
                    OutlinedButton.icon(
                        onPressed: _busy ? null : () => _export('print'),
                        icon: const Icon(Icons.print_outlined),
                        label: const Text('Print')),
                  ]),
                ],
              ),
            ),
          ),

          FutureBuilder<_ReportResult>(
            future: _data,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final data = snap.data!;
              final total = data.expenses.fold(0.0, (s, e) => s + e.amount);

              // Spending per department within the filtered expenses.
              final byDept = <String, double>{};
              for (final e in data.expenses) {
                final name = e.departmentName ?? '?';
                byDept[name] = (byDept[name] ?? 0) + e.amount;
              }
              final deptBars = byDept.entries
                  .map((e) => BarItem(e.key, e.value,
                      color: Theme.of(context).colorScheme.tertiary))
                  .toList()
                ..sort((a, b) => b.value.compareTo(a.value));

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader('Filtered spending',
                      trailing: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                            '${data.expenses.length} items · ${Fmt.money(total)}'),
                      )),
                  const SectionHeader('By category'),
                  BarBreakdown(items: [
                    for (final e in data.categoryTotals.entries)
                      BarItem(e.key.label, e.value, icon: categoryIcon(e.key)),
                  ]),
                  const SectionHeader('By department'),
                  BarBreakdown(items: deptBars),
                ],
              );
            },
          ),

          // ---- Profit / loss and investment offset table ----
          const SectionHeader('Department profit / loss'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: DataTable(
              columnSpacing: 20,
              headingRowHeight: 40,
              columns: const [
                DataColumn(label: Text('Department')),
                DataColumn(label: Text('Revenue'), numeric: true),
                DataColumn(label: Text('Expenses'), numeric: true),
                DataColumn(label: Text('Profit'), numeric: true),
                DataColumn(label: Text('Offset'), numeric: true),
                DataColumn(label: Text('Remaining'), numeric: true),
                DataColumn(label: Text('Surplus'), numeric: true),
              ],
              rows: [
                for (final d in summary.departments)
                  DataRow(cells: [
                    DataCell(Text(d.department.name)),
                    DataCell(Text(Fmt.compact(d.allocatedRevenue))),
                    DataCell(Text(Fmt.compact(d.totalExpenses))),
                    DataCell(Text(
                      '${d.profit < 0 ? '-' : ''}${Fmt.compact(d.profit.abs())}',
                      style: TextStyle(color: profitColor(context, d.profit)),
                    )),
                    DataCell(Text(Fmt.percent(d.offsetProgress))),
                    DataCell(Text(Fmt.compact(d.effectiveInvestment))),
                    DataCell(Text(Fmt.compact(d.surplus))),
                  ]),
                DataRow(cells: [
                  const DataCell(Text('Total',
                      style: TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(Fmt.compact(summary.totalRevenue))),
                  DataCell(Text(Fmt.compact(summary.totalExpenses))),
                  DataCell(Text(
                    '${summary.netProfit < 0 ? '-' : ''}${Fmt.compact(summary.netProfit.abs())}',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: profitColor(context, summary.netProfit)),
                  )),
                  const DataCell(Text('')),
                  DataCell(Text(Fmt.compact(summary.remainingInvestment))),
                  DataCell(Text(Fmt.compact(summary.totalSurplus))),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen PDF preview using the `printing` package's PdfPreview widget.
/// Its toolbar also has built-in print and share buttons.
class _PdfPreviewScreen extends StatelessWidget {
  const _PdfPreviewScreen({required this.report});
  final ReportData report;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('PDF preview')),
        body: PdfPreview(
          build: (format) => PdfService.build(report, format),
          initialPageFormat: PdfPageFormat.a4,
          pdfFileName: PdfService.fileName(),
          canChangeOrientation: false,
          canDebug: false,
        ),
      );
}
