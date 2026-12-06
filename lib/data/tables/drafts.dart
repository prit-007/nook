import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// An unfinished capture that has not been turned into a note yet.
///
/// Drafts are local-only (never synced) and survive an accidental dismissal
/// of the quick-write card, so a half-typed thought is never lost.
class Drafts extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();

  /// Note type the draft was captured as: text | checklist | doodle | voice |
  /// reminder.
  TextColumn get type => text().withDefault(const Constant('text'))();

  /// ISO-8601 timestamp of a pending reminder, when the draft is a reminder.
  DateTimeColumn get remindAt => dateTime().nullable()();

  DateTimeColumn get createdAt => dateTime().clientDefault(DateTime.now)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(DateTime.now)();

  @override
  Set<Column> get primaryKey => {id};
}
