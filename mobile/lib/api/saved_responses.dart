import 'package:sqflite/sqflite.dart';

/// The last answer of each request, kept per user so pages have data without the server.
/// A convenience: no failure here may break loading, login or logout.
class SavedResponses {
  SavedResponses({this._path});

  final String? _path;
  Database? _db;
  // One operation at a time, in call order: a clear always wins over an earlier write.
  Future<void> _queue = Future.value();

  Future<void> write(String owner, String path, String body) => _run(
    (db) => db.insert('responses', {
      'owner': owner,
      'path': path,
      'body': body,
      'saved_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace),
  );

  Future<({String body, DateTime savedAt})?> read(String owner, String path) => _run((db) async {
    final rows = await db.query('responses', where: 'owner = ? AND path = ?', whereArgs: [owner, path]);
    if (rows.isEmpty) return null;
    return (
      body: rows.first['body'] as String,
      savedAt: DateTime.fromMillisecondsSinceEpoch(rows.first['saved_at'] as int, isUtc: true),
    );
  });

  Future<void> clear() => _run((db) => db.delete('responses'));

  Future<void> keepOnly(String owner) => _run((db) => db.delete('responses', where: 'owner != ?', whereArgs: [owner]));

  Future<T?> _run<T>(Future<T?> Function(Database db) action) {
    final result = _queue.then<T?>((_) async {
      try {
        // Stays null when opening fails, so the next call tries again.
        final db = _db ??= await openDatabase(
          _path ?? '${await getDatabasesPath()}/keepitsimple.db',
          version: 1,
          onCreate: (db, _) => db.execute(
            'CREATE TABLE responses(owner TEXT, path TEXT, body TEXT, saved_at INTEGER, PRIMARY KEY(owner, path))',
          ),
        );
        return await action(db);
      } catch (_) {
        return null;
      }
    });
    _queue = result;
    return result;
  }
}
