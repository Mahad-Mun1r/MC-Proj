/// The fixed set of expense categories a department can log against.
///
/// Stored in SQLite as the plain-text [label] (e.g. 'Raw Materials') so the
/// database stays human-readable when inspected during the demo.
enum ExpenseCategory {
  rawMaterials('Raw Materials'),
  electricity('Electricity'),
  machinery('Machinery'),
  maintenance('Maintenance'),
  labor('Labor'),
  other('Other');

  const ExpenseCategory(this.label);

  /// Text stored in the `expenses.category` column and shown in the UI.
  final String label;

  /// Converts the stored DB text back into the enum.
  /// Unknown values fall back to [ExpenseCategory.other] instead of crashing.
  static ExpenseCategory fromLabel(String value) {
    for (final c in ExpenseCategory.values) {
      if (c.label == value) return c;
    }
    return ExpenseCategory.other;
  }

  /// True for capital expenditure (CapEx), i.e. long-term asset purchases.
  bool get isCapEx => this == ExpenseCategory.machinery;
}
