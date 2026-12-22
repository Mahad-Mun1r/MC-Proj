import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/finance_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/departments_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/reports_screen.dart';

void main() {
  // Needed because the database is opened before the first frame.
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    // One FinanceProvider for the whole app. `..refresh()` opens SQLite
    // (seeding demo data on first launch) and loads the summaries.
    ChangeNotifierProvider(
      create: (_) => FinanceProvider()..refresh(),
      child: const FactoryTrackerApp(),
    ),
  );
}

class FactoryTrackerApp extends StatelessWidget {
  const FactoryTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1E5AA8); // industrial blue
    return MaterialApp(
      title: 'Factory Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
        inputDecorationTheme:
            const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme:
            ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
        inputDecorationTheme:
            const InputDecorationTheme(border: OutlineInputBorder()),
      ),
      home: const HomeShell(),
    );
  }
}

/// Bottom navigation between the four main sections.
/// IndexedStack keeps each tab's state (scroll position, filters) when
/// switching tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _goTo(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<FinanceProvider>().isLoading;
    return Scaffold(
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _index,
              children: [
                DashboardScreen(onNavigate: _goTo),
                const DepartmentsScreen(),
                const ExpensesScreen(),
                const ReportsScreen(),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _goTo,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard'),
          NavigationDestination(
              icon: Icon(Icons.factory_outlined),
              selectedIcon: Icon(Icons.factory),
              label: 'Departments'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Expenses'),
          NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Reports'),
        ],
      ),
    );
  }
}
