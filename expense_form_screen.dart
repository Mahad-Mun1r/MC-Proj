import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/expense.dart';
import '../models/expense_category.dart';
import '../providers/finance_provider.dart';
import '../utils/formatters.dart';
import '../widgets/common_widgets.dart';

/// Screen 4: add a new expense or edit an existing one.
///
/// Validation rules:
///   - a department must be selected
///   - title cannot be empty
///   - amount must be a number greater than zero
///   - date cannot be in the future or before the year 2000
class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({super.key, this.expense, this.initialDepartmentId});

  final Expense? expense; // null = add mode
  final int? initialDepartmentId; // pre-selects a department when adding

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  static final _firstDate = DateTime(2000);

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  int? _departmentId;
  late ExpenseCategory _category;
  late DateTime _date;
  bool _saving = false;

  bool get _isEdit => widget.expense != null;

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    final e = widget.expense;
    _title = TextEditingController(text: e?.title ?? '');
    _amount = TextEditingController(
        text: e == null ? '' : e.amount.toStringAsFixed(e.amount % 1 == 0 ? 0 : 2));
    _notes = TextEditingController(text: e?.notes ?? '');
    _departmentId = e?.departmentId ?? widget.initialDepartmentId;
    _category = e?.category ?? ExpenseCategory.rawMaterials;
    _date = e?.expenseDate ?? _today;
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(_today) ? _today : _date,
      firstDate: _firstDate,
      lastDate: _today, // future dates cannot be picked
    );
    if (picked != null) setState(() => _date = picked);
  }

  String? _validateDate() {
    if (_date.isAfter(_today)) return 'Date cannot be in the future';
    if (_date.isBefore(_firstDate)) return 'Date is too far in the past';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final expense = Expense(
      id: widget.expense?.id,
      departmentId: _departmentId!,
      category: _category,
      title: _title.text.trim(),
      amount: double.parse(_amount.text.trim()),
      expenseDate: _date,
      notes: _notes.text.trim(),
    );
    await context.read<FinanceProvider>().saveExpense(expense);
    if (!mounted) return;
    showSnack(context, _isEdit ? 'Expense updated' : 'Expense added');
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context,
        title: 'Delete expense?', message: '"${widget.expense!.title}" will be removed.');
    if (!ok || !mounted) return;
    await context.read<FinanceProvider>().deleteExpense(widget.expense!.id!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final departments = context.watch<FinanceProvider>().departments;
    // If the pre-selected department no longer exists, clear it.
    if (_departmentId != null && !departments.any((d) => d.id == _departmentId)) {
      _departmentId = null;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit expense' : 'Add expense'),
        actions: [
          if (_isEdit)
            IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: _delete),
        ],
      ),
      body: departments.isEmpty
          ? const EmptyState(
              icon: Icons.factory_outlined,
              message: 'Add a department first, then log its expenses.')
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ---- Department selector ----
                  DropdownButtonFormField<int>(
                    // `value` keeps this compatible with older Flutter 3 releases.
                    value: _departmentId,
                    decoration: const InputDecoration(
                        labelText: 'Department',
                        prefixIcon: Icon(Icons.factory_outlined)),
                    items: [
                      for (final d in departments)
                        DropdownMenuItem(value: d.id, child: Text(d.name)),
                    ],
                    onChanged: (v) => setState(() => _departmentId = v),
                    validator: (v) => v == null ? 'Select a department' : null,
                  ),
                  const SizedBox(height: 16),

                  // ---- Category chips ----
                  Text('Category', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final c in ExpenseCategory.values)
                        ChoiceChip(
                          avatar: Icon(categoryIcon(c), size: 18),
                          label: Text(c.label),
                          selected: _category == c,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ---- Title ----
                  TextFormField(
                    controller: _title,
                    decoration: const InputDecoration(
                        labelText: 'Title', prefixIcon: Icon(Icons.title)),
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Title cannot be empty' : null,
                  ),
                  const SizedBox(height: 16),

                  // ---- Amount ----
                  TextFormField(
                    controller: _amount,
                    decoration: const InputDecoration(
                        labelText: 'Amount (Rs)',
                        prefixIcon: Icon(Icons.payments_outlined)),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                    ],
                    validator: (v) {
                      final n = double.tryParse((v ?? '').trim());
                      if (n == null) return 'Enter a valid amount';
                      if (n <= 0) return 'Amount must be greater than zero';
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),

                  // ---- Date (FormField so it takes part in validation) ----
                  FormField<DateTime>(
                    validator: (_) => _validateDate(),
                    builder: (field) => InkWell(
                      onTap: _pickDate,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Expense date',
                          prefixIcon: const Icon(Icons.calendar_today_outlined),
                          errorText: field.errorText,
                        ),
                        child: Text(Fmt.date(_date)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ---- Notes ----
                  TextFormField(
                    controller: _notes,
                    decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        prefixIcon: Icon(Icons.notes)),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save),
                    label: Text(_isEdit ? 'Save changes' : 'Add expense'),
                  ),
                ],
              ),
            ),
    );
  }
}
