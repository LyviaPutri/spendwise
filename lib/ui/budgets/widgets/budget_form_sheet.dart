import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:spendwise/data/services/db_helper.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/ui/budgets/view_models/budget_viewmodel.dart';
import 'package:spendwise/ui/budgets/widgets/budget_formatters.dart';
import 'package:spendwise/utils/validators.dart';

/// Bottom sheet form untuk Create (FR-15) dan Update (FR-17) batas anggaran.
class BudgetFormSheet extends StatefulWidget {
  final String periodMonthYear;
  final BudgetLimit? existingBudget;
  final Set<int> existingCategoryIds;

  const BudgetFormSheet({
    super.key,
    required this.periodMonthYear,
    this.existingBudget,
    this.existingCategoryIds = const <int>{},
  });

  /// Helper statis untuk membuka modal tambah/edit batas anggaran.
  static Future<bool?> show(
    BuildContext context, {
    required String periodMonthYear,
    BudgetLimit? existingBudget,
    Set<int> existingCategoryIds = const <int>{},
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return BudgetFormSheet(
          periodMonthYear: periodMonthYear,
          existingBudget: existingBudget,
          existingCategoryIds: existingCategoryIds,
        );
      },
    );
  }

  @override
  State<BudgetFormSheet> createState() => _BudgetFormSheetState();
}

