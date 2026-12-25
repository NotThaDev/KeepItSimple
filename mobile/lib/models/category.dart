import 'dart:ui';

import '../api/session.dart';

class Category {
  const Category({required this.id, required this.key, required this.name, required this.color, required this.icon});

  final int id;

  /// Fixed name of a system category; null for the user's own ones.
  final String? key;
  final String name;
  final Color color;

  /// Lucide icon name, e.g. "Utensils".
  final String icon;

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json['id'] as int,
    key: json['key'] as String?,
    name: json['name'] as String,
    color: _parseColor(json['color']),
    icon: json['icon'] as String? ?? '',
  );
}

const _grey = Color(0xFF9E9E9E);

Color _parseColor(Object? hex) {
  final rgb = hex is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex) ? int.parse(hex.substring(1), radix: 16) : null;
  return rgb == null ? _grey : Color(0xFF000000 | rgb);
}

class Categories {
  Categories(List<Category> all) : _byId = {for (final c in all) c.id: c};

  final Map<int, Category> _byId;

  late final Category _other = _byId.values.firstWhere(
    (c) => c.key == 'Other',
    orElse: () => const Category(id: 0, key: 'Other', name: 'Other', color: _grey, icon: 'MoreHorizontal'),
  );

  /// Unknown ids give "Other", as on the web.
  Category operator [](int? id) => _byId[id] ?? _other;

  Category? byKey(String key) => _byId.values.where((c) => c.key == key).firstOrNull;
}

Future<Categories> fetchCategories(Session session) async => Categories([
  for (final e in await session.get('/api/categories') as List<dynamic>) Category.fromJson(e as Map<String, dynamic>),
]);
