import 'package:flutter/material.dart';
import '../models/expense.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  static const List<_BudgetCategory> _categories = [
    _BudgetCategory(icon: '🍔', label: 'Food'),
    _BudgetCategory(icon: '✈️', label: 'Transport'),
    _BudgetCategory(icon: '🍿', label: 'Entertainment'),
    _BudgetCategory(icon: '💡', label: 'Utilities'),
    _BudgetCategory(icon: '🛍', label: 'Shopping'),
    _BudgetCategory(icon: '❓', label: 'Other'),
  ];

  final Map<String, TextEditingController> _controllers = {
    for (final category in _categories) category.label: TextEditingController(),
  };
  bool _isLoading = true;
  bool _isSaving = false;
  bool _showDifferenceView = false;

  @override
  void initState() {
    super.initState();
    _loadBudgets();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadBudgets() async {
    final budgets = await Budget.fetchAll();
    final budgetByCategory = {
      for (final budget in budgets) budget.category: budget.amount,
    };

    for (final category in _categories) {
      final value = budgetByCategory[category.label];
      _controllers[category.label]!.text = value?.toStringAsFixed(2) ?? '';
    }

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _saveBudgets() async {
    if (_isSaving) return;

    final parsedBudgets = <String, String>{};
    for (final category in _categories) {
      final rawValue = _controllers[category.label]!.text.trim();
      if (rawValue.isEmpty) {
        parsedBudgets[category.label] = '';
        continue;
      }

      final budget = double.tryParse(rawValue);
      if (budget == null || budget < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please enter a valid budget '),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      parsedBudgets[category.label] = budget.toStringAsFixed(2);
    }

    setState(() {
      _isSaving = true;
    });

    try {
      for (final entry in parsedBudgets.entries) {
        if (entry.value.isEmpty) {
          await Budget.deleteByCategory(entry.key);
        } else {
          await Budget(
            category: entry.key,
            amount: double.parse(entry.value),
          ).save();
        }
        _controllers[entry.key]!.text = entry.value;
      }

      if (!mounted) return;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error: budget save'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_showDifferenceView) {
      return FutureBuilder<List<_BudgetDifference>>(
        future: _loadBudgetDifferences(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Error: budget load',
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final differences = snapshot.data ?? const [];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Budget Tracker',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const SizedBox(height: 20),
              ...differences.map(
                (item) => Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(child: Text(item.icon)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.label,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Text(
                              '\$${item.difference.toStringAsFixed(2)}',
                              style: TextStyle(
                                color: item.difference >= 0
                                    ? Colors.green
                                    : Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Budget: \$${item.budget.toStringAsFixed(2)}    Spent: \$${item.spent.toStringAsFixed(2)}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _showDifferenceView = false;
                    });
                  },
                  child: const Text('Back'),
                ),
              ),
            ],
          );
        },
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Set Your Monthly Budget',
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),

        const SizedBox(height: 20),
        ..._categories.map(
          (category) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(child: Text(category.icon)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      category.label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 120,
                    child: TextField(
                      controller: _controllers[category.label],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        prefixText: '\$',
                        hintText: '0.00',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveBudgets,
            child: Text(_isSaving ? 'Saving...' : 'Update Budget Values'),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () {
              setState(() {
                _showDifferenceView = true;
              });
            },
            child: const Text('Analyze Spending'),
          ),
        ),
      ],
    );
  }

  Future<List<_BudgetDifference>> _loadBudgetDifferences() async {
    final expenses = await Expense.fetchAll();
    final spentByCategory = <String, double>{};
    final now = DateTime.now();

    for (final expense in expenses) {
      final date = _parseExpenseDate(expense.date);
      if (date == null) continue;
      if (date.year != now.year || date.month != now.month) continue;

      spentByCategory.update(
        expense.category,
        (current) => current + expense.amount,
        ifAbsent: () => expense.amount.toDouble(),
      );
    }

    return _categories.map((category) {
      final budget =
          double.tryParse(_controllers[category.label]!.text.trim()) ?? 0;
      final spent = spentByCategory[category.label] ?? 0;

      return _BudgetDifference(
        icon: category.icon,
        label: category.label,
        budget: budget,
        spent: spent,
        difference: budget - spent,
      );
    }).toList();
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
}

class _BudgetCategory {
  const _BudgetCategory({required this.icon, required this.label});

  final String icon;
  final String label;
}

class _BudgetDifference {
  const _BudgetDifference({
    required this.icon,
    required this.label,
    required this.budget,
    required this.spent,
    required this.difference,
  });

  final String icon;
  final String label;
  final double budget;
  final double spent;
  final double difference;
}
