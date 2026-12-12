import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:spendwise/domain/models/category_model.dart';
import 'package:spendwise/domain/models/expense_model.dart';
import 'package:spendwise/domain/models/receipt_model.dart';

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
      version: 3,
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
}