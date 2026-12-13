import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_summary_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';

/// Pilihan cakupan isi laporan PDF pada Layar A-06 (FR-20).
enum PdfReportContentType {
  allTransactions,
  byCategory,
  summaryOnly,
}

extension PdfReportContentTypeX on PdfReportContentType {
  String get title {
    switch (this) {
      case PdfReportContentType.allTransactions:
        return 'Semua transaksi';
      case PdfReportContentType.byCategory:
        return 'Berdasarkan kategori';
      case PdfReportContentType.summaryOnly:
        return 'Ringkasan saja';
    }
  }

  String get subtitle {
    switch (this) {
      case PdfReportContentType.allTransactions:
        return 'Ringkasan anggaran, rincian kategori, dan seluruh daftar transaksi';
      case PdfReportContentType.byCategory:
        return 'Ringkasan anggaran dan tabel perbandingan per kategori';
      case PdfReportContentType.summaryOnly:
        return 'Ringkasan eksekutif total anggaran, terpakai, dan sisa kuota';
    }
  }
}

/// Hasil pembuatan & penyimpanan file PDF lokal.
class GeneratedBudgetPdfResult {
  final File file;
  final Uint8List bytes;
  final String fileName;

  const GeneratedBudgetPdfResult({
    required this.file,
    required this.bytes,
    required this.fileName,
  });

  String get filePath => file.path;
}

/// Service khusus penyusunan dokumen PDF rekapitulasi anggaran & pengeluaran
/// serta penyimpanannya ke penyimpanan lokal perangkat (FR-20).
class BudgetPdfService {
  const BudgetPdfService();

  static const PdfColor _brandBluePdf = PdfColor.fromInt(0xFF3B82F6);
  static const PdfColor _darkSlatePdf = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _mutedSlatePdf = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _lightBgPdf = PdfColor.fromInt(0xFFF8FAFC);
  static const PdfColor _borderGreyPdf = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _orangePdf = PdfColor.fromInt(0xFFF97316);
  static const PdfColor _redPdf = PdfColor.fromInt(0xFFEF4444);
  static const PdfColor _greenPdf = PdfColor.fromInt(0xFF22C55E);

