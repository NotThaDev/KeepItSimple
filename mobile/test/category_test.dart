import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/models/category.dart';

Category parse(int id, String? key, String name, Object? color) =>
    Category.fromJson({'id': id, 'key': key, 'name': name, 'kind': 'Expense', 'group': 'x', 'icon': 'Tag', 'color': color});

void main() {
  test('finds system and custom categories by id', () {
    final categories = Categories([parse(2, 'Food', 'Food', '#4CAF50'), parse(1000, null, 'My dog', '#0d9488')]);
    expect(categories[2].color, const Color(0xFF4CAF50));
    expect(categories[1000].name, 'My dog');
    expect(categories[1000].color, const Color(0xFF0D9488));
  });

  test('unknown ids give Other, from the API or built in', () {
    expect(Categories([parse(21, 'Other', 'Altro', '#111111')])[999].name, 'Altro');
    expect(Categories([])[null].name, 'Other');
  });

  test('byKey finds a system category or gives null', () {
    final categories = Categories([parse(2, 'Food', 'Food', '#4CAF50'), parse(1000, null, 'My dog', '#0d9488')]);
    expect(categories.byKey('Food')?.id, 2);
    expect(categories.byKey('Rent'), isNull);
  });

  test('a bad colour is grey, not a crash', () {
    for (final color in ['', null, '#12', 'red', '#GGGGGG']) {
      expect(parse(1, null, 'x', color).color, const Color(0xFF9E9E9E));
    }
  });
}
