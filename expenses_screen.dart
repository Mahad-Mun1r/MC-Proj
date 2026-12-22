import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/expense_filter.dart';
import '../providers/finance_provider.dart';
import '../utils/formatters.dart';
import '../widgets/common_widgets.dart';
import '../widgets/expense_filter_bar.dart';
import '../widgets/expense_tile.dart';
import 'expense_form_screen.dart';

/// Screen 5: Expenses Explorer - search, filter and sort.
///
/// The screen only keeps an [ExpenseFilter]. Every change builds a new
/// filter and runs ONE SQL query (DatabaseHelper.getExpenses):
///   search  -> WHERE title/notes/department name LIKE '%text%'
///   filters -> WHERE department_id = ? AND category = ? AND date BETWEEN
///   sort    -> ORDER BY (from the ExpenseSort enum)
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  ExpenseFilter _filter = const ExpenseFilter();
  Future<List<Expense>>? _results;
  int _loadedRevision = -1;

  @override
  void dispose() {
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _setFilter(ExpenseFilter f) {
    setState(() {
      _filter = f;
      _results = context.read<FinanceProvider>().searchExpenses(f);
    });
  }

  /// Wait 300 ms after the last key press before querying, instead of
  /// running a query on every single letter.
  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300),
        () => _setFilter(_filter.copyWith(query: text)));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    // Data changed elsewhere (new expense, reset...) -> run the query again.
    if (provider.revision != _loadedRevision) {
      _loadedRevision = provider.revision;
      _results = provider.searchExpenses(_filter);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        actions: [
          PopupMenuButton<ExpenseSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            initialValue: _filter.sort,
            onSelected: (s) => _setFilter(_filter.copyWith(sort: s)),
            itemBuilder: (_) => [
              for (final s in ExpenseSort.values)
                CheckedPopupMenuItem(
                    value: s, checked: s == _filter.sort, child: Text(s.label)),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add expense',
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ExpenseFormScreen())),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search title, notes or department',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          _setFilter(_filter.copyWith(query: ''));
                        },
                      ),
              ),
            ),
          ),
          ExpenseFilterBar(
            filter: _filter,
            departments: provider.departments,
            onChanged: _setFilter,
          ),
          const SizedBox(height: 4),
          Expanded(
            child: FutureBuilder<List<Expense>>(
              future: _results,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = snap.data!;
                final total = list.fold(0.0, (s, e) => s + e.amount);
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      child: Row(children: [
                        Expanded(
                          child: Text('${list.length} result(s) · ${_filter.sort.label}',
                              style: Theme.of(context).textTheme.bodySmall),
                        ),
                        Text('Total ${Fmt.money(total)}',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ]),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: list.isEmpty
                          ? const EmptyState(
                              icon: Icons.search_off,
                              message: 'No expenses match your search or filters.')
                          : ListView.separated(
                              padding: const EdgeInsets.only(bottom: 88),
                              itemCount: list.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1, indent: 72),
                              itemBuilder: (_, i) => ExpenseTile(
                                expense: list[i],
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          ExpenseFormScreen(expense: list[i])),
                                ),
                              ),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
