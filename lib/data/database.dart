import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../core/providers/talker_provider.dart';
import '../core/security/dek_manager.dart';
import '../core/security/secure_kv_store.dart';
import 'tables/notebooks.dart';
import 'tables/notes.dart';
import 'tables/checklist_items.dart';
import 'tables/attachments.dart';
import 'tables/tags.dart';
import 'tables/note_tags.dart';
import 'tables/note_links.dart';
import 'tables/note_revisions.dart';
import 'tables/reminders.dart';
import 'tables/templates.dart';
import 'tables/trusted_devices.dart';
import 'tables/sync_log.dart';
import 'tables/drafts.dart';

part 'database.g.dart';

@DriftDatabase(tables: [
  Notebooks,
  Notes,
  ChecklistItems,
  Attachments,
  Tags,
  NoteTags,
  NoteLinks,
  NoteRevisions,
  Reminders,
  Templates,
  TrustedDevices,
  SyncLog,
  Drafts,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 13;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement(
            'CREATE VIRTUAL TABLE notes_fts USING fts5(id UNINDEXED, title, plainText)',
          );
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(attachments, attachments.deleted);
            await m.addColumn(attachments, attachments.deletedAt);
          }
          if (from < 3) {
            await m.addColumn(notebooks, notebooks.deleted);
            await m.addColumn(notebooks, notebooks.deletedAt);
            await m.addColumn(tags, tags.deleted);
            await m.addColumn(tags, tags.deletedAt);
          }
          if (from < 4) {
            await m.createTable(noteRevisions);
          }
          if (from < 5) {
            await m.createTable(noteLinks);
          }
          if (from < 6) {
            await m.createTable(reminders);
          }
          if (from < 7) {
            await m.createTable(templates);
          }
          if (from < 8) {
            await m.createTable(trustedDevices);
          }
          if (from < 9) {
            await m.addColumn(notes, notes.fontStyle);
          }
          if (from < 10) {
            await m.addColumn(notes, notes.archived);
          }
          if (from < 11) {
            await m.addColumn(notebooks, notebooks.parentId);
          }
          if (from < 12) {
            await m.addColumn(noteTags, noteTags.deleted);
            await m.addColumn(noteTags, noteTags.deletedAt);
            await m.addColumn(notes, notes.hlc);
            await m.addColumn(notebooks, notebooks.hlc);
          }
          if (from < 13) {
            await m.createTable(drafts);
            final attCols = await customSelect(
              "PRAGMA table_info('attachments')",
            ).get();
            final hasDuration = attCols.any(
              (r) => r.read<String>('name') == 'duration_ms',
            );
            if (!hasDuration) {
              await m.addColumn(attachments, attachments.durationMs);
            }
            final remCols = await customSelect(
              "PRAGMA table_info('reminders')",
            ).get();
            final hasSnoozed = remCols.any(
              (r) => r.read<String>('name') == 'snoozed_until',
            );
            if (!hasSnoozed) {
              await m.addColumn(reminders, reminders.snoozedUntil);
            }
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA secure_delete = ON;');
        },
      );
}

/// Opens an in-memory database for testing.
AppDatabase createTestDatabase() {
  return AppDatabase(NativeDatabase.memory());
}

const _secureStorage = FlutterSecureStorage();
const _keyStorageKey = 'db_encryption_key';

String _generateRandomKey(int byteLength) {
  final random = Random.secure();
  final bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
  return base64.encode(bytes);
}

Future<String> _readOrCreateEncryptionKey() async {
  try {
    final existing = await _secureStorage.read(key: _keyStorageKey);
    if (existing != null && existing.isNotEmpty) {
      nookLog(
        NookLogKey.security,
        'DB encryption key read from keystore',
        LogLevel.debug,
      );
      return existing;
    }
  } on Exception catch (e) {
    // A read failure here is concerning — the key may be corrupted.
    // Log the actual error so production issues are diagnosable.
    // Re-throw instead of silently generating a new key, which would
    // orphan all existing encrypted data.
    nookLog(
      NookLogKey.security,
      'DB encryption key read failed ($e)',
      LogLevel.error,
    );
    rethrow;
  }

  final key = _generateRandomKey(32);
  await _secureStorage.write(key: _keyStorageKey, value: key);
  nookLog(NookLogKey.security, 'DB encryption key generated', LogLevel.info);
  return key;
}

/// Opens the production encrypted database.
///
/// Requires the `sqlite3` build hook to bundle SQLCipher (see `pubspec.yaml`,
/// `hooks.user_defines.sqlite3.source = sqlcipher`) so that `PRAGMA key` is
/// understood by the underlying SQLite binary. `flutter_secure_storage`
/// persists the encryption key in the platform keystore (or wrapped under the
/// vault password when C2 DEK wrapping is enabled via [DekManager]).
///
/// If [overrideKey] is omitted and C2 DEK wrapping is active, throws
/// [VaultLockedException] so the database is never opened without unwrapping.
///
/// The biometric gate (`local_auth`) should be checked by the app layer
/// before calling this function, per ADR 0005.
Future<AppDatabase> openEncryptedDatabase({
  String? overrideKey,
  SecureKeyValueStore? store,
}) async {
  final String key;
  if (overrideKey != null && overrideKey.isNotEmpty) {
    key = overrideKey;
  } else {
    final dekManager = DekManager(store: store);
    if (await dekManager.isWrapped()) {
      throw const VaultLockedException();
    }
    key = await _readOrCreateEncryptionKey();
  }

  final dir = await getApplicationDocumentsDirectory();
  final dbFile = File(p.join(dir.path, 'notes.db'));
  nookLog(
    NookLogKey.database,
    'Opening encrypted DB at ${dbFile.path}',
    LogLevel.info,
  );

  return AppDatabase(
    NativeDatabase.createInBackground(
      dbFile,
      setup: (database) {
        database.execute("PRAGMA key = '$key';");
        database.execute('PRAGMA cipher_page_size = 4096;');
        database.execute('PRAGMA journal_mode = WAL;');
      },
      enableMigrations: true,
    ),
  );
}