  /// Menyusun byte dokumen PDF A4 sesuai filter periode dan jenis isi laporan.
  Future<Uint8List> buildReportBytes({
    required String periodTitle,
    required String periodFileSlug,
    required PdfReportContentType contentType,
    required double totalBudgetLimit,
    required double totalBudgetedSpent,
    required double totalAllExpenses,
    required double totalRemainingBudget,
    required double overallUsagePercentage,
    required BudgetSummaryList budgetSummaries,
    required CategorySpendingList categorySpendings,
    required ExpenseList expenses,
  }) async {
    final pw.Document doc = pw.Document(
      title: 'Laporan Pengeluaran SpendWise - $periodTitle',
      author: 'SpendWise Personal Expense Tracker',
    );

    final DateTime now = DateTime.now();
    final String printedAt =
        '${now.day.toString().padLeft(2, '0')}/'
        '${now.month.toString().padLeft(2, '0')}/'
        '${now.year} '
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (pw.Context context) => _buildPageHeader(
          periodTitle: periodTitle,
          contentType: contentType,
          printedAt: printedAt,
        ),
        footer: (pw.Context context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: _borderGreyPdf, width: 0.8),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              pw.Text(
                'SpendWise - Dokumen disimpan secara lokal di perangkat',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: _mutedSlatePdf,
                ),
              ),
              pw.Text(
                'Halaman ${context.pageNumber} dari ${context.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: _mutedSlatePdf,
                ),
              ),
            ],
          ),
        ),
        build: (pw.Context context) {
          final List<pw.Widget> widgets = <pw.Widget>[
            _buildExecutiveSummarySection(
              totalBudgetLimit: totalBudgetLimit,
              totalBudgetedSpent: totalBudgetedSpent,
              totalAllExpenses: totalAllExpenses,
              totalRemainingBudget: totalRemainingBudget,
              overallUsagePercentage: overallUsagePercentage,
              transactionCount: expenses.length,
            ),
          ];

          if (contentType == PdfReportContentType.byCategory ||
              contentType == PdfReportContentType.allTransactions) {
            widgets.add(pw.SizedBox(height: 18));
            widgets.add(_buildBudgetQuotaSection(budgetSummaries));
            widgets.add(pw.SizedBox(height: 16));
            widgets.add(_buildCategorySpendingSection(categorySpendings));
          }

          if (contentType == PdfReportContentType.allTransactions) {
            widgets.add(pw.SizedBox(height: 18));
            widgets.add(_buildTransactionsTableSection(expenses));
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  /// Membuat dan menyimpan file `.pdf` ke folder dokumen lokal perangkat.
  Future<GeneratedBudgetPdfResult> exportAndSavePdf({
    required String periodTitle,
    required String periodFileSlug,
    required PdfReportContentType contentType,
    required double totalBudgetLimit,
    required double totalBudgetedSpent,
    required double totalAllExpenses,
    required double totalRemainingBudget,
    required double overallUsagePercentage,
    required BudgetSummaryList budgetSummaries,
    required CategorySpendingList categorySpendings,
    required ExpenseList expenses,
  }) async {
    final Uint8List pdfBytes = await buildReportBytes(
      periodTitle: periodTitle,
      periodFileSlug: periodFileSlug,
      contentType: contentType,
      totalBudgetLimit: totalBudgetLimit,
      totalBudgetedSpent: totalBudgetedSpent,
      totalAllExpenses: totalAllExpenses,
      totalRemainingBudget: totalRemainingBudget,
      overallUsagePercentage: overallUsagePercentage,
      budgetSummaries: budgetSummaries,
      categorySpendings: categorySpendings,
      expenses: expenses,
    );

    final Directory baseDir = await getApplicationDocumentsDirectory();
    final Directory reportsDir = Directory(p.join(baseDir.path, 'reports'));
    if (!await reportsDir.exists()) {
      await reportsDir.create(recursive: true);
    }

    final int timestamp = DateTime.now().millisecondsSinceEpoch;
    final String safeSlug =
        periodFileSlug.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final String fileName = 'SpendWise_Laporan_${safeSlug}_$timestamp.pdf';
    final String fullPath = p.join(reportsDir.path, fileName);

    final File savedFile = File(fullPath);
    await savedFile.writeAsBytes(pdfBytes, flush: true);

    if (kDebugMode) {
      developer.log(
        'Laporan PDF berhasil disimpan di: $fullPath (${pdfBytes.length} bytes)',
        name: 'BudgetPdfService',
      );
    }

    return GeneratedBudgetPdfResult(
      file: savedFile,
      bytes: pdfBytes,
      fileName: fileName,
    );
  }

  /// Membuka lembar sistem Android/iOS untuk membagikan atau melihat file PDF.
  Future<void> shareOrPreviewPdf(GeneratedBudgetPdfResult result) async {
    await Printing.sharePdf(
      bytes: result.bytes,
      filename: result.fileName,
    );
  }

  pw.Widget _buildPageHeader({
    required String periodTitle,
    required PdfReportContentType contentType,
    required String printedAt,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 16),
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _brandBluePdf,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Text(
                'SPENDWISE',
                style: const pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                  letterSpacing: 1.2,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Laporan Pengeluaran & Anggaran',
                style: const pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                'Periode: $periodTitle  |  Jenis: ${contentType.title}',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.white,
                ),
              ),
            ],
          ),
          pw.Text(
            'Dicetak:\n$printedAt',
            textAlign: pw.TextAlign.right,
            style: const pw.TextStyle(
              fontSize: 9,
              color: PdfColors.white,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildExecutiveSummarySection({
    required double totalBudgetLimit,
    required double totalBudgetedSpent,
    required double totalAllExpenses,
    required double totalRemainingBudget,
    required double overallUsagePercentage,
    required int transactionCount,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _lightBgPdf,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: _borderGreyPdf, width: 1),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(
            'Ringkasan Rekapitulasi',
            style: const pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: _darkSlatePdf,
            ),
          ),
          pw.SizedBox(height: 10),
          _buildSummaryRow(
            'Total Batas Anggaran',
            BudgetFormatters.formatRupiah(totalBudgetLimit),
          ),
          _buildSummaryRow(
            'Anggaran Terpakai',
            '${BudgetFormatters.formatRupiah(totalBudgetedSpent)} '
                '(${overallUsagePercentage.round()}%)',
          ),
          _buildSummaryRow(
            'Sisa Kuota Anggaran',
            BudgetFormatters.formatRupiah(totalRemainingBudget),
          ),
          pw.Divider(color: _borderGreyPdf, height: 12),
          _buildSummaryRow(
            'Total Seluruh Pengeluaran',
            BudgetFormatters.formatRupiah(totalAllExpenses),
            isBold: true,
          ),
          _buildSummaryRow(
            'Jumlah Transaksi Tercatat',
            '$transactionCount transaksi',
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSummaryRow(
    String label,
    String value, {
    bool isBold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: isBold ? _darkSlatePdf : _mutedSlatePdf,
            ),
          ),
          pw.Text(
            value,
            style: const pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _darkSlatePdf,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildBudgetQuotaSection(BudgetSummaryList summaries) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.Text(
          'Status Kuota Batas Anggaran per Kategori',
          style: const pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: _darkSlatePdf,
          ),
        ),
        pw.SizedBox(height: 8),
        if (summaries.isEmpty)
          pw.Text(
            'Belum ada batas anggaran kategori yang ditetapkan pada periode ini.',
            style: const pw.TextStyle(fontSize: 10, color: _mutedSlatePdf),
          )
        else
          pw.TableHelper.fromTextArray(
            headerStyle: const pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _darkSlatePdf),
            cellStyle: const pw.TextStyle(fontSize: 9, color: _darkSlatePdf),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
            border: pw.TableBorder.all(color: _borderGreyPdf, width: 0.6),
            headers: const <String>[
              'Kategori',
              'Terpakai',
              'Batas Bulanan',
              'Pemakaian',
              'Status',
            ],
            data: summaries.map((BudgetSummary item) {
              return <String>[
                item.budgetLimit.categoryName ?? 'Kategori',
                BudgetFormatters.formatRupiah(item.spentAmount),
                BudgetFormatters.formatRupiah(item.monthlyLimit),
                '${item.roundedPercentage}%',
                item.status.label,
              ];
            }).toList(growable: false),
          ),
      ],
    );
  }

  pw.Widget _buildCategorySpendingSection(
    CategorySpendingList categorySpendings,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.Text(
          'Distribusi Pengeluaran Berdasarkan Kategori',
          style: const pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: _darkSlatePdf,
          ),
        ),
        pw.SizedBox(height: 8),
        if (categorySpendings.isEmpty)
          pw.Text(
            'Belum ada pengeluaran tercatat pada periode ini.',
            style: const pw.TextStyle(fontSize: 10, color: _mutedSlatePdf),
          )
        else
          pw.TableHelper.fromTextArray(
            headerStyle: const pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _brandBluePdf),
            cellStyle: const pw.TextStyle(fontSize: 9, color: _darkSlatePdf),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 6,
            ),
            border: pw.TableBorder.all(color: _borderGreyPdf, width: 0.6),
            headers: const <String>[
              'Kategori',
              'Jumlah Transaksi',
              'Total Pengeluaran',
              'Porsi',
            ],
            data: categorySpendings.map((CategorySpendingSummary item) {
              return <String>[
                item.categoryName,
                '${item.transactionCount}x',
                BudgetFormatters.formatRupiah(item.totalAmount),
                '${item.roundedPercentage}%',
              ];
            }).toList(growable: false),
          ),
      ],
    );
  }

  pw.Widget _buildTransactionsTableSection(ExpenseList expenses) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.Text(
          'Daftar Rincian Transaksi',
          style: const pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: _darkSlatePdf,
          ),
        ),
        pw.SizedBox(height: 8),
        if (expenses.isEmpty)
          pw.Text(
            'Tidak ada transaksi pengeluaran pada periode ini.',
            style: const pw.TextStyle(fontSize: 10, color: _mutedSlatePdf),
          )
        else
          pw.TableHelper.fromTextArray(
            headerStyle: const pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _darkSlatePdf),
            cellStyle: const pw.TextStyle(fontSize: 8.5, color: _darkSlatePdf),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            border: pw.TableBorder.all(color: _borderGreyPdf, width: 0.6),
            headers: const <String>[
              'Tanggal',
              'Merchant / Keterangan',
              'Kategori',
              'Metode',
              'Nominal',
            ],
            data: expenses.map((ExpenseModel exp) {
              final String rawDate = exp.expenseDate.trim();
              final String shortDate =
                  rawDate.length >= 10 ? rawDate.substring(0, 10) : rawDate;
              final String desc = exp.merchantName.trim().isNotEmpty
                  ? exp.merchantName.trim()
                  : (exp.notes?.trim().isNotEmpty == true
                      ? exp.notes!.trim()
                      : '-');

              return <String>[
                shortDate,
                desc,
                exp.categoryName ?? '-',
                exp.paymentMethod ?? 'Tunai',
                BudgetFormatters.formatRupiah(exp.amount),
              ];
            }).toList(growable: false),
          ),
      ],
    );
  }

  /// Helper warna status opsional jika dibutuhkan pada pengembangan lanjutan.
  PdfColor resolveStatusPdfColor(BudgetThresholdStatus status) {
    switch (status) {
      case BudgetThresholdStatus.safe:
        return _greenPdf;
      case BudgetThresholdStatus.nearLimit:
        return _orangePdf;
      case BudgetThresholdStatus.limitReached:
        return _redPdf;
    }
  }
}