import '../api/session.dart';
import 'pocket.dart';

typedef DailyExpense = ({int day, double thisMonth, double lastMonth});

class Overview {
  const Overview({
    required this.monthlyTotalExpenses,
    required this.previousMonthTotalExpenses,
    required this.currentMonthTotalBalance,
    required this.previousMonthTotalBalance,
    required this.dailyComparison,
    required this.expensesByCategory,
    required this.pockets,
  });

  final double monthlyTotalExpenses;
  final double previousMonthTotalExpenses;
  final double currentMonthTotalBalance;
  final double previousMonthTotalBalance;
  final List<DailyExpense> dailyComparison;
  final List<({String category, num total})> expensesByCategory;
  final List<Pocket> pockets;

  factory Overview.fromJson(Map<String, dynamic> json) {
    double number(Object? value) => (value as num?)?.toDouble() ?? 0;
    List<dynamic> list(String key) => json[key] as List<dynamic>? ?? const [];
    return Overview(
      monthlyTotalExpenses: number(json['monthlyTotalExpenses']),
      previousMonthTotalExpenses: number(json['previousMonthTotalExpenses']),
      currentMonthTotalBalance: number(json['currentMonthTotalBalance']),
      previousMonthTotalBalance: number(json['previousMonthTotalBalance']),
      dailyComparison: [
        for (final e in list('monthlyExpensesDailyComparison'))
          (day: number(e['day']).toInt(), thisMonth: number(e['thisMonth']), lastMonth: number(e['lastMonth'])),
      ],
      expensesByCategory: [
        for (final e in list('monthlyExpensesByCategory'))
          (category: e['category'] as String? ?? 'Other', total: number(e['total'])),
      ],
      pockets: [
        for (final e in list('expensesPerPocket')) Pocket.fromJson(e['pocket'] as Map<String, dynamic>),
      ],
    );
  }
}

Future<List<Pocket>> fetchPockets(Session session) async => [
  for (final e in await session.get('/api/pocket') as List<dynamic>) Pocket.fromJson(e as Map<String, dynamic>),
];

Future<Overview> fetchOverview(Session session) async =>
    Overview.fromJson(await session.get('/api/analytics/overview') as Map<String, dynamic>);
