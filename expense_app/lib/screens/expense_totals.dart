import '../models/expense.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class ExpenseTotalsScreen extends StatefulWidget {
  const ExpenseTotalsScreen({super.key, required this.refreshToken});

  final int refreshToken;

  @override
  State<ExpenseTotalsScreen> createState() => ExpenseTotalsScreenState();
}

class ExpenseTotalsScreenState extends State<ExpenseTotalsScreen> {
  static const List<CategoryDefinition> categories = [
    CategoryDefinition(icon: '🍔', label: 'Food'),
    CategoryDefinition(icon: '✈️', label: 'Transport'),
    CategoryDefinition(icon: '🍿', label: 'Entertainment'),
    CategoryDefinition(icon: '💡', label: 'Utilities'),
    CategoryDefinition(icon: '🛍', label: 'Shopping'),
    CategoryDefinition(icon: '❓', label: 'Other'),
  ];
  bool _showPieChart = false;

  static const List<Color> _chartColors = [
    Colors.yellow,
    Colors.blue,
    Colors.red,
    Colors.grey,
    Colors.pink,
    Colors.purple,
  ];

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CategoryTotal>>(
      future: loadCategoryTotals(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'error: expr totals',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final categoryTotals = snapshot.data ?? const [];
        final currency = categoryTotals.fold<double>(
          0,
          (sum, item) => sum + item.amount,
        );

        return RefreshIndicator(
          onRefresh: refreshCategoryTotals,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Center(
                child: Text('Total Monthly Expense', style: TextStyle(fontSize: 30)),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'Total spent: \$${currency.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_showPieChart)
                _ExpensePieChart(totals: categoryTotals, colors: _chartColors)
              else
                ...categoryTotals.map(
                  (item) => Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      leading: CircleAvatar(child: Text(item.icon)),
                      title: Text(item.label),
                      trailing: Text(
                        '\$${item.amount.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 40),
              Center(
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _showPieChart = !_showPieChart;
                    });
                  },
                  child: Text(
                    _showPieChart ? 'View Basic Data 📋' : 'View Pie Charts 🥧',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> refreshCategoryTotals() async {
    setState(() {});
  }

  Future<List<CategoryTotal>> loadCategoryTotals() async {
    final expenses = await Expense.fetchAll();
    final totalsByCategory = <String, double>{};
    final now = DateTime.now();

    for (final expense in expenses) {
      final date = _parseExpenseDate(expense.date);
      if (date == null) continue;
      if (date.year != now.year || date.month != now.month) continue;

      totalsByCategory.update(
        expense.category,
        (current) => current + expense.amount,
        ifAbsent: () => expense.amount.toDouble(),
      );
    }

    return categories
        .map(
          (category) => CategoryTotal(
            icon: category.icon,
            label: category.label,
            amount: totalsByCategory[category.label] ?? 0,
          ),
        )
        .toList();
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

class CategoryDefinition {
  const CategoryDefinition({required this.icon, required this.label});

  final String icon;
  final String label;
}

class CategoryTotal {
  const CategoryTotal({
    required this.icon,
    required this.label,
    required this.amount,
  });

  final String icon;
  final String label;
  final double amount;
}

class _ExpensePieChart extends StatelessWidget {
  const _ExpensePieChart({required this.totals, required this.colors});

  final List<CategoryTotal> totals;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final totalSpend = totals.fold<double>(0, (sum, item) => sum + item.amount);

    if (totalSpend == 0) {
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Add some expenses to see the pie chart.',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            SizedBox(
              height: 240,
              child: PieChart(
                PieChartData(
                  centerSpaceRadius: 40,
                  sectionsSpace: 3,
                  sections: [
                    for (var i = 0; i < totals.length; i++)
                      PieChartSectionData(
                        color: colors[i % colors.length],
                        value: totals[i].amount,
                        radius: 90,
                        title:
                            '${(totals[i].amount / totalSpend * 100).toStringAsFixed(0)}%',
                        titleStyle: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            ...[
              for (var i = 0; i < totals.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('${totals[i].icon} ${totals[i].label}'),
                      ),
                      Text('\$${totals[i].amount.toStringAsFixed(2)}'),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
