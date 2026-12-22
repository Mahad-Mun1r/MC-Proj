import 'expense_category.dart';

/// A single expense logged by a department. Maps to the `expenses` table.
class Expense {
  final int? id;
  final int departmentId; // FK -> departments.id
  final ExpenseCategory category;
  final String title;
  final double amount;
  final DateTime expenseDate;
  final String notes;

  /// Not a column of `expenses`: filled in when a query JOINs `departments`,
  /// so lists can show the department name without a second lookup.
  final String? departmentName;

  const Expense({
    this.id,
    required this.departmentId,
    required this.category,
    required this.title,
    required this.amount,
    required this.expenseDate,
    this.notes = '',
    this.departmentName,
  });

  /// Dates are stored as 'yyyy-MM-dd' text. That format sorts correctly as a
  /// string, so ORDER BY and BETWEEN work on it directly in SQL.
  static String dateToDb(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'department_id': departmentId,
        'category': category.label,
        'title': title,
        'amount': amount,
        'expense_date': dateToDb(expenseDate),
        'notes': notes,
      };

  factory Expense.fromMap(Map<String, Object?> map) => Expense(
        id: map['id'] as int,
        departmentId: map['department_id'] as int,
        category: ExpenseCategory.fromLabel(map['category'] as String),
        title: map['title'] as String,
        amount: (map['amount'] as num).toDouble(),
        expenseDate: DateTime.parse(map['expense_date'] as String),
        notes: (map['notes'] as String?) ?? '',
        departmentName: map['department_name'] as String?,
      );

  Expense copyWith({
    int? id,
    int? departmentId,
    ExpenseCategory? category,
    String? title,
    double? amount,
    DateTime? expenseDate,
    String? notes,
  }) =>
      Expense(
        id: id ?? this.id,
        departmentId: departmentId ?? this.departmentId,
        category: category ?? this.category,
        title: title ?? this.title,
        amount: amount ?? this.amount,
        expenseDate: expenseDate ?? this.expenseDate,
        notes: notes ?? this.notes,
        departmentName: departmentName,
      );
}
