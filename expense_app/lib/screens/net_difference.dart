import 'package:flutter/material.dart';

import '../models/expense.dart';

class NetSpendingScreen extends StatefulWidget {
  const NetSpendingScreen({super.key, required this.refreshToken});

  final int refreshToken;

  @override
  State<NetSpendingScreen> createState() => _NetSpendingScreenState();
}

class _NetSpendingScreenState extends State<NetSpendingScreen> {
  final _incomeController = TextEditingController();
  late Future<double> _currentMonthExpensesFuture;
  double? _monthlyIncome;

  @override
  void initState() {
    super.initState();
    _currentMonthExpensesFuture = _loadCurrentMonthExpenses();
  }

  @override
  void didUpdateWidget(covariant NetSpendingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _currentMonthExpensesFuture = _loadCurrentMonthExpenses();
    }
  }

  @override
  void dispose() {
    _incomeController.dispose();
    super.dispose();
  }

  Future<double> _loadCurrentMonthExpenses() async {
    final now = DateTime.now();
    final expenses = await Expense.fetchAll();
    var total = 0.0;

    for (final expense in expenses) {
      final date = _parseExpenseDate(expense.date);
      if (date == null) continue;

      if (date.year == now.year && date.month == now.month) {
        total += expense.amount;
      }
    }

    return total;
  }

  DateTime? _parseExpenseDate(String date) {
    final parts = date.split('-');
    if (parts.length != 3) return null;

    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);

    if (year == null || month == null || day == null) return null;

    return DateTime(year, month, day);
  }

  void _submitIncome() {
    final income = double.tryParse(_incomeController.text);

    if (income == null || income < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid monthly income. Reminder: Don\'t include commas'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _monthlyIncome = income;
    });
  }

  Future<void> _refreshExpenses() async {
    setState(() {
      _currentMonthExpensesFuture = _loadCurrentMonthExpenses();
    });
    await _currentMonthExpensesFuture;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<double>(
      future: _currentMonthExpensesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error loading monthly expenses. ',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final currentMonthExpenses = snapshot.data ?? 0;
        final netSpending = _monthlyIncome == null
            ? null
            : _monthlyIncome! - currentMonthExpenses;

        return RefreshIndicator(
          onRefresh: _refreshExpenses,
          child: ListView(
            padding: const EdgeInsets.all(16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              const Center(
                child: Text(
                  'Net Difference',
                  style: TextStyle(fontSize: 30),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _incomeController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Monthly income',
                  prefixText: '\$ ',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submitIncome(),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submitIncome,
                  child: const Text('Enter'),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Current month expense total',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '\$${currentMonthExpenses.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Income after expenses',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        netSpending == null
                            ? 'Enter income'
                            : '\$${netSpending.toStringAsFixed(2)}',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              color: netSpending == null
                                  ? Colors.grey[700]
                                  : netSpending >= 0
                                      ? Colors.green
                                      : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
