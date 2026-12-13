import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import 'package:spendwise/domain/models/receipt_model.dart';
import 'package:spendwise/domain/models/budget_limit_model.dart';

typedef BudgetLimitList = List<BudgetLimit>;
typedef CategorySpentMap = Map<int, double>;
typedef ExpenseList = List<ExpenseModel>;

class DbHelper {
  static final DbHelper instance = DbHelper._init();
  static Database? _database;

  DbHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('spendwise.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return openDatabase(
      path,
      version: 4,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon_name TEXT NOT NULL,
        color_hex TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        expense_date TEXT NOT NULL,
        merchant_name TEXT NOT NULL,
        payment_method TEXT,
        notes TEXT,
        source TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE receipt_images (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        expense_id INTEGER,
        file_path TEXT NOT NULL,
        note TEXT,
        captured_at TEXT NOT NULL,
        extracted_amount REAL,
        FOREIGN KEY (expense_id) REFERENCES expenses (id) ON DELETE SET NULL
      )
    ''');

   await db.execute('''
      CREATE TABLE budget_limits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        monthly_limit REAL NOT NULL,
        period_month_year TEXT NOT NULL,
        alert_80_sent INTEGER NOT NULL DEFAULT 0,
        is_synced INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
      )
    ''');

    await db.insert('categories', {
      'name': 'Makanan',
      'icon_name': 'restaurant',
      'color_hex': '#F59E0B',
    });
    await db.insert('categories', {
      'name': 'Transport',
      'icon_name': 'directions_car',
      'color_hex': '#2196F3',
    });
    await db.insert('categories', {
      'name': 'Belanja',
      'icon_name': 'shopping_bag',
      'color_hex': '#4CAF50',
    });
    await db.insert('categories', {
      'name': 'Hiburan',
      'icon_name': 'confirmation_number',
      'color_hex': '#9C27B0',
    });
    await db.insert('categories', {
      'name': 'Lainnya',
      'icon_name': 'grid_view_rounded',
      'color_hex': '#64748B',
    });
  }

  Future<bool> _hasColumn(
    Database db,
    String tableName,
    String columnName,
  ) async {
    final result = await db.rawQuery('PRAGMA table_info($tableName)');
    for (final row in result) {
      if (row['name'] == columnName) {
        return true;
      }
    }
    return false;
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      if (!await _hasColumn(db, 'expenses', 'is_synced')) {
        await db.execute(
          'ALTER TABLE expenses ADD COLUMN is_synced INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!await _hasColumn(db, 'expenses', 'updated_at')) {
        await db.execute(
          'ALTER TABLE expenses ADD COLUMN updated_at TEXT',
        );
      }
    }

    if (oldVersion < 3) {
      if (!await _hasColumn(db, 'expenses', 'payment_method')) {
        await db.execute(
          'ALTER TABLE expenses ADD COLUMN payment_method TEXT',
        );
      }
      await db.execute('''
        CREATE TABLE IF NOT EXISTS receipt_images (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          expense_id INTEGER,
          file_path TEXT NOT NULL,
          note TEXT,
          captured_at TEXT NOT NULL,
          extracted_amount REAL,
          FOREIGN KEY (expense_id) REFERENCES expenses (id) ON DELETE SET NULL
        )
      ''');
    }
        if (oldVersion < 4) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS budget_limits (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          category_id INTEGER NOT NULL,
          monthly_limit REAL NOT NULL,
          period_month_year TEXT NOT NULL,
          alert_80_sent INTEGER NOT NULL DEFAULT 0,
          is_synced INTEGER NOT NULL DEFAULT 0,
          updated_at TEXT,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
        )
      ''');
    }
  }

  Future<List<CategoryModel>> getCategories() async {
    final db = await database;
    final result = await db.query('categories');
    return result.map((json) => CategoryModel.fromJson(json)).toList();
  }

  Future<int> insertExpense(
    ExpenseModel expense, {
    bool isSynced = false,
    String? updatedAt,
  }) async {
    final db = await database;
    final row = <String, dynamic>{
      ...expense.toJson(),
      'is_synced': isSynced ? 1 : 0,
      'updated_at': updatedAt ?? DateTime.now().toIso8601String(),
    }..remove('id');

    return db.insert('expenses', row);
  }

  Future<int> markExpenseSynced(int id, {String? updatedAt}) async {
    final db = await database;
    return db.update(
      'expenses',
      {
        'is_synced': 1,
        'updated_at': updatedAt ?? DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List> getUnsyncedExpenses() async {
    final db = await database;
    return db.rawQuery('''
      SELECT expenses.*, categories.name AS category_name, categories.icon_name, categories.color_hex
      FROM expenses
      INNER JOIN categories ON expenses.category_id = categories.id
      WHERE expenses.is_synced = 0
      ORDER BY expenses.id ASC
    ''');
  }

  Future<List> getExpenses() async {
    final db = await database;
    return db.rawQuery('''
      SELECT expenses.*, categories.name AS category_name, categories.icon_name, categories.color_hex
      FROM expenses
      INNER JOIN categories ON expenses.category_id = categories.id
      ORDER BY expenses.expense_date DESC
    ''');
  }

  Future<int> deleteExpense(int id) async {
    final db = await database;
    return db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> updateExpenseRaw(int id, Map<String, dynamic> data) async {
    final db = await database;
    return db.update('expenses', data, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> insertReceipt(Receipt receipt) async {
    final db = await database;
    final data = receipt.toJson()..remove('id');
    return db.insert('receipt_images', data);
  }

  Future<List<Receipt>> getReceiptsByExpense(int expenseId) async {
    final db = await database;
    final rows = await db.query(
      'receipt_images',
      where: 'expense_id = ?',
      whereArgs: [expenseId],
      orderBy: 'captured_at DESC',
    );
    return rows.map((row) => Receipt.fromJson(row)).toList();
  }

  Future<List<Receipt>> getAllReceipts() async {
    final db = await database;
    final rows = await db.query('receipt_images', orderBy: 'captured_at DESC');
    return rows.map((row) => Receipt.fromJson(row)).toList();
  }

  Future<int> updateReceipt(int id, String filePath, String note) async {
    final db = await database;
    return db.update(
      'receipt_images',
      {'file_path': filePath, 'note': note},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateReceiptPath(int id, String newPath) async {
    final db = await database;
    return db.update(
      'receipt_images',
      {'file_path': newPath},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteReceipt(int id) async {
    final db = await database;
    return db.delete('receipt_images', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> insertBudgetLimit(
    BudgetLimit budget, {
    bool isSynced = false,
    String? updatedAt,
  }) async {
    final db = await database;
    final String nowIso = updatedAt ?? DateTime.now().toIso8601String();
    final String normalizedPeriod = budget.periodMonthYear.trim();

    final existingRows = await db.query(
      'budget_limits',
      where: 'category_id = ? AND period_month_year = ?',
      whereArgs: [budget.categoryId, normalizedPeriod],
      orderBy: 'id DESC',
      limit: 1,
    );

    if (existingRows.isNotEmpty) {
      final int existingId = existingRows.first['id'] as int;
      await db.update(
        'budget_limits',
        <String, dynamic>{
          'monthly_limit': budget.monthlyLimit,
          'alert_80_sent': 0,
          'is_synced': isSynced ? 1 : 0,
          'updated_at': nowIso,
          'is_deleted': 0,
        },
        where: 'id = ?',
        whereArgs: [existingId],
      );
      return existingId;
    }

    final row = budget
        .copyWith(
          periodMonthYear: normalizedPeriod,
          isSynced: isSynced,
          updatedAt: nowIso,
          isDeleted: false,
        )
        .toSqliteMap(includeId: false);

    return db.insert('budget_limits', row);
  }

  Future<BudgetLimitList> getBudgetLimitsByPeriod(
    String periodMonthYear,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT budget_limits.*,
             categories.name AS category_name,
             categories.icon_name,
             categories.color_hex
      FROM budget_limits
      INNER JOIN categories ON budget_limits.category_id = categories.id
      WHERE budget_limits.period_month_year = ?
        AND budget_limits.is_deleted = 0
      ORDER BY budget_limits.id ASC
      ''',
      [periodMonthYear.trim()],
    );
    return rows.map((row) => BudgetLimit.fromJson(row)).toList();
  }

  Future<BudgetLimit?> getBudgetLimitById(int id) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT budget_limits.*,
             categories.name AS category_name,
             categories.icon_name,
             categories.color_hex
      FROM budget_limits
      INNER JOIN categories ON budget_limits.category_id = categories.id
      WHERE budget_limits.id = ?
        AND budget_limits.is_deleted = 0
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return BudgetLimit.fromJson(rows.first);
  }

  Future<BudgetLimit?> getBudgetLimitByCategoryAndPeriod({
    required int categoryId,
    required String periodMonthYear,
  }) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT budget_limits.*,
             categories.name AS category_name,
             categories.icon_name,
             categories.color_hex
      FROM budget_limits
      INNER JOIN categories ON budget_limits.category_id = categories.id
      WHERE budget_limits.category_id = ?
        AND budget_limits.period_month_year = ?
        AND budget_limits.is_deleted = 0
      LIMIT 1
      ''',
      [categoryId, periodMonthYear.trim()],
    );
    if (rows.isEmpty) return null;
    return BudgetLimit.fromJson(rows.first);
  }

  Future<int> updateBudgetLimit(
    BudgetLimit budget, {
    bool isSynced = false,
    String? updatedAt,
  }) async {
    final int? id = budget.id;
    if (id == null || id <= 0) return 0;

    final db = await database;
    final String nowIso = updatedAt ?? DateTime.now().toIso8601String();
    return db.update(
      'budget_limits',
      <String, dynamic>{
        'category_id': budget.categoryId,
        'monthly_limit': budget.monthlyLimit,
        'period_month_year': budget.periodMonthYear.trim(),
        'alert_80_sent': budget.alert80Sent ? 1 : 0,
        'is_synced': isSynced ? 1 : 0,
        'updated_at': nowIso,
      },
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [id],
    );
  }

  Future<int> updateBudgetAlert80Sent(
    int id, {
    bool sent = true,
    String? updatedAt,
  }) async {
    final db = await database;
    return db.update(
      'budget_limits',
      <String, dynamic>{
        'alert_80_sent': sent ? 1 : 0,
        'is_synced': 0,
        'updated_at': updatedAt ?? DateTime.now().toIso8601String(),
      },
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [id],
    );
  }

  Future<int> softDeleteBudgetLimit(int id, {String? updatedAt}) async {
    final db = await database;
    return db.update(
      'budget_limits',
      <String, dynamic>{
        'is_deleted': 1,
        'is_synced': 0,
        'updated_at': updatedAt ?? DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> hardDeleteBudgetLimit(int id) async {
    final db = await database;
    return db.delete(
      'budget_limits',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> markBudgetLimitSynced(int id, {String? updatedAt}) async {
    final db = await database;
    return db.update(
      'budget_limits',
      <String, dynamic>{
        'is_synced': 1,
        'updated_at': updatedAt ?? DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<BudgetLimitList> getUnsyncedBudgetLimits() async {
    final db = await database;
    final rows = await db.query(
      'budget_limits',
      where: 'is_synced = 0',
      orderBy: 'id ASC',
    );
    return rows.map((row) => BudgetLimit.fromJson(row)).toList();
  }

  Future<bool> _expensesHasIsDeletedColumn(Database db) async {
    final result = await db.rawQuery('PRAGMA table_info(expenses)');
    for (final row in result) {
      if (row['name'] == 'is_deleted') {
        return true;
      }
    }
    return false;
  }

  Future<CategorySpentMap> getMonthlySpentByCategory(
    String periodMonthYear,
  ) async {
    final db = await database;
    final bool hasIsDeleted = await _expensesHasIsDeletedColumn(db);
    final String deletedFilter = hasIsDeleted ? 'AND is_deleted = 0' : '';

    final rows = await db.rawQuery(
      '''
      SELECT category_id, COALESCE(SUM(amount), 0) AS total_spent
      FROM expenses
      WHERE substr(expense_date, 1, 7) = ?
        $deletedFilter
      GROUP BY category_id
      ''',
      [periodMonthYear.trim()],
    );

    final Map<int, double> totals = <int, double>{};
    for (final row in rows) {
      final int? categoryId = row['category_id'] as int?;
      final num? rawTotal = row['total_spent'] as num?;
      if (categoryId != null) {
        totals[categoryId] = (rawTotal ?? 0).toDouble();
      }
    }
    return totals;
  }

  Future<ExpenseList> getExpensesByPeriod(
    String periodMonthYear,
  ) async {
    final db = await database;
    final bool hasIsDeleted = await _expensesHasIsDeletedColumn(db);
    final String deletedFilter =
        hasIsDeleted ? 'AND expenses.is_deleted = 0' : '';

    final rows = await db.rawQuery(
      '''
      SELECT expenses.*,
             categories.name AS category_name,
             categories.icon_name,
             categories.color_hex
      FROM expenses
      INNER JOIN categories ON expenses.category_id = categories.id
      WHERE substr(expenses.expense_date, 1, 7) = ?
        $deletedFilter
      ORDER BY expenses.expense_date DESC
      ''',
      [periodMonthYear.trim()],
    );

    return rows.map((row) => ExpenseModel.fromJson(row)).toList();
}
}