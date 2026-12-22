import 'package:flutter/material.dart';

import '../models/financial_summary.dart';
import '../utils/formatters.dart';
import 'common_widgets.dart';

/// Shows how far a department's profit has paid back its initial investment.
///
///   profit > 0 : bar fills by offset / investment; any profit beyond the
///                investment is shown as surplus.
///   profit < 0 : bar stays empty and the deficit adds to net exposure.
class InvestmentOffsetCard extends StatelessWidget {
  const InvestmentOffsetCard({super.key, required this.summary});
  final DepartmentSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final text = Theme.of(context).textTheme;
    final green = profitColor(context, 1);
    final red = profitColor(context, -1);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Investment recovery', style: text.titleSmall),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: s.offsetProgress,
                minHeight: 14,
                color: s.isProfitable ? green : red,
              ),
            ),
            const SizedBox(height: 6),
            Text('${Fmt.percent(s.offsetProgress)} of '
                '${Fmt.money(s.initialInvestment)} recovered'),
            const Divider(height: 24),
            _row('Initial investment', Fmt.money(s.initialInvestment)),
            _row('Offset by profit', Fmt.money(s.investmentOffset),
                color: green),
            _row('Remaining investment', Fmt.money(s.effectiveInvestment)),
            if (s.surplus > 0)
              _row('Surplus (after full recovery)', Fmt.money(s.surplus),
                  color: green, bold: true),
            if (s.deficit > 0) ...[
              _row('Operating shortfall', Fmt.money(s.deficit), color: red),
              _row('Net exposure (remaining + shortfall)',
                  Fmt.money(s.netExposure),
                  color: red, bold: true),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {Color? color, bool bold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value,
              style: TextStyle(
                  color: color,
                  fontWeight: bold ? FontWeight.bold : FontWeight.w500)),
        ]),
      );
}
