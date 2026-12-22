import 'expense.dart';
import 'expense_category.dart';

/// Sort options for the Expenses Explorer. Each one maps to an SQL ORDER BY.
enum ExpenseSort {
  newest('Date: newest first', 'e.expense_date DESC, e.id DESC'),
  oldest('Date: oldest first', 'e.expense_date ASC, e.id ASC'),
  amountHigh('Amount: highest first', 'e.amount DESC'),
  amountLow('Amount: lowest first', 'e.amount ASC'),
  titleAZ('Title: A to Z', 'e.title COLLATE NOCASE ASC');

  const ExpenseSort(this.label, this.orderBy);
  final String label;

  /// Fixed SQL fragment, never built from user input, so it is safe to put
  /// straight into the query (column names cannot be `?` parameters).
  final String orderBy;
}

/// Everything the user can search / filter / sort by, in one immutable object.
/// The database layer turns it into one parameterised SQL query.
class ExpenseFilter {
  final String query; // matched against title, notes and department name
  final int? departmentId; // null = all departments
  final ExpenseCategory? category; // null = all categories
  final DateTime? from; // inclusive
  final DateTime? to; // inclusive
  final ExpenseSort sort;

  const ExpenseFilter({
    this.query = '',
    this.departmentId,
    this.category,
    this.from,
    this.to,
    this.sort = ExpenseSort.newest,
  });

  /// True when anything narrows the list (sort order does not count).
  bool get hasFilters =>
      query.trim().isNotEmpty ||
      departmentId != null ||
      category != null ||
      from != null ||
      to != null;

  /// copyWith that can also *clear* nullable fields via the `clearX` flags.
  ExpenseFilter copyWith({
    String? query,
    int? departmentId,
    ExpenseCategory? category,
    DateTime? from,
    DateTime? to,
    ExpenseSort? sort,
    bool clearDepartment = false,
    bool clearCategory = false,
    bool clearFrom = false,
    bool clearTo = false,
  }) =>
      ExpenseFilter(
        query: query ?? this.query,
        departmentId: clearDepartment ? null : (departmentId ?? this.departmentId),
        category: clearCategory ? null : (category ?? this.category),
        from: clearFrom ? null : (from ?? this.from),
        to: clearTo ? null : (to ?? this.to),
        sort: sort ?? this.sort,
      );

  /// Builds the WHERE clause and its arguments.
  ///
  /// Values always go in as `?` arguments, never pasted into the SQL string,
  /// which prevents SQL injection from the search box.
  ({String where, List<Object?> args}) toSqlWhere() {
    final clauses = <String>[];
    final args = <Object?>[];

    final q = query.trim();
    if (q.isNotEmpty) {
      // LIKE is case-insensitive for English letters in SQLite.
      clauses.add('(e.title LIKE ? OR e.notes LIKE ? OR d.name LIKE ?)');
      final pattern = '%$q%';
      args.addAll([pattern, pattern, pattern]);
    }
    if (departmentId != null) {
      clauses.add('e.department_id = ?');
      args.add(departmentId);
    }
    if (category != null) {
      clauses.add('e.category = ?');
      args.add(category!.label);
    }
    // 'yyyy-MM-dd' strings compare in date order, so >= / <= work directly.
    if (from != null) {
      clauses.add('e.expense_date >= ?');
      args.add(Expense.dateToDb(from!));
    }
    if (to != null) {
      clauses.add('e.expense_date <= ?');
      args.add(Expense.dateToDb(to!));
    }

    return (
      where: clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}',
      args: args,
    );
  }
}
