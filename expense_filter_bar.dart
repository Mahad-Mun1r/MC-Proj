import 'package:flutter/material.dart';

import '../models/department.dart';
import '../models/expense_category.dart';
import '../models/expense_filter.dart';
import '../utils/formatters.dart';

/// Horizontal row of filter chips: department, category, date range, clear.
/// Shared by the Expenses Explorer and the Reports screen so both filter
/// the same way. It only edits an [ExpenseFilter]; the screen runs the query.
class ExpenseFilterBar extends StatelessWidget {
  const ExpenseFilterBar({
    super.key,
    required this.filter,
    required this.departments,
    required this.onChanged,
  });

  final ExpenseFilter filter;
  final List<Department> departments;
  final ValueChanged<ExpenseFilter> onChanged;

  static const _all = 'all'; // menu value meaning "no filter"

  String get _deptLabel {
    for (final d in departments) {
      if (d.id == filter.departmentId) return d.name;
    }
    return 'All departments';
  }

  Future<void> _pickRange(BuildContext context) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: filter.from != null && filter.to != null
          ? DateTimeRange(start: filter.from!, end: filter.to!)
          : null,
    );
    if (range != null) {
      onChanged(filter.copyWith(from: range.start, to: range.end));
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasRange = filter.from != null || filter.to != null;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          // ---- Department ----
          PopupMenuButton<String>(
            onSelected: (v) => onChanged(v == _all
                ? filter.copyWith(clearDepartment: true)
                : filter.copyWith(departmentId: int.parse(v))),
            itemBuilder: (_) => [
              const PopupMenuItem(value: _all, child: Text('All departments')),
              for (final d in departments)
                PopupMenuItem(value: '${d.id}', child: Text(d.name)),
            ],
            child: _FakeChip(
              icon: Icons.factory_outlined,
              label: _deptLabel,
              active: filter.departmentId != null,
            ),
          ),
          const SizedBox(width: 8),

          // ---- Category ----
          PopupMenuButton<String>(
            onSelected: (v) => onChanged(v == _all
                ? filter.copyWith(clearCategory: true)
                : filter.copyWith(category: ExpenseCategory.fromLabel(v))),
            itemBuilder: (_) => [
              const PopupMenuItem(value: _all, child: Text('All categories')),
              for (final c in ExpenseCategory.values)
                PopupMenuItem(value: c.label, child: Text(c.label)),
            ],
            child: _FakeChip(
              icon: Icons.category_outlined,
              label: filter.category?.label ?? 'All categories',
              active: filter.category != null,
            ),
          ),
          const SizedBox(width: 8),

          // ---- Date range ----
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _pickRange(context),
            child: _FakeChip(
              icon: Icons.date_range_outlined,
              label: hasRange
                  ? '${Fmt.shortDate(filter.from!)} - ${Fmt.shortDate(filter.to!)}'
                  : 'Any date',
              active: hasRange,
            ),
          ),

          // ---- Clear ----
          if (filter.hasFilters) ...[
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.clear, size: 18),
              label: const Text('Clear'),
              // Keep the search text and sort order, clear the rest.
              onPressed: () => onChanged(ExpenseFilter(
                  query: filter.query, sort: filter.sort)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Looks like a Material chip; tapping is handled by the parent
/// (PopupMenuButton / InkWell).
class _FakeChip extends StatelessWidget {
  const _FakeChip(
      {required this.icon, required this.label, required this.active});
  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: active ? scheme.secondaryContainer : null,
        border: Border.all(color: active ? scheme.secondaryContainer : scheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18),
        const SizedBox(width: 6),
        Text(label),
        const Icon(Icons.arrow_drop_down, size: 18),
      ]),
    );
  }
}

/// Human-readable lines describing the active filters (for the PDF).
List<String> describeFilter(ExpenseFilter f, List<Department> departments) {
  final lines = <String>[];
  if (f.query.trim().isNotEmpty) lines.add('Search: "${f.query.trim()}"');
  if (f.departmentId != null) {
    final d = departments.where((d) => d.id == f.departmentId);
    lines.add('Department: ${d.isEmpty ? '?' : d.first.name}');
  }
  if (f.category != null) lines.add('Category: ${f.category!.label}');
  if (f.from != null) lines.add('From: ${Fmt.date(f.from!)}');
  if (f.to != null) lines.add('To: ${Fmt.date(f.to!)}');
  lines.add('Sort: ${f.sort.label}');
  return lines;
}
