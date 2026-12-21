import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import '../../core/providers/database_provider.dart';
import '../../core/widgets/safe_back_button.dart';
import '../../data/database.dart';
import '../../data/repositories/note_repository.dart';
import '../../data/repositories/sync_log_repository.dart';
import '../../data/tables/sync_log.dart';

/// Sync history screen — past transfers.
class SyncHistoryScreen extends ConsumerStatefulWidget {
  const SyncHistoryScreen({super.key});

  @override
  ConsumerState<SyncHistoryScreen> createState() => _SyncHistoryScreenState();
}

class _SyncHistoryScreenState extends ConsumerState<SyncHistoryScreen> {
  int _refreshKey = 0;

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(databaseProvider);
    final repo = SyncLogRepository(db);

    return Scaffold(
      appBar: AppBar(
        leading: const SafeBackButton(fallbackRoute: '/sync'),
        title: const Text('Sync History'),
        actions: [
          IconButton(
            icon: Builder(
                builder: (context) => HugeIcon(
                    icon: HugeIcons.strokeRoundedDelete02,
                    size: 24,
                    color: Theme.of(context).colorScheme.onSurface)),
            tooltip: 'Clear History',
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Clear History'),
                  content: const Text(
                    'Are you sure you want to clear all sync history?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              );
              if (confirmed == true && mounted) {
                await repo.clearHistory();
                setState(() => _refreshKey++);
              }
            },
          ),
        ],
      ),
      body: DesktopConstrainedBody(
        child: FutureBuilder<List<SyncLogData>>(
          key: ValueKey(_refreshKey),
          future: repo.getRecentLogs(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            final logs = snapshot.data ?? [];

            if (logs.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HugeIcon(
                      icon: HugeIcons.strokeRoundedTransactionHistory,
                      size: 64,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant
                          .withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No sync history yet',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              itemCount: logs.length,
              itemBuilder: (context, index) {
                final log = logs[index];
                return ListTile(
                  key: ValueKey('${log.timestamp}-${log.noteId}'),
                  leading: HugeIcon(
                      icon: _actionIcon(log.action),
                      size: 24,
                      color: Theme.of(context).colorScheme.onSurface),
                  title: Text(_actionLabel(log.action)),
                  subtitle: FutureBuilder<String?>(
                    future: _getNoteTitle(log.noteId),
                    builder: (context, snapshot) {
                      final title = snapshot.data;
                      final display = title ?? log.noteId;
                      return Text('${log.deviceName} - $display');
                    },
                  ),
                  trailing: Text(
                    DateFormat.yMMMd().add_jm().format(log.timestamp),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  List<List<dynamic>> _actionIcon(SyncAction action) {
    switch (action) {
      case SyncAction.sent:
        return HugeIcons.strokeRoundedSendToMobile;
      case SyncAction.received:
        return HugeIcons.strokeRoundedDownload01;
      case SyncAction.conflict:
        return HugeIcons.strokeRoundedAlert01;
    }
  }

  String _actionLabel(SyncAction action) {
    switch (action) {
      case SyncAction.sent:
        return 'Sent';
      case SyncAction.received:
        return 'Received';
      case SyncAction.conflict:
        return 'Conflict';
    }
  }

  Future<String?> _getNoteTitle(String noteId) async {
    try {
      final db = ref.read(databaseProvider);
      final note = await NoteRepository(db).getNoteById(noteId);
      return note?.title;
    } catch (_) {
      return null;
    }
  }
}
