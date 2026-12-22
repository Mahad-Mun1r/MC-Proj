/// Audit-log row for every revenue allocation or adjustment made to a
/// department. Maps to the `revenue_entries` table.
///
/// `departments.allocated_revenue` always holds the *current* allocation;
/// this table records *how* it got there (initial seed, edits, % split...).
class RevenueEntry {
  final int? id;
  final int departmentId; // FK -> departments.id
  final double amount; // change applied (+ increase, - decrease)
  final String source; // e.g. 'Initial allocation', 'Percentage split'
  final DateTime entryDate;

  const RevenueEntry({
    this.id,
    required this.departmentId,
    required this.amount,
    required this.source,
    required this.entryDate,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'department_id': departmentId,
        'amount': amount,
        'source': source,
        'entry_date': entryDate.toIso8601String(),
      };

  factory RevenueEntry.fromMap(Map<String, Object?> map) => RevenueEntry(
        id: map['id'] as int,
        departmentId: map['department_id'] as int,
        amount: (map['amount'] as num).toDouble(),
        source: map['source'] as String,
        entryDate: DateTime.parse(map['entry_date'] as String),
      );
}
