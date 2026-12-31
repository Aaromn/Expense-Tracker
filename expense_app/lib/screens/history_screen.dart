import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/expense.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.refreshToken});

  final int refreshToken;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<MonthlyExpenseTotal>> _monthlyTotalsFuture;

  @override
  void initState() {
    super.initState();
    _monthlyTotalsFuture = _loadMonthlyTotals();
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _monthlyTotalsFuture = _loadMonthlyTotals();
    }
  }

  Future<List<MonthlyExpenseTotal>> _loadMonthlyTotals() async {
    final now = DateTime.now();
    final months = [
      for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i),
    ];

    final totalsByMonth = {for (final month in months) _monthKey(month): 0.0};

    final expenses = await Expense.fetchAll();
    for (final expense in expenses) {
      final date = _parseExpenseDate(expense.date);
      if (date == null) continue;

      final month = DateTime(date.year, date.month);
      final key = _monthKey(month);

      if (totalsByMonth.containsKey(key)) {
        totalsByMonth[key] = totalsByMonth[key]! + expense.amount;
      }
    }

    return [
      for (final month in months)
        MonthlyExpenseTotal(
          month: month,
          amount: totalsByMonth[_monthKey(month)] ?? 0,
        ),
    ];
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

  String _monthKey(DateTime date) {
    return '${date.year}-${date.month}';
  }

  Future<void> _refresh() async {
    setState(() {
      _monthlyTotalsFuture = _loadMonthlyTotals();
    });
    await _monthlyTotalsFuture;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MonthlyExpenseTotal>>(
      future: _monthlyTotalsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load expense history.',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final totals = snapshot.data ?? const [];

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Center(
                child: Text('History', style: TextStyle(fontSize: 30)),
              ),
              const SizedBox(height: 16),
              _MonthlyExpenseChart(totals: totals),
            ],
          ),
        );
      },
    );
  }
}

class MonthlyExpenseTotal {
  const MonthlyExpenseTotal({required this.month, required this.amount});

  final DateTime month;
  final double amount;
}

class _MonthlyExpenseChart extends StatelessWidget {
  const _MonthlyExpenseChart({required this.totals});

  final List<MonthlyExpenseTotal> totals;

  @override
  Widget build(BuildContext context) {
    final maxAmount = totals.fold<double>(
      0,
      (currentMax, total) =>
          total.amount > currentMax ? total.amount : currentMax,
    );
    final chartMaxY = maxAmount == 0 ? 100.0 : maxAmount * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 20, 16),
        child: SizedBox(
          height: 320,
          child: BarChart(
            BarChartData(
              maxY: chartMaxY,
              alignment: BarChartAlignment.spaceAround,
              gridData: const FlGridData(show: true, drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 54,
                    getTitlesWidget: (value, meta) {
                      if (value == 0 || value == chartMaxY) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        '\$${value.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 11),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= totals.length) {
                        return const SizedBox.shrink();
                      }

                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _monthLabel(totals[index].month),
                          style: const TextStyle(fontSize: 12),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < totals.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: totals[i].amount,
                        width: 24,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ],
                  ),
              ],
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final total = totals[group.x];
                    return BarTooltipItem(
                      '${_fullMonthLabel(total.month)}\n\$${total.amount.toStringAsFixed(2)}',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _monthLabel(DateTime date) {
    const labels = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return labels[date.month - 1];
  }

  static String _fullMonthLabel(DateTime date) {
    return '${_monthLabel(date)} ${date.year}';
  }
}
