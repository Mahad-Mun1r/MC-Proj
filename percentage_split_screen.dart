import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/finance_provider.dart';
import '../utils/formatters.dart';
import '../widgets/common_widgets.dart';

/// Divide one factory revenue pool across departments by percentage.
///
///   department revenue = pool * percent / 100
///
/// The percentages must add up to exactly 100. Saving runs in one SQLite
/// transaction, and every change is logged in `revenue_entries`.
class PercentageSplitScreen extends StatefulWidget {
  const PercentageSplitScreen({super.key});

  @override
  State<PercentageSplitScreen> createState() => _PercentageSplitScreenState();
}

class _PercentageSplitScreenState extends State<PercentageSplitScreen> {
  late final TextEditingController _pool;
  final Map<int, TextEditingController> _pct = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final provider = context.read<FinanceProvider>();
    final total = provider.factory.totalRevenue;
    // Start from the current split so the user only adjusts what they need.
    _pool = TextEditingController(text: total.toStringAsFixed(0));
    for (final s in provider.summaries) {
      final share = total == 0 ? 0.0 : s.allocatedRevenue / total * 100;
      _pct[s.department.id!] =
          TextEditingController(text: share.toStringAsFixed(1));
    }
  }

  @override
  void dispose() {
    _pool.dispose();
    for (final c in _pct.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get _poolValue => double.tryParse(_pool.text.trim()) ?? 0;
  double _pctOf(int id) => double.tryParse(_pct[id]!.text.trim()) ?? 0;
  double get _pctTotal => _pct.keys.fold(0.0, (s, id) => s + _pctOf(id));

  // Allow a tiny rounding tolerance (e.g. 33.3 + 33.3 + 33.4).
  bool get _isValid => (_pctTotal - 100).abs() < 0.05 && _poolValue > 0;

  void _splitEvenly() {
    final each = 100 / _pct.length;
    setState(() {
      for (final c in _pct.values) {
        c.text = each.toStringAsFixed(2);
      }
    });
  }

  Future<void> _apply() async {
    setState(() => _saving = true);
    await context.read<FinanceProvider>().applyPercentageSplit(
          _poolValue,
          {for (final id in _pct.keys) id: _pctOf(id)},
        );
    if (!mounted) return;
    showSnack(context, 'Revenue split applied');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final summaries = context.watch<FinanceProvider>().summaries;
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    final ok = (_pctTotal - 100).abs() < 0.05;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Split revenue by %'),
        actions: [
          TextButton(onPressed: _splitEvenly, child: const Text('Even split')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _pool,
            decoration: const InputDecoration(
              labelText: 'Total factory revenue pool (Rs)',
              prefixIcon: Icon(Icons.savings_outlined),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: digits,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          for (final s in summaries)
            if (_pct.containsKey(s.department.id))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.department.name),
                        Text(
                          '= ${Fmt.money(_poolValue * _pctOf(s.department.id!) / 100)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _pct[s.department.id!],
                      decoration: const InputDecoration(
                          suffixText: '%', isDense: true),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: digits,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ]),
              ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Total'),
            trailing: Text(
              '${_pctTotal.toStringAsFixed(1)}%',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: profitColor(context, ok ? 1 : -1),
              ),
            ),
            subtitle: ok ? null : const Text('Percentages must add up to 100%'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _isValid && !_saving ? _apply : null,
            icon: const Icon(Icons.check),
            label: const Text('Apply split'),
          ),
        ],
      ),
    );
  }
}
