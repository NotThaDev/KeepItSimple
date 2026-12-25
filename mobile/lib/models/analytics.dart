import '../api/session.dart';
import 'pocket.dart';
import 'transaction.dart';

typedef CategoryTotal = ({int? categoryId, double total});
typedef PocketTotal = ({Pocket pocket, double total});

double? _optional(Object? value) => (value as num?)?.toDouble();

double _number(Object? value) => _optional(value) ?? 0;

List<T> _list<T>(Object? value, T Function(Map<String, dynamic> json) fromJson) => [
  for (final item in value as List? ?? const []) fromJson(item as Map<String, dynamic>),
];

Map<int, double> _amounts(Object? value) => {
  for (final entry in (value as Map<String, dynamic>? ?? const {}).entries) int.parse(entry.key): _number(entry.value),
};

CategoryTotal _categoryTotal(Map<String, dynamic> json) =>
    (categoryId: json['categoryId'] as int?, total: _number(json['total']));

PocketTotal _pocketTotal(Map<String, dynamic> json) =>
    (pocket: Pocket.fromJson(json['pocket'] as Map<String, dynamic>), total: _number(json['total']));

String _currencyOf(List<PocketTotal> pockets) => pockets.isEmpty ? 'EUR' : pockets.first.pocket.currency;

class MonthlyCategories {
  const MonthlyCategories({required this.month, required this.amounts});

  final int month;
  /// Amount by category id.
  final Map<int, double> amounts;

  factory MonthlyCategories.fromJson(Map<String, dynamic> json) => MonthlyCategories(
    month: _number(json['month']).toInt(),
    amounts: _amounts(json['categoryIds']),
  );
}

class DailyPace {
  const DailyPace({required this.day, this.thisMonth, this.lastMonth});

  final int day;
  final double? thisMonth;
  final double? lastMonth;

  factory DailyPace.fromJson(Map<String, dynamic> json) => DailyPace(
    day: _number(json['day']).toInt(),
    thisMonth: _optional(json['thisMonth']),
    lastMonth: _optional(json['lastMonth']),
  );
}

class MonthlySpend {
  const MonthlySpend({required this.month, this.thisYear, required this.lastYear});

  final int month;
  final double? thisYear;
  final double lastYear;

  factory MonthlySpend.fromJson(Map<String, dynamic> json) => MonthlySpend(
    month: _number(json['month']).toInt(),
    thisYear: _optional(json['thisYear']),
    lastYear: _number(json['lastYear']),
  );
}

class MonthlySaving {
  const MonthlySaving({required this.month, this.leftover, this.saved, this.savingRate});

  final int month;
  final double? leftover;
  final double? saved;
  final double? savingRate;

  factory MonthlySaving.fromJson(Map<String, dynamic> json) => MonthlySaving(
    month: _number(json['month']).toInt(),
    leftover: _optional(json['leftover']),
    saved: _optional(json['saved']),
    savingRate: _optional(json['savingRate']),
  );
}

class IncomeAnalytics {
  IncomeAnalytics.fromJson(Map<String, dynamic> json)
    : totalMonthlyIncome = _number(json['totalMonthlyIncome']),
      netMonthlyIncome = _number(json['netMonthlyIncome']),
      monthlyExpenses = _number(json['monthlyExpenses']),
      previousMonthIncome = _number(json['previousMonthIncome']),
      sixMonthAverageIncome = _number(json['sixMonthAverageIncome']),
      savingsRate = _number(json['savingsRate']),
      monthlyActiveIncome = _number(json['monthlyActiveIncome']),
      monthlyPassiveIncome = _number(json['monthlyPassiveIncome']),
      monthlyIncomeByCategory = _list(json['monthlyIncomeByCategory'], _categoryTotal),
      twelveMonthIncomeTrend = _list(json['twelveMonthIncomeTrend'], MonthlyCategories.fromJson),
      monthlyIncomePerPocket = _list(json['monthlyIncomePerPocket'], _pocketTotal),
      topMonthlyIncome = _list(json['topMonthlyIncome'], Transaction.fromJson);

