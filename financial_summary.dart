import 'department.dart';

/// Read-only financial view of one department, built from the department row
/// plus the SUM of its expenses (see DatabaseHelper.getDepartmentSummaries).
///
/// All formulas live here, in one place, so they are easy to explain:
///
///   profit             = allocatedRevenue - totalExpenses
///   investmentOffset   = min(profit, initialInvestment)        (if profit > 0)
///   effectiveInvestment= max(0, initialInvestment - profit)    (if profit > 0)
///   surplus            = max(0, profit - initialInvestment)    (profit left
///                                                               after fully
///                                                               recovering the
///                                                               investment)
///   deficit            = -profit                               (if profit < 0)
///   netExposure        = initialInvestment + deficit           (if profit < 0)
class DepartmentSummary {
  final Department department;
  final double totalExpenses;
  final int expenseCount;

  const DepartmentSummary({
    required this.department,
    required this.totalExpenses,
    required this.expenseCount,
  });

  double get allocatedRevenue => department.allocatedRevenue;
  double get initialInvestment => department.initialInvestment;

  /// Profit (> 0) or deficit (< 0).
  double get profit => allocatedRevenue - totalExpenses;

  bool get isProfitable => profit > 0;

  /// Part of the initial investment that profit has paid back.
  double get investmentOffset {
    if (profit <= 0) return 0;
    return profit < initialInvestment ? profit : initialInvestment;
  }

  /// Investment still not recovered.
  /// Profit reduces it; a deficit leaves it untouched (shortfall is separate).
  double get effectiveInvestment {
    final remaining = initialInvestment - (profit > 0 ? profit : 0);
    return remaining > 0 ? remaining : 0;
  }

  /// Profit left over after the whole investment has been recovered.
  double get surplus {
    final extra = profit - initialInvestment;
    return extra > 0 ? extra : 0;
  }

  /// Shortfall when expenses exceed allocated revenue (always >= 0).
  double get deficit => profit < 0 ? -profit : 0;

  /// Total money at risk: unrecovered investment + any operating shortfall.
  double get netExposure => effectiveInvestment + deficit;

  /// 0.0 to 1.0, for the "investment recovered" progress bar.
  double get offsetProgress {
    if (initialInvestment <= 0) return profit > 0 ? 1 : 0;
    return (investmentOffset / initialInvestment).clamp(0.0, 1.0);
  }
}

/// Factory-wide totals: simply the sum of every DepartmentSummary.
class FactorySummary {
  final List<DepartmentSummary> departments;

  const FactorySummary(this.departments);

  double _sum(double Function(DepartmentSummary d) pick) =>
      departments.fold(0.0, (total, d) => total + pick(d));

  double get totalRevenue => _sum((d) => d.allocatedRevenue);
  double get totalExpenses => _sum((d) => d.totalExpenses);
  double get netProfit => totalRevenue - totalExpenses;
  double get totalInvestment => _sum((d) => d.initialInvestment);

  /// Sum of each department's unrecovered investment. Calculated per
  /// department so one department's profit never "pays back" another's.
  double get remainingInvestment => _sum((d) => d.effectiveInvestment);
  double get totalSurplus => _sum((d) => d.surplus);
  double get totalDeficit => _sum((d) => d.deficit);
  double get totalExposure => _sum((d) => d.netExposure);
}
