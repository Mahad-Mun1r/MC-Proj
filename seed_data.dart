import '../models/expense_category.dart';

/// Demo data written on first launch and by "Reset Demo Data".
///
/// Amounts are chosen so the dashboard shows every case at once:
///   Assembly          profit, investment partly recovered (~61%)
///   Packaging         profit, investment fully recovered + surplus
///   Utilities & Power deficit (expenses exceed allocated revenue)
///   R&D / Tooling     small profit, investment barely recovered (~9%)
class SeedDepartment {
  final String name;
  final String code;
  final double allocatedRevenue;
  final double initialInvestment;
  final List<SeedExpense> expenses;

  const SeedDepartment(
    this.name,
    this.code,
    this.allocatedRevenue,
    this.initialInvestment,
    this.expenses,
  );
}

class SeedExpense {
  final ExpenseCategory category;
  final String title;
  final double amount;

  /// Dates are relative to "today" so the demo always looks current and the
  /// date-range filters have recent data to work on.
  final int daysAgo;
  final String notes;

  const SeedExpense(this.category, this.title, this.amount, this.daysAgo,
      [this.notes = '']);
}

const List<SeedDepartment> seedDepartments = [
  SeedDepartment('Assembly', 'ASM', 12000000, 5000000, [
    SeedExpense(ExpenseCategory.rawMaterials, 'Cold-rolled steel sheets (bulk)',
        2400000, 12, 'PO #4471, 60 tonnes'),
    SeedExpense(ExpenseCategory.rawMaterials, 'Aluminium extrusions', 1150000,
        40, 'Quarterly supplier contract'),
    SeedExpense(ExpenseCategory.electricity, 'Electricity bill - this month',
        620000, 20, 'Peak-hour tariff applied'),
    SeedExpense(ExpenseCategory.electricity, 'Electricity bill - last month',
        585000, 51),
    SeedExpense(ExpenseCategory.machinery, 'CNC press brake (CapEx)', 1800000,
        65, 'New machine, 10-year useful life'),
    SeedExpense(ExpenseCategory.maintenance, 'Conveyor belt overhaul', 240000,
        30, 'Rollers and drive motor replaced'),
    SeedExpense(ExpenseCategory.labor, 'Line workers payroll - this month',
        1050000, 21, '42 workers, 2 shifts'),
    SeedExpense(ExpenseCategory.labor, 'Line workers payroll - last month',
        1030000, 52),
    SeedExpense(ExpenseCategory.other, 'Safety gear and PPE', 95000, 8,
        'Helmets, gloves, goggles'),
  ]),
  SeedDepartment('Packaging', 'PKG', 6000000, 1500000, [
    SeedExpense(ExpenseCategory.rawMaterials, 'Corrugated cartons', 980000, 10,
        '25,000 units'),
    SeedExpense(ExpenseCategory.rawMaterials, 'Stretch film and tape', 310000,
        35),
    SeedExpense(ExpenseCategory.electricity, 'Electricity bill - this month',
        240000, 20),
    SeedExpense(ExpenseCategory.machinery, 'Automatic carton sealer (CapEx)',
        650000, 70, 'Replaces manual taping station'),
    SeedExpense(ExpenseCategory.maintenance, 'Sealer blade replacement', 45000,
        15),
    SeedExpense(ExpenseCategory.labor, 'Packers payroll - this month', 720000,
        21),
    SeedExpense(ExpenseCategory.labor, 'Packers payroll - last month', 705000,
        52),
  ]),
  SeedDepartment('Utilities & Power', 'UTL', 3000000, 4000000, [
    SeedExpense(ExpenseCategory.electricity, 'Grid electricity - main feed',
        1450000, 18, 'Factory-wide HT connection'),
    SeedExpense(ExpenseCategory.rawMaterials, 'Diesel for backup generators',
        620000, 25, 'Load-shedding cover'),
    SeedExpense(ExpenseCategory.maintenance, 'Transformer servicing', 380000,
        44, 'Oil filtration and testing'),
    SeedExpense(ExpenseCategory.machinery, '500 kVA standby generator (CapEx)',
        1100000, 80),
    SeedExpense(ExpenseCategory.labor, 'Technician wages - this month', 410000,
        21),
    SeedExpense(ExpenseCategory.other, 'Water treatment chemicals', 85000, 5),
  ]),
  SeedDepartment('R&D / Tooling', 'RND', 4000000, 6000000, [
    SeedExpense(ExpenseCategory.rawMaterials, 'Prototype materials', 280000, 14,
        'New bracket design trials'),
    SeedExpense(ExpenseCategory.rawMaterials, '3D printer resin and filament',
        95000, 33),
    SeedExpense(ExpenseCategory.machinery, '5-axis CNC milling machine (CapEx)',
        1750000, 60, 'Used for die and mould making'),
    SeedExpense(ExpenseCategory.maintenance, 'Die and mould repair', 160000, 27),
    SeedExpense(ExpenseCategory.labor, 'Engineer salaries - this month', 900000,
        21, '6 engineers'),
    SeedExpense(ExpenseCategory.electricity, 'Lab electricity', 130000, 20),
    SeedExpense(ExpenseCategory.other, 'Patent filing fees', 120000, 45),
  ]),
];
