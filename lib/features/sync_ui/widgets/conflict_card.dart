import 'package:material_ui/material_ui.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import 'conflict_diff_sheet.dart';

/// Conflict resolution card — editorial split-view layout.
///
/// The local version gets the primary theme tint and the incoming remote
/// version gets a secondary tint, making the decision visually intuitive.
class ConflictCard extends StatelessWidget {
  const ConflictCard({
    super.key,
    required this.noteTitle,
    required this.localDeviceName,
    required this.remoteDeviceName,
    this.localUpdatedAt,
    this.remoteUpdatedAt,
    this.contentPreview,
    this.localContent,
    this.remoteContent,
    this.onResolved,
  });

  final String noteTitle;
  final String localDeviceName;
  final String remoteDeviceName;
  final DateTime? localUpdatedAt;
  final DateTime? remoteUpdatedAt;
  final String? contentPreview;
  final String? localContent;
  final String? remoteContent;
  final void Function(String choice)? onResolved;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HugeIcon(
                icon: HugeIcons.strokeRoundedAlertCircle,
                color: scheme.error,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Conflict: $noteTitle',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Edited independently on both devices. Choose which version to keep.',
            style: TextStyle(
              fontSize: 12,
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          if ((contentPreview != null && contentPreview!.isNotEmpty) ||
              (localContent != null && localContent!.isNotEmpty) ||
              (remoteContent != null && remoteContent!.isNotEmpty)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (contentPreview != null && contentPreview!.isNotEmpty)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        contentPreview!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    showConflictDiffSheet(
                      context,
                      noteTitle: noteTitle,
                      localDeviceName: localDeviceName,
                      remoteDeviceName: remoteDeviceName,
                      localText: localContent ?? '',
                      remoteText: remoteContent ?? (contentPreview ?? ''),
                      localUpdatedAt: localUpdatedAt,
                      remoteUpdatedAt: remoteUpdatedAt,
                      onResolved: onResolved,
                    );
                  },
                  icon: HugeIcon(
                    icon: HugeIcons.strokeRoundedGitFork,
                    size: 16,
                    color: scheme.primary,
                  ),
                  label: const Text(
                    'Diff',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Local version.
                Expanded(
                  child: _VersionPanel(
                    tint: scheme.primary,
                    containerColor:
                        scheme.primaryContainer.withValues(alpha: 0.6),
                    onContainerColor: scheme.onPrimaryContainer,
                    icon: HugeIcons.strokeRoundedSmartPhone01,
                    deviceName: localDeviceName,
                    label: 'This device',
                    updatedAt: localUpdatedAt,
                    actionLabel: 'Keep this device',
                    onAction: () => _resolve(context, 'local'),
                  ),
                ),
                const SizedBox(width: 12),
                // Incoming remote version.
                Expanded(
                  child: _VersionPanel(
                    tint: scheme.tertiary,
                    containerColor:
                        scheme.tertiaryContainer.withValues(alpha: 0.6),
                    onContainerColor: scheme.onTertiaryContainer,
                    icon: HugeIcons.strokeRoundedLayers01,
                    deviceName: remoteDeviceName,
                    label: 'Incoming',
                    updatedAt: remoteUpdatedAt,
                    actionLabel: 'Keep incoming',
                    onAction: () => _resolve(context, 'remote'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () => _resolve(context, 'both'),
            icon: HugeIcon(
                icon: HugeIcons.strokeRoundedCopyPlus,
                size: 18,
                color: scheme.onSurface),
            label: const Text(
              'Keep both',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _resolve(BuildContext context, String choice) {
    if (onResolved != null) {
      onResolved!(choice);
    } else {
      Navigator.of(context).pop(choice);
    }
  }
}

class _VersionPanel extends StatelessWidget {
  const _VersionPanel({
    required this.tint,
    required this.containerColor,
    required this.onContainerColor,
    required this.icon,
    required this.deviceName,
    required this.label,
    this.updatedAt,
    required this.actionLabel,
    required this.onAction,
  });

  final Color tint;
  final Color containerColor;
  final Color onContainerColor;
  final List<List<dynamic>> icon;
  final String deviceName;
  final String label;
  final DateTime? updatedAt;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: containerColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tint.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HugeIcon(icon: icon, size: 18, color: tint),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  deviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: onContainerColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: tint,
            ),
          ),
          if (updatedAt != null) ...[
            const SizedBox(height: 4),
            Text(
              DateFormat.yMMMd().add_jm().format(updatedAt!),
              style: TextStyle(
                fontSize: 12,
                color: onContainerColor.withValues(alpha: 0.7),
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: tint,
                foregroundColor: onContainerColor,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: onAction,
              child: Text(
                actionLabel,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
