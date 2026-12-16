import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class BudgetDesignTokens {
  const BudgetDesignTokens._();

  static const Color brandBlue = Color(0xFF3B82F6);
  static const Color warningOrange = Color(0xFFF97316);
  static const Color warningOrangeSoft = Color(0xFFFFEDD5);
  static const Color dangerRed = Color(0xFFEF4444);
  static const Color dangerRedSoft = Color(0xFFFEE2E2);
  static const Color successGreen = Color(0xFF22C55E);
  static const Color successGreenSoft = Color(0xFFDCFCE7);
  static const Color accentPurple = Color(0xFF8B5CF6);
  static const Color heatmapGrey = Color(0xFFF1F5F9);
  static const Color borderGrey = Color(0xFFE2E8F0);
  static const Color mutedLight = Color(0xFF94A3B8);
  static const Color mutedSlate = Color(0xFF64748B);
  static const Color cardBackground = Color(0xFFFFFFFF);
  static const Color pageBackground = Color(0xFFF8FAFC);

  static const double modalRadius = 16.0;
  static const double cardRadius = 12.0;

  static const List<Color> chartPalette = <Color>[
    successGreen,
    warningOrange,
    brandBlue,
    accentPurple,
    Color(0xFFEC4899),
    Color(0xFF14B8A6),
  ];
}

class BudgetFormatters {
  const BudgetFormatters._();

  static const List<String> _indonesianMonths = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _shortIndonesianMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static String formatRupiah(double amount) {
    return NumberFormat.currency(
      locale: 'id',
      symbol: 'Rp',
      decimalDigits: 0,
    ).format(amount);
  }

  static String formatPeriodLabel(String periodMonthYear) {
    final List<String> parts = periodMonthYear.trim().split('-');
    if (parts.length != 2) return periodMonthYear;
    final int? year = int.tryParse(parts[0]);
    final int? month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) {
      return periodMonthYear;
    }
    return '${_indonesianMonths[month - 1]} $year';
  }

  static String formatShortPeriodLabel(String periodMonthYear) {
    final List<String> parts = periodMonthYear.trim().split('-');
    if (parts.length != 2) return periodMonthYear;
    final int? year = int.tryParse(parts[0]);
    final int? month = int.tryParse(parts[1]);
    if (year == null || month == null || month < 1 || month > 12) {
      return periodMonthYear;
    }
    return '${_shortIndonesianMonths[month - 1]} $year';
  }

  static String formatMonthOnly(String periodMonthYear) {
    final List<String> parts = periodMonthYear.trim().split('-');
    if (parts.length != 2) return periodMonthYear;
    final int? month = int.tryParse(parts[1]);
    if (month == null || month < 1 || month > 12) {
      return periodMonthYear;
    }
    return _indonesianMonths[month - 1];
  }

  static String shiftPeriodMonth(String periodMonthYear, int monthDelta) {
    final List<String> parts = periodMonthYear.trim().split('-');
    if (parts.length != 2) return periodMonthYear;
    final int? year = int.tryParse(parts[0]);
    final int? month = int.tryParse(parts[1]);
    if (year == null || month == null) return periodMonthYear;

    final DateTime shifted = DateTime(year, month + monthDelta, 1);
    final String y = shifted.year.toString().padLeft(4, '0');
    final String m = shifted.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  static IconData resolveCategoryIcon(String? iconName) {
    switch (iconName) {
      case 'restaurant':
        return Icons.restaurant;
      case 'directions_car':
        return Icons.directions_car;
      case 'shopping_bag':
        return Icons.shopping_bag;
      case 'confirmation_number':
        return Icons.confirmation_number;
      case 'receipt_long':
        return Icons.receipt_long;
      case 'local_hospital':
        return Icons.local_hospital_outlined;
      case 'school':
        return Icons.school_outlined;
      default:
        return Icons.category_rounded;
    }
  }

  static Color resolveCategoryColor(String? hexColor) {
    if (hexColor == null || hexColor.trim().isEmpty) {
      return BudgetDesignTokens.brandBlue;
    }
    String cleaned = hexColor.trim().replaceAll('#', '');
    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }
    final int? parsed = int.tryParse(cleaned, radix: 16);
    return parsed != null ? Color(parsed) : BudgetDesignTokens.brandBlue;
  }
}
