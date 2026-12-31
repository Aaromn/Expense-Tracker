import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

// class Expense {
//   final String id;
//   final double amount;
//   final String category;
//   final String description;
//   final DateTime date;

//   const Expense({
//     required this.id,
//     required this.amount,
//     required this.category,
//     this.description = '',
//     required this.date,
//   });

//   Map<String, dynamic> toJson() => {
//         'id': id,
//         'amount': amount,
//         'category': category,
//         'description': description,
//         'date': date.toIso8601String(),
//       };

//   factory Expense.fromJson(Map<String, dynamic> json) => Expense(
//         id: json['id'] as String,
//         amount: (json['amount'] as num).toDouble(),
//         category: json['category'] as String,
//         description: json['description'] as String? ?? '',
//         date: DateTime.parse(json['date'] as String),
//       );

//   static String encode(List<Expense> expenses) =>
//       json.encode(expenses.map((e) => e.toJson()).toList());

//   static List<Expense> decode(String source) =>
//       (json.decode(source) as List<dynamic>)
//           .map((item) => Expense.fromJson(item as Map<String, dynamic>))
//           .toList();
// }

class Expense {
  final int id;
  final double amount;
  final String category;
  final String description;
  final String date;

  const Expense({
    required this.id,
    required this.amount,
    required this.category,
    this.description = '',
    required this.date,
  });

  Map<String, Object?> toMap() {
    return {
      if (id > 0) 'id': id,
      'amount': amount,
      'category': category,
      'description': description,
      'date': date,
    };
  }

  static Future<Database> openExpenseDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'expenses.db');

    return openDatabase(
      path,
      onCreate: (db, version) {
        return db.transaction((txn) async {
          await txn.execute(
            'CREATE TABLE expense(id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL, category TEXT, description TEXT, date TEXT)',
          );
          await txn.execute(
            'CREATE TABLE budget(category TEXT PRIMARY KEY, amount REAL)',
          );
        });
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'CREATE TABLE budget(category TEXT PRIMARY KEY, amount REAL)',
          );
        }
      },
      version: 2,
    );
  }

  @override
  String toString() {
    return 'Expense{id: $id, amount : $amount, category: $category, description: $description, date: $date}';
  }

  Future<int> insertExpense(Database db) async {
    return db.insert('expense', toMap());
  }

  Future<List<Expense>> expenses(Database db) async {
    final List<Map<String, Object?>> expenseMaps = await db.query("expense");

    return [
      for (final {
            'id': id as int,
            'amount': amount as num,
            'category': category as String,
            'description': description as String,
            'date': date as String,
          }
          in expenseMaps)
        Expense(
          id: id,
          amount: amount.toDouble(),
          category: category,
          description: description,
          date: date,
        ),
    ];
  }

  static Future<List<Expense>> fetchAll() async {
    final db = await openExpenseDatabase();
    final List<Map<String, Object?>> expenseMaps = await db.query('expense');

    return [
      for (final {
            'id': id as int,
            'amount': amount as num,
            'category': category as String,
            'description': description as String,
            'date': date as String,
          }
          in expenseMaps)
        Expense(
          id: id,
          amount: amount.toDouble(),
          category: category,
          description: description,
          date: date,
        ),
    ];
  }

  Future<void> update(Database db) async {
    // Have not tested yet

    await db.update('expense', toMap(), where: 'id = ?', whereArgs: [id]);
  }

  Future<void> delete(Database db, int id) async {
    // Have not tested yet

    await db.delete('expense', where: 'id = ?', whereArgs: [id]);
  }
}

class Budget {
  const Budget({required this.category, required this.amount});

  final String category;
  final double amount;

  Map<String, Object?> toMap() {
    return {'category': category, 'amount': amount};
  }

  static Future<List<Budget>> fetchAll() async {
    final db = await Expense.openExpenseDatabase();
    final budgetMaps = await db.query('budget');

    return [
      for (final {'category': category as String, 'amount': amount as num}
          in budgetMaps)
        Budget(category: category, amount: amount.toDouble()),
    ];
  }

  Future<void> save() async {
    final db = await Expense.openExpenseDatabase();
    await db.insert(
      'budget',
      toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> deleteByCategory(String category) async {
    final db = await Expense.openExpenseDatabase();
    await db.delete('budget', where: 'category = ?', whereArgs: [category]);
  }
}
