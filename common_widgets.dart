import 'package:flutter/material.dart';

import '../models/expense_category.dart';
import '../utils/formatters.dart';

/// Green for profit, red for loss. Used on every screen for consistency.
Color profitColor(BuildContext context, double value) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  if (value >= 0) return dark ? Colors.green.shade300 : Colors.green.shade700;
  return dark ? Colors.red.shade300 : Colors.red.shade700;
}

/// One icon per expense category.
IconData categoryIcon(ExpenseCategory c) => switch (c) {
      ExpenseCategory.rawMaterials => Icons.inventory_2_outlined,
      ExpenseCategory.electricity => Icons.bolt_outlined,
      ExpenseCategory.machinery => Icons.precision_manufacturing_outlined,
      ExpenseCategory.maintenance => Icons.build_outlined,
      ExpenseCategory.labor => Icons.groups_outlined,
      ExpenseCategory.other => Icons.more_horiz,
    };

/// Bold section title with an optional action on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// Shown when a list has nothing in it.
class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.icon, required this.message, this.action});
  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge),
            if (action != null) ...[const SizedBox(height: 12), action!],
          ],
        ),
      );
}

/// Small coloured "Profit Rs 1.2M" / "Deficit Rs 300K" label.
class ProfitChip extends StatelessWidget {
  const ProfitChip(this.profit, {super.key});
  final double profit;

  @override
  Widget build(BuildContext context) {
    final color = profitColor(context, profit);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(31), // ~12% opacity
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '${profit >= 0 ? 'Profit' : 'Deficit'} ${Fmt.compact(profit.abs())}',
        style: TextStyle(
            color: color, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

/// Yes/No dialog. Returns true only if the user confirms.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Delete',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel)),
      ],
    ),
  );
  return result ?? false;
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
