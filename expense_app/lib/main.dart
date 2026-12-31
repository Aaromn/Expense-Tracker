import 'package:flutter/material.dart';
import 'screens/budget_screen.dart';
import 'screens/expense_totals.dart';
import 'screens/history_screen.dart';
import 'screens/input_screen.dart';
import 'screens/net_difference.dart';
import 'screens/scanner_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Expense Tracker',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  int _expenseTotalsRefreshToken = 0;

  @override
  Widget build(BuildContext context) {
    final screens = [
      InputScreen(
        onExpenseAdded: () {
          setState(() {
            _expenseTotalsRefreshToken++;
          });
        },
      ),
      ExpenseTotalsScreen(
        key: ValueKey(_expenseTotalsRefreshToken),
        refreshToken: _expenseTotalsRefreshToken,
      ),
      const BudgetScreen(),
      ScannerScreen(
        onExpensesAdded: () {
          setState(() {
            _expenseTotalsRefreshToken++;
          });
        },
      ),
      HistoryScreen(refreshToken: _expenseTotalsRefreshToken),
      NetSpendingScreen(refreshToken: _expenseTotalsRefreshToken),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Expense Tracker'),
      ),

      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.add), label: 'Input'),
          BottomNavigationBarItem(
            icon: Icon(Icons.attach_money),
            label: 'Expense Totals',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.manage_accounts),
            label: 'Budgeting',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.camera_alt),
            label: 'Scanner',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.auto_graph),
            label: 'History',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.difference), label: 'Net'),
        ],
      ),
    );
  }
}
