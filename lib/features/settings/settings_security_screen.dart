import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/haptics/haptics.dart';
import '../../core/providers/biometric_provider.dart';
import '../../core/providers/pin_provider.dart';
import '../../core/providers/screenshot_blocker_provider.dart';
import '../../core/providers/vault_password_provider.dart';
import '../../core/security/dek_manager.dart';
import '../../core/security/recovery_key_provider.dart';
import '../../core/widgets/dock_safe_area.dart';
import '../../core/widgets/safe_back_button.dart';
import '../../features/security/pin_entry_screen.dart';
import '../../features/security/recovery_key_dialog.dart';
import '../../features/security/vault_password_dialog.dart';

class SettingsSecurityScreen extends ConsumerWidget {
  const SettingsSecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final gate = ref.watch(biometricGateProvider);
    final blocker = ref.watch(screenshotBlockerProvider);
    final pinProv = ref.watch(pinProvider);
    final vaultProv = ref.watch(vaultPasswordProvider);

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        leading: const SafeBackButton(fallbackRoute: '/settings'),
        title: const Text(
          'Security',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.5),
        ),
        backgroundColor: Colors.transparent,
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
            _buildGlassCard(
              scheme,
              child: ListTile(
                leading: HugeIcon(
                  icon: HugeIcons.strokeRoundedDatabaseLocked,
                  color: scheme.primary,
                  size: 28,
                ),
                title: const Text(
                  'Encrypted at Rest',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  vaultProv.enabled
                      ? 'SQLCipher AES-256 · Key wrapped by Vault Password'
                      : 'SQLCipher AES-256 · Key stored in device keystore',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildGlassCard(
              scheme,
              child: SwitchListTile.adaptive(
                title: const Text(
                  'Biometric Lock',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Secure vault with Face ID or fingerprint',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                secondary: HugeIcon(
                  icon: HugeIcons.strokeRoundedFingerPrint,
                  color: scheme.primary,
                  size: 28,
                ),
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
            const SizedBox(height: 16),
            _buildGlassCard(
              scheme,
              child: SwitchListTile.adaptive(
                title: const Text(
                  'Block Screenshots',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Prevent screen recording and captures',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                secondary: HugeIcon(
                  icon: HugeIcons.strokeRoundedBlockGame,
                  color: scheme.primary,
                  size: 28,
                ),
                value: blocker.blocked,
                activeThumbColor: scheme.primary,
                onChanged: (value) {
                  HapticFeedback.lightImpact();
                  ref.read(screenshotBlockerProvider).setBlocked(value);
                },
              ),
            ),
            if (gate.enabled) ...[
              const SizedBox(height: 32),
              Padding(
                padding: const EdgeInsets.only(left: 16, bottom: 8),
                child: Text(
                  'Auto-lock timer',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                    color: scheme.primary,
                  ),
                ),
              ),
              _buildGlassCard(
                scheme,
                child: Column(
                  children: [
                    for (final duration in AutoLockDuration.values)
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref
                                .read(biometricGateProvider)
                                .setAutoLockDuration(duration);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _labelFor(duration),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (gate.autoLockDuration == duration)
                                  HugeIcon(
                                    icon: HugeIcons
                                        .strokeRoundedCheckmarkCircle01,
                                    color: scheme.primary,
                                    size: 22,
                                  )
                                else
                                  HugeIcon(
                                    icon: HugeIcons.strokeRoundedCircle,
                                    color: scheme.onSurfaceVariant
                                        .withValues(alpha: 0.6),
                                    size: 22,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildGlassCard(
                scheme,
                child: ListTile(
                  leading: HugeIcon(
                    icon: HugeIcons.strokeRoundedLock,
                    color: scheme.primary,
                    size: 24,
                  ),
                  title: const Text(
                    'Lock Vault Now',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Immediately lock app and require authentication',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  trailing: const HugeIcon(
                    icon: HugeIcons.strokeRoundedArrowRight01,
                    size: 18,
                  ),
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    ref.read(biometricGateProvider).lock();
                  },
                ),
              ),
            ],
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 8),
              child: Text(
                'Pin fallback',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: scheme.primary,
                ),
              ),
            ),
            _buildGlassCard(
              scheme,
              child: SwitchListTile.adaptive(
                title: const Text(
                  'PIN Access',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  pinProv.enabled
                      ? 'PIN is set'
                      : 'Set a PIN as biometric fallback',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                secondary: HugeIcon(
                  icon: pinProv.enabled
                      ? HugeIcons.strokeRoundedLock
                      : HugeIcons.strokeRoundedKey01,
                  color: scheme.primary,
                  size: 28,
                ),
                value: pinProv.enabled,
                activeThumbColor: scheme.primary,
                onChanged: (value) async {
                  unawaited(HapticFeedback.lightImpact());
                  if (value) {
                    final result = await Navigator.of(context).push<bool>(
                      EditorialPageRoute(
                        builder: (_) => const PinEntryScreen(isSetup: true),
                      ),
                    );
                    if (result != true) return;
                  } else {
                    await ref.read(pinProvider).clearPin();
                  }
                },
              ),
            ),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 8),
              child: Text(
                'Vault password',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: scheme.primary,
                ),
              ),
            ),
            _buildGlassCard(
              scheme,
              child: SwitchListTile.adaptive(
                title: const Text(
                  'Vault password',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  vaultProv.enabled
                      ? 'Locked notes also require this password'
                      : 'Second secret for locked notes (session gate)',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                secondary: HugeIcon(
                  icon: vaultProv.enabled
                      ? HugeIcons.strokeRoundedLock
                      : HugeIcons.strokeRoundedKey01,
                  color: scheme.primary,
                  size: 28,
                ),
                value: vaultProv.enabled,
                activeThumbColor: scheme.primary,
                onChanged: (value) async {
                  unawaited(HapticFeedback.lightImpact());
                  if (value) {
                    final ok = await showSetVaultPasswordDialog(context);
                    if (!ok) return;
                  } else {
                    await ref.read(vaultPasswordProvider).clearPassword();
                  }
                },
              ),
            ),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 8),
              child: Text(
                'Vault recovery',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: scheme.primary,
                ),
              ),
            ),
            _buildGlassCard(
              scheme,
              child: ListTile(
                leading: HugeIcon(
                  icon: HugeIcons.strokeRoundedShield01,
                  color: scheme.primary,
                  size: 24,
                ),
                title: const Text(
                  'Recovery Key',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  vaultProv.enabled
                      ? '24-word phrase to restore vault if password is lost'
                      : 'Enable a vault password first to protect & recover your vault',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                trailing: const HugeIcon(
                  icon: HugeIcons.strokeRoundedArrowRight01,
                  size: 18,
                ),
                onTap: () async {
                  unawaited(AppHaptics.medium());
                  if (!vaultProv.enabled) {
                    await showSetVaultPasswordDialog(context);
                    return;
                  }
                  final dek = vaultProv.sessionDek;
                  if (dek == null) {
                    final unlocked = await ensureVaultUnlocked(context, ref);
                    if (!unlocked || !context.mounted) return;
                  }
                  final activeDek = ref.read(vaultPasswordProvider).sessionDek;
                  if (activeDek == null || !context.mounted) return;
                  final words = generateRecoveryKey();
                  final confirmed =
                      await showRecoveryKeyDialog(context, words: words);
                  if (confirmed == true) {
                    await DekManager().wrapDekWithRecoveryKey(activeDek, words);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Recovery key verified and linked to vault.'),
                        ),
                      );
                    }
                  }
                },
              ),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassCard(ColorScheme scheme, {required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          // Material keeps SwitchListTile ink splashes on top of the frosted
          // background (avoids the "ink splashes may be invisible" warning).
          child: Material(
            type: MaterialType.transparency,
            child: child,
          ),
        ),
      ),
    );
  }

  static String _labelFor(AutoLockDuration d) => switch (d) {
        AutoLockDuration.immediately => 'Immediately',
        AutoLockDuration.oneMinute => 'After 1 minute',
        AutoLockDuration.fiveMinutes => 'After 5 minutes',
        AutoLockDuration.fifteenMinutes => 'After 15 minutes',
        AutoLockDuration.thirtyMinutes => 'After 30 minutes',
        AutoLockDuration.oneHour => 'After 1 hour',
        AutoLockDuration.never => 'Never',
      };
}
