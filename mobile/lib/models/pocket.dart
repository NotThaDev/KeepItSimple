class Pocket {
  const Pocket({
    required this.id,
    required this.name,
    required this.balance,
    required this.currency,
  });

  final int id;
  final String name;
  final double balance;
  final String currency;

  factory Pocket.fromJson(Map<String, dynamic> json) => Pocket(
    id: json['id'] as int,
    name: json['name'] as String,
    balance: (json['balance'] as num).toDouble(),
    currency: json['currency'] as String,
  );
}
