/// A factory department, e.g. "Assembly" or "Packaging".
///
/// Maps 1:1 to a row in the `departments` table.
class Department {
  final int? id; // null until the row is inserted (AUTOINCREMENT)
  final String name;
  final String code; // short unique code, e.g. "ASM"
  final double allocatedRevenue; // share of total factory revenue
  final double initialInvestment; // capital sunk into the department
  final DateTime createdAt;

  const Department({
    this.id,
    required this.name,
    required this.code,
    required this.allocatedRevenue,
    required this.initialInvestment,
    required this.createdAt,
  });

  /// Model -> DB row. `id` is left out when null so SQLite assigns it.
  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'code': code,
        'allocated_revenue': allocatedRevenue,
        'initial_investment': initialInvestment,
        'created_at': createdAt.toIso8601String(),
      };

  /// DB row -> model. `num` handles SQLite returning ints for whole numbers.
  factory Department.fromMap(Map<String, Object?> map) => Department(
        id: map['id'] as int,
        name: map['name'] as String,
        code: map['code'] as String,
        allocatedRevenue: (map['allocated_revenue'] as num).toDouble(),
        initialInvestment: (map['initial_investment'] as num).toDouble(),
        createdAt: DateTime.parse(map['created_at'] as String),
      );

  Department copyWith({
    int? id,
    String? name,
    String? code,
    double? allocatedRevenue,
    double? initialInvestment,
    DateTime? createdAt,
  }) =>
      Department(
        id: id ?? this.id,
        name: name ?? this.name,
        code: code ?? this.code,
        allocatedRevenue: allocatedRevenue ?? this.allocatedRevenue,
        initialInvestment: initialInvestment ?? this.initialInvestment,
        createdAt: createdAt ?? this.createdAt,
      );
}
