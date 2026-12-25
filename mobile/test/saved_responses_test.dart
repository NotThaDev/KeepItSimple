import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:keepitsimple/api/saved_responses.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late SavedResponses responses;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('kis');
    responses = SavedResponses(path: '${dir.path}/test.db');
  });
  tearDown(() => dir.delete(recursive: true));

  Future<String?> body(String owner, [String path = '/p']) async => (await responses.read(owner, path))?.body;

  test('write, read and replace', () async {
    expect(await body('a'), isNull);
    await responses.write('a', '/p', '1');
    expect(await body('a'), '1');
    await responses.write('a', '/p', '2');
    expect(await body('a'), '2');
    expect((await responses.read('a', '/p'))!.savedAt.isUtc, isTrue);
  });

  test('owners do not see each other, keepOnly and clear delete', () async {
    await responses.write('a', '/p', '1');
    await responses.write('b', '/p', '2');
    expect(await body('a'), '1');
    expect(await body('b'), '2');
    await responses.keepOnly('b');
    expect(await body('a'), isNull);
    expect(await body('b'), '2');
    await responses.clear();
    expect(await body('b'), isNull);
  });

  test('a broken database never throws, and is opened again later', () async {
    final file = File('${dir.path}/test.db');
    await file.writeAsString('not a database ' * 100);
    await responses.write('a', '/p', '1');
    expect(await body('a'), isNull);
    await responses.keepOnly('a');
    await responses.clear();

    await file.delete();
    await responses.write('a', '/p', '1');
    expect(await body('a'), '1');
  });
}
