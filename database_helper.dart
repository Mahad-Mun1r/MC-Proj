import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/department.dart';
import '../models/expense.dart';
import '../models/expense_category.dart';
import '../models/expense_filter.dart';
import '../models/financial_summary.dart';
import '../models/revenue_entry.dart';
import 'seed_data.dart';

/// The only class that talks to SQLite. Screens and providers call these
/// methods and never write SQL themselves.
///
/// It is a singleton (one shared instance) so the app opens one database
/// connection and reuses it.
class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const _dbName = 'factory_tracker.db';
  static const _dbVersion = 1;

  Database? _db;

  /// Opens the database the first time it is needed, then reuses it.
  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    // App-private folder: no storage permission needed, removed on uninstall.
    final path = join(await getDatabasesPath(), _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
    );
  }

  /// SQLite leaves foreign keys OFF by default. Turning them on makes
  /// ON DELETE CASCADE work and stops expenses pointing at missing departments.
  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  /// Runs only once, when the database file is first created.
  Future<void> _onCreate(Database db, int version) async {
    await db.transaction((txn) async {
      await _createTables(txn);
      await _seed(txn);
    });
  }

  // ---------------------------------------------------------------------------
  // SCHEMA
  // ---------------------------------------------------------------------------

  Future<void> _createTables(DatabaseExecutor db) async {
    // One row per department. `code` is UNIQUE so two departments cannot
    // share the same short code.
    await db.execute('''
      CREATE TABLE departments (
        id                 INTEGER PRIMARY KEY AUTOINCREMENT,
        name               TEXT    NOT NULL,
        code               TEXT    NOT NULL UNIQUE,
        allocated_revenue  REAL    NOT NULL DEFAULT 0 CHECK (allocated_revenue >= 0),
        initial_investment REAL    NOT NULL DEFAULT 0 CHECK (initial_investment >= 0),
        created_at         TEXT    NOT NULL
      )
    ''');

    // Many expenses belong to one department (1-to-many).
    // ON DELETE CASCADE: deleting a department deletes its expenses too.
    await db.execute('''
      CREATE TABLE expenses (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        department_id INTEGER NOT NULL,
        category      TEXT    NOT NULL,
        title         TEXT    NOT NULL,
        amount        REAL    NOT NULL CHECK (amount > 0),
        expense_date  TEXT    NOT NULL,
        notes         TEXT    NOT NULL DEFAULT '',
        FOREIGN KEY (department_id) REFERENCES departments(id) ON DELETE CASCADE
      )
    ''');

    // Audit trail of revenue allocations and adjustments (also 1-to-many).
    await db.execute('''
      CREATE TABLE revenue_entries (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        department_id INTEGER NOT NULL,
        amount        REAL    NOT NULL,
        source        TEXT    NOT NULL,
        entry_date    TEXT    NOT NULL,
        FOREIGN KEY (department_id) REFERENCES departments(id) ON DELETE CASCADE
      )
    ''');

    // Indexes on the columns we filter and sort by most often.
    await db.execute(
        'CREATE INDEX idx_expenses_department ON expenses(department_id)');
    await db.execute('CREATE INDEX idx_expenses_date ON expenses(expense_date)');
    await db.execute(
        'CREATE INDEX idx_revenue_department ON revenue_entries(department_id)');
  }

  /// Inserts the demo departments, their expenses, and an
  /// "Initial allocation" audit row for each.
  Future<void> _seed(DatabaseExecutor db) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final d in seedDepartments) {
      final deptId = await db.insert(
        'departments',
        Department(
          name: d.name,
          code: d.code,
          allocatedRevenue: d.allocatedRevenue,
          initialInvestment: d.initialInvestment,
          createdAt: now,
        ).toMap(),
      );

      await db.insert(
        'revenue_entries',
        RevenueEntry(
          departmentId: deptId,
          amount: d.allocatedRevenue,
          source: 'Initial allocation',
          entryDate: now,
        ).toMap(),
      );

      for (final e in d.expenses) {
        await db.insert(
          'expenses',
          Expense(
            departmentId: deptId,
            category: e.category,
            title: e.title,
            amount: e.amount,
            expenseDate: today.subtract(Duration(days: e.daysAgo)),
            notes: e.notes,
          ).toMap(),
        );
      }
    }
  }

  /// "Reset Demo Data": wipe every table and seed again, all in ONE
  /// transaction, so a failure halfway leaves the old data untouched.
  Future<void> resetDemoData() async {
    final db = await database;
    await db.transaction((txn) async {
      // Children first, then parents (CASCADE would also handle this).
      await txn.delete('expenses');
      await txn.delete('revenue_entries');
      await txn.delete('departments');
      // Restart AUTOINCREMENT ids from 1 so the demo looks clean.
      await txn.delete('sqlite_sequence');
      await _seed(txn);
    });
  }

  // ---------------------------------------------------------------------------
  // DEPARTMENTS (CRUD)
  // ---------------------------------------------------------------------------

  Future<List<Department>> getDepartments() async {
    final db = await database;
    final rows = await db.query('departments', orderBy: 'name COLLATE NOCASE');
    return rows.map(Department.fromMap).toList();
  }

  Future<Department?> getDepartment(int id) async {
    final db = await database;
    final rows =
        await db.query('departments', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Department.fromMap(rows.first);
  }

  /// Used by form validation: is this code already used by another department?
  Future<bool> isCodeTaken(String code, {int? excludeId}) async {
    final db = await database;
    final rows = await db.query(
      'departments',
      columns: ['id'],
      where: excludeId == null
          ? 'UPPER(code) = UPPER(?)'
          : 'UPPER(code) = UPPER(?) AND id != ?',
      whereArgs: excludeId == null ? [code] : [code, excludeId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Insert the department AND its first audit row together (transaction).
  Future<int> insertDepartment(Department dept) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert('departments', dept.toMap());
      if (dept.allocatedRevenue != 0) {
        await txn.insert(
          'revenue_entries',
          RevenueEntry(
            departmentId: id,
            amount: dept.allocatedRevenue,
            source: 'Initial allocation',
            entryDate: DateTime.now(),
          ).toMap(),
        );
      }
      return id;
    });
  }

  /// Update the department. If its revenue changed, log the difference
  /// (new - old) in the audit table inside the same transaction.
  Future<void> updateDepartment(Department dept) async {
    final db = await database;
    await db.transaction((txn) async {
      final old = await txn.query('departments',
          columns: ['allocated_revenue'], where: 'id = ?', whereArgs: [dept.id]);
      final oldRevenue = old.isEmpty
          ? 0.0
          : (old.first['allocated_revenue'] as num).toDouble();

      await txn.update('departments', dept.toMap(),
          where: 'id = ?', whereArgs: [dept.id]);

      final diff = dept.allocatedRevenue - oldRevenue;
      if (diff != 0) {
        await txn.insert(
          'revenue_entries',
          RevenueEntry(
            departmentId: dept.id!,
            amount: diff,
            source: 'Manual adjustment',
            entryDate: DateTime.now(),
          ).toMap(),
        );
      }
    });
  }

  /// Deletes the department; its expenses and revenue entries go with it
  /// thanks to ON DELETE CASCADE.
  Future<void> deleteDepartment(int id) async {
    final db = await database;
    await db.delete('departments', where: 'id = ?', whereArgs: [id]);
  }

  /// Percentage split of a factory revenue pool.
  ///
  /// `percentages` maps departmentId -> percent (should add up to 100; the
  /// screen checks that). Each department gets: pool * percent / 100.
  /// All updates and audit rows are written in one transaction, so the
  /// allocation is never left half-applied.
  Future<void> applyPercentageSplit(
      double pool, Map<int, double> percentages) async {
    final db = await database;
    final now = DateTime.now();
    await db.transaction((txn) async {
      for (final entry in percentages.entries) {
        final deptId = entry.key;
        final percent = entry.value;
        final newRevenue = pool * percent / 100;

        final old = await txn.query('departments',
            columns: ['allocated_revenue'],
            where: 'id = ?',
            whereArgs: [deptId]);
        if (old.isEmpty) continue;
        final oldRevenue = (old.first['allocated_revenue'] as num).toDouble();

        await txn.update('departments', {'allocated_revenue': newRevenue},
            where: 'id = ?', whereArgs: [deptId]);

        final diff = newRevenue - oldRevenue;
        if (diff != 0) {
          await txn.insert(
            'revenue_entries',
            RevenueEntry(
              departmentId: deptId,
              amount: diff,
              source: 'Percentage split '
                  '(${percent.toStringAsFixed(1)}% of ${pool.toStringAsFixed(0)})',
              entryDate: now,
            ).toMap(),
          );
        }
      }
    });
  }

  Future<List<RevenueEntry>> getRevenueEntries(int departmentId) async {
    final db = await database;
    final rows = await db.query(
      'revenue_entries',
      where: 'department_id = ?',
      whereArgs: [departmentId],
      orderBy: 'entry_date DESC, id DESC',
    );
    return rows.map(RevenueEntry.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // EXPENSES (CRUD + search / filter / sort)
  // ---------------------------------------------------------------------------

  Future<int> insertExpense(Expense e) async {
    final db = await database;
    return db.insert('expenses', e.toMap());
  }

  Future<void> updateExpense(Expense e) async {
    final db = await database;
    await db.update('expenses', e.toMap(), where: 'id = ?', whereArgs: [e.id]);
  }

  Future<void> deleteExpense(int id) async {
    final db = await database;
    await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  /// One query powers the Explorer, the Department Detail list and the PDF.
  ///
  /// - JOIN departments so we can show the department name and search it.
  /// - WHERE comes from ExpenseFilter.toSqlWhere() (values passed as `?`).
  /// - ORDER BY comes from a fixed list in ExpenseSort (never user text).
  Future<List<Expense>> getExpenses([ExpenseFilter filter = const ExpenseFilter()]) async {
    final db = await database;
    final w = filter.toSqlWhere();
    final rows = await db.rawQuery('''
      SELECT e.*, d.name AS department_name
      FROM expenses e
      JOIN departments d ON d.id = e.department_id
      ${w.where}
      ORDER BY ${filter.sort.orderBy}
    ''', w.args);
    return rows.map(Expense.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // AGGREGATES (reports and dashboard)
  // ---------------------------------------------------------------------------

  /// Each department with its total expenses, in ONE query.
  ///
  /// LEFT JOIN keeps departments that have no expenses yet;
  /// COALESCE turns their NULL sum into 0.
  /// Profit, offset and surplus are then worked out in DepartmentSummary.
  Future<List<DepartmentSummary>> getDepartmentSummaries() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT d.*,
             COALESCE(SUM(e.amount), 0) AS total_expenses,
             COUNT(e.id)                AS expense_count
      FROM departments d
      LEFT JOIN expenses e ON e.department_id = d.id
      GROUP BY d.id
      ORDER BY d.name COLLATE NOCASE
    ''');
    return rows
        .map((r) => DepartmentSummary(
              department: Department.fromMap(r),
              totalExpenses: (r['total_expenses'] as num).toDouble(),
              expenseCount: r['expense_count'] as int,
            ))
        .toList();
  }

  /// Total spent per category, for the Reports chart.
  /// Reuses ExpenseFilter so the chart follows the same filters as the list.
  Future<Map<ExpenseCategory, double>> getCategoryTotals(
      [ExpenseFilter filter = const ExpenseFilter()]) async {
    final db = await database;
    final w = filter.toSqlWhere();
    final rows = await db.rawQuery('''
      SELECT e.category, SUM(e.amount) AS total
      FROM expenses e
      JOIN departments d ON d.id = e.department_id
      ${w.where}
      GROUP BY e.category
      ORDER BY total DESC
    ''', w.args);
    return {
      for (final r in rows)
        ExpenseCategory.fromLabel(r['category'] as String):
            (r['total'] as num).toDouble(),
    };
  }

  /// Closes the connection (mainly useful for tests).
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
