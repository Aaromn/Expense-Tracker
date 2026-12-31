import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import '../models/expense.dart';

const List<String> categories = [
  'Food',
  'Transport',
  'Entertainment',
  'Utilities',
  'Shopping',
  'Other',
];

class History extends StatelessWidget {
  final String amount;
  final String category;
  final String description;
  final String date;

  const History({
    super.key,
    required this.amount,
    required this.category,
    required this.description,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.blue.withValues(alpha: 0.1),
              child: const Icon(Icons.receipt_long, color: Colors.blue),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  if (description.isNotEmpty)
                    Text(
                      description,
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  Text(
                    date,
                    style: TextStyle(
                      color: Colors.grey[500],
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '\$$amount',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.green,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class InputScreen extends StatefulWidget {
  const InputScreen({super.key, this.onExpenseAdded});

  final VoidCallback? onExpenseAdded;

  @override
  State<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends State<InputScreen> {
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _dateController = TextEditingController();
  String _selectedCategory = categories.first;
  late Future<Database> database;
  bool _isSaving = false;
  final List<Expense> _recentExpenses = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dateController.text = "${now.year}-${now.month}-${now.day}";
    database = _initDatabase();
  }

  Future<Database> _initDatabase() async {
    return Expense.openExpenseDatabase();
  }

  Future<void> _addExpense() async {
    // TODO: validate input, save the expense, and update the UI
    if (_isSaving) return;

    final amount = double.tryParse(_amountController.text);
    if (amount == null || _dateController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Amount and Date need input'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final expense = Expense(
      id: 0,
      amount: amount,
      category: _selectedCategory,
      description: _descriptionController.text,
      date: _dateController.text,
    );

    final db = await database;
    final insertedId = await expense.insertExpense(db);
    final savedExpense = Expense(
      id: insertedId,
      amount: expense.amount,
      category: expense.category,
      description: expense.description,
      date: expense.date,
    );
    widget.onExpenseAdded?.call();

    setState(() {
      _recentExpenses.insert(0, savedExpense);
      if (_recentExpenses.length > 10) {
        _recentExpenses.removeLast();
      }
      _amountController.clear();
      _descriptionController.clear();
      final now = DateTime.now();
      _dateController.text = "${now.year}-${now.month}-${now.day}";
      _selectedCategory = categories.first;
      _isSaving = false;
    });
  }

  Future<void> _deleteExpense(Expense expense) async {
    final db = await database;
    await expense.delete(db, expense.id);
    widget.onExpenseAdded?.call();

    if (!mounted) return;

    setState(() {
      _recentExpenses.removeWhere((e) => e.id == expense.id);
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        TextField(
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Amount',
            prefixText: '\$ ',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _selectedCategory,
          decoration: const InputDecoration(
            labelText: 'Category',
            border: OutlineInputBorder(),
          ),
          items: categories
              .map((c) => DropdownMenuItem(value: c, child: Text(c)))
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _selectedCategory = value);
            }
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descriptionController,
          decoration: const InputDecoration(
            labelText: 'Description (optional)',
            border: OutlineInputBorder(),
          ),
        ),
        TextField(
          controller: _dateController,
          decoration: const InputDecoration(
            labelText: 'Date of Expense',
            prefixIcon: Icon(Icons.calendar_today),
          ),
          readOnly: true,
          onTap: () async {
            DateTime initialDate = DateTime.now();
            final parts = _dateController.text.split('-');
            if (parts.length == 3) {
              final year = int.tryParse(parts[0]);
              final month = int.tryParse(parts[1]);
              final day = int.tryParse(parts[2]);
              if (year != null && month != null && day != null) {
                initialDate = DateTime(year, month, day);
              }
            }

            DateTime? pickedDate = await showDatePicker(
              context: context,
              initialDate: initialDate,
              firstDate: DateTime(2000),
              lastDate: DateTime(2101),
            );

            if (pickedDate != null) {
              String formattedDate =
                  "${pickedDate.year}-${pickedDate.month}-${pickedDate.day}";
              setState(() {
                _dateController.text = formattedDate;
              });
            }
          },
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _addExpense,
            child: const Text('Add Expense'),
          ),
        ),
        ..._recentExpenses.map(
          (expense) => Dismissible(
            key: Key(expense.id.toString()),
            direction: DismissDirection.endToStart,
            confirmDismiss: (_) async {
              final shouldDelete = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Remove expense'),
                  content: const Text(
                    'Please confirm your decision to remove this expense',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              );
              return shouldDelete ?? false;
            },
            background: Container(
              margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: const Icon(Icons.delete, color: Colors.white),
            ),
            onDismissed: (_) async {
              await _deleteExpense(expense);
            },
            child: History(
              amount: expense.amount.toStringAsFixed(2),
              category: expense.category,
              description: expense.description,
              date: expense.date,
            ),
          ),
        ),
      ],
    );
  }
}