  final double totalMonthlyIncome;
  final double netMonthlyIncome;
  final double monthlyExpenses;
  final double previousMonthIncome;
  final double sixMonthAverageIncome;
  final double savingsRate;
  final double monthlyActiveIncome;
  final double monthlyPassiveIncome;
  final List<CategoryTotal> monthlyIncomeByCategory;
  final List<MonthlyCategories> twelveMonthIncomeTrend;
  final List<PocketTotal> monthlyIncomePerPocket;
  final List<Transaction> topMonthlyIncome;

  String get currency => _currencyOf(monthlyIncomePerPocket);
}

class ExpenseAnalytics {
  ExpenseAnalytics.fromJson(Map<String, dynamic> json)
    : totalMonthlyExpenses = _number(json['totalMonthlyExpenses']),
      previousMonthExpenses = _number(json['previousMonthExpenses']),
      dailyBurn = _number(json['dailyBurn']),
      monthProjection = _number(json['monthProjection']),
      monthlyIncome = _number(json['monthlyIncome']),
      spendingRate = _number(json['spendingRate']),
      projectedSpendingRate = _number(json['projectedSpendingRate']),
      previousMonthSpendingRate = _number(json['previousMonthSpendingRate']),
      fixedExpenses = _number(json['fixedExpenses']),
      topExpenses = _list(json['topExpenses'], Transaction.fromJson),
      expensePerDay = _amounts(json['expensePerDay']),
      expenseByCategory = _list(json['expenseByCategory'], _categoryTotal),
      monthlySpendingPace = _list(json['monthlySpendingPace'], DailyPace.fromJson),
      monthlySpendComparison = _list(json['monthlySpendComparison'], MonthlySpend.fromJson),
      expensePerPocket = _list(json['expensePerPocket'], _pocketTotal);

  final double totalMonthlyExpenses;
  final double previousMonthExpenses;
  final double dailyBurn;
  final double monthProjection;
  final double monthlyIncome;
  final double spendingRate;
  final double projectedSpendingRate;
  final double previousMonthSpendingRate;
  final double fixedExpenses;
  final List<Transaction> topExpenses;
  final Map<int, double> expensePerDay;
  final List<CategoryTotal> expenseByCategory;
  final List<DailyPace> monthlySpendingPace;
  final List<MonthlySpend> monthlySpendComparison;
  final List<PocketTotal> expensePerPocket;

  String get currency => _currencyOf(expensePerPocket);
}

class SavingAnalytics {
  SavingAnalytics.fromJson(Map<String, dynamic> json)
    : totalMonthlySavings = _number(json['totalMonthlySavings']),
      previousMonthSavings = _number(json['previousMonthSavings']),
      savingsRate = _number(json['savingsRate']),
      captureRate = _number(json['captureRate']),
      leftOver = _number(json['leftOver']),
      monthlySavings = _list(json['monthlySavings'], MonthlySaving.fromJson),
      savingsByCategory = _list(json['savingsByCategory'], _categoryTotal),
      topSavings = _list(json['topSavings'], _categoryTotal),
      monthlyExpenses = _number(json['monthlyExpenses']),
      monthlyIncome = _number(json['monthlyIncome']),
      currency = json['currency'] as String? ?? 'EUR';

  final double totalMonthlySavings;
  final double previousMonthSavings;
  final double savingsRate;
  final double captureRate;
  final double leftOver;
  final List<MonthlySaving> monthlySavings;
  final List<CategoryTotal> savingsByCategory;
  final List<CategoryTotal> topSavings;
  final double monthlyExpenses;
  final double monthlyIncome;
  final String currency;
}

Future<Map<String, dynamic>> _get(Fetch get, String view, int month) async =>
    await get('/api/analytics/$view?month=$month') as Map<String, dynamic>;

Future<IncomeAnalytics> fetchIncomeAnalytics(Fetch get, int month) async =>
    IncomeAnalytics.fromJson(await _get(get, 'income', month));

Future<ExpenseAnalytics> fetchExpenseAnalytics(Fetch get, int month) async =>
    ExpenseAnalytics.fromJson(await _get(get, 'expense', month));

Future<SavingAnalytics> fetchSavingAnalytics(Fetch get, int month) async =>
    SavingAnalytics.fromJson(await _get(get, 'saving', month));
