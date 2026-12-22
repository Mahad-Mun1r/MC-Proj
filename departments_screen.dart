import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/financial_summary.dart';
import '../providers/finance_provider.dart';
import '../utils/formatters.dart';
import '../widgets/common_widgets.dart';
import 'department_detail_screen.dart';
import 'department_form_screen.dart';
import 'percentage_split_screen.dart';

/// Screen 2: Departments list and revenue allocation.
/// Add / edit / delete departments and open the percentage-split tool.
class DepartmentsScreen extends StatelessWidget {
  const DepartmentsScreen({super.key});

  void _openForm(BuildContext context, [DepartmentSummary? s]) {
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => DepartmentFormScreen(department: s?.department)),
    );
  }

  Future<void> _delete(BuildContext context, DepartmentSummary s) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete ${s.department.name}?',
      message: 'This also deletes its ${s.expenseCount} expense(s) and its '
          'revenue history (ON DELETE CASCADE).',
    );
    if (!ok || !context.mounted) return;
    await context.read<FinanceProvider>().deleteDepartment(s.department.id!);
    if (context.mounted) showSnack(context, '${s.department.name} deleted');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final summaries = provider.summaries;
    final total = provider.factory.totalRevenue;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Departments'),
        actions: [
          IconButton(
            tooltip: 'Split revenue by percentage',
            icon: const Icon(Icons.pie_chart_outline),
            onPressed: summaries.isEmpty
                ? null
                : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const PercentageSplitScreen()),
                    ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Department'),
      ),
      body: summaries.isEmpty
          ? EmptyState(
              icon: Icons.factory_outlined,
              message: 'No departments yet.\nTap "+ Department" to add one.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Text(
                  'Factory revenue pool: ${Fmt.money(total)}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                for (final s in summaries)
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => DepartmentDetailScreen(
                                departmentId: s.department.id!)),
                      ),
                      leading: CircleAvatar(
                        child: Text(s.department.code.length > 3
                            ? s.department.code.substring(0, 3)
                            : s.department.code),
                      ),
                      title: Text(s.department.name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Revenue ${Fmt.money(s.allocatedRevenue)} '
                              '(${Fmt.percent(total == 0 ? 0 : s.allocatedRevenue / total)})'),
                          Text('Investment ${Fmt.money(s.initialInvestment)}'),
                          const SizedBox(height: 4),
                          ProfitChip(s.profit),
                        ],
                      ),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'edit') _openForm(context, s);
                          if (v == 'delete') _delete(context, s);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
