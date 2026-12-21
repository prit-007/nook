import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_info.dart';
import '../../core/providers/biometric_provider.dart';
import '../../core/providers/screenshot_blocker_provider.dart';
import '../../core/providers/talker_provider.dart';
import '../../core/providers/voice_preference_provider.dart';
import '../../core/theme/nook_tokens.dart';
import '../../core/widgets/dock_safe_area.dart';
import '../../core/widgets/safe_back_button.dart';
import '../../sync/sync_orchestrator.dart';
import 'providers/vault_stats_provider.dart';
import 'widgets/offline_voice_models_sheet.dart';

/// Settings root screen.
/// Frosted glass section cards with tight macro-typography and tactile
/// haptic feedback. HugeIcons iconography throughout.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final gate = ref.watch(biometricGateProvider);
    final screenshotBlocker = ref.watch(screenshotBlockerProvider);
    final vaultStats = ref.watch(vaultStatsProvider);
    final syncState = ref.watch(syncOrchestratorProvider);
    final deviceCount = syncState.devices.length;
    final logCount = ref.watch(talkerLogCountProvider).maybeWhen(
          data: (count) => '$count entries',
          orElse: () => '\u2014',
        );
    final version = ref.watch(appInfoProvider).maybeWhen(
          data: (info) => info.version,
          orElse: () => '',
        );

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        leading: (GoRouter.maybeOf(context)?.canPop() ?? false)
            ? const SafeBackButton(fallbackRoute: '/home')
            : null,
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.5),
        ),
        centerTitle: false,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      body: DesktopConstrainedBody(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            DockSafeArea.bottomOf(context) + 16,
          ),
          children: [
            _Section(
              title: 'Appearance',
              children: [
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedSwatch,
                  title: 'Theme & Colors',
                  value: 'System',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/appearance');
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            _Section(
              title: 'Security & Privacy',
              children: [
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedFingerPrint,
                  title: 'Biometric Lock',
                  trailing: Switch.adaptive(
                    value: gate.enabled,
                    activeThumbColor: scheme.primary,
                    onChanged: (value) => unawaited(() async {
                      unawaited(HapticFeedback.lightImpact());
                      final gate = ref.read(biometricGateProvider);
                      if (!value) {
                        gate.setEnabled(false);
                        return;
                      }
                      final enabled = await gate.enableWithVerification();
                      if (!enabled && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Authentication is unavailable on this device.',
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }()),
                  ),
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedTimer01,
                  title: 'Auto-Lock Timer',
                  value: _autoLockLabel(gate.autoLockDuration),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/security');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedBlockGame,
                  title: 'Screenshot Blocking',
                  trailing: Switch.adaptive(
                    value: screenshotBlocker.blocked,
                    activeThumbColor: scheme.primary,
                    onChanged: (value) {
                      HapticFeedback.lightImpact();
                      ref.read(screenshotBlockerProvider).setBlocked(value);
                    },
                  ),
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedMic01,
                  title: 'Voice Dictation',
                  value: ref.watch(voicePreferenceProvider).enabled
                      ? 'On · uses device speech service'
                      : 'Off by default',
                  trailing: Switch.adaptive(
                    value: ref.watch(voicePreferenceProvider).enabled,
                    activeThumbColor: scheme.primary,
                    onChanged: (value) {
                      HapticFeedback.lightImpact();
                      ref.read(voicePreferenceProvider).setEnabled(value);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _Section(
              title: 'Storage & Sync',
              children: [
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedHardDrive,
                  title: 'Storage Used',
                  value: vaultStats.maybeWhen(
                    data: (stats) => '${formatBytes(stats.dbBytes)} '
                        '\u00b7 ${stats.noteCount} notes',
                    orElse: () => '\u2014',
                  ),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/storage');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedUpload01,
                  title: 'Export Vault',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/storage');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedArchive,
                  title: 'Archive',
                  value: 'Long-term inactive notes',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/archive');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedDelete01,
                  title: 'Trash / Bin',
                  value: '30-day retention',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/trash');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedAlarmClock,
                  title: 'Reminders',
                  value: 'Scheduled alerts',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/reminders');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedDashboardSquare01,
                  title: 'Home Screen Widgets',
                  value: '3 widgets · Mockups',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/widgets');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedCheckList,
                  title: 'Open Tasks',
                  value: 'Cross-note checklists',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/tasks');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedShieldKey,
                  title: 'Encrypted Backup',
                  value: '.nookbackup',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/backup');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedMic01,
                  title: 'Offline Voice Models',
                  value: 'SHA-256 verified',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    showModalBottomSheet<void>(
                      context: context,
                      useRootNavigator: true,
                      useSafeArea: true,
                      showDragHandle: true,
                      builder: (_) => const OfflineVoiceModelsSheet(),
                    );
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedWifi01,
                  title: 'Peer Sync',
                  value: 'Send & receive',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/sync');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedSmartPhone01,
                  title: 'Paired Devices',
                  value: deviceCount > 0 ? '$deviceCount active' : 'None',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/sync-devices');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedTransactionHistory,
                  title: 'Sync History',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/sync/history');
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            _Section(
              title: 'Developer',
              children: [
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedComputerTerminal01,
                  title: 'App Logs',
                  value: logCount,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/logs');
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            _Section(
              title: 'About',
              children: [
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedSecurityCheck,
                  title: 'Privacy Policy',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/privacy');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedCode,
                  title: 'Open Source Licenses',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    showLicensePage(context: context);
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedInformationCircle,
                  title: 'Version',
                  value: version,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    context.push('/settings/about');
                  },
                ),
                _SettingsTile(
                  icon: HugeIcons.strokeRoundedPlay,
                  title: 'Replay Onboarding',
                  onTap: () async {
                    unawaited(HapticFeedback.lightImpact());
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('onboarding_completed', false);
                    if (context.mounted) context.go('/onboarding');
                  },
                ),
              ],
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}

String _autoLockLabel(AutoLockDuration duration) => switch (duration) {
      AutoLockDuration.immediately => 'Immediately',
      AutoLockDuration.oneMinute => '1 minute',
      AutoLockDuration.fiveMinutes => '5 minutes',
      AutoLockDuration.fifteenMinutes => '15 minutes',
      AutoLockDuration.thirtyMinutes => '30 minutes',
      AutoLockDuration.oneHour => '1 hour',
      AutoLockDuration.never => 'Never',
    };

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.primary,
              letterSpacing: 0.2,
            ),
          ),
        ),
        ClipRRect(
          borderRadius: context.tokens.borderRadiusXl,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              borderRadius: context.tokens.borderRadiusXl,
            ),
            child: Column(children: children),
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    this.value,
    this.trailing,
    this.onTap,
  });
  final dynamic icon;
  final String title;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: HugeIcon(icon: icon, size: 20, color: scheme.onSurface),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (value != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        value!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (trailing != null)
                trailing!
              else if (onTap != null)
                HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowRight01,
                  size: 18,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
