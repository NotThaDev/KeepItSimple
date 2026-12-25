class Transaction {
  const Transaction({
    required this.id,
    required this.amount,
    required this.date,
    required this.categoryId,
    required this.pocketId,
  });

  final int id;
  final double amount;
  final DateTime date;
  final int? categoryId;
  final int pocketId;

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
    id: json['id'] as int? ?? 0,
    amount: (json['amount'] as num?)?.toDouble() ?? 0,
    date: DateTime.parse(json['date'] as String).toLocal(),
    categoryId: json['categoryId'] as int?,
    pocketId: json['pocketId'] as int? ?? 0,
  );
}
