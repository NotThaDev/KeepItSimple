const _symbols = <String, String>{
  'EUR': '€',
  'USD': '\$',
  'GBP': '£',
  'JPY': '¥',
  'CHF': 'CHF',
  'CAD': 'CA\$',
  'AUD': 'A\$',
  'INR': '₹',
  'CNY': 'CN¥',
};

const _monthLabels = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// en-US formatting without intl: fixed decimals, comma thousands, leading minus.
String _formatNumber(num value, int digits) {
  final fixed = value.abs().toStringAsFixed(digits);
  final dot = fixed.indexOf('.');
  final intPart = dot == -1 ? fixed : fixed.substring(0, dot);
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buffer.write(',');
    buffer.write(intPart[i]);
  }
  if (dot != -1) buffer.write(fixed.substring(dot));
  return buffer.toString();
}

/// Matches the web: the symbol goes before the sign, so -12 gives "€-12.00".
String formatAmount(num amount, [String? currency, int digits = 2]) {
  final number = _formatNumber(amount, digits);
  return currency == null ? number : '${currencySymbol(currency)}$number';
}

String currencySymbol(String code) => _symbols[code] ?? code;

String formatPercent(num ratio) => '${_formatNumber(ratio * 100, 0)}%';

String monthLabel(int month) =>
    month < 1 || month > 12 ? '$month' : _monthLabels[month - 1];

/// Local time as '3 Dec, 18:20', with the year when it is not the current one.
String formatUpdated(DateTime time) {
  final local = time.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  final year = local.year == DateTime.now().year ? '' : ' ${local.year}';
  return '${local.day} ${monthLabel(local.month)}$year, ${two(local.hour)}:${two(local.minute)}';
}
