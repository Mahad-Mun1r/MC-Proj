# Factory Departmental Expense & Revenue Tracker

Offline-first Flutter 3 app (Mobile Computing semester project). It tracks how
factory revenue is split across departments, logs each department's expenses,
and calculates profit/deficit and how profit pays back each department's initial
investment. All data is kept in a local SQLite database (`sqflite`): no Firebase,
no cloud, no backend.

## Run it in Android Studio

1. Open this folder in Android Studio (File > Open). The Flutter and Dart plugins
   must be installed.
2. Run `flutter pub get` (or click "Pub get" on the banner above `pubspec.yaml`).
3. Start an emulator (Device Manager) or plug in a phone with USB debugging on.
4. Select `main.dart` and press Run, or from a terminal:

   ```
   flutter run
   ```

5. To build an installable APK: `flutter build apk --release`
   (output: `build/app/outputs/flutter-apk/app-release.apk`).

Demo data (4 departments, 29 expenses) is seeded automatically on first launch.
**Dashboard > ⋮ > Reset demo data** restores it at any time.

Unit tests for the financial formulas: `flutter test`.

## Android notes

- **No permissions needed.** The database lives in the app's private folder
  (`getDatabasesPath()`). PDFs are saved to the app documents folder
  (`getApplicationDocumentsDirectory()`) or exported through the system
  share/print sheet. The deprecated `WRITE_EXTERNAL_STORAGE` permission is not
  used, so this works with scoped storage on Android 10+.
- `minSdk`/`compileSdk` use Flutter's defaults; no Gradle changes required.
- `printing` is pinned to 5.x on purpose: 6.x depends on the new `material_ui`
  package (Flutter 3.47+), which clashes with the classic
  `package:flutter/material.dart` used here. Keeping 5.x lets the project build
  on both older and newer Flutter 3 releases.
- Requires Flutter 3.22 or newer (uses `surfaceContainerHighest`).

## Architecture

```
lib/
├── main.dart                 App entry: provider, Material 3 theme, bottom nav
├── models/                   Plain Dart classes <-> SQLite rows
│   ├── department.dart, expense.dart, revenue_entry.dart, expense_category.dart
│   ├── expense_filter.dart   Search/filter/sort -> parameterised SQL WHERE/ORDER BY
│   └── financial_summary.dart  ALL profit / offset formulas
├── database/
│   ├── database_helper.dart  Singleton; the only class that runs SQL
│   └── seed_data.dart        Demo departments + expenses
├── providers/
│   └── finance_provider.dart ChangeNotifier: write to DB -> refresh -> notify UI
├── services/
│   └── pdf_service.dart      Builds the PDF; preview / share / print / save
├── screens/                  Dashboard, Departments (+ form, % split),
│                             Department detail, Expense form, Expenses explorer,
│                             Reports & PDF
├── widgets/                  KPI card, expense tile, bar chart, filter bar...
└── utils/formatters.dart     Currency (Rs) and date formatting
```

**Data flow:** Screen → `FinanceProvider` method → `DatabaseHelper` (SQL) →
`refresh()` re-reads summaries → `notifyListeners()` → screens rebuild.

### Database (SQLite)

| Table | Key columns |
|---|---|
| `departments` | `id` PK, `name`, `code` UNIQUE, `allocated_revenue`, `initial_investment`, `created_at` |
| `expenses` | `id` PK, `department_id` FK → departments ON DELETE CASCADE, `category`, `title`, `amount` CHECK > 0, `expense_date` (yyyy-MM-dd), `notes` |
| `revenue_entries` | `id` PK, `department_id` FK ON DELETE CASCADE, `amount`, `source`, `entry_date` |

- `PRAGMA foreign_keys = ON` in `onConfigure` (SQLite has FKs off by default).
- Transactions: first-time seed, add/edit department + audit row,
  percentage split, reset demo data.
- Department totals come from one `LEFT JOIN … GROUP BY` query with
  `COALESCE(SUM(amount), 0)`.

### Formulas (`financial_summary.dart`)

```
profit              = allocated_revenue - total_expenses
investment_offset   = min(profit, initial_investment)       if profit > 0
effective_investment= max(0, initial_investment - profit)   (remaining)
surplus             = max(0, profit - initial_investment)
deficit             = -profit                               if profit < 0
net_exposure        = effective_investment + deficit
```

Factory totals add these up per department, so one department's profit never
pays back another department's investment.
