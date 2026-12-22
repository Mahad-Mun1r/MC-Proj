import 'package:flutter/material.dart';

import '../utils/formatters.dart';

/// One bar in a [BarBreakdown].
class BarItem {
  final String label;
  final double value;
  final Color? color;
  final IconData? icon;
  const BarItem(this.label, this.value, {this.color, this.icon});
}

/// A simple horizontal bar chart built from plain widgets, so no chart
/// package is needed.
///
/// Each bar's length = value / largest value, and the label shows the
/// amount and its share of the total.
class BarBreakdown extends StatelessWidget {
  const BarBreakdown({super.key, required this.items});
  final List<BarItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No data for the selected filters.'),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final max = items.map((i) => i.value).reduce((a, b) => a > b ? a : b);
    final total = items.fold(0.0, (s, i) => s + i.value);

    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  if (item.icon != null) ...[
                    Icon(item.icon, size: 16),
                    const SizedBox(width: 6),
                  ],
                  Expanded(child: Text(item.label)),
                  Text(
                    '${Fmt.compact(item.value)} · '
                    '${Fmt.percent(total == 0 ? 0 : item.value / total)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ]),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: max == 0 ? 0 : item.value / max,
                    minHeight: 10,
                    backgroundColor: scheme.surfaceContainerHighest,
                    color: item.color ?? scheme.primary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