class _BudgetFormSheetState extends State<BudgetFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;

  List<CategoryModel> _categories = <CategoryModel>[];
  bool _isLoadingCategories = true;
  int? _selectedCategoryId;
  bool _hasUnsavedChanges = false;
  bool _allowPopAfterConfirm = false;

  bool get _isEditMode => widget.existingBudget != null;

  static const List<double> _quickLimitPresets = <double>[
    250000,
    500000,
    1000000,
    2000000,
  ];

  static final List<CategoryModel> _fallbackCategories = <CategoryModel>[
    CategoryModel(
      id: 1,
      name: 'Makanan',
      iconName: 'restaurant',
      colorHex: '#F59E0B',
    ),
    CategoryModel(
      id: 2,
      name: 'Transport',
      iconName: 'directions_car',
      colorHex: '#2196F3',
    ),
    CategoryModel(
      id: 3,
      name: 'Belanja',
      iconName: 'shopping_bag',
      colorHex: '#4CAF50',
    ),
    CategoryModel(
      id: 4,
      name: 'Hiburan',
      iconName: 'confirmation_number',
      colorHex: '#9C27B0',
    ),
    CategoryModel(
      id: 5,
      name: 'Lainnya',
      iconName: 'grid_view_rounded',
      colorHex: '#64748B',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final double? initialLimit = widget.existingBudget?.monthlyLimit;
    _amountController = TextEditingController(
      text: initialLimit != null && initialLimit > 0
          ? initialLimit.toInt().toString()
          : '',
    );
    _selectedCategoryId = widget.existingBudget?.categoryId;
    _amountController.addListener(_markDirty);
    _loadCategories();
  }

  void _markDirty() {
    if (!_hasUnsavedChanges && mounted) {
      setState(() {
        _hasUnsavedChanges = true;
      });
    }
  }

  Future<void> _loadCategories() async {
    try {
      DbHelper dbHelper;
      try {
        dbHelper = context.read<DbHelper>();
      } catch (_) {
        dbHelper = DbHelper.instance;
      }

      final List<CategoryModel> fetched = await dbHelper.getCategories();
      final List<CategoryModel> loaded =
          fetched.isNotEmpty ? fetched : _fallbackCategories;
      if (!mounted) return;

      int? defaultCategoryId = _selectedCategoryId;
      if (!_isEditMode && loaded.isNotEmpty) {
        final CategoryModel preferred = loaded.firstWhere(
          (c) => c.id != null && !widget.existingCategoryIds.contains(c.id),
          orElse: () => loaded.first,
        );
        defaultCategoryId = preferred.id;
      }

      setState(() {
        _categories = loaded;
        _selectedCategoryId = defaultCategoryId;
        _isLoadingCategories = false;
      });
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'Gagal memuat daftar kategori pada form anggaran: $e',
          name: 'BudgetFormSheet',
          error: e,
          stackTrace: stackTrace,
        );
      }
      if (!mounted) return;
      final List<CategoryModel> loaded = _fallbackCategories;
      final CategoryModel preferred = loaded.firstWhere(
        (c) => c.id != null && !widget.existingCategoryIds.contains(c.id),
        orElse: () => loaded.first,
      );
      setState(() {
        _categories = loaded;
        _selectedCategoryId = _selectedCategoryId ?? preferred.id;
        _isLoadingCategories = false;
      });
    }
  }

  @override
  void dispose() {
    _amountController.removeListener(_markDirty);
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _handlePopInvoked(bool didPop, Object? result) async {
    if (didPop) return;

    final bool shouldDiscard = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) => AlertDialog(
            title: const Text('Batalkan Perubahan?'),
            content: const Text(
              'Perubahan batas anggaran belum disimpan. Keluar sekarang?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Lanjut Isi'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text(
                  'Keluar',
                  style: TextStyle(color: BudgetDesignTokens.dangerRed),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (!mounted || !shouldDiscard) return;
    setState(() {
      _allowPopAfterConfirm = true;
    });
    Navigator.of(context).pop(false);
  }

  Future<void> _submitForm() async {
    final BudgetViewModel viewModel = context.read<BudgetViewModel>();
    if (viewModel.isSubmitting) return;

    final FormState? formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    final double? parsedLimit =
        SpendWiseValidators.parseCurrencyInput(_amountController.text);
    if (parsedLimit == null || parsedLimit <= 0) {
      return;
    }

    bool success = false;
    if (_isEditMode) {
      success = await viewModel.updateBudget(
        existingBudget: widget.existingBudget!,
        newMonthlyLimit: parsedLimit,
      );
    } else {
      final int? categoryId = _selectedCategoryId;
      if (categoryId == null) return;
      success = await viewModel.saveBudget(
        categoryId: categoryId,
        monthlyLimit: parsedLimit,
        periodMonthYear: widget.periodMonthYear,
      );
    }

    if (!mounted) return;

    if (success) {
      setState(() {
        _allowPopAfterConfirm = true;
      });
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            viewModel.errorMessage ?? 'Gagal menyimpan batas anggaran.',
          ),
          backgroundColor: BudgetDesignTokens.dangerRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final BudgetViewModel viewModel = context.watch<BudgetViewModel>();
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final String periodDisplay =
        BudgetFormatters.formatPeriodLabel(widget.periodMonthYear);

    return PopScope(
      canPop: _allowPopAfterConfirm ||
          (!_hasUnsavedChanges && !viewModel.isSubmitting),
      onPopInvokedWithResult: _handlePopInvoked,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          decoration: const BoxDecoration(
            color: BudgetDesignTokens.cardBackground,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(BudgetDesignTokens.modalRadius),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: SafeArea(
            top: false,
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Drag handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: BudgetDesignTokens.borderGrey,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Judul Form & Tombol Tutup
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isEditMode
                                    ? 'Edit Batas Anggaran'
                                    : 'Tambah Batas Anggaran',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Periode $periodDisplay',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: BudgetDesignTokens.mutedSlate,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: viewModel.isSubmitting
                              ? null
                              : () => Navigator.of(context).maybePop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Input 1: Pilihan Kategori
                    const Text(
                      'Kategori Pengeluaran',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_isEditMode)
                      _ReadOnlyCategoryTile(
                        categoryName:
                            widget.existingBudget?.categoryName ?? 'Kategori',
                        iconName: widget.existingBudget?.categoryIcon,
                        colorHex: widget.existingBudget?.categoryColor,
                      )
                    else if (_isLoadingCategories)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    else
                      DropdownButtonFormField<int>(
                        initialValue: _selectedCategoryId,
                        hint: const Text('Pilih kategori pengeluaran'),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: BudgetDesignTokens.heatmapGrey,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              BudgetDesignTokens.cardRadius,
                            ),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        validator: SpendWiseValidators.validateCategorySelection,
                        items: _categories.map((CategoryModel cat) {
                          final bool alreadyHasLimit = cat.id != null &&
                              widget.existingCategoryIds.contains(cat.id);
                          return DropdownMenuItem<int>(
                            value: cat.id,
                            child: Row(
                              children: [
                                Icon(
                                  BudgetFormatters.resolveCategoryIcon(
                                    cat.iconName,
                                  ),
                                  size: 18,
                                  color: BudgetFormatters.resolveCategoryColor(
                                    cat.colorHex,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(cat.name),
                                if (alreadyHasLimit) ...[
                                  const SizedBox(width: 6),
                                  const Text(
                                    '(akan diperbarui)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: BudgetDesignTokens.mutedSlate,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }).toList(growable: false),
                        onChanged: viewModel.isSubmitting
                            ? null
                            : (int? value) {
                                setState(() {
                                  _selectedCategoryId = value;
                                  _hasUnsavedChanges = true;
                                });
                              },
                      ),

                    const SizedBox(height: 18),

                    // Input 2: Nominal Batas Bulanan
                    const Text(
                      'Batas Maksimal Bulanan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _amountController,
                      enabled: !viewModel.isSubmitting,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      validator: (String? value) =>
                          SpendWiseValidators.validatePositiveAmount(
                        value,
                        fieldLabel: 'Batas anggaran bulanan',
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        prefixText: 'Rp ',
                        prefixStyle: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: BudgetDesignTokens.brandBlue,
                        ),
                        hintText: 'Contoh: 500000',
                        hintStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: BudgetDesignTokens.mutedLight,
                        ),
                        filled: true,
                        fillColor: BudgetDesignTokens.heatmapGrey,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            BudgetDesignTokens.cardRadius,
                          ),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(
                            BudgetDesignTokens.cardRadius,
                          ),
                          borderSide: const BorderSide(
                            color: BudgetDesignTokens.brandBlue,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Preset Nominal Cepat
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _quickLimitPresets.map((double preset) {
                        return ActionChip(
                          label: Text(
                            BudgetFormatters.formatRupiah(preset),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF334155),
                            ),
                          ),
                          backgroundColor: BudgetDesignTokens.heatmapGrey,
                          side: const BorderSide(
                            color: BudgetDesignTokens.borderGrey,
                          ),
                          onPressed: viewModel.isSubmitting
                              ? null
                              : () {
                                  _amountController.text =
                                      preset.toInt().toString();
                                  _amountController.selection =
                                      TextSelection.collapsed(
                                    offset: _amountController.text.length,
                                  );
                                },
                        );
                      }).toList(growable: false),
                    ),

                    const SizedBox(height: 22),

                    // Tombol Simpan
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BudgetDesignTokens.brandBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            BudgetDesignTokens.cardRadius,
                          ),
                        ),
                      ),
                      onPressed: viewModel.isSubmitting ? null : _submitForm,
                      child: viewModel.isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isEditMode
                                  ? 'Simpan Perubahan'
                                  : 'Simpan Batas Anggaran',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadOnlyCategoryTile extends StatelessWidget {
  final String categoryName;
  final String? iconName;
  final String? colorHex;

  const _ReadOnlyCategoryTile({
    required this.categoryName,
    this.iconName,
    this.colorHex,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = BudgetFormatters.resolveCategoryColor(colorHex);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: BudgetDesignTokens.heatmapGrey,
        borderRadius: BorderRadius.circular(BudgetDesignTokens.cardRadius),
        border: Border.all(color: BudgetDesignTokens.borderGrey),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color.withValues(alpha: 0.14),
            child: Icon(
              BudgetFormatters.resolveCategoryIcon(iconName),
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              categoryName,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
          const Icon(
            Icons.lock_outline_rounded,
            size: 16,
            color: BudgetDesignTokens.mutedSlate,
          ),
        ],
      ),
    );
  }
}