import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/finance_provider.dart';
import '../utils/formatters.dart';
import '../widgets/common_widgets.dart';
import '../widgets/kpi_card.dart';
import 'department_detail_screen.dart';
import 'expense_form_screen.dart';

/// Screen 1: Executive Dashboard - factory-wide KPIs, revenue allocation per
/// department, and quick navigation.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onNavigate});

  /// Switches the bottom-navigation tab (1 = Departments, 2 = Expenses, 3 = Reports).
  final ValueChanged<int> onNavigate;

  Future<void> _resetDemo(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: 'Reset demo data?',
      message: 'All departments and expenses will be replaced with the '
          'original sample data. This cannot be undone.',
      confirmLabel: 'Reset',
    );
    if (!ok || !context.mounted) return;
    await context.read<FinanceProvider>().resetDemoData();
    if (context.mounted) showSnack(context, 'Demo data restored');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FinanceProvider>();
    final f = provider.factory; // FactorySummary: sums of all departments
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Factory Dashboard'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'reset') _resetDemo(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'reset',
                child: ListTile(
                  leading: Icon(Icons.restart_alt),
                  title: Text('Reset demo data'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ExpenseFormScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
      body: RefreshIndicator(
        onRefresh: provider.refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            // ---- KPI cards (2 per row on phones, 4 on tablets) ----
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: GridView.count(
                crossAxisCount: width > 700 ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 1.45,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                children: [
                  KpiCard(
                    label: 'Total revenue',
                    value: Fmt.compact(f.totalRevenue),
                    icon: Icons.payments_outlined,
                    color: scheme.primary,
                    subtitle: '${f.departments.length} departments',
                  ),
                  KpiCard(
                    label: 'Total expenses',
                    value: Fmt.compact(f.totalExpenses),
                    icon: Icons.receipt_long_outlined,
                    color: Colors.orange.shade800,
                    subtitle: f.totalRevenue == 0
                        ? null
                        : '${Fmt.percent(f.totalExpenses / f.totalRevenue)} of revenue',
                  ),
                  KpiCard(
                    label: f.netProfit >= 0 ? 'Net profit' : 'Net loss',
                    value: Fmt.compact(f.netProfit.abs()),
                    icon: f.netProfit >= 0
                        ? Icons.trending_up
                        : Icons.trending_down,
                    color: profitColor(context, f.netProfit),
                    subtitle: 'Revenue - expenses',
                  ),
                  KpiCard(
                    label: 'Adjusted investment',
                    value: Fmt.compact(f.remainingInvestment),
                    icon: Icons.account_balance_outlined,
                    color: Colors.purple,
                    subtitle: 'of ${Fmt.compact(f.totalInvestment)} still to recover',
                  ),
                ],
              ),
            ),

            // ---- Surplus / deficit / exposure strip ----
            Card(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    _MiniStat('Surplus', Fmt.compact(f.totalSurplus),
                        profitColor(context, 1)),
                    _MiniStat('Deficit', Fmt.compact(f.totalDeficit),
                        profitColor(context, -1)),
                    _MiniStat('Net exposure', Fmt.compact(f.totalExposure),
                        scheme.onSurface),
                  ],
                ),
              ),
            ),

            // ---- Quick navigation ----
            const SectionHeader('Quick actions'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                      avatar: const Icon(Icons.factory_outlined, size: 18),
                      label: const Text('Departments'),
                      onPressed: () => onNavigate(1)),
                  ActionChip(
                      avatar: const Icon(Icons.search, size: 18),
                      label: const Text('Search expenses'),
                      onPressed: () => onNavigate(2)),
                  ActionChip(
                      avatar: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('Reports & PDF'),
                      onPressed: () => onNavigate(3)),
                ],
              ),
            ),

            // ---- Department allocation breakdown ----
            const SectionHeader('Revenue allocation by department'),
            if (provider.summaries.isEmpty)
              EmptyState(
                icon: Icons.factory_outlined,
                message: 'No departments yet.',
                action: FilledButton(
                    onPressed: () => onNavigate(1),
                    child: const Text('Add a department')),
              ),
            for (final s in provider.summaries)
              Card(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => DepartmentDetailScreen(
                            departmentId: s.department.id!)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(
                                '${s.department.name}  (${s.department.code})',
                                style: Theme.of(context).textTheme.titleSmall),
                          ),
                          ProfitChip(s.profit),
                        ]),
                        const SizedBox(height: 4),
                        // Share of total factory revenue.
                        Text(
                          '${Fmt.money(s.allocatedRevenue)} · '
                          '${Fmt.percent(f.totalRevenue == 0 ? 0 : s.allocatedRevenue / f.totalRevenue)} '
                          'of factory revenue',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        // Bar = how much of its revenue the department has spent.
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: s.allocatedRevenue == 0
                                ? 1
                                : (s.totalExpenses / s.allocatedRevenue)
                                    .clamp(0.0, 1.0),
                            minHeight: 8,
                            color: profitColor(context, s.profit),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Spent ${Fmt.compact(s.totalExpenses)} · '
                          'Investment recovered ${Fmt.percent(s.offsetProgress)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: color, fontSize: 16)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ]),
      );
}
