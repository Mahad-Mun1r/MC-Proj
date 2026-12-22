import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/department.dart';
import '../providers/finance_provider.dart';
import '../widgets/common_widgets.dart';

/// Add a new department (department == null) or edit an existing one.
///
/// Revenue can be entered as a direct amount here. To divide a revenue pool
/// across all departments by percentage, use the Percentage Split screen.
class DepartmentFormScreen extends StatefulWidget {
  const DepartmentFormScreen({super.key, this.department});
  final Department? department;

  @override
  State<DepartmentFormScreen> createState() => _DepartmentFormScreenState();
}

class _DepartmentFormScreenState extends State<DepartmentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _revenue;
  late final TextEditingController _investment;
  bool _saving = false;

  bool get _isEdit => widget.department != null;

  @override
  void initState() {
    super.initState();
    final d = widget.department;
    _name = TextEditingController(text: d?.name ?? '');
    _code = TextEditingController(text: d?.code ?? '');
    _revenue = TextEditingController(
        text: d == null ? '' : d.allocatedRevenue.toStringAsFixed(0));
    _investment = TextEditingController(
        text: d == null ? '' : d.initialInvestment.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _revenue.dispose();
    _investment.dispose();
    super.dispose();
  }

  /// Amounts may be 0 (a new department may have no revenue yet) but not
  /// negative or non-numeric.
  String? _validateAmount(String? v) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null) return 'Enter a number';
    if (n < 0) return 'Cannot be negative';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<FinanceProvider>();
    final code = _code.text.trim().toUpperCase();

    setState(() => _saving = true);
    // UNIQUE check before saving, so the user sees a friendly message
    // instead of an SQLite constraint error.
    if (await provider.isCodeTaken(code, excludeId: widget.department?.id)) {
      setState(() => _saving = false);
      if (mounted) showSnack(context, 'Code "$code" is already used');
      return;
    }

    final dept = Department(
      id: widget.department?.id,
      name: _name.text.trim(),
      code: code,
      allocatedRevenue: double.parse(_revenue.text.trim()),
      initialInvestment: double.parse(_investment.text.trim()),
      createdAt: widget.department?.createdAt ?? DateTime.now(),
    );
    if (_isEdit) {
      await provider.updateDepartment(dept);
    } else {
      await provider.addDepartment(dept);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit department' : 'New department')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                  labelText: 'Department name', prefixIcon: Icon(Icons.factory)),
              textCapitalization: TextCapitalization.words,
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Name is required' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _code,
              decoration: const InputDecoration(
                  labelText: 'Short code (e.g. ASM)', prefixIcon: Icon(Icons.tag)),
              textCapitalization: TextCapitalization.characters,
              maxLength: 6,
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return 'Code is required';
                if (!RegExp(r'^[A-Za-z0-9]+$').hasMatch(t)) {
                  return 'Letters and numbers only';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _revenue,
              decoration: const InputDecoration(
                labelText: 'Allocated revenue (Rs)',
                prefixIcon: Icon(Icons.payments_outlined),
                helperText: 'Direct amount. Use "Split by %" on the list for a pool.',
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: digits,
              validator: _validateAmount,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _investment,
              decoration: const InputDecoration(
                labelText: 'Initial investment (Rs)',
                prefixIcon: Icon(Icons.account_balance_outlined),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: digits,
              validator: _validateAmount,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: Text(_isEdit ? 'Save changes' : 'Add department'),
            ),
          ],
        ),
      ),
    );
  }
}
