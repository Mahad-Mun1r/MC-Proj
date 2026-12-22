import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/expense_filter.dart';
import '../models/revenue_entry.dart';
import '../providers/finance_provider.dart';
import '../utils/formatters.dart';
import '../widgets/bar_breakdown.dart';
import '../widgets/common_widgets.dart';
import '../widgets/expense_tile.dart';
import '../widgets/investment_offset_card.dart';
import 'department_form_screen.dart';
import 'expense_form_screen.dart';

/// Screen 3: one department's revenue, itemised expenses, profit/loss and
/// investment-offset progress.
class DepartmentDetailScreen extends StatefulWidget {
  const DepartmentDetailScreen({super.key, required this.departmentId});
  final int departmentId;

  @override
  State<DepartmentDetailScreen> createState() => _DepartmentDetailScreenState();
}

class _DepartmentDetailScreenState extends State<DepartmentDetailScreen> {
  Future<List<Expense>>? _expenses;
  Future<List<RevenueEntry>>? _history;
  int _loadedRevision = -1;

  /// Re-query whenever the provider's revision changes (an expense was
  /// added, edited or deleted anywhere in the app).
  void _loadIfChanged(FinanceProvider p) {
    if (p.revision == _loadedRevision) return;
    _loadedRevision = p.revision;
    _expenses = p.searchExpenses(ExpenseFilter(departmentId: widget.departmentId));
    _history = p.revenueHistory(widget.departmentId);
  }

  Future<void> _deleteExpense(Expense e) async {
    final ok = await confirmDialog(context,
        title: 'Delete expense?', message: '"${e.title}" will be removed.');
    if (!ok || !mounted) return;
    await context.read<FinanceProvider>().deleteExpense(e.id!);
    if (mounted) showSnack(context, 'Expense deleted');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final s = provider.summaryFor(widget.departmentId);
    if (s == null) {
      // Department was deleted while this screen was open.
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Department not found.')),
      );
    }
    _loadIfChanged(provider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.department.name),
        actions: [
          IconButton(
            tooltip: 'Edit department',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => DepartmentFormScreen(department: s.department)),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  ExpenseFormScreen(initialDepartmentId: widget.departmentId)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          // ---- Profit / loss header ----
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Code ${s.department.code} · ${s.expenseCount} expenses',
                      style: text.bodySmall),
                  const SizedBox(height: 12),
                  _line('Allocated revenue', Fmt.money(s.allocatedRevenue)),
                  _line('Total expenses', '- ${Fmt.money(s.totalExpenses)}'),
                  const Divider(height: 20),
                  Row(children: [
                    Expanded(
                      child: Text(s.profit >= 0 ? 'Profit' : 'Deficit',
                          style: text.titleMedium),
                    ),
                    Text(
                      Fmt.money(s.profit.abs()),
                      style: text.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: profitColor(context, s.profit)),
                    ),
                  ]),
                  Text('Profit = revenue - total expenses', style: text.bodySmall),
                ],
              ),
            ),
          ),

          // ---- Investment offset ----
          InvestmentOffsetCard(summary: s),

          // ---- Expenses + per-category breakdown ----
          FutureBuilder<List<Expense>>(
            future: _expenses,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final list = snap.data!;
              // Group totals per category in Dart (small list, already loaded).
              final byCategory = <String, double>{};
              for (final e in list) {
                byCategory[e.category.label] =
                    (byCategory[e.category.label] ?? 0) + e.amount;
              }
              final bars = byCategory.entries
                  .map((e) => BarItem(e.key, e.value))
                  .toList()
                ..sort((a, b) => b.value.compareTo(a.value));

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (bars.isNotEmpty) ...[
                    const SectionHeader('Spending by category'),
                    BarBreakdown(items: bars),
                  ],
                  SectionHeader('Expenses (${list.length})'),
                  if (list.isEmpty)
                    const EmptyState(
                        icon: Icons.receipt_long_outlined,
                        message: 'No expenses logged yet.'),
                  for (final e in list)
                    // Swipe left to delete, tap to edit.
                    Dismissible(
                      key: ValueKey('exp-${e.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Theme.of(context).colorScheme.errorContainer,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        child: const Icon(Icons.delete_outline),
                      ),
                      confirmDismiss: (_) async {
                        await _deleteExpense(e);
                        return false; // list rebuilds from the database
                      },
                      child: ExpenseTile(
                        expense: e,
                        showDepartment: false,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => ExpenseFormScreen(expense: e)),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),

          // ---- Revenue audit log ----
          const SectionHeader('Revenue history'),
          FutureBuilder<List<RevenueEntry>>(
            future: _history,
            builder: (context, snap) {
              final entries = snap.data ?? const <RevenueEntry>[];
              if (entries.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text('No revenue entries.'),
                );
              }
              return Column(
                children: [
                  for (final r in entries)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        r.amount >= 0 ? Icons.add_circle_outline : Icons.remove_circle_outline,
                        color: profitColor(context, r.amount),
                      ),
                      title: Text(r.source),
                      subtitle: Text(Fmt.date(r.entryDate)),
                      trailing: Text(Fmt.signed(r.amount),
                          style: TextStyle(color: profitColor(context, r.amount))),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [Expanded(child: Text(label)), Text(value)]),
      );
}
