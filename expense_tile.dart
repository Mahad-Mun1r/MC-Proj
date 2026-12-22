import 'package:flutter/material.dart';

import '../models/expense.dart';
import '../utils/formatters.dart';
import 'common_widgets.dart';

/// One expense row, used by the Explorer and the Department Detail screen.
class ExpenseTile extends StatelessWidget {
  const ExpenseTile({
    super.key,
    required this.expense,
    this.showDepartment = true,
    this.onTap,
  });

  final Expense expense;
  final bool showDepartment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final parts = <String>[
      if (showDepartment && expense.departmentName != null)
        expense.departmentName!,
      expense.category.label,
      Fmt.date(expense.expenseDate),
    ];
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: scheme.secondaryContainer,
        child: Icon(categoryIcon(expense.category),
            color: scheme.onSecondaryContainer, size: 20),
      ),
      title: Text(expense.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(parts.join(' · '),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(Fmt.money(expense.amount),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          if (expense.category.isCapEx)
            Text('CapEx',
                style: TextStyle(fontSize: 11, color: scheme.tertiary)),
        ],
      ),
    );
  }
}
