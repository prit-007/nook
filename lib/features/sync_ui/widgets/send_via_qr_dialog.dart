import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../sync/sync_orchestrator.dart';
import '../../../sync/transport/sync_transport.dart';
import '../sync_pairing_screen.dart';
import 'incoming_pairing_card.dart';
import 'qr_display_card.dart';

/// Desktop "send to mobile" flow. The desktop shows its QR code; the mobile
/// scans it, dials the desktop, and approves pairing — then the desktop pushes
/// the selected notes back to the mobile.
///
/// Opens [noteIds] to transfer once the mobile has paired. Returns true when a
/// transfer was actually sent, false if the user backed out or nothing paired.
Future<bool> showSendViaQrDialog(
  BuildContext context, {
  required List<String> noteIds,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SendViaQrDialog(noteIds: noteIds),
  ).then((result) => result ?? false);
}

class _SendViaQrDialog extends ConsumerStatefulWidget {
  const _SendViaQrDialog({required this.noteIds});

  final List<String> noteIds;

  @override
  ConsumerState<_SendViaQrDialog> createState() => _SendViaQrDialogState();
}

class _SendViaQrDialogState extends ConsumerState<_SendViaQrDialog> {
  List<String> _ownAddresses = const [];
  bool _pairingPushed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _showPairingScreen(PairingRequest request) async {
    if (!mounted) return;
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SyncPairingScreen(
          pairingCode: request.pairingCode,
          deviceName: request.remoteDeviceName,
          onConfirm: () async {
            await ref.read(syncOrchestratorProvider.notifier).confirmPairing();
            return ref.read(syncOrchestratorProvider).phase != SyncPhase.error;
          },
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await _confirmed();
    } else if (mounted) {
      _pairingPushed = false;
    }
  }

  Future<void> _start() async {
    final notifier = ref.read(syncOrchestratorProvider.notifier);
    await notifier.startAdvertising();
    if (!mounted) return;
    setState(() {
      _ownAddresses = notifier.localMultiaddresses;
    });
  }

  Future<void> _confirmed() async {
    if (!mounted) return;
    await ref.read(syncOrchestratorProvider.notifier).stop();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final syncState = ref.watch(syncOrchestratorProvider);
    // Prefer an IPv4 address (see [preferredMultiaddress]) so the scanned
    // code routes reliably on LANs.
    final primaryAddress = preferredMultiaddress(_ownAddresses);

    // When a pairing request arrives, push the full-screen SyncPairingScreen
    // so both devices display the same prominent code view simultaneously.
    ref.listen<SyncOrchestratorState>(
      syncOrchestratorProvider,
      (prev, next) {
        final request = next.pendingPairing;
        if (request != null &&
            (prev?.pendingPairing == null) &&
            !_pairingPushed) {
          _pairingPushed = true;
          _showPairingScreen(request);
        }
      },
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        ref.read(syncOrchestratorProvider.notifier).stop();
        if (context.mounted) Navigator.of(context).pop(false);
      },
      child: AlertDialog(
        title: const Text('Send to phone'),
        content: SizedBox(
          width: 340,
          height: 460,
          child: syncState.pendingPairing != null
              ? SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedSmartPhone01,
                            color: scheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'A phone found your code — approve the '
                              'pairing, then it will receive the notes.',
                              style: TextStyle(
                                fontSize: 13,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      IncomingPairingCard(onAccept: _confirmed),
                      const SizedBox(height: 16),
                      FilledButton.tonal(
                        onPressed: () {
                          Navigator.of(context).pop(false);
                          ref.read(syncOrchestratorProvider.notifier).stop();
                        },
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Ask the phone to open "Receive notes" and scan this '
                      'code.',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (primaryAddress.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      )
                    else
                      QrDisplayCard(
                        data: primaryAddress,
                        title: 'Scan to receive',
                        caption: 'Show this QR code to the phone.',
                      ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop(false);
                        ref.read(syncOrchestratorProvider.notifier).stop();
                      },
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
        ),
        actions: const [],
      ),
    );
  }
}
