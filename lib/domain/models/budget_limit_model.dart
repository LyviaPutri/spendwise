/// Model domain untuk tabel `budget_limits` pada Modul 3 SpendWise.
///
/// Menyimpan batas anggaran bulanan per kategori dan periode (`YYYY-MM`),
/// status pengiriman peringatan 80% (`alert_80_sent`), serta metadata
/// sinkronisasi offline-first (`is_synced`, `updated_at`, `is_deleted`).
class BudgetLimit {
  final int? id;
  final int categoryId;
  final double monthlyLimit;
  final String periodMonthYear; // Format wajib: YYYY-MM (contoh: 2026-09)
  final bool alert80Sent;
  final bool isSynced;
  final String? updatedAt; // ISO-8601
  final bool isDeleted;

  // Metadata opsional hasil JOIN dengan tabel `categories`
  final String? categoryName;
  final String? categoryIcon;
  final String? categoryColor;

  const BudgetLimit({
    this.id,
    required this.categoryId,
    required this.monthlyLimit,
    required this.periodMonthYear,
    this.alert80Sent = false,
    this.isSynced = false,
    this.updatedAt,
    this.isDeleted = false,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
  });

  /// Konversi dari baris SQLite (`Map<String, dynamic>`) atau JSON REST API.
  /// Aman terhadap variasi tipe angka (`int`, `double`, `String` decimal MySQL)
  /// dan variasi boolean (`0`/`1`, `true`/`false`, `"0"`/`"1"`).
  factory BudgetLimit.fromJson(Map<String, dynamic> json) {
    return BudgetLimit(
      id: _parseNullableInt(json['id']),
      categoryId: _parseInt(json['category_id']),
      monthlyLimit: _parseDouble(json['monthly_limit']),
      periodMonthYear: (json['period_month_year'] as String? ?? '').trim(),
      alert80Sent: _parseBool(json['alert_80_sent']),
      isSynced: _parseBool(json['is_synced']),
      updatedAt: json['updated_at'] as String?,
      isDeleted: _parseBool(json['is_deleted']),
      categoryName: json['category_name'] as String?,
      categoryIcon: json['icon_name'] as String?,
      categoryColor: json['color_hex'] as String?,
    );
  }

  /// Serialisasi ke payload JSON untuk sinkronisasi ke REST API PHP/MySQL.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'category_id': categoryId,
      'monthly_limit': monthlyLimit,
      'period_month_year': periodMonthYear,
      'alert_80_sent': alert80Sent ? 1 : 0,
      'is_synced': isSynced ? 1 : 0,
      'updated_at': updatedAt,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  /// Serialisasi khusus baris tabel SQLite (`INTEGER` 0/1 untuk kolom boolean).
  Map<String, dynamic> toSqliteMap({bool includeId = false}) {
    final map = <String, dynamic>{
      'category_id': categoryId,
      'monthly_limit': monthlyLimit,
      'period_month_year': periodMonthYear,
      'alert_80_sent': alert80Sent ? 1 : 0,
      'is_synced': isSynced ? 1 : 0,
      'updated_at': updatedAt ?? DateTime.now().toIso8601String(),
      'is_deleted': isDeleted ? 1 : 0,
    };
    if (includeId && id != null) {
      map['id'] = id;
    }
    return map;
  }

  BudgetLimit copyWith({
    int? id,
    int? categoryId,
    double? monthlyLimit,
    String? periodMonthYear,
    bool? alert80Sent,
    bool? isSynced,
    String? updatedAt,
    bool? isDeleted,
    String? categoryName,
    String? categoryIcon,
    String? categoryColor,
  }) {
    return BudgetLimit(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      periodMonthYear: periodMonthYear ?? this.periodMonthYear,
      alert80Sent: alert80Sent ?? this.alert80Sent,
      isSynced: isSynced ?? this.isSynced,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      categoryName: categoryName ?? this.categoryName,
      categoryIcon: categoryIcon ?? this.categoryIcon,
      categoryColor: categoryColor ?? this.categoryColor,
    );
  }

  static double _parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim()) ?? 0.0;
    return 0.0;
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      return normalized == '1' || normalized == 'true';
    }
    return false;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BudgetLimit &&
        other.id == id &&
        other.categoryId == categoryId &&
        other.monthlyLimit == monthlyLimit &&
        other.periodMonthYear == periodMonthYear &&
        other.alert80Sent == alert80Sent &&
        other.isSynced == isSynced &&
        other.updatedAt == updatedAt &&
        other.isDeleted == isDeleted &&
        other.categoryName == categoryName &&
        other.categoryIcon == categoryIcon &&
        other.categoryColor == categoryColor;
  }

  @override
  int get hashCode => Object.hash(
        id,
        categoryId,
        monthlyLimit,
        periodMonthYear,
        alert80Sent,
        isSynced,
        updatedAt,
        isDeleted,
        categoryName,
        categoryIcon,
        categoryColor,
      );

  @override
  String toString() {
    return 'BudgetLimit(id: $id, categoryId: $categoryId, '
        'period: $periodMonthYear, limit: $monthlyLimit, '
        'alert80Sent: $alert80Sent, isDeleted: $isDeleted)';
  }
}