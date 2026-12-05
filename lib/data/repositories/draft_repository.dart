import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';

/// CRUD for local-only drafts.
///
/// Drafts are never synced — they are scratch space for a thought that has
/// not been filed into a note yet.
class DraftRepository {
  DraftRepository(this._db);

  final AppDatabase _db;

  Future<List<Draft>> all() {
    return (_db.select(_db.drafts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
  }

  Future<Draft?> byId(String id) {
    return (_db.select(_db.drafts)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// The most recently touched draft — the one the quick-write card restores.
  Future<Draft?> latest() {
    return (_db.select(_db.drafts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<Draft> save({
    String? id,
    required String body,
    String title = '',
    String type = 'text',
    DateTime? remindAt,
  }) async {
    final now = DateTime.now();
    if (id == null) {
      final draftId = const Uuid().v4();
      await _db.into(_db.drafts).insert(
            DraftsCompanion.insert(
              id: Value(draftId),
              body: Value(body),
              title: Value(title),
              type: Value(type),
              remindAt: Value(remindAt),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      return (await byId(draftId))!;
    }

    await (_db.update(_db.drafts)..where((t) => t.id.equals(id))).write(
      DraftsCompanion(
        body: Value(body),
        title: Value(title),
        type: Value(type),
        remindAt: Value(remindAt),
        updatedAt: Value(now),
      ),
    );
    return (await byId(id))!;
  }

  Future<void> delete(String id) async {
    await (_db.delete(_db.drafts)..where((t) => t.id.equals(id))).go();
  }

  Future<void> clear() async {
    await _db.delete(_db.drafts).go();
  }
}
